// ---------- Arlo's Kitty Heist: Nine Lives. Phase 2: the first heist ----------
// A crew of 1 to 4 cats slips through the cat flap of the Suburb House at night, finds the Golden Tuna Can and carries it
// back out. The owner sleeps upstairs and a Roomba roams downstairs. Noise wakes the owner; whoever is caught costs the crew
// one of its nine shared lives and turns into a ghost, until a crewmate purrs them back (once per cat per heist).
// Host-authoritative: the host runs the guards, the items, the lives and the treat; each player moves their own cat.
import * as THREE from 'three';
import { CONFIG, TEST, QS } from './kit/config.js';
import { Interp } from './kit/net.js';
import { showResults } from './kit/ui.js';
import { sfx, loadSound, audioOut } from './kit/audio.js';
import { lib } from './kit/assets.js';
import { CREW, MOTIONS, makeCat, meowSound } from './cat.js';
import { createLook } from './look.js';
import { buildHouse, rng, STOREY } from './house.js';
import { createOwner, createRoomba, ownerBrain, roombaBrain, OWNER_STATES, ROOMBA_STATES } from './guards.js';

export const ACTIONS = {
  jump: { keys: ['Space'], pad: 'A', touch: 'JUMP' },
  swat: { keys: ['KeyV'], mouse: 0, pad: 'RT', touch: 'PAW' },
  sprint: { keys: ['KeyR'], pad: 'LB', touch: 'ZOOM' },
  sneak: { keys: ['ShiftLeft', 'ShiftRight'], pad: 'LT', touch: 'SNEAK' },
  meow: { keys: ['KeyQ'], pad: 'Y', touch: 'MEOW' },
  trick: { keys: ['KeyE'], pad: 'X', touch: 'TRICK' },
  purr: { keys: ['KeyF'], pad: 'B' }, // on a phone, holding TRICK beside a ghost purrs
  pause: { keys: ['Escape'], pad: 'MENU' },
};
// the four starting cats' tricks, in CREW order
export const TRICKS = [
  { name: 'Squeeze', say: 'Slips under locked doors and unlocks them', color: '#ff8a2a' },
  { name: 'Shove', say: 'Heavy: holds the pantry plate alone, shoves things and flips the Roomba', color: '#9aa3b2' },
  { name: 'Climb', say: 'Runs up bookcases and wardrobes', color: '#c98d55' },
  { name: 'Vanish', say: 'Unseen in the dark, and can vanish for 4 seconds', color: '#b04ae0' },
];

// what can be knocked over: a library model, its size in metres, mass in kg, crash sound, and whether it shatters
const KINDS = {
  glass: { m: 'kenney-food/glass.glb', s: [0.07, 0.12, 0.07], kg: 0.25, snd: 'glass', brk: 1, c: 0xbfe6ff },
  wine: { m: 'kenney-food/glass-wine.glb', s: [0.08, 0.18, 0.08], kg: 0.2, snd: 'glass', brk: 1, c: 0xd6f0ff },
  mug: { m: 'kenney-food/mug.glb', s: [0.11, 0.1, 0.08], kg: 0.3, snd: 'plate', brk: 1, c: 0xff7a5a },
  plate: { m: 'kenney-food/plate-dinner.glb', s: [0.24, 0.03, 0.24], kg: 0.4, snd: 'plate', brk: 1, c: 0xf4f1ea },
  bowl: { m: 'kenney-food/bowl.glb', s: [0.16, 0.07, 0.16], kg: 0.35, snd: 'plate', brk: 1, c: 0x7ab8ff },
  cup: { m: 'kenney-food/cup-saucer.glb', s: [0.13, 0.08, 0.13], kg: 0.3, snd: 'plate', brk: 1, c: 0xffffff },
  apple: { m: 'kenney-food/apple.glb', s: [0.08, 0.08, 0.08], kg: 0.2, snd: 'soft', c: 0xe0262f },
  banana: { m: 'kenney-food/banana.glb', s: [0.18, 0.05, 0.07], kg: 0.15, snd: 'soft', c: 0xffd23f },
  can: { m: 'kenney-food/can.glb', s: [0.07, 0.11, 0.07], kg: 0.35, snd: 'tin', c: 0xc0c6cc },
  carton: { m: 'kenney-food/carton.glb', s: [0.08, 0.2, 0.08], kg: 0.5, snd: 'soft', c: 0xffffff },
  ketchup: { m: 'kenney-food/bottle-ketchup.glb', s: [0.06, 0.18, 0.06], kg: 0.4, snd: 'soft', c: 0xd8241f },
  pan: { m: 'kenney-food/frying-pan.glb', s: [0.32, 0.05, 0.2], kg: 0.8, snd: 'bell', c: 0x30333a },
  plant: { m: 'kenney-furniture/plantSmall1.glb', s: [0.14, 0.24, 0.14], kg: 0.8, snd: 'soft', c: 0x5aa05a },
  sack: { m: null, s: [0.42, 0.3, 0.32], kg: 2.4, snd: 'soft', c: 0xe9dcc0 },
};
const SND = { glass: ['impactGlass_heavy_000', 'impactGlass_light_001'], plate: ['impactPlate_medium_001', 'impactPlate_light_000'], soft: ['impactSoft_medium_000', 'impactSoft_heavy_001'], tin: ['impactTin_medium_000'], bell: ['impactBell_heavy_000'], step: ['footstep_wood_000', 'footstep_wood_002'], thump: ['impactWood_light_002'] };

const newStats = () => ({ loot: 0, purrs: 0, caught: 0, carried: 0 });
const blankState = () => ({ lives: 9, streak: 0, crew: {}, ghosts: {}, used: {}, carrier: null, treat: null, grabbed: false, doors: [], lamps: [], alert: false, loot: [], tp: {}, stats: {}, over: null });

