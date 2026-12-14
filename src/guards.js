// ---------- the guards: the sleepy owner and the Roomba. The host runs their brains; everyone draws them ----------
// The owner sleeps upstairs. A loud enough crash or meow wakes them: they get up, switch on a flashlight and come to look.
// Whatever their light (or a lamp) shows them fills a "huh?" meter; when it is full they chase. A cat they reach is scooped
// up (one of the crew's nine lives). The Roomba wanders the ground floor and beeps (loud) when it spots a cat on the floor.
import * as THREE from 'three';
import { lib, animator, fitHeight } from './kit/assets.js';
import { STOREY } from './house.js';

export const OWNER_STATES = ['sleep', 'wake', 'walk', 'search', 'chase', 'scoop', 'return', 'patrol'];
export const ROOMBA_STATES = ['roam', 'hunt', 'spin', 'dock'];

function badge() { // the ? or ! over the owner's head
  const c = document.createElement('canvas'); c.width = c.height = 128; const g = c.getContext('2d'), t = new THREE.CanvasTexture(c);
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: t, depthTest: false, transparent: true })); s.renderOrder = 6; s.scale.set(0.5, 0.5, 1);
  s.material.userData.toon = 1; s.material.userData.outlineParameters = { visible: false };
  let last = ''; s.draw = (ch, color, fill) => { const k = ch + color + Math.round(fill * 10); if (k === last) return; last = k; g.clearRect(0, 0, 128, 128);
    if (!ch) { t.needsUpdate = true; return; } g.fillStyle = 'rgba(20,12,30,.75)'; g.beginPath(); g.arc(64, 64, 52, 0, 7); g.fill();
    g.strokeStyle = color; g.lineWidth = 9; g.beginPath(); g.arc(64, 64, 52, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * fill); g.stroke();
    g.fillStyle = color; g.font = '900 78px sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(ch, 64, 70); t.needsUpdate = true; };
  return s;
}

