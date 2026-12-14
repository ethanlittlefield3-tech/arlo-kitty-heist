// ---------- the cats: built from rounded shapes in code, with a physics tail, blinking eyes and moves ----------
//   const cat = makeCat(CREW[0]); cat.addTo(scene); every frame: cat.motion = 'walk'; cat.update(t, dt);
// One unit is one metre. At size 1 a cat stands about 0.42 m to the top of its head.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

// one cat per seat: name, trick (used from phase 2), coat, belly, stripes, collar, eye color, size and build
export const CREW = [
  { name: 'Arlo', trick: 'squeeze', coat: 0xff8a2a, belly: 0xfff0dc, stripe: 0xc9500c, collar: 0xe0262f, iris: 0x7fcf3a, size: 1, thin: 1, socks: true },
  { name: 'Biscuit', trick: 'sit', coat: 0x9aa3b2, belly: 0xeef0f5, stripe: 0x7d8696, collar: 0x3d7be0, iris: 0xffb52e, size: 1.25, thin: 1.4, bell: true },
  { name: 'Zip', trick: 'climb', coat: 0x9a6a44, belly: 0xe8cfa8, stripe: 0x4a2e18, collar: 0x2fc4b8, iris: 0xffd23a, size: 0.95, thin: 0.8 },
  { name: 'Shade', trick: 'vanish', coat: 0x232029, belly: 0x2e2a35, stripe: 0x232029, collar: 0xb04ae0, iris: 0x9cff5a, size: 1, thin: 0.95 },
  { name: 'Duchess', trick: 'charm', coat: 0xf4f1ee, belly: 0xffffff, stripe: 0xf4f1ee, collar: 0xff7ab8, iris: 0x5ab8ff, size: 1, thin: 1.1, bell: true },
  { name: 'Socks', trick: 'swipe', coat: 0x1d1b22, belly: 0xf6f6f6, stripe: 0x1d1b22, collar: 0xffd23f, iris: 0xffd23a, size: 1, thin: 1, socks: true },
  { name: 'Pip', trick: 'ride', coat: 0xf2d8b0, belly: 0xffffff, stripe: 0xd8742a, collar: 0x9dff5a, iris: 0x7fcf3a, size: 0.75, thin: 0.9, calico: true },
];
export const SCALE = 0.62; // the cat's drawn size at size 1, in metres per model unit

const hex = c => '#' + c.toString(16).padStart(6, '0');
const mats = new Map();
const toon = c => { if (!mats.has(c)) mats.set(c, new THREE.MeshStandardMaterial({ color: c, roughness: 0.75 })); return mats.get(c); };
function furMat(draw) { const c = document.createElement('canvas'); c.width = 256; c.height = 128; draw(c.getContext('2d'), 256, 128); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return new THREE.MeshStandardMaterial({ map: t, roughness: 0.85 }); }
// the torso sphere is turned so its poles point nose and tail: v runs along the body, u round it (0.25 underneath, 0.75 on the back)
const bodyFur = d => furMat((g, w, h) => {
  g.fillStyle = hex(d.coat); g.fillRect(0, 0, w, h);
  g.fillStyle = hex(d.belly); g.beginPath(); g.ellipse(w * 0.25, h * 0.55, w * 0.13, h * 0.5, 0, 0, 7); g.fill();
  if (d.calico) { for (const [x, y, r, c] of [[0.6, 0.3, 26, d.stripe], [0.85, 0.6, 22, 0x2a2228], [0.7, 0.8, 18, d.stripe]]) { g.fillStyle = hex(c); g.beginPath(); g.ellipse(w * x, h * y, r * 1.4, r, 0.3, 0, 7); g.fill(); } return; }
  if (d.coat !== d.stripe) { g.strokeStyle = hex(d.stripe); g.lineCap = 'round'; for (let i = 0; i < 7; i++) { const y = h * (0.2 + i * 0.1); g.lineWidth = 5 + (i % 2) * 2; g.beginPath(); g.moveTo(w * 0.45, y + 6); g.quadraticCurveTo(w * 0.75, y - 6, w * 1.05, y + 6); g.stroke(); } }
});
// the head sphere: the canvas top is the crown and x = 0.25w faces forward
const headFur = d => furMat((g, w, h) => {
  g.fillStyle = hex(d.coat); g.fillRect(0, 0, w, h);
  if (d.calico) { g.fillStyle = hex(d.stripe); g.beginPath(); g.ellipse(w * 0.1, h * 0.25, 30, 22, 0, 0, 7); g.fill(); g.fillStyle = '#2a2228'; g.beginPath(); g.ellipse(w * 0.42, h * 0.2, 26, 20, 0, 0, 7); g.fill(); return; }
  if (d.coat === d.stripe) return;
  g.strokeStyle = hex(d.stripe); g.lineWidth = 4; g.lineCap = 'round'; const cx = w * 0.25;
  g.beginPath(); g.moveTo(cx - 14, h * 0.38); g.lineTo(cx - 8, h * 0.22); g.lineTo(cx, h * 0.33); g.lineTo(cx + 8, h * 0.22); g.lineTo(cx + 14, h * 0.38); g.stroke(); // the tabby M
  for (let i = 0; i < 5; i++) { const x = w * (0.42 + i * 0.1); g.beginPath(); g.moveTo(x, h * 0.08); g.lineTo(x + 8, h * 0.45); g.stroke(); }
  for (const s of [-1, 1]) { g.beginPath(); g.moveTo(cx + s * 30, h * 0.5); g.lineTo(cx + s * 46, h * 0.46); g.stroke(); }
});
const geo = new Map(); const S = (r, ws = 16, hs = 12) => { const k = `s${r}_${ws}_${hs}`; if (!geo.has(k)) geo.set(k, new THREE.SphereGeometry(r, ws, hs)); return geo.get(k); };