export function createGame({ renderer, physics, net, input, quality, hud, settings }) {
  const G = { scene: new THREE.Scene(), cam: new THREE.PerspectiveCamera(70, 1, 0.03, 80), players: new Map(), crates: [], loot: [], t: 0, snapT: 0, sendT: 0, yaw: Math.PI, pitch: -0.3, face: Math.PI, running: false, zoom: 1, tired: false, noise: 0, idle: 0, shake: 0, over: false, camD: 1.25, lives: 9, streak: 0, ghost: false, gp: new THREE.Vector3(), trickCd: 0, vanishT: 0, calm: QS.has('calm') };
  const { scene, cam } = G; const { world, RAPIER } = physics;
  let S = blankState(), H = null, owner = null, roomba = null, Ob = null, Rb = null, treat = null, serial = 0;
  const NIGHT = 0x0b1026; scene.background = new THREE.Color(NIGHT); scene.fog = new THREE.Fog(NIGHT, 16, 40);
  renderer.toneMapping = THREE.NoToneMapping; // toon colors stay as painted
  const look = G.look = createLook(renderer, scene, { time: 'night' }); let sweepT = 0;
  if (!TEST) for (const [k, list] of Object.entries(SND)) list.forEach((f, i) => loadSound(`${k}${i}`, `assets/sounds/${f}.ogg`).catch(() => { }));
  const play = (k, gain = 1) => { const n = SND[k] ? SND[k].length : 0; if (n) sfx(`${k}${Math.floor(Math.random() * n)}`, gain, 0.9 + Math.random() * 0.2); else sfx('thud', gain); };

  // night: a dim blue fill everywhere, and the moon through the windows. The lamps and the owner's flashlight do the rest
  scene.add(new THREE.HemisphereLight(0x6f80d0, 0x141428, 0.85));
  const moon = new THREE.DirectionalLight(0x9db4ff, 1.1); moon.position.set(-7, 12, -9); moon.castShadow = true;
  Object.assign(moon.shadow.camera, { left: -11, right: 11, top: 11, bottom: -11, near: 1, far: 40 }); moon.shadow.bias = -0.0005; moon.shadow.normalBias = 0.03; scene.add(moon, moon.target);
  G.onQuality = (level, L, shChanged) => {
    moon.shadow.mapSize.set(L.map, L.map); if (moon.shadow.map) { moon.shadow.map.dispose(); moon.shadow.map = null; }
    if (shChanged) scene.traverse(o => { if (o.material) o.material.needsUpdate = true; });
  };

  // ----- the heist's own bits of screen: nine paw prints, the goal line, the red edge on the last life, the cat picker -----
  const css = document.createElement('style'); css.textContent = `
#ak-top{position:fixed;left:50%;top:104px;transform:translateX(-50%);z-index:12;text-align:center;pointer-events:none;display:none}
body.nk-ingame #ak-top{display:block}
#ak-lives{display:flex;gap:3px;justify-content:center;font-size:17px;line-height:1;filter:drop-shadow(0 1px 0 #000)}
#ak-lives i{font-style:normal;transition:opacity .3s,filter .3s}
#ak-lives i.gone{opacity:.28;filter:grayscale(1)}
#ak-goal{margin-top:5px;font-size:13px;letter-spacing:.06em;color:#fff3dc;text-shadow:0 1px 0 #000,0 0 8px rgba(0,0,0,.7)}
#ak-edge{position:fixed;inset:0;pointer-events:none;z-index:11;box-shadow:inset 0 0 130px 36px rgba(255,40,80,.6);opacity:0}
#ak-edge.on{animation:akbeat 1s infinite}
#ak-edge.ghost{opacity:1;box-shadow:inset 0 0 160px 40px rgba(150,200,255,.35);animation:none}
@keyframes akbeat{0%,100%{opacity:.25}12%{opacity:1}30%{opacity:.4}42%{opacity:.9}}
#ak-pick .ak-cats{display:grid;grid-template-columns:repeat(2,1fr);gap:10px}
#ak-pick .ak-cats button{display:flex;flex-direction:column;gap:4px;align-items:flex-start;text-align:left;padding:12px;border-left:8px solid var(--c)}
#ak-pick .ak-cats button b{font-size:17px}#ak-pick .ak-cats button span{font-size:12px;opacity:.8;text-transform:none;letter-spacing:0}
#ak-pick .ak-cats button em{font-size:11px;font-style:normal;color:var(--c)}
#ak-pick .ak-cats button.mine{outline:3px solid var(--c)}`; document.head.appendChild(css);
  const top = document.createElement('div'); top.id = 'ak-top'; top.innerHTML = '<div id="ak-lives"></div><div id="ak-goal"></div>'; document.body.appendChild(top);
  const edge = document.createElement('div'); edge.id = 'ak-edge'; document.body.appendChild(edge);
  const livesEl = top.querySelector('#ak-lives'), goalEl = top.querySelector('#ak-goal'); let livesShown = -1, goalShown = '';
  const paintLives = () => { if (livesShown === S.lives) return; livesShown = S.lives; livesEl.innerHTML = [...Array(9)].map((_, i) => `<i class="${i < S.lives ? '' : 'gone'}">🐾</i>`).join(''); livesEl.title = `${S.lives} lives`; };
  const goal = t => { if (t !== goalShown) { goalShown = t; goalEl.textContent = t; } };
  const esc = s => String(s).replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');
  G.names = {}; const name = id => (G.names[id] = (net.players.get(id) || {}).name || G.names[id] || 'Cat');
  const catName = id => CREW[S.crew[id] ?? 0].name;
  let pickEl = null;
  function showPick() {
    if (pickEl || TEST || QS.has('autopick')) return; input.wantLock = false; input.enabled = false;
    pickEl = document.createElement('div'); pickEl.className = 'nk-overlay'; pickEl.id = 'ak-pick';
    pickEl.innerHTML = `<div class="nk-panel nk-wide"><p class="nk-lbl">The Suburb House · tonight</p><h1>Pick your cat</h1><div class="ak-cats"></div><p class="nk-hint">Get in through the cat flap, find the Golden Tuna Can and carry it back out. The crew shares nine lives.</p><div class="nk-row"><button class="nk-main" data-default data-go>Start sneaking</button></div></div>`;
    pickEl.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; if (b.dataset.k != null) net.send({ t: 'pick', k: +b.dataset.k }); if (b.dataset.go != null) hidePick(); });
    pickEl.addEventListener('nk-back', hidePick); document.body.appendChild(pickEl); paintPick(); input.menu(pickEl);
  }
  function paintPick() {
    if (!pickEl) return; const owners = {}; for (const [id, k] of Object.entries(S.crew)) owners[k] = id;
    pickEl.querySelector('.ak-cats').innerHTML = TRICKS.map((T, k) => { const who = owners[k], mine = who === net.myId; return `<button data-k="${k}" style="--c:${T.color}" class="${mine ? 'mine' : ''}" ${who && !mine ? 'disabled' : ''}><b>${CREW[k].name}</b><span><b>${T.name}.</b> ${T.say}</span><em>${mine ? 'You' : who ? esc(name(who)) : 'Free'}</em></button>`; }).join('');
  }
  function hidePick() { if (!pickEl) return; pickEl.remove(); pickEl = null; input.menu(null); input.enabled = true; input.wantLock = true; input.lockPointer(); }

  // ----- the world for one heist: the house, its loose things, the treat, the loot and the guards -----
  const glassM = new THREE.MeshStandardMaterial({ color: 0xd8f0ff, transparent: true, opacity: 0.6 });
  const goldM = new THREE.MeshStandardMaterial({ color: 0xffd23f, emissive: 0xffa000, emissiveIntensity: 0.9 }); goldM.userData.noLine = 1;
  function setup(seed) {
    G.seed = seed; H = G.H = buildHouse(seed, { physics, TEST }); scene.add(H.root); const R = rng(seed ^ 0xa710);
    const mat = c => new THREE.MeshStandardMaterial({ color: c });
    const list = [...H.items.slice(0, 34), ...H.sacks.map(s => ['sack', s.x, s.y, s.z])];
    list.forEach(([kind, x, topY, z]) => {
      const K = KINDS[kind], g = new THREE.Group(); scene.add(g);
      const stand = new THREE.Mesh(new THREE.BoxGeometry(...K.s), mat(K.c)); stand.castShadow = true; g.add(stand);
      if (!TEST && K.m) lib(K.m).then(o => { const b = new THREE.Box3().setFromObject(o), s = b.getSize(new THREE.Vector3()), k = Math.min(K.s[0] / s.x, K.s[1] / s.y, K.s[2] / s.z); o.scale.setScalar(k); if (kind === 'glass' || kind === 'wine') o.traverse(n => { if (n.isMesh) n.material = glassM; }); o.updateMatrixWorld(true); const c = new THREE.Box3().setFromObject(o).getCenter(new THREE.Vector3()); o.position.sub(c); g.add(o); stand.visible = false; }).catch(() => { });
      const home = [x, topY + K.s[1] / 2 + 0.003, z], rot = (R() - 0.5) * 1.2; g.position.fromArray(home); g.rotation.y = rot;
      const body = physics.box({ mesh: g, size: K.s, pos: home, mass: K.kg, kinematic: !net.host, friction: 0.6, restitution: 0.15 });
      const q = new THREE.Quaternion().setFromEuler(new THREE.Euler(0, rot, 0)); body.setRotation({ x: q.x, y: q.y, z: q.z, w: q.w }, true);
      G.crates.push({ m: g, body, kind, K, interp: new Interp(110), home, gone: false, landed: false, by: null });
    });
    // the Golden Tuna Can
    treat = new THREE.Group(); const can = new THREE.Mesh(new THREE.CylinderGeometry(0.075, 0.075, 0.055, 20), goldM); can.castShadow = true; treat.add(can);
    const lid = new THREE.Mesh(new THREE.TorusGeometry(0.06, 0.008, 6, 20), goldM); lid.rotation.x = Math.PI / 2; lid.position.y = 0.03; treat.add(lid);
    const glow = new THREE.PointLight(0xffd23f, 1.6, 2.6, 1.5); glow.position.y = 0.2; treat.add(glow); scene.add(treat);
    // bonus loot: little gold fish biscuits on the floor
    const fishG = new THREE.OctahedronGeometry(0.045); fishG.scale(1.5, 0.7, 0.5);
    G.loot = H.rooms.filter(o => o.type !== 'hall' && o.type !== 'landing').map(o => { const m = new THREE.Mesh(fishG, goldM); m.position.set(o.x + (R() - 0.5), o.y + 0.09, o.z + (R() - 0.5) * 0.6 - 0.25); scene.add(m); return m; });
    // the guards: drawn by everyone, thought for by the host
    owner = createOwner({ scene, physics, TEST }); roomba = createRoomba({ scene, physics });
    const bedRoom = H.rooms[H.bed.room], rr = H.rooms.find(o => o.f === 0 && o.type !== 'hall' && o.type !== 'kitchen');
    Ob = { x: bedRoom.x, y: bedRoom.y, z: bedRoom.z, yaw: 0, st: 'sleep', huh: 0, path: [], goal: null, seenT: 0 };
    Rb = { x: rr.x, y: 0, z: rr.z, yaw: 0, st: 'roam', path: [], goal: null, t: 0, beepT: 0, lostT: 0 };
    G.ov = { x: Ob.x, y: Ob.y, z: Ob.z, yaw: 0, st: 0, huh: 0 }; G.rv = { x: Rb.x, z: Rb.z, yaw: 0, st: 0 };
    G.noise = 0; G.purr = {}; G.safe = {}; G.runT = {}; G.over = false; G.ghost = false; G.vanishT = 0; G.trickCd = 0; G.lastNoise = null; G.tpSerial = 0;
    look.sweep();
  }
  function teardown() {
    for (const C of G.crates) { physics.remove(C.body); scene.remove(C.m); } G.crates = [];
    for (const m of G.loot) scene.remove(m); G.loot = []; if (treat) scene.remove(treat); treat = null;
    shards.splice(0).forEach(s => scene.remove(s)); if (owner) owner.remove(); if (roomba) roomba.remove(); owner = roomba = null; if (H) H.dispose(); H = G.H = null;
  }

  // ----- the cats -----
  function tag(nm, color) {
    const c = document.createElement('canvas'); c.width = 256; c.height = 64; const x = c.getContext('2d');
    x.font = '700 34px Oxanium, sans-serif'; x.textAlign = 'center'; x.lineWidth = 6; x.strokeStyle = '#2a1424'; x.strokeText(nm, 128, 44); x.fillStyle = '#' + color.toString(16).padStart(6, '0'); x.fillText(nm, 128, 44);
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), depthTest: false, transparent: true })); s.scale.set(0.48, 0.12, 1); s.renderOrder = 5; return s;
  }
  const ghostM = new THREE.MeshBasicMaterial({ color: 0xbfe6ff, transparent: true, opacity: 0.34, depthWrite: false }), hideM = new THREE.MeshBasicMaterial({ color: 0x241c36, transparent: true, opacity: 0.4, depthWrite: false });
  for (const m of [ghostM, hideM]) { m.userData.toon = 1; m.userData.outlineParameters = { visible: false }; }
  // a cat's skin: its own coat, a ghost's pale blue, or Shade's vanish
  function setSkin(P, mode) {
    if (P.skin === mode) return; P.skin = mode; const M = mode === 'ghost' ? ghostM : hideM;
    const each = o => { if (o.isLineSegments) { o.visible = !mode; return; } if (!o.isMesh) return; if (mode) { if (!o.userData.mat0) o.userData.mat0 = o.material; o.material = M; o.castShadow = false; } else if (o.userData.mat0) { o.material = o.userData.mat0; o.userData.mat0 = null; o.castShadow = true; } };
    P.cat.root.traverse(each); P.cat.beads.forEach(each);
  }
  function setCrew(P, k) {
    const p = net.players.get(P.id), was = P.cat; P.k = k; P.crew = CREW[k]; P.cat = makeCat(P.crew, { lite: TEST }); P.skin = null;
    P.cat.root.traverse(o => { if (o.isMesh && o.material.userData.noLine && o.material.emissive) { o.material.emissive.copy(o.material.color); o.material.emissiveIntensity = 1.3; } }); // eyes glow at night
    if (was) { P.cat.root.position.copy(was.root.position); P.cat.root.rotation.copy(was.root.rotation); was.remove(); }
    P.cat.addTo(scene); P.g = P.cat.root; if (P.tag) P.tag.removeFromParent(); P.tag = null;
    if (P.id !== net.myId && p) { P.tag = tag(p.name, p.color); P.tag.position.y = 0.55 * P.crew.size; P.g.add(P.tag); }
  }
  function addPlayer(p) {
    const seat = Math.max(0, [...net.players.keys()].indexOf(p.id));
    const P = { id: p.id, cat: null, interp: new Interp(110), prev: new THREE.Vector3(), skin: null, seat }; setCrew(P, S.crew[p.id] ?? seat % 4);
    if (net.host && p.id !== net.myId) { P.kin = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(0, -50, 0)); world.createCollider(RAPIER.ColliderDesc.capsule(0.05, 0.13), P.kin); }
    G.players.set(p.id, P); return P;
  }
  const spawnOf = P => H.spawns[P.seat % H.spawns.length];
  const cat_ch = pos => { const C = physics.character({ pos, radius: 0.13, height: 0.36, step: 0.1, slope: 55 }); C.ctl.setCharacterMass(3); return C; };
  function dropPlayer(id) { const P = G.players.get(id); if (!P) return; P.cat.remove(); if (P.kin) world.removeRigidBody(P.kin); G.players.delete(id); }
  const syncRoster = () => { for (const p of net.players.values()) if (!G.players.has(p.id)) addPlayer(p); for (const id of [...G.players.keys()]) if (!net.players.has(id)) dropPlayer(id); if (net.host) hostRoster(); };

  // ----- the shared state: the host changes it and sends it whole; everyone draws from it -----
  const pushState = () => net.broadcast({ t: 'st', s: S });
  function applyState(s) {
    S = s; if (!H) return;
    for (const P of G.players.values()) { const k = S.crew[P.id]; if (k != null && k !== P.k) setCrew(P, k); }
    H.lamps.forEach((l, i) => H.setLamp(i, !!S.lamps[i])); H.doors.forEach((d, i) => H.setDoor(i, !!S.doors[i]));
    G.loot.forEach((m, i) => { if (S.loot[i] && m.visible) { m.visible = false; sfx('ding', 0.5); } });
    const tp = S.tp[net.myId]; if (tp && tp[3] !== G.tpSerial && G.me) { G.tpSerial = tp[3]; G.me.teleport(tp[0], tp[1], tp[2]); G.ghost = false; }
    const ghost = !!S.ghosts[net.myId];
    if (ghost && !G.ghost && G.me) { const f = G.me.feet(); G.gp.set(f.x, f.y + 0.25, f.z); G.me.teleport(0, -30, 0); G.ghost = true; input.rumble(1, 0.6, 400); G.shake = 0.6; sfx('buzz', 0.7); }
    if (!ghost && G.ghost && G.me) { G.ghost = false; if (!tp) G.me.teleport(...spawnOf(G.players.get(net.myId))); }
    edge.classList.toggle('on', S.lives === 1 && !S.over); edge.classList.toggle('ghost', G.ghost);
    paintLives(); paintPick();
  }
  const aliveIds = () => [...net.players.keys()].filter(id => !S.ghosts[id]);
  function hostRoster() {
    if (!G.running) return; let ch = false;
    for (const p of net.players.values()) if (S.crew[p.id] == null) { const used = new Set(Object.values(S.crew)); let k = 0; while (used.has(k) && k < 3) k++; S.crew[p.id] = k; S.stats[p.id] ||= newStats(); ch = true; }
    for (const id of Object.keys(S.crew)) if (!net.players.has(id)) { delete S.crew[id]; delete S.ghosts[id]; if (S.carrier === id) { S.carrier = null; S.treat = G.lastPos && G.lastPos[id] || null; } ch = true; }
    if (ch) pushState();
  }
  function hostInit() {
    S = blankState(); S.lives = G.lives; S.streak = G.streak; S.lamps = H.lamps.map(l => l.on ? 1 : 0); S.doors = H.doors.map(() => 0); S.loot = G.loot.map(() => 0);
    G.lastPos = {}; hostRoster(); pushState();
  }

  // ----- network -----
  net.on('msg', (from, m) => {
    if (!G.running) return;
    if (m.t === 'me') { const P = G.players.get(from); if (P && from !== net.myId) { P.interp.push(m); P.last = m; } }
    if (!net.host) return;
    if (m.t === 'swat') hostSwat(from, m);
    if (m.t === 'trick') hostTrick(from, m);
    if (m.t === 'meow') { net.broadcast({ t: 'meow', id: from }); const c = posOf(from); if (c && !S.ghosts[from]) noise(c.x, c.y, c.z, 0.6); }
    if (m.t === 'pick' && TRICKS[m.k] && !Object.entries(S.crew).some(([id, k]) => k === m.k && id !== from) && !S.grabbed) { S.crew[from] = m.k; pushState(); }
  });
  net.on('hostmsg', m => {
    if (m.t === 'st') { applyState(m.s); return; }
    if (!G.running) return;
    if (m.t === 'feed') { hud.feed(m.html); return; }
    if (m.t === 'crash') { crashFx(m); return; }
    if (m.t === 'meow') { const P = G.players.get(m.id); if (P) { P.cat.meow = 0.6; if (m.id !== net.myId) meowAt(P); } return; }
    if (m.t === 'paw') { const P = G.players.get(m.id); if (P && m.id !== net.myId) P.cat.swat = 0.35; return; }
    if (m.t === 'end') { heistOver(m); return; }
    if (m.t === 'again') { showResults.close && showResults.close(); G.lives = m.lives; G.streak = m.streak; restart(m.seed); return; }
    if (m.t !== 'snap' || net.host) return;
    const now = performance.now(); G.noise = m.n || 0; G.ovT = m.o; G.rvT = m.r; G.purr = Object.fromEntries(m.g || []);
    for (const [id, x, y, z, yaw, a, f] of m.p) { if (id === net.myId) continue; const P = G.players.get(id); if (P) { P.interp.push({ x, y, z, yaw, a }, now); P.flags = f; } }
    m.c.forEach((c, i) => { const C = G.crates[i]; if (C) C.interp.push(c, now); });
  });
  net.on('roster', () => G.running && syncRoster());
  net.on('join', id => { if (G.running && net.started) { net.sendTo(id, { t: 'start', seed: G.seed }); net.sendTo(id, { t: 'st', s: S }); net.broadcast({ t: 'feed', html: `<b>${esc(name(id))}</b> slinked in` }); } });
  net.on('leave', id => G.running && net.host && net.broadcast({ t: 'feed', html: `${esc(G.names[id] || 'A cat')} wandered off` }));
  const feed = html => net.broadcast({ t: 'feed', html });

  // ----- the host's rules -----
  const posOf = id => { if (id === net.myId) { const f = myFeet(); return { x: f.x, y: f.y, z: f.z, a: MOTIONS.indexOf(G.motion), f: myFlags() }; } const P = G.players.get(id); return P && P.last ? P.last : null; };
  const noises = []; // this frame's sounds, for the owner's ears
  function noise(x, y, z, loud) { noises.push({ x, y, z, loud }); G.noise = Math.min(1, G.noise + loud * 0.33); G.lastNoise = { x, y, z }; }
  function dropTreat(x, y, z) { S.carrier = null; S.treat = [x, y + 0.04, z]; }
  function hostCatch(id, by) {
    if (S.over || S.ghosts[id] || !net.players.has(id)) return; const c = posOf(id) || { x: 0, y: 0, z: 0 };
    S.lives = Math.max(0, S.lives - 1); (S.stats[id] ||= newStats()).caught++; S.ghosts[id] = 1; if (S.carrier === id) dropTreat(c.x, c.y, c.z);
    feed(`<b>${esc(name(id))}</b> was ${by === 'roomba' ? 'cornered by the Roomba' : 'scooped up and shut in the bathroom'} <b>−1 life</b>`);
    if (S.lives <= 0) S.over = 'fail';
    else if (aliveIds().length === 0) { // nobody left to purr: a lone cat slips back out to the yard; a whole crew caught at once is a bust
      if (net.players.size === 1) { delete S.ghosts[id]; S.tp[id] = [...spawnOf(G.players.get(id)), ++serial]; G.safe[id] = G.t + 3; } else S.over = 'fail';
    }
    pushState();
  }
  // a swat: drop or grab the can, flick a lamp, or knock whatever is just in front of the paw
  function hostSwat(from, m) {
    if (S.over) return; net.broadcast({ t: 'paw', id: from }); const ghost = !!S.ghosts[from];
    if (S.carrier === from) { dropTreat(m.x, m.y, m.z); pushState(); return; }
    const tp = S.treat || [H.treat.x, H.treat.y, H.treat.z];
    if (!ghost && !S.carrier && Math.hypot(tp[0] - m.x, tp[2] - m.z) < 0.8 && Math.abs(tp[1] - m.y) < 0.7) {
      S.carrier = from; (S.stats[from] ||= newStats()).carried++;
      if (!S.grabbed) { S.grabbed = true; S.alert = true; S.lamps = S.lamps.map(() => 1); feed(`<b>${esc(name(from))}</b> has the Golden Tuna Can! <b>The house wakes up</b>`); }
      pushState(); return;
    }
    if (ghost && Math.hypot(Rb.x - m.x, Rb.z - m.z) < 0.9 && m.y < 0.6) { Rb.st = 'spin'; Rb.stT = 0; feed(`A ghost spooked the Roomba`); return; }
    const L = !ghost && H.lamps.find(l => Math.hypot(l.x - m.x, l.z - m.z) < 0.75 && m.y > l.y - 0.3 && m.y < l.y + 1.6);
    if (L) { S.lamps[L.i] = S.lamps[L.i] ? 0 : 1; pushState(); return; }
    const reachX = m.x + m.dx * 0.22, reachZ = m.z + m.dz * 0.22;
    for (const C of G.crates) {
      if (C.gone || (ghost && C.K.kg > 0.45)) continue; const t = C.body.translation(), dx = t.x - reachX, dz = t.z - reachZ;
      if (Math.hypot(dx, dz) > 0.3 + Math.max(C.K.s[0], C.K.s[2]) / 2 || t.y < m.y - 0.15 || t.y > m.y + 0.55) continue;
      const k = C.K.kg; C.body.applyImpulse({ x: m.dx * k * 3.2, y: k * 1.4, z: m.dz * k * 3.2 }, true); C.body.applyTorqueImpulse({ x: (Math.random() - 0.5) * k * 0.02, y: (Math.random() - 0.5) * k * 0.02, z: (Math.random() - 0.5) * k * 0.02 }, true); C.by = from;
    }
  }
  function hostTrick(from, m) {
    if (S.over || S.ghosts[from]) return; const k = S.crew[from];
    if (k === 0 && m.d != null && H.doors[m.d] && H.doors[m.d].kind === 'locked' && !S.doors[m.d]) { S.doors[m.d] = 1; pushState(); feed(`<b>${esc(name(from))}</b> squeezed under a locked door and opened it`); }
    if (k === 1 && m.dx != null) { // Biscuit's shove
      net.broadcast({ t: 'paw', id: from });
      for (const C of G.crates) { if (C.gone) continue; const t = C.body.translation(), dx = t.x - (m.x + m.dx * 0.35), dz = t.z - (m.z + m.dz * 0.35); if (Math.hypot(dx, dz) > 0.6 || Math.abs(t.y - m.y - 0.15) > 0.5) continue; const kg = C.K.kg; C.body.applyImpulse({ x: m.dx * kg * 4.5, y: kg * 1.2, z: m.dz * kg * 4.5 }, true); C.by = from; }
      if (Math.hypot(Rb.x - m.x, Rb.z - m.z) < 0.85 && m.y < 0.4) { Rb.st = 'spin'; Rb.stT = 0; feed(`<b>${esc(name(from))}</b> flipped the Roomba`); }
    }
  }
  // things that land after a fall make noise; breakables shatter
  function hostItems() {
    for (const [i, C] of G.crates.entries()) {
      if (C.gone || C.landed) continue; const t = C.body.translation(), v = C.body.linvel(), sp = Math.hypot(v.x, v.y, v.z);
      if (C.home[1] - t.y > 0.3 && sp < 1.4) {
        C.landed = true; if (C.K.brk) { C.gone = true; C.body.setTranslation({ x: t.x, y: -3 - i * 0.3, z: t.z }, true); C.body.setBodyType(RAPIER.RigidBodyType.Fixed, true); }
        noise(t.x, t.y, t.z, C.K.brk ? 0.9 : 0.5); net.broadcast({ t: 'crash', i, x: +t.x.toFixed(2), y: +t.y.toFixed(2), z: +t.z.toFixed(2), by: C.by });
      }
    }
  }
  function hostTick(dt) {
    const cats = []; for (const id of net.players.keys()) { const c = posOf(id); if (!c) continue; G.lastPos[id] = [c.x, c.y, c.z]; const ghost = !!S.ghosts[id], fl = c.f || 0; cats.push({ id, x: c.x, y: c.y, z: c.z, ghost, alive: !ghost && (G.safe[id] || 0) < G.t, shade: S.crew[id] === 3, sneak: !!(fl & 1), vanish: !!(fl & 2), purr: !!(fl & 4), run: c.a === 2, k: S.crew[id] }); }
    hostItems(); if (S.over) return; let dirty = false;
    for (const c of cats) if (c.alive && c.run) { G.runT[c.id] = (G.runT[c.id] || 0) + dt; if (G.runT[c.id] > 0.45) { G.runT[c.id] = 0; noise(c.x, c.y, c.z, 0.2); } }
    // the pantry plate: Biscuit alone, any two cats, or the flour sack
    for (const pl of H.plates) {
      const on = (x, z) => Math.abs(x - pl.x) < pl.w / 2 + 0.08 && Math.abs(z - pl.z) < pl.d / 2 + 0.08; let w = 0;
      for (const c of cats) if (!c.ghost && on(c.x, c.z) && Math.abs(c.y - pl.y) < 0.3) w += c.k === 1 ? 2 : 1;
      for (const C of G.crates) if (C.kind === 'sack') { const t = C.body.translation(); if (on(t.x, t.z) && t.y - pl.y < 0.5) w += 2; }
      const open = w >= 2 ? 1 : 0; if (S.doors[pl.door] !== open) { S.doors[pl.door] = open; dirty = true; }
    }
    // loot, and the way out
    G.loot.forEach((m, i) => { if (S.loot[i]) return; for (const c of cats) if (!c.ghost && Math.hypot(c.x - m.position.x, c.z - m.position.z) < 0.34 && Math.abs(c.y - m.position.y) < 0.5) { S.loot[i] = 1; (S.stats[c.id] ||= newStats()).loot++; dirty = true; break; } });
    const car = S.carrier && cats.find(c => c.id === S.carrier);
    if (car && car.z < H.exitZ - 0.15 && car.y < 0.6) { S.over = 'win'; dirty = true; }
    // purring a ghost back: a living cat holds purr beside it for 3 s. Once per cat per heist
    for (const g of cats) {
      if (!g.ghost || S.used[g.id]) continue; const near = cats.find(c => c.alive && c.purr && Math.hypot(c.x - g.x, c.z - g.z) < 1.0 && Math.abs(c.y - g.y) < 1.3);
      G.purr[g.id] = near ? (G.purr[g.id] || 0) + dt : Math.max(0, (G.purr[g.id] || 0) - dt * 2);
      if (near && G.purr[g.id] >= 3) { delete S.ghosts[g.id]; S.used[g.id] = 1; S.tp[g.id] = [near.x, near.y + 0.05, near.z, ++serial]; G.safe[g.id] = G.t + 3; G.purr[g.id] = 0; (S.stats[near.id] ||= newStats()).purrs++; dirty = true; feed(`<b>${esc(name(near.id))}</b> purred <b>${esc(name(g.id))}</b> back to life`); }
    }
    // the guards
    if (!G.calm) {
      if (G.noise >= 1 && Ob.st === 'sleep') { Ob.st = 'wake'; Ob.stT = 0; Ob.heard = G.lastNoise; G.noise = 0.45; feed('Upstairs, the owner gets out of bed…'); }
      const was = Ob.st, oc = owner.collider ? owner.collider.collider(0) : undefined, rc = roomba.collider ? roomba.collider.collider(0) : undefined;
      const o = ownerBrain(Ob, H, dt, { cats, noises, alert: S.alert, ray: (a, b, c) => physics.ray(a, b, c, oc) });
      if (Ob.st === 'chase' && was !== 'chase') { const who = cats.find(c => c.id === Ob.target); feed(`The owner spotted <b>${esc(who ? name(who.id) : 'a cat')}</b>!`); }
      if (o.caught) hostCatch(o.caught, 'owner');
      if (Ob.st !== 'sleep') for (const d of H.doors) if (d.kind === 'locked' && !S.doors[d.i] && Math.hypot(d.x - Ob.x, d.z - Ob.z) < 0.9 && Math.abs(d.y - Ob.y) < 1) { S.doors[d.i] = 1; dirty = true; }
      const r = roombaBrain(Rb, H, dt, { cats, alert: S.alert, ray: (a, b, c) => physics.ray(a, b, c, rc) });
      if (r.beep) noise(r.beep.x, 0, r.beep.z, r.beep.loud); if (r.caught) hostCatch(r.caught, 'roomba');
    }
    noises.length = 0; G.noise = Math.max(0, G.noise - dt * 0.02);
    if (dirty) pushState();
    if (S.over && !G.sentEnd) { G.sentEnd = true; net.broadcast({ t: 'end', ...endCard() }); }
  }
  function endCard() {
    const win = S.over === 'win', lootN = S.loot.filter(Boolean).length, total = (win ? 500 : 0) + S.lives * (win ? 50 : 0) + lootN * 25;
    const rows = [...net.players.values()].map(p => { const s = S.stats[p.id] || newStats(); return { id: p.id, name: `${p.name} · ${catName(p.id)}`, color: p.color, score: s.loot * 25 + s.purrs * 50 + (win && S.carrier === p.id ? 200 : 0), stats: { Loot: s.loot, Purrs: s.purrs, Caught: s.caught } }; });
    return { rows, win, title: win ? 'The Golden Tuna Can is ours!' : S.lives <= 0 ? 'Out of lives' : 'The whole crew got caught', subtitle: `Heist ${S.streak + 1} · ${S.lives} ${S.lives === 1 ? 'life' : 'lives'} left · crew score ${total}` };
  }
  // everyone: the crash sound and shards
  const shardG = new THREE.TetrahedronGeometry(0.02), shards = [];
  function crashFx(m) {
    const C = G.crates[m.i]; if (!C) return; const me = myFeet(), d = Math.hypot(me.x - m.x, me.z - m.z) + Math.abs(me.y - m.y) * 2;
    play(C.K.snd, Math.max(0.12, 1.2 - d * 0.12)); G.shake = Math.max(G.shake, 0.25 / (1 + d)); if (m.by === net.myId) input.rumble(0.5, 0.3, 120);
    if (C.K.brk) { C.gone = true; C.m.visible = false; const smat = look.apply(new THREE.Mesh(shardG, new THREE.MeshStandardMaterial({ color: C.K.c }))).material; for (let k = 0; k < 10; k++) { const s = new THREE.Mesh(shardG, smat); s.position.set(m.x, m.y + 0.03, m.z); s.userData.v = new THREE.Vector3((Math.random() - 0.5) * 2.5, 1.5 + Math.random() * 2, (Math.random() - 0.5) * 2.5); s.userData.floor = m.y; s.userData.life = 2.5; scene.add(s); shards.push(s); } }
  }
  function meowAt(P) { const [ac, out] = audioOut(); const me = myFeet(), p = P.g.position, d = Math.hypot(me.x - p.x, me.z - p.z); meowSound(ac, out, P.crew.size, Math.max(0.08, 0.45 - d * 0.05)); }
  async function heistOver(m) {
    if (G.over) return; G.over = true; hidePick(); input.unlockPointer(); sfx(m.win ? 'ding' : 'buzz');
    const pick = await showResults({ title: m.title, subtitle: m.subtitle, rows: m.rows, input, canReplay: net.host, you: net.myId, mvpLabel: 'Top cat' });
    if (pick === 'again' && net.host) net.broadcast({ t: 'again', seed: Math.floor(Math.random() * 1e9), lives: m.win ? S.lives : 9, streak: m.win ? S.streak + 1 : 0 }); // a win keeps the lives for the next house; a bust starts over at nine
    else if (pick === 'leave') { net.leave(); location.href = location.pathname; }
  }

  // ----- start, and the next house -----
  function place() { const mine = G.players.get(net.myId), sp = spawnOf(mine); if (G.me) G.me.teleport(...sp); else G.me = cat_ch(sp); G.face = G.yaw = Math.PI; G.pitch = -0.25; G.camNow = 0; }
  function restart(seed) { teardown(); G.sentEnd = false; setup(seed); place(); if (net.host) hostInit(); else { S = blankState(); S.lives = G.lives; S.streak = G.streak; paintLives(); } hud.feed(S.streak ? `House ${S.streak + 1}. The crew still has ${S.lives} lives` : 'A new night. Nine lives again'); }
  G.start = ({ seed }) => {
    for (const p of net.players.values()) name(p.id);
    G.sentEnd = false; setup(seed); syncRoster(); G.running = true; document.body.classList.add('nk-ingame'); place();
    input.wantLock = true; input.showTouch(true); hud.timer(null);
    if (net.host) hostInit(); paintLives(); showPick();
    hud.feed('Sneak in through the cat flap. Find the Golden Tuna Can');
  };
  // for the tests and the console
  G.test = { S: () => S, H: () => H, owner: () => Ob, roomba: () => Rb, catch: id => hostCatch(id, 'owner'), tp: (x, y, z) => G.me.teleport(x, y, z) };

  const lerpP = (a, b, k) => ({ x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k, z: a.z + (b.z - a.z) * k, yaw: a.yaw + (((b.yaw - a.yaw + Math.PI * 3) % (Math.PI * 2)) - Math.PI) * k, a: k < 0.5 ? a.a : b.a });
  const Qa = new THREE.Quaternion(), Qb = new THREE.Quaternion();
  const lerpC = (a, b, k) => { Qa.fromArray(a, 3); Qb.fromArray(b, 3); Qa.slerp(Qb, k); return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, Qa.x, Qa.y, Qa.z, Qa.w]; };
  const r3 = v => Math.round(v * 1000) / 1000;
  const turn = (a, b, k) => a + (((b - a + Math.PI * 3) % (Math.PI * 2)) - Math.PI) * k;
  const restMotion = idle => idle > 25 ? 'sleep' : idle > 6 ? 'sit' : 'idle';
  const camRay = new THREE.Vector3();
  const myFeet = () => G.ghost ? G.gp : G.me ? G.me.feet() : G.gp;
  const myFlags = () => (G.sneaking ? 1 : 0) | (G.vanishT > 0 ? 2 : 0) | (G.purring ? 4 : 0);
  const myK = () => S.crew[net.myId] ?? 0;

  // ----- every frame -----
  G.frame = dt => {
    if (!G.running || !H) return;
    G.t += dt; const k = myK(), carrying = S.carrier === net.myId, alive = !G.ghost;
    G.yaw -= input.look.x; G.pitch = Math.max(-1.25, Math.min(0.55, G.pitch - input.look.y));
    // move my own cat relative to the camera, and turn it to face where it walks
    const cx = -Math.sin(G.yaw), cz = -Math.cos(G.yaw), mx = input.move.x, my = input.move.y, mag = Math.min(1, Math.hypot(mx, my));
    const sneak = input.down('sneak'), sprint = input.down('sprint') && !carrying;
    let speed = 0, gm = null; if (mag >= 0.08) { if (sneak) { speed = 1.2 * mag; gm = 'sneak'; } else if (sprint && !G.tired && G.zoom > 0) { speed = 5.2 * mag; gm = 'run'; } else { speed = 2.8 * mag; gm = 'walk'; } }
    if (carrying) speed *= 0.6;
    const wx = cx * my + -cz * mx, wz = cz * my + cx * mx;
    if (mag > 0.08) G.face = turn(G.face, Math.atan2(-wx, -wz), Math.min(1, dt * 12));
    let vx = mag > 0.08 ? (wx / mag) * speed : 0, vz = mag > 0.08 ? (wz / mag) * speed : 0;
    if (gm === 'run') { G.zoom = Math.max(0, G.zoom - dt * 0.3); if (G.zoom === 0) G.tired = true; } else G.zoom = Math.min(1, G.zoom + dt * 0.18); if (G.tired && G.zoom > 0.35) G.tired = false;
    let jumped = alive && input.pressed('jump') ? 6.4 : 0; if (jumped && G.me.grounded) play('thump', 0.2);
    G.trickCd = Math.max(0, G.trickCd - dt); G.vanishT = Math.max(0, G.vanishT - dt);
    let f = myFeet(), fx = -Math.sin(G.face), fz = -Math.cos(G.face);
    // Zip climbs while the trick is held beside something tall
    let climb = null; if (alive && k === 2 && !carrying && input.down('trick')) climb = H.climbs.find(c => Math.hypot(c.x - f.x, c.z - f.z) < c.r && f.y < c.top - 0.02 && f.y > c.y - 0.3) || null;
    if (climb) { const dx = climb.x - f.x, dz = climb.z - f.z, d = Math.hypot(dx, dz) || 1; vx = dx / d * 1.3; vz = dz / d * 1.3; G.face = turn(G.face, Math.atan2(-dx, -dz), Math.min(1, dt * 12)); }
    if (alive) physics.step(dt, step => { if (climb) G.me.vy = 3.4; G.me.move(vx, vz, step, jumped); jumped = 0; if (net.host) for (const P of G.players.values()) if (P.kin) { const L = P.last; P.kin.setNextKinematicTranslation(L && !S.ghosts[P.id] ? { x: L.x, y: L.y + 0.18, z: L.z } : { x: 0, y: -50, z: 0 }); } });
    else { // a ghost floats through walls: jump rises, sneak sinks
      physics.step(dt, () => { if (net.host) for (const P of G.players.values()) if (P.kin) { const L = P.last; P.kin.setNextKinematicTranslation(L && !S.ghosts[P.id] ? { x: L.x, y: L.y + 0.18, z: L.z } : { x: 0, y: -50, z: 0 }); } });
      const B = H.bounds; G.gp.x = Math.max(B.x0 - 1.4, Math.min(B.x1 + 1.4, G.gp.x + vx * 1.15 * dt)); G.gp.z = Math.max(B.z0 - 5, Math.min(B.z1 + 0.5, G.gp.z + vz * 1.15 * dt));
      G.gp.y = Math.max(0.05, Math.min(B.y1 - 0.7, G.gp.y + ((input.down('jump') ? 1 : 0) - (sneak ? 1 : 0)) * 2.2 * dt));
    }
    f = myFeet();
    G.idle = (mag > 0.08 || (alive && !G.me.grounded)) ? 0 : G.idle + dt; G.sneaking = gm === 'sneak';
    G.motion = !alive ? (mag > 0.08 ? 'walk' : 'idle') : climb ? 'jump' : !G.me.grounded && Math.abs(G.me.vy) > 1.5 ? 'jump' : gm || restMotion(G.idle);
    // what is in reach, for the prompt and the buttons
    const tpos = S.carrier ? null : S.treat || [H.treat.x, H.treat.y, H.treat.z];
    const nearTreat = alive && tpos && Math.hypot(tpos[0] - f.x, tpos[2] - f.z) < 0.8 && Math.abs(tpos[1] - f.y) < 0.7;
    const nearLamp = alive && H.lamps.find(l => Math.hypot(l.x - f.x, l.z - f.z) < 0.75 && f.y > l.y - 0.3 && f.y < l.y + 1.6);
    const door = alive && k === 0 && !carrying && H.doors.find(d => d.kind === 'locked' && !S.doors[d.i] && Math.abs(d.y - f.y) < 1 && Math.hypot(d.x - f.x, d.z - f.z) < 1.0);
    let ghostNear = null; if (alive) for (const P of G.players.values()) if (P.id !== net.myId && S.ghosts[P.id] && !S.used[P.id] && Math.hypot(P.g.position.x - f.x, P.g.position.z - f.z) < 1.0 && Math.abs(P.g.position.y - f.y) < 1.3) ghostNear = P;
    G.purring = !!ghostNear && (input.down('purr') || input.down('trick'));
    let nearItem = false; for (const C of G.crates) { if (C.gone) continue; const p = C.m.position, dx = p.x - (f.x + fx * 0.22), dz = p.z - (f.z + fz * 0.22); if (Math.hypot(dx, dz) < 0.35 && p.y > f.y - 0.15 && p.y < f.y + 0.55) { nearItem = true; break; } }
    const nearClimb = alive && k === 2 && !carrying && H.climbs.some(c => Math.hypot(c.x - f.x, c.z - f.z) < c.r && f.y < c.top - 0.02 && f.y > c.y - 0.3);
    if (ghostNear) hud.prompt(input.device === 'touch' ? 'trick' : 'purr', `Hold to purr ${name(ghostNear.id)} back`); else if (carrying) hud.prompt('swat', 'Drop the can'); else if (nearTreat) hud.prompt('swat', 'Grab the Golden Tuna Can'); else if (door) hud.prompt('trick', 'Squeeze under the door'); else if (nearClimb) hud.prompt('trick', 'Hold to climb'); else if (nearLamp) hud.prompt('swat', nearLamp.on ? 'Lamp off' : 'Lamp on'); else if (nearItem) hud.prompt('swat', G.ghost ? 'Bump it' : 'Swat it'); else hud.prompt(null);
    // swat, meow and the trick
    const mine = G.players.get(net.myId);
    if (input.pressed('swat')) { net.send({ t: 'swat', x: f.x, y: f.y, z: f.z, dx: fx, dz: fz }); if (mine) mine.cat.swat = 0.35; input.rumble(0.3, 0.2, 70); sfx('click', 0.25, 0.6); G.idle = 0; }
    if (input.pressed('meow')) { if (mine) { mine.cat.meow = 0.6; meowAt(mine); } net.send({ t: 'meow' }); G.idle = 0; }
    if (alive && !carrying && !ghostNear && input.pressed('trick') && G.trickCd <= 0) {
      if (k === 0 && door) { const side = door.axis === 'x' ? Math.sign(f.z - door.z) || 1 : Math.sign(f.x - door.x) || 1; door.axis === 'x' ? G.me.teleport(door.x, door.y + 0.02, door.z - side * 0.6) : G.me.teleport(door.x - side * 0.6, door.y + 0.02, door.z); net.send({ t: 'trick', d: door.i }); G.trickCd = 1; sfx('click', 0.4, 1.6); }
      if (k === 1) { net.send({ t: 'trick', x: f.x, y: f.y, z: f.z, dx: fx, dz: fz }); if (mine) mine.cat.swat = 0.35; G.trickCd = 1.5; play('thump', 0.5); input.rumble(0.6, 0.4, 120); }
      if (k === 3) { G.vanishT = 4; G.trickCd = 12; sfx('click', 0.4, 0.4); }
    }
    // the host runs the house
    if (net.host) hostTick(dt);
    // footsteps, soft for a sneak
    if (alive && G.me.grounded && speed > 0.5) { G.stepT = (G.stepT || 0) + dt * speed; if (G.stepT > 0.9) { G.stepT = 0; play('step', gm === 'sneak' ? 0.03 : gm === 'run' ? 0.2 : 0.1); } }
    // HUD
    hud.bar('zoom', { label: 'Zoomies', color: '#ff8a2a' }).set(G.zoom); hud.bar('noise', { label: 'House noise', color: '#ff4f7b', high: true }).set(G.noise);
    for (let i = 0; i < 4; i++) { const b = hud.bar('trick' + i, { label: TRICKS[i].name, color: TRICKS[i].color, warn: 0 }); b.el.style.display = i === k ? '' : 'none'; if (i === k) b.set(G.ghost ? 0 : k === 3 && G.vanishT > 0 ? G.vanishT / 4 : 1 - G.trickCd / (k === 3 ? 12 : k === 1 ? 1.5 : 1)); }
    const pb = hud.bar('purr', { label: 'Purr', color: '#bfe6ff', warn: 0 }), pv = ghostNear ? G.purr[ghostNear.id] || 0 : G.ghost ? G.purr[net.myId] || 0 : 0; pb.el.style.display = pv > 0.01 ? '' : 'none'; pb.set(pv / 3);
    const marks = []; for (const P of G.players.values()) if (P.id !== net.myId) { const p = net.players.get(P.id); marks.push({ yaw: Math.atan2(-(P.g.position.x - f.x), -(P.g.position.z - f.z)), color: S.carrier === P.id ? 0xffd23f : p ? p.color : 0xffffff }); }
    if (S.grabbed) marks.push({ yaw: Math.atan2(-(H.flap.x - f.x), -(H.flap.z - 0.6 - f.z)), color: 0x9dff5a, label: 'Cat flap' });
    hud.compass(G.yaw, marks);
    goal(S.over ? '' : G.ghost ? (S.used[net.myId] ? 'You are a ghost. Bump things to help the crew' : 'You are a ghost. Float to a crewmate so they can purr you back') : carrying ? 'You have the can! Out through the cat flap' : S.carrier ? `${name(S.carrier)} has the can. Clear the way to the cat flap` : S.grabbed ? 'The can was dropped. Grab it and get out' : 'Find the Golden Tuna Can');
    if (mine) { mine.g.position.set(f.x, f.y, f.z); mine.g.rotation.y = G.face + Math.PI; mine.cat.motion = G.motion; mine.cat.vy = alive ? G.me.vy : 0; mine.cat.pace = 1; mine.flags = myFlags(); }
    if ((G.sendT += dt) > 1 / CONFIG.tickRate) { G.sendT = 0; if (!net.host) net.send({ t: 'me', x: r3(f.x), y: r3(f.y), z: r3(f.z), yaw: r3(G.face), a: MOTIONS.indexOf(G.motion), f: myFlags() }, true); }
    if (net.host && net.online && (G.snapT += dt) > 1 / CONFIG.tickRate) {
      G.snapT = 0; const p = [[net.myId, r3(f.x), r3(f.y), r3(f.z), r3(G.face), MOTIONS.indexOf(G.motion), myFlags()]];
      for (const P of G.players.values()) if (P.last && P.id !== net.myId) p.push([P.id, P.last.x, P.last.y, P.last.z, P.last.yaw, P.last.a, P.last.f || 0]);
      const c = G.crates.map(C => { const t = C.body.translation(), q = C.body.rotation(); return [r3(t.x), r3(t.y), r3(t.z), r3(q.x), r3(q.y), r3(q.z), r3(q.w)]; });
      net.broadcast({ t: 'snap', p, c, n: r3(G.noise), o: [r3(Ob.x), r3(Ob.y), r3(Ob.z), r3(Ob.yaw), OWNER_STATES.indexOf(Ob.st), r3(Ob.huh)], r: [r3(Rb.x), r3(Rb.z), r3(Rb.yaw), ROOMBA_STATES.indexOf(Rb.st)], g: Object.entries(G.purr).filter(e => e[1] > 0).map(([id, v]) => [id, r3(v)]) }, { fast: true, self: false });
    }
    // the other cats, 110 ms in the past, smoothly; ghosts pale, a vanished Shade faint
    for (const P of G.players.values()) {
      if (P.id !== net.myId) { const s = P.interp.sample(lerpP); if (s) { P.g.position.set(s.x, s.y, s.z); P.g.rotation.y = s.yaw + Math.PI; P.cat.motion = MOTIONS[s.a] || 'idle'; P.cat.vy = (s.y - P.prev.y) / Math.max(dt, 1e-3); P.prev.copy(P.g.position); } if (net.host && P.last) P.flags = P.last.f || 0; }
      setSkin(P, S.ghosts[P.id] ? 'ghost' : (P.flags & 2) ? 'hide' : null); if (S.ghosts[P.id]) P.g.position.y += Math.sin(G.t * 2 + P.seat) * 0.03;
      P.cat.update(G.t, dt);
    }
    if (!net.host) for (const C of G.crates) { const s = C.interp.sample(lerpC); if (s) { C.body.setNextKinematicTranslation({ x: s[0], y: s[1], z: s[2] }); C.body.setNextKinematicRotation({ x: s[3], y: s[4], z: s[5], w: s[6] }); } }
    for (let i = shards.length - 1; i >= 0; i--) { const s = shards[i], v = s.userData.v, fl = s.userData.floor + 0.01; v.y -= 20 * dt; s.position.addScaledVector(v, dt); if (s.position.y < fl) { s.position.y = fl; v.set(v.x * 0.5, -v.y * 0.3, v.z * 0.5); } s.rotation.x += dt * 8; if ((s.userData.life -= dt) < 0) { scene.remove(s); shards.splice(i, 1); } }
    // the guards, the doors, the treat and the loot
    if (net.host) { G.ov = { x: Ob.x, y: Ob.y, z: Ob.z, yaw: Ob.yaw, st: OWNER_STATES.indexOf(Ob.st), huh: Ob.huh }; G.rv = { x: Rb.x, z: Rb.z, yaw: Rb.yaw, st: ROOMBA_STATES.indexOf(Rb.st) }; }
    else { const e = Math.min(1, dt * 12); if (G.ovT) { const o = G.ovT, v = G.ov; v.x += (o[0] - v.x) * e; v.y += (o[1] - v.y) * e; v.z += (o[2] - v.z) * e; v.yaw = turn(v.yaw, o[3], e); v.st = o[4]; v.huh = o[5]; } if (G.rvT) { const o = G.rvT, v = G.rv; v.x += (o[0] - v.x) * e; v.z += (o[1] - v.z) * e; v.yaw = turn(v.yaw, o[2], e); v.st = o[3]; } }
    owner.draw(dt, G.ov, H); roomba.draw(dt, G.rv); H.animate(dt);
    if (G.rv.st === 1 && (G.beepT = (G.beepT || 0) - dt) <= 0) { G.beepT = 1.2; const d = Math.hypot(G.rv.x - f.x, G.rv.z - f.z) + Math.abs(f.y) * 2; sfx('buzz', Math.max(0.03, 0.4 - d * 0.04), 1.8); }
    const carP = S.carrier && G.players.get(S.carrier);
    if (carP) treat.position.set(carP.g.position.x, carP.g.position.y + 0.44 * carP.crew.size, carP.g.position.z); else if (S.treat) treat.position.fromArray(S.treat); else treat.position.set(H.treat.x, H.treat.y + 0.03, H.treat.z);
    treat.rotation.y += dt * 1.5; for (const m of G.loot) if (m.visible) { m.rotation.y += dt * 2; }
    // the camera: behind and above my cat, pulled in so walls never come between (a ghost's camera floats free)
    const tx = f.x, ty = f.y + 0.32, tz = f.z, cp = Math.cos(G.pitch);
    camRay.set(Math.sin(G.yaw) * cp, -Math.sin(G.pitch), Math.cos(G.yaw) * cp);
    const hit = alive ? physics.ray({ x: tx, y: ty, z: tz }, { x: camRay.x, y: camRay.y, z: camRay.z }, G.camD + 0.2, G.me.col) : null;
    const want = hit && !G.crates.some(C => C.body === hit.body) ? Math.max(0.25, hit.toi - 0.12) : G.camD;
    G.camNow = G.camNow ? Math.min(want, G.camNow + dt * 2.5) : want; if (want < G.camNow) G.camNow = want;
    cam.position.set(tx + camRay.x * G.camNow, ty + camRay.y * G.camNow, tz + camRay.z * G.camNow); cam.lookAt(tx, ty, tz);
    if (mine) mine.cat.setVisible(G.camNow > 0.45); // backed into a wall: the view turns into the cat's eyes
    // only the floor the camera is on draws its furniture and loose things (from the stairs and the landing you see both)
    const cy = cam.position.y, seeUp = cy > STOREY - 1, camRoom = cy > STOREY - 1 ? H.roomAt(cam.position.x, STOREY, cam.position.z) : null, seeDown = cy < STOREY + 0.2 || !camRoom || camRoom.type === 'landing';
    H.fur[0].visible = seeDown; H.fur[1].visible = seeUp; for (const C of G.crates) if (!C.gone) C.m.visible = C.m.position.y > STOREY - 0.3 ? seeUp : seeDown;
    if (alive && G.vanishT > 0 && mine) setSkin(mine, 'hide');
    if (G.shake > 0 && G.shakeOn) { cam.position.x += (Math.random() - 0.5) * G.shake * 0.1; cam.position.y += (Math.random() - 0.5) * G.shake * 0.1; } G.shake = Math.max(0, G.shake - dt * 2);
    if (alive && f.y < -5 && mine) G.me.teleport(...spawnOf(mine)); // fell out of the world
    if ((sweepT -= dt) < 0) { sweepT = 0.5; look.sweep(); } // late library loads and new cats get the toon look
    G.lastDraws = look.render(scene, cam, quality.level);
  };
  G.stop = () => { G.running = false; document.body.classList.remove('nk-ingame'); input.wantLock = false; input.showTouch(false); input.unlockPointer(); hidePick(); };
  G.onSettings = S2 => { cam.fov = S2.fov; cam.updateProjectionMatrix(); G.shakeOn = S2.shake; };
  G.resize = (w, h) => { cam.aspect = w / h; cam.updateProjectionMatrix(); };
  return G;
}