// ---------- the owner ----------
export function createOwner({ scene, physics, TEST }) {
  const root = new THREE.Group(), body = new THREE.Group(); root.add(body); scene.add(root);
  const O = { root, x: 0, y: 0, z: 0, yaw: 0, st: 'sleep', huh: 0, path: [], goal: null, t: 0, target: null, seenT: 0, model: null, anim: null };
  // a stand-in until the model loads (and in the tests): pyjamas in toon blue
  const stand = new THREE.Group(); body.add(stand);
  const pj = new THREE.MeshStandardMaterial({ color: 0x8fb2ff }), skin = new THREE.MeshStandardMaterial({ color: 0xf2c6a0 });
  const torso = new THREE.Mesh(new THREE.CapsuleGeometry(0.22, 0.7, 4, 12), pj); torso.position.y = 1.1; stand.add(torso);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.15, 14, 10), skin); head.position.y = 1.68; stand.add(head);
  for (const s of [-1, 1]) { const leg = new THREE.Mesh(new THREE.CapsuleGeometry(0.08, 0.6, 4, 8), pj); leg.position.set(0.1 * s, 0.4, 0); stand.add(leg); }
  stand.traverse(o => { if (o.isMesh) o.castShadow = true; });
  if (!TEST) lib('mixamo/ybot.glb').then(m => {
    fitHeight(m, 1.75); m.traverse(o => { if (o.isMesh && o.material) { o.material = o.material.clone(); o.material.color.set(/joint/i.test(o.material.name) ? 0x2a3a6a : 0x8fb2ff); o.frustumCulled = false; } });
    // the clips walk on the spot: keep the hips' height, drop their travel
    for (const c of m.userData.clips || []) for (const tr of c.tracks) if (/hips\.position$/i.test(tr.name)) for (let i = 0; i < tr.values.length; i += 3) { tr.values[i] = tr.values[0]; tr.values[i + 2] = tr.values[2]; }
    body.add(m); stand.visible = false; O.model = m; O.anim = animator(m); O.anim.play('Idle');
  }).catch(() => { });
  // the flashlight: a spotlight from the chest, its pool is the owner's sight cone on the floor
  const flash = new THREE.SpotLight(0xfff1c8, 0, 10, 0.5, 0.45, 1.2); flash.position.set(0, 1.25, 0.15); body.add(flash);
  const aim = new THREE.Object3D(); aim.position.set(0, 0, 4); body.add(aim); flash.target = aim;
  // asleep: a lump under a quilt with a head on the pillow (the walking figure shows once the owner is up)
  const asleep = new THREE.Group(); asleep.visible = false; root.add(asleep);
  const quilt = new THREE.Mesh(new THREE.SphereGeometry(1, 18, 12), new THREE.MeshStandardMaterial({ color: 0x86a6e6 })); quilt.scale.set(0.44, 0.27, 0.72); quilt.position.set(0, 0.02, 0.2); asleep.add(quilt);
  const nod = new THREE.Mesh(new THREE.SphereGeometry(0.14, 14, 10), pj); nod.position.set(0, 0.12, -0.62); asleep.add(nod);
  const mark = badge(); mark.position.y = 2.05; root.add(mark);
  O.collider = physics ? physics.world.createRigidBody(physics.RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(0, -40, 0)) : null;
  if (O.collider) physics.world.createCollider(physics.RAPIER.ColliderDesc.capsule(0.6, 0.25), O.collider);
  // draw from a state: everyone calls this, the host with its own brain's numbers, the others with snapshots
  O.draw = (dt, s, H) => {
    O.t += dt; const st = OWNER_STATES[s.st] || 'sleep';
    if (st === 'sleep' && H.bed) { // lying on the bed, head on the pillow
      const b = H.bed, f = b.foot; root.position.set(f.x, b.y, f.z); root.rotation.set(0, Math.atan2(f.x - b.x, f.z - b.z), 0); body.rotation.set(-Math.PI / 2, 0, 0); body.position.set(0, 0.14 + Math.sin(O.t * 1.4) * 0.012, 0.8);
    } else { root.position.set(s.x, s.y, s.z); root.rotation.set(0, s.yaw, 0); body.rotation.set(0, 0, 0); body.position.set(0, 0, 0); }
    asleep.visible = st === 'sleep'; body.visible = !asleep.visible; if (asleep.visible) quilt.scale.y = 0.27 + Math.sin(O.t * 1.4) * 0.012; // breathing
    flash.intensity = st === 'sleep' || st === 'wake' ? 0 : 40;
    if (O.anim) { O.anim.play(st === 'chase' ? 'Run' : st === 'scoop' ? 'PickUp' : st === 'walk' || st === 'return' || st === 'patrol' ? 'Walk' : st === 'search' ? 'Idle' : 'Idle'); O.anim.update(dt); }
    else { // the stand-in bobs as it walks
      const moving = st === 'walk' || st === 'chase' || st === 'return' || st === 'patrol'; stand.position.y = moving ? Math.abs(Math.sin(O.t * (st === 'chase' ? 12 : 7))) * 0.05 : 0;
    }
    const h = s.huh || 0; mark.draw(st === 'chase' ? '!' : h > 0.05 || st === 'search' || st === 'walk' && s.alertish ? '?' : st === 'sleep' ? 'z' : '', st === 'chase' ? '#ff4f7b' : '#ffd23f', st === 'chase' ? 1 : h);
    mark.position.y = st === 'sleep' ? 0.9 : 2.05;
    if (O.collider) O.collider.setNextKinematicTranslation(st === 'sleep' ? { x: 0, y: -40, z: 0 } : { x: s.x, y: s.y + 0.85, z: s.z });
  };
  O.remove = () => { scene.remove(root); if (O.collider && physics) physics.world.removeRigidBody(O.collider); };
  return O;
}