export function makeCat(d, { lite = false } = {}) {
  const root = new THREE.Group(), model = new THREE.Group(); root.add(model); model.scale.setScalar(SCALE * d.size);
  const hipY = 0.26, pivot = new THREE.Group(), inner = new THREE.Group(); pivot.position.set(0, hipY, -0.17); inner.position.set(0, -hipY, 0.17); pivot.add(inner); model.add(pivot);
  const coat = toon(d.coat), belly = toon(d.belly), stripe = toon(d.stripe), pink = toon(0xff8fab), dark = toon(0x1a0e16);
  const tg = new THREE.SphereGeometry(0.22, lite ? 16 : 32, lite ? 10 : 20); tg.rotateX(Math.PI / 2);
  const torso = new THREE.Mesh(tg, bodyFur(d)); torso.userData.keep = 1; torso.scale.set(d.thin, 0.85 * Math.sqrt(d.thin), 1.35); torso.position.y = 0.31; inner.add(torso);
  if (d.thin > 1.2) { const sag = new THREE.Mesh(S(0.2), belly); sag.scale.set(d.thin * 0.95, 0.55, 1.05); sag.position.set(0, 0.2, 0); inner.add(sag); }
  const chest = new THREE.Mesh(S(0.12), belly); chest.scale.set(1.1 * d.thin, 1.1, 0.8); chest.position.set(0, 0.33, 0.22); inner.add(chest);
  const neck = new THREE.Mesh(S(0.12), coat); neck.position.set(0, 0.42, 0.22); inner.add(neck);
  const head = new THREE.Group(); head.userData.part = 1; head.position.set(0, 0.52, 0.28); inner.add(head);
  const skull = new THREE.Mesh(new THREE.SphereGeometry(0.17, lite ? 16 : 32, lite ? 12 : 20), headFur(d)); skull.userData.keep = 1; skull.scale.set(1.15, 1, 1); head.add(skull);
  const muzzle = new THREE.Mesh(S(0.07), belly); muzzle.scale.set(1.4, 0.85, 0.85); muzzle.position.set(0, -0.055, 0.125); head.add(muzzle);
  const chin = new THREE.Mesh(S(0.04), belly); chin.position.set(0, -0.1, 0.11); head.add(chin);
  const nose = new THREE.Mesh(new THREE.ConeGeometry(0.024, 0.022, 3), pink); nose.rotation.set(Math.PI / 2 + 0.3, 0, Math.PI); nose.position.set(0, -0.025, 0.19); head.add(nose);
  const mouth = new THREE.Group(); mouth.userData.keep = 1; head.add(mouth);
  for (const s of [-1, 1]) { const m = new THREE.Mesh(new THREE.TorusGeometry(0.018, 0.004, 6, 12, Math.PI), dark); m.position.set(0.017 * s, -0.062, 0.178); m.rotation.set(0.25, 0, Math.PI); mouth.add(m); }
  const meowMouth = new THREE.Mesh(S(0.026, 10, 8), toon(0x6a1a2e)); meowMouth.scale.set(1, 0.8, 0.4); meowMouth.position.set(0, -0.075, 0.172); meowMouth.visible = false; meowMouth.userData.keep = 1; head.add(meowMouth);
  const lids = [], ears = [];
  for (const s of [-1, 1]) {
    const cheek = new THREE.Mesh(S(0.07), coat); cheek.scale.set(1, 0.8, 0.8); cheek.position.set(0.12 * s, -0.06, 0.05); head.add(cheek);
    const tuft = new THREE.Mesh(new THREE.ConeGeometry(0.03, 0.07, 5), coat); tuft.position.set(0.18 * s, -0.08, 0.02); tuft.rotation.z = s * -2.2; head.add(tuft);
    const ear = new THREE.Group(); ear.userData.part = 1; ear.position.set(0.1 * s, 0.13, -0.01); ear.rotation.set(-0.1, 0, -0.32 * s); head.add(ear);
    const earCoat = d.calico && s > 0 ? toon(0x2a2228) : coat;
    const outer = new THREE.Mesh(new THREE.ConeGeometry(0.068, 0.15, 4), earCoat); outer.rotation.y = Math.PI / 4; outer.scale.z = 0.55; outer.position.y = 0.06; ear.add(outer);
    const innerE = new THREE.Mesh(new THREE.ConeGeometry(0.045, 0.11, 4), pink); innerE.rotation.y = Math.PI / 4; innerE.scale.z = 0.35; innerE.position.set(0, 0.05, 0.017); ear.add(innerE);
    ears.push(ear);
    const eye = new THREE.Group(); eye.position.set(0.072 * s, 0.025, 0.122); eye.rotation.y = 0.35 * s; head.add(eye);
    const white = new THREE.Mesh(S(0.05, 20, 14), toon(0xfdf8e8)); white.scale.z = 0.62; eye.add(white);
    const iris = new THREE.Mesh(new THREE.CircleGeometry(0.036, 20), new THREE.MeshStandardMaterial({ color: d.iris, roughness: 0.3, emissive: d.iris, emissiveIntensity: d.coat < 0x404040 ? 0.35 : 0 })); iris.material.userData.noLine = 1; iris.position.z = 0.032; eye.add(iris);
    const pupil = new THREE.Mesh(new THREE.CircleGeometry(0.024, 16), new THREE.MeshBasicMaterial({ color: 0x0a0508 })); pupil.scale.x = 0.42; pupil.position.z = 0.0325; eye.add(pupil);
    const glint = new THREE.Mesh(new THREE.CircleGeometry(0.009, 10), new THREE.MeshBasicMaterial({ color: 0xffffff })); glint.position.set(0.01, 0.014, 0.0335); eye.add(glint);
    const lid = new THREE.Mesh(new THREE.SphereGeometry(0.053, 20, 10, 0, Math.PI * 2, 0, Math.PI / 2), coat); lid.scale.set(1, 0.15, 0.68); lid.position.y = 0.002; eye.add(lid); lids.push(lid); lid.userData.keep = 1;
    if (!lite) { const pts = []; for (let k = 0; k < 3; k++) pts.push(new THREE.Vector3(0.07 * s, -0.05 + k * 0.012, 0.15), new THREE.Vector3(0.2 * s, -0.05 + k * 0.03, 0.12 + k * 0.01)); head.add(new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: d.coat === d.belly ? 0x9a9a9a : 0xffffff }))); }
  }
  const collar = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.018, 8, 28), toon(d.collar)); collar.position.set(0, 0.42, 0.24); collar.rotation.x = 1.2; inner.add(collar);
  const charm = new THREE.Mesh(S(d.bell ? 0.035 : 0.022), new THREE.MeshStandardMaterial({ color: 0xffd24a, metalness: 0.85, roughness: 0.25 })); charm.position.set(0, 0.33, 0.31); if (!d.bell) charm.scale.set(1, 1, 0.4); inner.add(charm);
  // legs: front left, front right, back left, back right. A positive angle swings the paw backward
  const legs = [], legG = new THREE.CapsuleGeometry(0.042, 0.15, 4, 12);
  for (const [x, z] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
    const hip = new THREE.Group(); hip.userData.part = 1; hip.position.set(0.1 * x * d.thin, 0.26, 0.17 * z); inner.add(hip);
    if (z < 0) { const thigh = new THREE.Mesh(S(0.085), coat); thigh.scale.set(0.75, 1.1, 1.1); thigh.position.set(0.02 * x, 0.01, 0); hip.add(thigh); }
    const leg = new THREE.Mesh(legG, coat); leg.position.y = -0.12; hip.add(leg);
    const sock = d.socks ? belly : coat, paw = new THREE.Group(); paw.position.set(0, -0.225, 0.012); hip.add(paw);
    const pad = new THREE.Mesh(S(0.05), sock); pad.scale.set(1, 0.55, 1.2); paw.add(pad);
    if (!lite) for (const tx of [-0.025, 0, 0.025]) { const toe = new THREE.Mesh(S(0.018, 10, 8), sock); toe.position.set(tx, -0.005, 0.05); paw.add(toe); }
    if (d.socks) { const cuff = new THREE.Mesh(new THREE.CapsuleGeometry(0.044, 0.04, 4, 10), belly); cuff.position.y = -0.19; hip.add(cuff); }
    legs.push(hip);
  }
  // the tail: beads on a little spring chain, simulated in world space
  const N = lite ? 9 : 14, radii = [];
  const tail = new THREE.InstancedMesh(S(1, 10, 8), new THREE.MeshStandardMaterial({ roughness: 0.8 }), N); tail.castShadow = true; tail.frustumCulled = false;
  for (let i = 0; i < N; i++) { radii.push(0.048 * (1 - i / N * 0.5) * SCALE * d.size); tail.setColorAt(i, new THREE.Color(i >= N - 2 && (d.name === 'Zip' || d.calico) ? d.belly : (i % 3 === 1 && d.coat !== d.stripe) ? d.stripe : d.coat)); }
  const beads = [tail];
  // fewer draw calls: everything that never moves against its part is merged into one mesh per part
  for (const part of [inner, head, ...ears, ...legs]) bake(part);
  model.traverse(o => { if (o.isMesh) o.castShadow = true; });
  const pts = [...Array(N)].map(() => new THREE.Vector3()), vel = [...Array(N)].map(() => new THREE.Vector3()); let init = false;
  const M4 = new THREE.Matrix4(), Q1 = new THREE.Quaternion(), V1 = new THREE.Vector3(), anchor = new THREE.Vector3(), rest = new THREE.Vector3(), tmp = new THREE.Vector3(), q = new THREE.Quaternion();
  let blinkAt = 1 + Math.random() * 3, twitchAt = 2 + Math.random() * 4;
  const cat = {
    root, beads, data: d, ph: 0, motion: 'idle', meow: 0, swat: 0,
    addTo(scene) { scene.add(root); beads.forEach(b => scene.add(b)); },
    remove() { root.removeFromParent(); beads.forEach(b => b.removeFromParent()); },
    setVisible(v) { root.visible = v; beads.forEach(b => b.visible = v); },
    update(t, dt) {
      const P = pose(cat, dt), u = SCALE * d.size;
      pivot.position.set(0, hipY + P.y / u - P.crouch * 0.08 - P.lie * 0.17 + (P.sit ? -0.06 : 0), -0.17 + P.fwd / u); pivot.rotation.set(P.pitch, 0, P.roll);
      inner.scale.set(1 + P.squash * 0.5, 1 - P.squash, 1 + P.squash * 0.3);
      const fh = P.sit ? (hipY - 0.06 + 0.34 * Math.sin(-P.pitch)) / 0.265 : 1;
      legs.forEach((h, i) => { h.rotation.x = P.legs[i]; h.scale.y = i < 2 ? Math.max(0.6, fh * (1 - P.crouch * 0.3)) : (1 - P.crouch * 0.35) * (P.sit ? 0.7 : 1); });
      head.rotation.set(P.headX, P.headY + Math.sin(t * 0.7 + d.size * 3) * 0.25 * (1 - P.lie) * (P.moving ? 0.3 : 1), Math.sin(t * 0.5) * 0.08);
      if (t > blinkAt) blinkAt = t + 2 + Math.random() * 4;
      const b = Math.max(0, 1 - Math.abs(t - blinkAt + 0.12) / 0.08), sleepy = cat.motion === 'sleep' ? 1 : 0;
      lids.forEach(l => l.scale.y = 0.15 + Math.max(b, sleepy) * 0.9);
      if (t > twitchAt) twitchAt = t + 1.5 + Math.random() * 4; const tw = Math.max(0, 1 - Math.abs(t - twitchAt + 0.1) / 0.1);
      ears.forEach((e, i) => { e.rotation.x = -0.1 + (i ? tw * 0.5 : 0) + P.earsBack; });
      const meowing = cat.meow > 0; meowMouth.visible = meowing; mouth.visible = !meowing; cat.meow = Math.max(0, cat.meow - dt); cat.swat = Math.max(0, cat.swat - dt);
      root.updateMatrixWorld(true); root.getWorldQuaternion(q);
      const seg = 0.042 * u;
      anchor.set(0, 0.31, -0.29).applyMatrix4(inner.matrixWorld);
      if (!init || anchor.distanceToSquared(pts[0]) > 1) { pts.forEach((p, i) => { p.copy(anchor).add(tmp.set(0, i * seg, -i * seg * 0.3)); vel[i].set(0, 0, 0); }); init = true; }
      pts[0].copy(anchor); const k60 = Math.min(dt * 60, 2);
      for (let i = 1; i < N; i++) {
        const k = i / N, sway = Math.sin(t * 2.2 - i * 0.45) * 0.35 * k + P.tailSide * k;
        rest.set(sway * 0.15 * u, 0.05 * P.tailUp * u, (-0.035 + k * 0.06 * P.tailUp) * u).applyQuaternion(q);
        tmp.copy(pts[i - 1]).add(rest);
        vel[i].multiplyScalar(0.84).addScaledVector(tmp.sub(pts[i]), k60 * 0.16); pts[i].add(vel[i]);
        tmp.copy(pts[i]).sub(pts[i - 1]).setLength(seg); pts[i].copy(pts[i - 1]).add(tmp);
      }
      for (let i = 0; i < N; i++) { M4.compose(pts[i], Q1, V1.setScalar(radii[i])); tail.setMatrixAt(i, M4); } tail.instanceMatrix.needsUpdate = true;
    },
  };
  return cat;
}

