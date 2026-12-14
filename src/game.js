// ---------- Arlo's Kitty Heist: Nine Lives. Phase 1: one kitchen, up to 7 cats, knock everything off the counters ----------
// The humans just left. Each round the crew has 2 minutes to make the biggest mess: swat glasses, plates and mugs off
// the counters, shelves and the top of the fridge. The higher it falls, the more it scores. Breakables shatter.
// Host-authoritative: the host simulates every object and scores every crash; each player moves their own cat.
import * as THREE from 'three';
import { CONFIG, TEST } from './kit/config.js';
import { Interp } from './kit/net.js';
import { mergeStatic } from './kit/quality.js';
import { showResults } from './kit/ui.js';
import { sfx, loadSound, audioOut } from './kit/audio.js';
import { lib } from './kit/assets.js';
import { CREW, MOTIONS, makeCat, meowSound } from './cat.js';
import { createLook, PAINT } from './look.js';

const ROUND = +(new URLSearchParams(location.search).get('round') || 120); // seconds a round lasts

// deterministic random from the match seed, so every player builds the same kitchen
export function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

export const ACTIONS = {
  jump: { keys: ['Space'], pad: 'A', touch: 'JUMP' },
  swat: { keys: ['KeyV'], mouse: 0, pad: 'RT', touch: 'SWAT' },
  sprint: { keys: ['KeyR'], pad: 'LB', touch: 'ZOOM' },
  sneak: { keys: ['ShiftLeft', 'ShiftRight'], pad: 'LT', touch: 'SNEAK' },
  meow: { keys: ['KeyQ'], pad: 'Y', touch: 'MEOW' },
  pause: { keys: ['Escape'], pad: 'MENU' },
};

// what can be knocked over: a library model, its size in metres, mass in kg, points, crash sound, and whether it shatters
const KINDS = {
  glass: { m: 'kenney-food/glass.glb', s: [0.07, 0.12, 0.07], kg: 0.25, pts: 3, snd: 'glass', brk: 1, c: 0xbfe6ff },
  wine: { m: 'kenney-food/glass-wine.glb', s: [0.08, 0.18, 0.08], kg: 0.2, pts: 4, snd: 'glass', brk: 1, c: 0xd6f0ff },
  mug: { m: 'kenney-food/mug.glb', s: [0.11, 0.1, 0.08], kg: 0.3, pts: 2, snd: 'plate', brk: 1, c: 0xff7a5a },
  plate: { m: 'kenney-food/plate-dinner.glb', s: [0.24, 0.03, 0.24], kg: 0.4, pts: 2, snd: 'plate', brk: 1, c: 0xf4f1ea },
  bowl: { m: 'kenney-food/bowl.glb', s: [0.16, 0.07, 0.16], kg: 0.35, pts: 2, snd: 'plate', brk: 1, c: 0x7ab8ff },
  cup: { m: 'kenney-food/cup-saucer.glb', s: [0.13, 0.08, 0.13], kg: 0.3, pts: 2, snd: 'plate', brk: 1, c: 0xffffff },
  apple: { m: 'kenney-food/apple.glb', s: [0.08, 0.08, 0.08], kg: 0.2, pts: 1, snd: 'soft', c: 0xe0262f },
  banana: { m: 'kenney-food/banana.glb', s: [0.18, 0.05, 0.07], kg: 0.15, pts: 1, snd: 'soft', c: 0xffd23f },
  can: { m: 'kenney-food/can.glb', s: [0.07, 0.11, 0.07], kg: 0.35, pts: 1, snd: 'tin', c: 0xc0c6cc },
  carton: { m: 'kenney-food/carton.glb', s: [0.08, 0.2, 0.08], kg: 0.5, pts: 1, snd: 'soft', c: 0xffffff },
  ketchup: { m: 'kenney-food/bottle-ketchup.glb', s: [0.06, 0.18, 0.06], kg: 0.4, pts: 2, snd: 'soft', c: 0xd8241f },
  pan: { m: 'kenney-food/frying-pan.glb', s: [0.32, 0.05, 0.2], kg: 0.8, pts: 2, snd: 'bell', c: 0x30333a },
  plant: { m: 'kenney-furniture/plantSmall1.glb', s: [0.14, 0.24, 0.14], kg: 0.8, pts: 3, snd: 'soft', c: 0x5aa05a },
};
// where things start: [kind, x, surface height, z]
const ITEMS = [
  // back counter (top 0.9, front edge z -2.4)
  ['glass', -3.2, 0.9, -2.5], ['mug', -2.7, 0.9, -2.48], ['plate', -2.1, 0.9, -2.55], ['wine', -1.4, 0.9, -2.48], ['ketchup', -0.9, 0.9, -2.5], ['carton', 0.9, 0.9, -2.52], ['glass', 1.3, 0.9, -2.47],
  // left counter (top 0.9, front edge x -3.4)
  ['bowl', -3.52, 0.9, -1.6], ['cup', -3.52, 0.9, -0.4], ['can', -3.5, 0.9, 0.3],
  // the island (top 0.9)
  ['apple', -0.3, 0.9, -0.38], ['banana', 0.2, 0.9, -0.36], ['apple', 0.5, 0.9, 0.37], ['plate', -0.45, 0.9, 0.3], ['mug', 0.95, 0.9, 0.05], ['wine', -0.6, 0.9, -0.1],
  // the table (top 0.75)
  ['plate', 2.3, 0.75, 1.3], ['cup', 2.95, 0.75, 1.9], ['glass', 3.15, 0.75, 1.3], ['pan', 2.6, 0.75, 1.8],
  // the open shelf (top 1.47)
  ['glass', -3.4, 1.47, -2.88], ['mug', -2.9, 1.47, -2.88], ['wine', -2.5, 1.47, -2.88], ['bowl', -2.15, 1.47, -2.88],
  // on top of the fridge (1.85) and the upper cabinets (2.2): the big points
  ['plant', 2.05, 1.85, -2.62], ['wine', -0.8, 2.2, -2.68], ['plate', 0.4, 2.2, -2.7],
];
const SND = { glass: ['impactGlass_heavy_000', 'impactGlass_light_001'], plate: ['impactPlate_medium_001', 'impactPlate_light_000'], soft: ['impactSoft_medium_000', 'impactSoft_heavy_001'], tin: ['impactTin_medium_000'], bell: ['impactBell_heavy_000'], step: ['footstep_wood_000', 'footstep_wood_002'], thump: ['impactWood_light_002'] };