// ---------- the Roomba ----------
export function createRoomba({ scene, physics }) {
  const root = new THREE.Group(); scene.add(root);
  const shell = new THREE.Mesh(new THREE.CylinderGeometry(0.17, 0.17, 0.08, 24), new THREE.MeshStandardMaterial({ color: 0x3a3d46 })); shell.position.y = 0.045; shell.castShadow = true; root.add(shell);
  const ringM = new THREE.MeshStandardMaterial({ color: 0x5aff9a, emissive: 0x2aff6a, emissiveIntensity: 1 }); ringM.userData.noLine = 1;
  const ring = new THREE.Mesh(new THREE.TorusGeometry(0.1, 0.012, 6, 24), ringM); ring.rotation.x = Math.PI / 2; ring.position.y = 0.09; root.add(ring);
  const eye = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.02, 0.02), ringM); eye.position.set(0, 0.06, 0.165); root.add(eye);
  const R = { root, x: 0, z: 0, yaw: 0, st: 'roam', path: [], t: 0, beepT: 0, target: null, spinT: 0, lostT: 0 };
  R.collider = physics ? physics.world.createRigidBody(physics.RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(0, -40, 0)) : null;
  if (R.collider) physics.world.createCollider(physics.RAPIER.ColliderDesc.cylinder(0.04, 0.17), R.collider);
  R.draw = (dt, s) => {
    root.position.set(s.x, 0, s.z); root.rotation.y = s.yaw; const st = ROOMBA_STATES[s.st] || 'roam';
    const c = st === 'hunt' ? 0xff3a5a : st === 'spin' ? 0x9a7bff : 0x5aff9a; ringM.color.set(c); ringM.emissive.set(c); ringM.emissiveIntensity = st === 'hunt' ? 1 + Math.sin(performance.now() / 80) * 0.6 : 1;
    if (R.collider) R.collider.setNextKinematicTranslation({ x: s.x, y: 0.045, z: s.z });
  };
  R.remove = () => { scene.remove(root); if (R.collider && physics) physics.world.removeRigidBody(R.collider); };
  return R;
}

// ---------- the brains (host only) ----------
// cats: [{ id, x, y, z, shade, vanish, sneak, ghost, alive }]. Returns { caught: id|null, noise: [...] }
const ang = (a, b) => Math.abs(((a - b + Math.PI * 3) % (Math.PI * 2)) - Math.PI);
const onFloor = G => Math.abs(G.y - Math.round(G.y / STOREY) * STOREY) < 0.05;
function walkTo(G, H, x, y, z, ok) { // set a path of nodes to a point
  const mid = !onFloor(G) && G.path && G.path.length ? H.nodes.indexOf(G.path[0]) : -1; // half way up the stairs: finish them first
  let from = mid >= 0 ? mid : H.nodeOf(G.x, G.y + 0.3, G.z);
  if (mid < 0) for (const i of H.stairNodes || []) { const s = H.nodes[i]; if (Math.abs(s.y - G.y) < 0.3 && Math.hypot(s.x - G.x, s.z - G.z) < 0.35) from = i; } // standing at the stairs: leave by their own way, not through the wall
  const room = H.roomAt(x, y, z), to = room ? room.node : H.nodeOf(0, 0, 99), p = H.path(from, to), n = H.nodes[to];
  G.path = (mid >= 0 ? p : p.slice(1)).map(i => H.nodes[i]); if (room && G.path.length && G.path[G.path.length - 1] === n) G.path.pop(); // straight from the doorway to the spot
  G.goal = room ? { x: Math.max(room.x - 1.5, Math.min(room.x + 1.5, x)), y: room.y, z: Math.max(room.z - 1.5, Math.min(room.z + 1.5, z)) } : { x: n.x, y: n.y, z: n.z };
}
function stepPath(G, sp, dt) { // move along the path, then to the goal. true once there
  const tgt = G.path.length ? G.path[0] : G.goal; if (!tgt) return true;
  const dx = tgt.x - G.x, dz = tgt.z - G.z, d = Math.hypot(dx, dz), step = sp * dt;
  if (d > 0.02) G.yaw = Math.atan2(dx, dz);
  if (d <= step) { G.x = tgt.x; G.z = tgt.z; if (tgt.y != null) G.y = tgt.y; if (G.path.length) G.path.shift(); else { G.goal = null; return true; } return false; }
  const k = step / d; G.x += dx * k; G.z += dz * k; if (tgt.y != null && G.y !== tgt.y) G.y += (tgt.y - G.y) * k;
  return false;
}