// merge a part's fixed meshes into one, their material colors baked into vertex colors.
// Stops at child parts that move on their own (ears, legs) and leaves meshes marked keep (textured fur, eyelids, the mouth)
const bakedM = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.7 });
function bake(part) {
  part.updateMatrixWorld(true); const inv = new THREE.Matrix4().copy(part.matrixWorld).invert(), geos = [], drop = [], M = new THREE.Matrix4();
  const walk = o => { for (const c of [...o.children]) { if (c.userData.part || c.userData.keep || c.isLineSegments) continue; if (c.isMesh && !c.isInstancedMesh) { M.multiplyMatrices(inv, c.matrixWorld); let g = c.geometry.index ? c.geometry.toNonIndexed() : c.geometry.clone(); g.applyMatrix4(M); for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal') g.deleteAttribute(k); const col = c.material.color || new THREE.Color(1, 1, 1), n = g.attributes.position.count, a = new Float32Array(n * 3); for (let i = 0; i < n; i++) { a[i * 3] = col.r; a[i * 3 + 1] = col.g; a[i * 3 + 2] = col.b; } g.setAttribute('color', new THREE.BufferAttribute(a, 3)); geos.push(g); drop.push(c); } walk(c); } };
  walk(part); if (!geos.length) return;
  const merged = new THREE.Mesh(mergeGeometries(geos), bakedM); merged.castShadow = true; part.add(merged);
  for (const c of drop) { const kids = c.children.filter(k => k.userData.keep || k.userData.part || k.isLineSegments); c.removeFromParent(); for (const k of kids) { k.applyMatrix4(c.matrix); c.parent ? c.parent.add(k) : part.add(k); } }
}

// ---------- moves ----------
// idle, walk, run, sneak, jump (in the air), sit, sleep, plus two that play over the top: swat and meow
export const MOTIONS = ['idle', 'walk', 'run', 'sneak', 'jump', 'sit', 'sleep'];
export function pose(a, dt) {
  const m = a.motion, P = { y: 0, fwd: 0, pitch: 0, roll: 0, crouch: 0, squash: 0, lie: 0, sit: 0, headX: 0, headY: 0, tailUp: 1, tailSide: 0, earsBack: 0, legs: [0, 0, 0, 0], moving: false };
  const ph = a.ph += dt * (a.pace || 1);
  const gait = (rate, amp, bound) => { const g = Math.sin(ph * rate); P.legs = bound ? [g * amp, g * amp * 0.8, -g * amp, -g * amp * 0.8] : [g * amp, -g * amp, -g * amp, g * amp]; P.y = Math.abs(Math.sin(ph * rate)) * 0.006 * amp * (bound ? 3 : 1); P.moving = true; };
  if (m === 'walk') gait(9, 0.5);
  else if (m === 'run') { gait(15, 0.9, true); P.pitch = Math.sin(ph * 15) * 0.1; P.tailUp = 0.3; P.earsBack = 0.4; }
  else if (m === 'sneak') { gait(5, 0.3); P.crouch = 0.55; P.headX = 0.2; P.tailUp = -0.4; P.earsBack = 0.5; }
  else if (m === 'jump') { P.legs = [-0.9, -0.9, 1, 1]; P.pitch = Math.max(-0.4, Math.min(0.4, -(a.vy || 0) * 0.06)); P.squash = -0.06; P.tailUp = 0; }
  else if (m === 'sit') { P.sit = 1; P.pitch = -0.6; P.legs = [0.6, 0.6, -0.5, -0.5]; P.tailSide = 1.2; P.tailUp = -0.6; P.headX = -0.15; }
  else if (m === 'sleep') { P.lie = 1; P.legs = [-1.35, -1.25, 1.3, 1.35]; P.headX = 0.35; P.tailSide = 1.4; P.tailUp = -0.6; P.squash = Math.sin(ph * 1.5) * 0.025 + 0.04; P.roll = 0.15; }
  else { P.tailSide = Math.sin(ph * 0.8) * 0.3; } // idle: stand, look about, swish
  if (a.swat > 0) { const k = 1 - a.swat / 0.35; P.legs[0] = -Math.sin(k * Math.PI) * 2.2; P.headX -= 0.1; P.earsBack = 0.3; if (!P.sit) P.pitch -= Math.sin(k * Math.PI) * 0.25; }
  if (a.meow > 0) { P.headX -= 0.35 * Math.min(1, a.meow * 4); }
  return P;
}

// a cat's meow, made from two oscillators so it needs no sound file. Smaller cats meow higher
export function meowSound(ac, out, size = 1, gain = 0.5) {
  if (!ac) return; const t = ac.currentTime, f = 620 / Math.sqrt(size) * (0.92 + Math.random() * 0.16);
  const o = ac.createOscillator(), o2 = ac.createOscillator(), g = ac.createGain(), bp = ac.createBiquadFilter();
  o.type = 'sawtooth'; o2.type = 'sine'; bp.type = 'bandpass'; bp.Q.value = 3;
  o.frequency.setValueAtTime(f * 0.8, t); o.frequency.linearRampToValueAtTime(f * 1.25, t + 0.12); o.frequency.exponentialRampToValueAtTime(f * 0.7, t + 0.5);
  o2.frequency.setValueAtTime(f * 1.6, t); o2.frequency.linearRampToValueAtTime(f * 2.4, t + 0.12); o2.frequency.exponentialRampToValueAtTime(f * 1.3, t + 0.5);
  bp.frequency.setValueAtTime(900, t); bp.frequency.linearRampToValueAtTime(2200, t + 0.15); bp.frequency.linearRampToValueAtTime(800, t + 0.5);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(gain, t + 0.05); g.gain.setValueAtTime(gain, t + 0.3); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.55);
  o.connect(bp); o2.connect(bp); bp.connect(g).connect(out); o.start(t); o2.start(t); o.stop(t + 0.6); o2.stop(t + 0.6);
}