export function createGame({ renderer, physics, net, input, quality, hud, settings, couch }) {
  const G = { scene: new THREE.Scene(), cam: new THREE.PerspectiveCamera(70, 1, 0.03, 60), players: new Map(), crates: [], t: 0, snapT: 0, sendT: 0, yaw: 0.6, pitch: -0.3, face: 0, running: false, zoom: 1, tired: false, noise: 0, idle: 0, shake: 0, scores: {}, endAt: 0, over: false, camD: 1.25 };
  const { scene, cam } = G; const { world, RAPIER } = physics;
  scene.background = new THREE.Color(0xfff1d6); scene.fog = new THREE.Fog(0xfff1d6, 14, 30);
  renderer.toneMapping = THREE.NoToneMapping; // toon colors stay as painted
  const look = G.look = createLook(renderer, scene); let sweepT = 0;
  if (!TEST) for (const [k, list] of Object.entries(SND)) list.forEach((f, i) => loadSound(`${k}${i}`, `assets/sounds/${f}.ogg`).catch(() => { }));
  const play = (k, gain = 1) => { const n = SND[k] ? SND[k].length : 0; if (n) sfx(`${k}${Math.floor(Math.random() * n)}`, gain, 0.9 + Math.random() * 0.2); else sfx('thud', gain); };

  // light: a warm morning sun through the window, a soft fill, and the ceiling lamp (toon bands read best with gentle light)
  scene.add(new THREE.HemisphereLight(0xffffff, 0x9a8c7a, 1.5));
  const sun = new THREE.DirectionalLight(0xfff0d8, 1.7); sun.position.set(-7, 6, 2); sun.castShadow = true;
  Object.assign(sun.shadow.camera, { left: -6, right: 6, top: 6, bottom: -6, near: 1, far: 20 }); sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.02; scene.add(sun, sun.target);
  const lamp = new THREE.PointLight(0xffd6a0, 2, 7, 1.5); lamp.position.set(0, 2.4, 0); scene.add(lamp);
  G.onQuality = (level, L, shChanged) => {
    sun.shadow.mapSize.set(L.map, L.map); if (sun.shadow.map) { sun.shadow.map.dispose(); sun.shadow.map = null; }
    if (shChanged) scene.traverse(o => { if (o.material) o.material.needsUpdate = true; });
  };

  // ----- the kitchen: 8 m by 6 m, the same on every machine -----
  G.build = seed => {
    const R = rng(seed), lvl = new THREE.Group(), deco = new THREE.Group(), mat = (c, r = 0.8) => new THREE.MeshStandardMaterial({ color: c, roughness: r });
    const painted = map => new THREE.MeshStandardMaterial({ color: 0xffffff, map });
    const floorM = painted(PAINT.tiles([6, 4.5])), wallM = painted(PAINT.wallpaper([10, 3])), tileM = painted(PAINT.tiles([16, 1.1], '#ffffff', '#cfeee6'));
    const cabM = mat(0x7fc6b9), topM = painted(PAINT.wood([4, 1])), islandM = mat(0xffc4d6), woodM = painted(PAINT.wood([1, 1], '#b07a4a')), lineM = mat(0x5fa89b), metalM = new THREE.MeshStandardMaterial({ color: 0xd8dde2, metalness: 0.7, roughness: 0.3 }), blackM = mat(0x1d1f24, 0.5);
    const box = (w, h, d, x, y, z, m, solid = true) => { const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); b.position.set(x, y, z); b.castShadow = w * h * d > 0.002; b.receiveShadow = true; lvl.add(b); if (solid) physics.staticBox({ mesh: b }); return b; };
    // floor, walls, ceiling
    box(8, 0.2, 6, 0, -0.1, 0, floorM);
    box(8, 2.6, 0.2, 0, 1.3, -3.1, wallM); box(8, 2.6, 0.2, 0, 1.3, 3.1, wallM); box(0.2, 2.6, 6, -4.1, 1.3, 0, wallM); box(0.2, 2.6, 6, 4.1, 1.3, 0, wallM);
    box(8, 0.1, 6, 0, 2.65, 0, mat(0xfff6ee), true);
    // a counter run: cabinet body, worktop, door lines and a kick plate. along: 'x' or 'z'
    const counter = (x0, x1, z0, z1, h = 0.9, body = cabM) => {
      const w = x1 - x0, d = z1 - z0, cx = (x0 + x1) / 2, cz = (z0 + z1) / 2;
      box(w, h - 0.04, d, cx, (h - 0.04) / 2, cz, body, false); box(w + 0.02, 0.04, d + 0.02, cx, h - 0.02, cz, topM, false);
      physics.staticBox({ size: [w + 0.02, h, d + 0.02], pos: [cx, h / 2, cz] });
      const alongX = w > d, n = Math.max(1, Math.round((alongX ? w : d) / 0.6));
      for (let i = 1; i < n; i++) { const t = i / n; alongX ? box(0.012, h - 0.2, 0.01, x0 + w * t, h / 2, z1 + 0.003, lineM, false) : box(0.01, h - 0.2, 0.012, x1 + 0.003, h / 2, z0 + d * t, lineM, false); }
      for (let i = 0; i < n; i++) { const t = (i + 0.5) / n; alongX ? box(0.12, 0.015, 0.02, x0 + w * t, h - 0.14, z1 + 0.01, metalM, false) : box(0.02, 0.015, 0.12, x1 + 0.01, h - 0.14, z0 + d * t, metalM, false); }
    };
    counter(-4, 1.6, -3, -2.4);              // back counter
    counter(-4, -3.4, -2.4, 0.6);            // left counter, under the window
    counter(-0.7, 1.1, -0.45, 0.45, 0.9, islandM); // the island
    box(5.6, 0.55, 0.02, -1.2, 1.18, -2.99, tileM, false); // backsplash
    // the stove and the sink (looks only)
    box(0.58, 0.012, 0.5, 0.1, 0.906, -2.7, blackM, false); for (const [dx, dz] of [[-0.14, -0.1], [0.14, -0.1], [-0.14, 0.12], [0.14, 0.12]]) box(0.16, 0.004, 0.16, 0.1 + dx, 0.914, -2.7 + dz, mat(0x45474f), false);
    box(0.4, 0.01, 0.7, -3.7, 0.905, -0.9, metalM, false); box(0.04, 0.3, 0.04, -3.92, 1.05, -0.9, metalM, false); box(0.2, 0.04, 0.04, -3.83, 1.2, -0.9, metalM, false);
    // the fridge: a solid block (the cats' launch pad to the cabinets)
    box(0.9, 1.85, 0.7, 2.05, 0.925, -2.65, mat(0xfff4e6, 0.35)); box(0.03, 0.5, 0.04, 1.68, 1.3, -2.28, metalM, false); box(0.88, 0.01, 0.01, 2.05, 1.1, -2.295, lineM, false);
    // upper cabinets and the open shelf
    box(3.0, 0.7, 0.35, 0.1, 1.85, -2.825, cabM); for (let i = 1; i < 5; i++) box(0.012, 0.62, 0.01, -1.4 + i * 0.6, 1.85, -2.645, lineM, false);
    box(2.0, 0.04, 0.24, -2.6, 1.45, -2.88, woodM); for (const x of [-3.5, -1.7]) box(0.03, 0.1, 0.2, x, 1.39, -2.9, metalM, false);
    // the window above the left counter, with daylight behind it
    box(0.04, 1.0, 1.6, -3.99, 1.65, -0.9, new THREE.MeshBasicMaterial({ map: PAINT.sky() }), false);
    for (const [y, h, z, d] of [[1.15, 0.06, -0.9, 1.7], [2.15, 0.06, -0.9, 1.7], [1.65, 1.0, -1.72, 0.06], [1.65, 1.0, -0.08, 0.06], [1.65, 1.0, -0.9, 0.04]]) box(0.08, h, d, -3.96, y, z, mat(0xffffff), false);
    // the table and two chairs
    box(1.3, 0.05, 0.85, 2.6, 0.725, 1.6, woodM); for (const [dx, dz] of [[-0.58, -0.36], [0.58, -0.36], [-0.58, 0.36], [0.58, 0.36]]) box(0.05, 0.7, 0.05, 2.6 + dx, 0.35, 1.6 + dz, woodM);
    for (const [x, s] of [[1.72, -1], [3.48, 1]]) { box(0.42, 0.04, 0.42, x, 0.45, 1.6, woodM); for (const [dx, dz] of [[-0.18, -0.18], [0.18, -0.18], [-0.18, 0.18], [0.18, 0.18]]) box(0.035, 0.43, 0.035, x + dx, 0.215, 1.6 + dz, woodM); box(0.04, 0.5, 0.42, x + s * 0.19, 0.72, 1.6, woodM); }
    // a door on the right wall, a rug, the cats' own corner: a bed and a food bowl
    box(0.04, 2.05, 0.95, 3.99, 1.025, -0.6, mat(0xd9b48a), false); box(0.05, 0.06, 0.03, 3.96, 1.0, -0.25, metalM, false);
    const rug = new THREE.Mesh(new THREE.CircleGeometry(1.1, 40), mat(0xff9cc4)); rug.rotation.x = -Math.PI / 2; rug.position.set(0.2, 0.003, 1.6); rug.receiveShadow = true; lvl.add(rug);
    const bed = new THREE.Mesh(new THREE.TorusGeometry(0.28, 0.08, 10, 24), mat(0xff6fa8)); bed.rotation.x = Math.PI / 2; bed.position.set(-3.3, 0.08, 2.4); bed.castShadow = true; lvl.add(bed);
    const cush = new THREE.Mesh(new THREE.CylinderGeometry(0.26, 0.26, 0.05, 24), mat(0xfff4f8)); cush.position.set(-3.3, 0.03, 2.4); lvl.add(cush);
    const dish = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.08, 0.05, 20), mat(0x3d7be0)); dish.position.set(-2.6, 0.025, 2.7); lvl.add(dish);
    const merged = mergeStatic(lvl); scene.add(merged, deco); G.level = merged;
    // a few library models for looks, each on a solid box the size of its footprint
    if (!TEST) {
      const put = (path, size, pos, ry = 0) => lib(path).then(o => { const b = new THREE.Box3().setFromObject(o), s = b.getSize(new THREE.Vector3()); o.scale.set(size[0] / s.x, size[1] / s.y, size[2] / s.z); o.rotation.y = ry; o.updateMatrixWorld(true); const b2 = new THREE.Box3().setFromObject(o), c = b2.getCenter(new THREE.Vector3()); o.position.set(pos[0] - c.x, pos[1] - b2.min.y, pos[2] - c.z); deco.add(o); }).catch(e => console.warn('[game] model', path, e));
      put('kenney-furniture/kitchenCoffeeMachine.glb', [0.25, 0.35, 0.25], [-0.4, 0.9, -2.8]); physics.staticBox({ size: [0.25, 0.35, 0.25], pos: [-0.4, 1.075, -2.8] });
      put('kenney-furniture/kitchenMicrowave.glb', [0.5, 0.3, 0.35], [-1.7, 1.47, -2.85]);
      put('kenney-furniture/pottedPlant.glb', [0.45, 0.9, 0.45], [3.6, 0, 2.6]); physics.staticBox({ size: [0.35, 0.5, 0.35], pos: [3.6, 0.25, 2.6] });
    } else { physics.staticBox({ size: [0.25, 0.35, 0.25], pos: [-0.4, 1.075, -2.8] }); physics.staticBox({ size: [0.35, 0.5, 0.35], pos: [3.6, 0.25, 2.6] }); }
    // the microwave sits on the shelf: keep it solid there
    physics.staticBox({ size: [0.5, 0.3, 0.3], pos: [-1.7, 1.62, -2.85] });
    const glassM = new THREE.MeshStandardMaterial({ color: 0xd8f0ff, roughness: 0.05, metalness: 0.1, transparent: true, opacity: 0.6 });
    // everything that can be knocked off: the host simulates, everyone else holds kinematic copies
    ITEMS.forEach(([kind, x, top, z], i) => {
      const K = KINDS[kind], g = new THREE.Group(); scene.add(g);
      const stand = new THREE.Mesh(new THREE.BoxGeometry(...K.s), mat(K.c, 0.4)); stand.castShadow = true; g.add(stand);
      if (!TEST) lib(K.m).then(o => { const b = new THREE.Box3().setFromObject(o), s = b.getSize(new THREE.Vector3()), k = Math.min(K.s[0] / s.x, K.s[1] / s.y, K.s[2] / s.z); o.scale.setScalar(k); if (kind === 'glass' || kind === 'wine') o.traverse(n => { if (n.isMesh) n.material = glassM; }); o.updateMatrixWorld(true); const c = new THREE.Box3().setFromObject(o).getCenter(new THREE.Vector3()); o.position.sub(c); g.add(o); stand.visible = false; }).catch(() => { });
      const home = [x, top + K.s[1] / 2 + 0.003, z], rot = (R() - 0.5) * 1.2; g.position.fromArray(home); g.rotation.y = rot;
      const body = physics.box({ mesh: g, size: K.s, pos: home, mass: K.kg, kinematic: !net.host, friction: 0.6, restitution: 0.15 });
      const q = new THREE.Quaternion().setFromEuler(new THREE.Euler(0, rot, 0)); body.setRotation({ x: q.x, y: q.y, z: q.z, w: q.w }, true);
      G.crates.push({ m: g, body, kind, K, interp: new Interp(110), home, q: [q.x, q.y, q.z, q.w], gone: false, scored: false, by: null, byT: 0 });
    });
  };

  // ----- the cats -----
  function tag(name, color) {
    const c = document.createElement('canvas'); c.width = 256; c.height = 64; const x = c.getContext('2d');
    x.font = '700 34px Oxanium, sans-serif'; x.textAlign = 'center'; x.lineWidth = 6; x.strokeStyle = '#2a1424'; x.strokeText(name, 128, 44); x.fillStyle = '#' + color.toString(16).padStart(6, '0'); x.fillText(name, 128, 44);
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), depthTest: false, transparent: true })); s.scale.set(0.48, 0.12, 1); s.renderOrder = 5; return s;
  }
  function addPlayer(p) {
    const seat = Math.max(0, [...net.players.keys()].indexOf(p.id)), d = CREW[seat % CREW.length];
    const cat = makeCat(d, { lite: TEST }); cat.addTo(scene);
    const P = { id: p.id, cat, interp: new Interp(110), x: 0, y: 0, z: 0, yaw: 0, prev: new THREE.Vector3(), spd: 0, crew: d, g: cat.root };
    if (p.id !== net.myId) { P.tag = tag(p.name, p.color); P.tag.position.y = 0.55 * d.size; cat.root.add(P.tag); }
    const a = (seat / CONFIG.maxPlayers) * Math.PI * 2, spawn = [0.2 + Math.cos(a) * 0.9, 0.05, 1.6 + Math.sin(a) * 0.7];
    if (net.host && p.pad) { P.ch = cat_ch(spawn); P.face = a; P.zoom = 1; P.idle = 0; } // a phone player: the host moves it
    else if (net.host && p.id !== net.myId) { P.kin = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(0, -50, 0)); world.createCollider(RAPIER.ColliderDesc.capsule(0.05, 0.13), P.kin); }
    P.spawn = spawn; G.players.set(p.id, P); return P;
  }
  const cat_ch = pos => { const C = physics.character({ pos, radius: 0.13, height: 0.36, step: 0.1, slope: 55 }); C.ctl.setCharacterMass(3); return C; };
  function dropPlayer(id) { const P = G.players.get(id); if (!P) return; P.cat.remove(); if (P.kin) world.removeRigidBody(P.kin); if (P.ch) P.ch.free(); G.players.delete(id); }
  const syncRoster = () => { for (const p of net.players.values()) if (!G.players.has(p.id)) addPlayer(p); for (const id of [...G.players.keys()]) if (!net.players.has(id)) dropPlayer(id); };

  // ----- network -----
  net.on('msg', (from, m) => {
    if (!G.running) return;
    if (m.t === 'me') { const P = G.players.get(from); if (P && from !== net.myId) { P.interp.push(m); P.last = m; } }
    if (m.t === 'swat') swat(from, m);
    if (m.t === 'meow' && net.host) net.broadcast({ t: 'meow', id: from });
  });
  net.on('hostmsg', m => {
    if (!G.running) return;
    if (m.t === 'feed') { hud.feed(m.html); return; }
    if (m.t === 'score') { G.scores = m.s; return; }
    if (m.t === 'crash') { crashFx(m); return; }
    if (m.t === 'meow') { const P = G.players.get(m.id); if (P) { P.cat.meow = 0.6; if (m.id !== net.myId) meowAt(P); } return; }
    if (m.t === 'paw') { const P = G.players.get(m.id); if (P && m.id !== net.myId) P.cat.swat = 0.35; return; }
    if (m.t === 'end') { roundOver(m.rows); return; }
    if (m.t === 'again') { showResults.close && showResults.close(); G.over = false; G.endAt = performance.now() + m.dur * 1000; G.scores = {}; resetItems(); hud.feed('New round! The humans left again.'); return; }
    if (m.t !== 'snap' || net.host) return;
    const now = performance.now(); G.noise = m.n || 0;
    for (const [id, x, y, z, yaw, a] of m.p) { if (id === net.myId) continue; const P = G.players.get(id); if (P) P.interp.push({ x, y, z, yaw, a }, now); }
    m.c.forEach((c, i) => { const C = G.crates[i]; if (C) C.interp.push(c, now); });
  });
  net.on('roster', () => G.running && syncRoster());
  net.on('join', id => { if (G.running && net.started) { net.sendTo(id, { t: 'start', seed: G.seed, dur: Math.max(5, (G.endAt - performance.now()) / 1000) }); net.sendTo(id, { t: 'score', s: G.scores }); } });
  net.on('join', id => G.running && net.host && net.broadcast({ t: 'feed', html: `<b>${esc(name(id))}</b> slinked in` }));
  net.on('leave', id => G.running && net.host && net.broadcast({ t: 'feed', html: `${esc(G.names[id] || 'A cat')} wandered off` }));
  const esc = s => String(s).replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');
  G.names = {}; const name = id => (G.names[id] = (net.players.get(id) || {}).name || G.names[id] || 'Cat');
  const scoreOf = id => G.scores[id] ||= { score: 0, swats: 0, smashed: 0, best: 0 };

  // the host: a swat knocks whatever is just in front of the cat's paw
  function swat(from, m) {
    if (!net.host || G.over) return 0; let hits = 0; const reachX = m.x + m.dx * 0.22, reachZ = m.z + m.dz * 0.22;
    for (const C of G.crates) {
      if (C.gone) continue; const t = C.body.translation(), dx = t.x - reachX, dz = t.z - reachZ;
      if (Math.hypot(dx, dz) > 0.3 + Math.max(C.K.s[0], C.K.s[2]) / 2 || t.y < m.y - 0.15 || t.y > m.y + 0.55) continue;
      const k = C.K.kg; C.body.applyImpulse({ x: m.dx * k * 3.2, y: k * 1.4, z: m.dz * k * 3.2 }, true); C.body.applyTorqueImpulse({ x: (Math.random() - 0.5) * k * 0.02, y: (Math.random() - 0.5) * k * 0.02, z: (Math.random() - 0.5) * k * 0.02 }, true);
      C.by = from; C.byT = G.t; hits++;
    }
    scoreOf(from).swats++; net.broadcast({ t: 'score', s: G.scores }); net.broadcast({ t: 'paw', id: from });
    return hits;
  }
  // the host: anything that reaches the floor from up high scores for the cat that knocked it, once
  function hostItems(cats) {
    for (const [i, C] of G.crates.entries()) {
      if (C.gone || C.scored) continue; const t = C.body.translation(), v = C.body.linvel(), sp = Math.hypot(v.x, v.y, v.z);
      if (sp > 0.25 && (!C.by || G.t - C.byT > 3)) { let best = 0.6, who = null; for (const c of cats) { const d = Math.hypot(c.x - t.x, c.y - t.y, c.z - t.z); if (d < best) { best = d; who = c.id; } } if (who) { C.by = who; C.byT = G.t; } }
      if (t.y < C.K.s[1] / 2 + 0.06 && C.home[1] > 0.4 && sp < 4) {
        C.scored = true; const height = C.home[1], pts = Math.round(C.K.pts * (1 + height)), who = C.by;
        if (C.K.brk) { C.gone = true; C.body.setTranslation({ x: t.x, y: -3 - i * 0.3, z: t.z }, true); C.body.setBodyType(RAPIER.RigidBodyType.Fixed, true); }
        G.noise = Math.min(1, G.noise + (C.K.brk ? 0.14 : 0.07)); if (G.noise >= 1 && !G.stirred) { G.stirred = true; net.broadcast({ t: 'feed', html: 'Upstairs, a human rolls over in bed…' }); }
        if (who) { const s = scoreOf(who); s.score += pts; s.smashed++; s.best = Math.max(s.best, pts); net.broadcast({ t: 'score', s: G.scores }); }
        net.broadcast({ t: 'crash', i, x: +t.x.toFixed(2), y: +t.y.toFixed(2), z: +t.z.toFixed(2), by: who, pts });
      }
    }
  }
  // everyone: the crash sound, shards and a line in the feed
  const shardG = new THREE.TetrahedronGeometry(0.02), shards = [];
  function crashFx(m) {
    const C = G.crates[m.i]; if (!C) return; const me = G.me && G.me.feet(), d = me ? Math.hypot(me.x - m.x, me.z - m.z) : 3;
    play(C.K.snd, Math.max(0.25, 1.2 - d * 0.12)); G.shake = Math.max(G.shake, 0.25 / (1 + d)); if (m.by === net.myId) { input.rumble(0.5, 0.3, 120); hud.hit(); }
    if (C.K.brk) { C.gone = true; C.m.visible = false; const smat = look.apply(new THREE.Mesh(shardG, new THREE.MeshStandardMaterial({ color: C.K.c }))).material; for (let k = 0; k < 10; k++) { const s = new THREE.Mesh(shardG, smat); s.position.set(m.x, Math.max(0.03, m.y), m.z); s.userData.v = new THREE.Vector3((Math.random() - 0.5) * 2.5, 1.5 + Math.random() * 2, (Math.random() - 0.5) * 2.5); s.userData.life = 2.5; scene.add(s); shards.push(s); } }
    if (m.by) hud.feed(`<b>${esc(name(m.by))}</b> ${C.K.brk ? 'smashed' : 'knocked down'} a ${C.kind} <b>+${m.pts}</b>`);
  }
  function meowAt(P) { const [ac, out] = audioOut(); const me = G.me && G.me.feet(), p = P.g.position, d = me ? Math.hypot(me.x - p.x, me.z - p.z) : 2; meowSound(ac, out, P.crew.size, Math.max(0.08, 0.45 - d * 0.05)); }
  function resetItems() {
    G.noise = 0; G.stirred = false; shards.splice(0).forEach(s => scene.remove(s));
    for (const C of G.crates) {
      C.gone = C.scored = false; C.by = null; C.m.visible = true; C.m.position.fromArray(C.home); C.interp = new Interp(110);
      if (net.host) C.body.setBodyType(RAPIER.RigidBodyType.Dynamic, true);
      C.body.setTranslation({ x: C.home[0], y: C.home[1], z: C.home[2] }, true); C.body.setRotation({ x: C.q[0], y: C.q[1], z: C.q[2], w: C.q[3] }, true);
      if (net.host) { C.body.setLinvel({ x: 0, y: 0, z: 0 }, true); C.body.setAngvel({ x: 0, y: 0, z: 0 }, true); }
    }
  }
  const rowsNow = () => [...net.players.values()].map(p => { const s = G.scores[p.id] || { score: 0, swats: 0, smashed: 0, best: 0 }; return { id: p.id, name: p.name, color: p.color, score: s.score, stats: { Smashed: s.smashed, Swats: s.swats, 'Biggest crash': s.best } }; });
  async function roundOver(rows) {
    if (G.over) return; G.over = true; input.unlockPointer(); sfx('ding');
    const pick = await showResults({ title: 'The humans are home', subtitle: 'Kitchen chaos', rows, input, canReplay: net.host, you: net.myId });
    if (pick === 'again' && net.host) { resetItems(); G.scores = {}; G.over = false; G.endAt = performance.now() + ROUND * 1000; net.broadcast({ t: 'again', dur: ROUND }); }
    else if (pick === 'leave') { net.leave(); location.href = location.pathname; }
    else if (pick !== 'closed') G.over = false;
  }

  // ----- start -----
  G.start = ({ seed, dur = ROUND }) => {
    G.endAt = performance.now() + dur * 1000; for (const p of net.players.values()) name(p.id);
    G.seed = seed; G.build(seed); syncRoster(); G.running = true; document.body.classList.add('nk-ingame');
    const mine = G.players.get(net.myId); G.me = cat_ch(mine.spawn); G.face = Math.atan2(0.2 - mine.spawn[0], 1.6 - mine.spawn[2]) + Math.PI; G.yaw = G.face;
    input.wantLock = true; input.showTouch(true);
    hud.feed('The humans just left. Knock everything off the counters!');
  };
  // for the tests: stand on the back counter, facing the glass at its edge
  G.testSpot = () => { G.me.teleport(-3.2, 0.92, -2.8); G.face = Math.PI; G.yaw = Math.PI * 0.75; G.faceLock = 0.6; };

  const lerpP = (a, b, k) => ({ x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k, z: a.z + (b.z - a.z) * k, yaw: a.yaw + (((b.yaw - a.yaw + Math.PI * 3) % (Math.PI * 2)) - Math.PI) * k, a: k < 0.5 ? a.a : b.a });
  const Qa = new THREE.Quaternion(), Qb = new THREE.Quaternion();
  const lerpC = (a, b, k) => { Qa.fromArray(a, 3); Qb.fromArray(b, 3); Qa.slerp(Qb, k); return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, Qa.x, Qa.y, Qa.z, Qa.w]; };
  const r3 = v => Math.round(v * 1000) / 1000;
  const turn = (a, b, k) => a + (((b - a + Math.PI * 3) % (Math.PI * 2)) - Math.PI) * k;
  // how a cat moves for a given stick, buttons and stamina: returns its speed and its motion
  const gaitFor = (mag, sneak, sprint, st) => { if (mag < 0.08) return [0, null]; if (sneak) return [1.2 * mag, 'sneak']; if (sprint && !st.tired && st.zoom > 0) return [5.2 * mag, 'run']; return [2.8 * mag, mag > 0.7 ? 'walk' : 'walk']; };
  const restMotion = idle => idle > 25 ? 'sleep' : idle > 6 ? 'sit' : 'idle';
  const camRay = new THREE.Vector3();

  // ----- every frame -----
  G.frame = dt => {
    if (!G.running) return;
    G.t += dt;
    G.yaw -= input.look.x; G.pitch = Math.max(-1.25, Math.min(0.55, G.pitch - input.look.y));
    // move my own cat relative to the camera, and turn it to face where it walks
    const cx = -Math.sin(G.yaw), cz = -Math.cos(G.yaw), mx = input.move.x, my = input.move.y, mag = Math.min(1, Math.hypot(mx, my));
    const [speed, gm] = gaitFor(mag, input.down('sneak'), input.down('sprint'), G);
    const wx = cx * my + -cz * mx, wz = cz * my + cx * mx;
    if (G.faceLock > 0 && mag < 0.08) G.faceLock -= dt; else if (mag > 0.08) G.face = turn(G.face, Math.atan2(-wx, -wz), Math.min(1, dt * 12));
    const vx = mag > 0.08 ? (wx / mag) * speed : 0, vz = mag > 0.08 ? (wz / mag) * speed : 0;
    if (gm === 'run') { G.zoom = Math.max(0, G.zoom - dt * 0.3); if (G.zoom === 0) G.tired = true; } else G.zoom = Math.min(1, G.zoom + dt * 0.18); if (G.tired && G.zoom > 0.35) G.tired = false;
    let jumped = input.pressed('jump') ? 6.4 : 0; if (jumped && G.me.grounded) play('thump', 0.2);
    // phone players (host only): the same moves, from the phone's stick and buttons
    const phones = []; if (net.host && couch) for (const P of G.players.values()) {
      const pad = P.ch && couch.pad(P.id); if (!pad) continue;
      P.yaw = (P.yaw || P.face) - pad.look.x; const pcx = -Math.sin(P.yaw), pcz = -Math.cos(P.yaw), pm = Math.min(1, Math.hypot(pad.move.x, pad.move.y));
      const [sp, m] = gaitFor(pm, pad.down('sneak'), pad.down('sprint'), P); const ux = pcx * pad.move.y + -pcz * pad.move.x, uz = pcz * pad.move.y + pcx * pad.move.x;
      if (pm > 0.08) P.face = turn(P.face, Math.atan2(-ux, -uz), Math.min(1, dt * 12));
      if (m === 'run') { P.zoom = Math.max(0, P.zoom - dt * 0.3); if (!P.zoom) P.tired = true; } else P.zoom = Math.min(1, P.zoom + dt * 0.18); if (P.tired && P.zoom > 0.35) P.tired = false;
      phones.push({ P, pad, m, vx: pm > 0.08 ? ux / pm * sp : 0, vz: pm > 0.08 ? uz / pm * sp : 0, jump: pad.pressed('jump') ? 6.4 : 0 });
    }
    physics.step(dt, step => {
      G.me.move(vx, vz, step, jumped); jumped = 0;
      for (const o of phones) { o.P.ch.move(o.vx, o.vz, step, o.jump); o.jump = 0; }
      if (net.host) for (const P of G.players.values()) if (P.kin && P.last) P.kin.setNextKinematicTranslation({ x: P.last.x, y: P.last.y + 0.18, z: P.last.z });
    });
    const f = G.me.feet(), fx = -Math.sin(G.face), fz = -Math.cos(G.face);
    // my cat's motion: in the air, moving, or resting (sits after 6 s, curls up after 25 s)
    G.idle = (mag > 0.08 || !G.me.grounded) ? 0 : G.idle + dt;
    G.motion = !G.me.grounded && Math.abs(G.me.vy) > 1.5 ? 'jump' : gm || restMotion(G.idle);
    for (const o of phones) { const pf = o.P.ch.feet(); o.P.idle = (o.m || !o.P.ch.grounded) ? 0 : o.P.idle + dt; o.P.motion = !o.P.ch.grounded && Math.abs(o.P.ch.vy) > 1.5 ? 'jump' : o.m || restMotion(o.P.idle); o.P.vy = o.P.ch.vy;
      if (pf.y < -5) o.P.ch.teleport(...o.P.spawn); o.P.last = { x: r3(pf.x), y: r3(pf.y), z: r3(pf.z), yaw: r3(o.P.face), a: MOTIONS.indexOf(o.P.motion) };
      if (o.pad.pressed('swat')) { o.P.cat.swat = 0.35; const hits = swat(o.P.id, { x: pf.x, y: pf.y, z: pf.z, dx: -Math.sin(o.P.face), dz: -Math.cos(o.P.face) }); couch.vibrate(o.P.id, hits ? 60 : 20); }
      if (o.pad.pressed('meow')) net.broadcast({ t: 'meow', id: o.P.id });
      const sc = G.scores[o.P.id]; couch.status(o.P.id, { msg: G.over ? 'The humans are home' : `Score ${sc ? sc.score : 0} · ${Math.max(0, Math.ceil((G.endAt - performance.now()) / 1000))} s`, hp: o.P.zoom });
    }
    // swat and meow
    if (input.pressed('swat')) { G.me && net.send({ t: 'swat', x: f.x, y: f.y, z: f.z, dx: fx, dz: fz }); const mine = G.players.get(net.myId); if (mine) mine.cat.swat = 0.35; input.rumble(0.3, 0.2, 70); sfx('click', 0.25, 0.6); G.idle = 0; }
    if (input.pressed('meow')) { const mine = G.players.get(net.myId); if (mine) { mine.cat.meow = 0.6; meowAt({ g: { position: new THREE.Vector3(f.x, f.y, f.z) }, crew: mine.crew }); } net.send({ t: 'meow' }); G.idle = 0; }
    // the host runs the items and the noise
    if (net.host) {
      G.noise = Math.max(0, G.noise - dt * 0.025);
      const cats = [{ id: net.myId, x: f.x, y: f.y + 0.15, z: f.z }]; for (const P of G.players.values()) if (P.id !== net.myId && P.last) cats.push({ id: P.id, x: P.last.x, y: P.last.y + 0.15, z: P.last.z });
      hostItems(cats);
    }
    // footsteps, soft for a sneak
    if (G.me.grounded && speed > 0.5) { G.stepT = (G.stepT || 0) + dt * speed; if (G.stepT > 0.9) { G.stepT = 0; play('step', gm === 'sneak' ? 0.04 : 0.12); } }
    // HUD: zoomies (sprint stamina), the house's noise, the compass, the round clock
    hud.bar('zoom', { label: G.tired ? 'Out of zoomies' : 'Zoomies', color: '#ff8a2a' }).set(G.zoom); hud.bar('noise', { label: 'Noise', color: '#ff4f7b', high: true }).set(G.noise);
    const marks = []; for (const P of G.players.values()) if (P.id !== net.myId) { const p = net.players.get(P.id); marks.push({ yaw: Math.atan2(-(P.g.position.x - f.x), -(P.g.position.z - f.z)), color: p ? p.color : 0xffffff }); }
    hud.compass(G.yaw, marks);
    let near = false; for (const C of G.crates) { if (C.gone || C.scored) continue; const p = C.m.position, dx = p.x - (f.x + fx * 0.22), dz = p.z - (f.z + fz * 0.22); if (Math.hypot(dx, dz) < 0.35 && p.y > f.y - 0.15 && p.y < f.y + 0.55) { near = true; break; } }
    hud.prompt(near ? 'swat' : null, 'Swat it'); const left = (G.endAt - performance.now()) / 1000; hud.timer(left);
    if (net.host && !G.over && left <= 0) net.broadcast({ t: 'end', rows: rowsNow() });
    const mine = G.players.get(net.myId); if (mine) { mine.g.position.set(f.x, f.y, f.z); mine.g.rotation.y = G.face + Math.PI; mine.cat.motion = G.motion; mine.cat.vy = G.me.vy; mine.cat.pace = 1; }
    if ((G.sendT += dt) > 1 / CONFIG.tickRate) { G.sendT = 0; if (!net.host) net.send({ t: 'me', x: r3(f.x), y: r3(f.y), z: r3(f.z), yaw: r3(G.face), a: MOTIONS.indexOf(G.motion) }, true); }
    if (net.host && net.online && (G.snapT += dt) > 1 / CONFIG.tickRate) {
      G.snapT = 0; const p = [[net.myId, r3(f.x), r3(f.y), r3(f.z), r3(G.face), MOTIONS.indexOf(G.motion)]];
      for (const P of G.players.values()) if (P.last && P.id !== net.myId) p.push([P.id, P.last.x, P.last.y, P.last.z, P.last.yaw, P.last.a]);
      const c = G.crates.map(C => { const t = C.body.translation(), q = C.body.rotation(); return [r3(t.x), r3(t.y), r3(t.z), r3(q.x), r3(q.y), r3(q.z), r3(q.w)]; });
      net.broadcast({ t: 'snap', p, c, n: r3(G.noise) }, { fast: true, self: false });
    }
    // the other cats: phone cats straight from the host's physics, the rest 110 ms in the past, smoothly
    for (const P of G.players.values()) {
      if (P.id === net.myId) { P.cat.update(G.t, dt); continue; }
      if (P.ch) { const pf = P.ch.feet(); P.g.position.set(pf.x, pf.y, pf.z); P.g.rotation.y = P.face + Math.PI; P.cat.motion = P.motion || 'idle'; P.cat.vy = P.vy; }
      else { const s = P.interp.sample(lerpP); if (s) { P.g.position.set(s.x, s.y, s.z); P.g.rotation.y = s.yaw + Math.PI; P.cat.motion = MOTIONS[s.a] || 'idle'; P.cat.vy = (s.y - P.prev.y) / Math.max(dt, 1e-3); P.prev.copy(P.g.position); } }
      P.cat.update(G.t, dt);
    }
    if (!net.host) for (const C of G.crates) { const s = C.interp.sample(lerpC); if (s) { C.body.setNextKinematicTranslation({ x: s[0], y: s[1], z: s[2] }); C.body.setNextKinematicRotation({ x: s[3], y: s[4], z: s[5], w: s[6] }); } }
    for (let i = shards.length - 1; i >= 0; i--) { const s = shards[i], v = s.userData.v; v.y -= 20 * dt; s.position.addScaledVector(v, dt); if (s.position.y < 0.01) { s.position.y = 0.01; v.set(v.x * 0.5, -v.y * 0.3, v.z * 0.5); } s.rotation.x += dt * 8; if ((s.userData.life -= dt) < 0) { scene.remove(s); shards.splice(i, 1); } }
    // the camera: behind and above my cat, pulled in so walls never come between
    const tx = f.x, ty = f.y + 0.32, tz = f.z, cp = Math.cos(G.pitch);
    camRay.set(Math.sin(G.yaw) * cp, -Math.sin(G.pitch), Math.cos(G.yaw) * cp);
    const hit = physics.ray({ x: tx, y: ty, z: tz }, { x: camRay.x, y: camRay.y, z: camRay.z }, G.camD + 0.2, G.me.col);
    const want = hit && !G.crates.some(C => C.body === hit.body) ? Math.max(0.25, hit.toi - 0.12) : G.camD;
    G.camNow = G.camNow ? Math.min(want, G.camNow + dt * 2.5) : want; if (want < G.camNow) G.camNow = want;
    cam.position.set(tx + camRay.x * G.camNow, ty + camRay.y * G.camNow, tz + camRay.z * G.camNow);
    cam.lookAt(tx, ty, tz);
    // backed into a wall: hide my own cat rather than fill the screen with fur (the view turns into the cat's eyes)
    { const mine = G.players.get(net.myId); if (mine) mine.cat.setVisible(G.camNow > 0.45); }
    if (G.shake > 0 && G.shakeOn) { cam.position.x += (Math.random() - 0.5) * G.shake * 0.1; cam.position.y += (Math.random() - 0.5) * G.shake * 0.1; } G.shake = Math.max(0, G.shake - dt * 2);
    if (f.y < -5) G.me.teleport(...mine.spawn); // fell out of the world
    if ((sweepT -= dt) < 0) { sweepT = 0.5; look.sweep(); } // late library loads and new cats get the toon look
    G.lastDraws = look.render(scene, cam, quality.level);
  };
  G.stop = () => { G.running = false; document.body.classList.remove('nk-ingame'); input.wantLock = false; input.showTouch(false); input.unlockPointer(); };
  G.onSettings = S => { cam.fov = S.fov; cam.updateProjectionMatrix(); G.shakeOn = S.shake; };
  G.resize = (w, h) => { cam.aspect = w / h; cam.updateProjectionMatrix(); };
  return G;
}