export function ownerBrain(O, H, dt, { cats, noises, alert, ray }) {
  const out = { caught: null, opened: [] }, st = O.st; O.stT = (O.stT || 0) + dt;
  const set = s => { if (O.st !== s) { O.st = s; O.stT = 0; } };
  // hearing: asleep, only a loud noise nearby; awake, most things in the house
  for (const n of noises) {
    const d = Math.hypot(n.x - O.x, n.z - O.z) + (Math.abs(n.y - O.y) > 1.5 ? 4 : 0);
    if (st === 'sleep' && d < 4.8 * n.loud * (alert ? 2 : 1)) { set('wake'); O.heard = n; }
    else if (st !== 'sleep' && st !== 'wake' && st !== 'chase' && st !== 'scoop' && d < 11 * n.loud) { O.heard = n; set('walk'); walkTo(O, H, n.x, n.y, n.z); }
  }
  if (O.st === 'sleep') { if (alert) { set('wake'); O.heard = { ...H.treat }; } O.huh = 0; return out; }
  if (O.st === 'wake') { if (O.stT > 1.6) { const b = H.rooms[H.bed.room]; O.x = b.x; O.y = b.y; O.z = b.z; const n = O.heard || b; set('walk'); walkTo(O, H, n.x, n.y, n.z); } return out; }
  // sight: the flashlight cone, plus anyone in a lamp's pool or right up close
  const eye = { x: O.x, y: O.y + 1.5, z: O.z }; let best = null, bestD = 1e9;
  for (const c of cats) {
    if (!c.alive) continue; const dx = c.x - O.x, dz = c.z - O.z, dy = c.y - O.y, d = Math.hypot(dx, dz); if (Math.abs(dy) > 3.3 || d > 10) continue;
    const a = ang(Math.atan2(dx, dz), O.yaw), lamp = H.lit(c.x, c.y, c.z), flash = d < 7 && a < 0.5, near = d < 1.3 && a < 1.7;
    let see = flash || (lamp && a < 1.1) || near;
    if (c.shade && !lamp && d > 1.3) see = false; // Shade in the dark
    if (c.vanish && d > 0.9) see = false;
    if (!see) continue;
    const to = { x: c.x - eye.x, y: c.y + 0.15 - eye.y, z: c.z - eye.z }, L = Math.hypot(to.x, to.y, to.z), hit = ray(eye, { x: to.x / L, y: to.y / L, z: to.z / L }, L);
    if (hit && hit.toi < L - 0.35) continue; // a wall or a cupboard in the way
    if (d < bestD) { bestD = d; best = c; }
  }
  if (best && O.st !== 'scoop') { O.huh = Math.min(1, O.huh + dt * (0.9 + 2.6 / (bestD + 0.4)) * (best.sneak ? 0.55 : 1) * (alert ? 1.5 : 1)); O.lastSeen = { x: best.x, y: best.y, z: best.z }; if (O.st !== 'chase') O.yaw += Math.sign(((Math.atan2(best.x - O.x, best.z - O.z) - O.yaw + Math.PI * 3) % (Math.PI * 2)) - Math.PI) * Math.min(dt * 2, 0.05); }
  else O.huh = Math.max(0, O.huh - dt * 0.22);
  if (O.huh >= 1 && O.st !== 'chase' && O.st !== 'scoop' && best) { set('chase'); O.target = best.id; }
  if (O.st === 'chase') {
    const c = cats.find(c => c.id === O.target && c.alive);
    if (!c) { set('search'); O.huh = 0.5; return out; }
    if (best && best.id === c.id) O.seenT = 0; else O.seenT += dt;
    if (O.seenT < 1.5 && !c.vanish) O.lastSeen = { x: c.x, y: c.y, z: c.z }; // for a moment the owner still knows which way the cat ran
    if (O.seenT > 12) { set('search'); O.huh = 0.6; return out; }
    const tgt = O.seenT === 0 ? c : O.lastSeen, same = onFloor(O) && Math.abs(tgt.y - O.y) < 1.6 && H.roomAt(O.x, O.y + 0.3, O.z) === H.roomAt(tgt.x, tgt.y + 0.3, tgt.z);
    if (same) { O.path = []; O.goal = { x: tgt.x, y: null, z: tgt.z }; } else if (!O.path.length || O.stT > 0.6) { walkTo(O, H, tgt.x, tgt.y, tgt.z); O.stT = 0; }
    const there = stepPath(O, 2.5 * (alert ? 1.1 : 1), dt);
    if (there && O.seenT > 0.6) { set('search'); O.huh = 0.6; return out; } // reached the last place the cat was seen: look around there
    const dx = c.x - O.x, dz = c.z - O.z, dy = c.y - O.y;
    if (Math.hypot(dx, dz) < 0.62 && dy > -0.4 && dy < 1.45) { out.caught = c.id; set('scoop'); O.huh = 0.3; }
    return out;
  }
  if (O.st === 'scoop') { if (O.stT > 1.4) set('search'); return out; }
  if (O.st === 'walk') { if (stepPath(O, 1.25 * (alert ? 1.3 : 1), dt)) set('search'); return out; }
  if (O.st === 'search') { O.yaw += dt * 1.1 * Math.sin(O.stT * 1.3); if (O.stT > 5) { if (alert) { set('patrol'); const r = H.rooms[Math.floor(Math.random() * H.rooms.length)]; walkTo(O, H, r.x, r.y, r.z); } else { set('return'); const b = H.rooms[H.bed.room]; walkTo(O, H, b.x, b.y, b.z); } } return out; }
  if (O.st === 'patrol') { if (stepPath(O, 1.2, dt)) set('search'); return out; }
  if (O.st === 'return') { if (stepPath(O, 1.1, dt)) { set('sleep'); O.huh = 0; } return out; }
  return out;
}

export function roombaBrain(B, H, dt, { cats, alert, ray, okNode }) {
  const out = { caught: null, beep: null }; B.t += dt;
  const set = s => { if (B.st !== s) { B.st = s; B.stT = 0; } }; B.stT = (B.stT || 0) + dt;
  if (B.st === 'spin') { B.yaw += dt * 6; if (B.stT > 4) set('roam'); return out; }
  // it sees cats on the floor in front of it, a short way
  let best = null, bd = 1e9;
  for (const c of cats) {
    if (!c.alive || c.y > 0.3 || c.y < -0.2) continue; const dx = c.x - B.x, dz = c.z - B.z, d = Math.hypot(dx, dz);
    if (d > 2.0 || ang(Math.atan2(dx, dz), B.yaw) > 0.7 || (c.vanish && d > 0.6)) continue;
    const hit = ray({ x: B.x, y: 0.08, z: B.z }, { x: dx / d, y: 0, z: dz / d }, d); if (hit && hit.toi < d - 0.3) continue;
    if (d < bd) { bd = d; best = c; }
  }
  if (best) { set('hunt'); B.target = best.id; B.lostT = 0; }
  if (B.st === 'hunt') {
    const c = cats.find(c => c.id === B.target && c.alive && c.y < 0.3);
    if (!best) B.lostT += dt; if (!c || B.lostT > 2) { set('roam'); B.path = []; return out; }
    const dx = c.x - B.x, dz = c.z - B.z, d = Math.hypot(dx, dz); B.yaw = Math.atan2(dx, dz); const sp = (alert ? 1.5 : 1.25) * dt;
    if (d > 0.01) { B.x += dx / d * Math.min(sp, d); B.z += dz / d * Math.min(sp, d); }
    if ((B.beepT -= dt) <= 0) { B.beepT = 1.2; out.beep = { x: B.x, y: 0, z: B.z, loud: 0.85 }; }
    if (d < 0.33) { out.caught = c.id; set('spin'); }
    return out;
  }
  // roam: drive to a random ground-floor room, then another
  if (!B.path.length && !B.goal) { const rs = H.rooms.filter(r => r.f === 0 && r.type !== 'hall'); const r = rs[Math.floor(Math.random() * rs.length)]; walkTo(B, H, r.x + (Math.random() - 0.5), 0, r.z - 0.2 + (Math.random() - 0.5) * 0.6); B.path = B.path.filter(n => n.f === 0); B.y = 0; }
  stepPath(B, alert ? 0.9 : 0.55, dt); B.y = 0;
  return out;
}
