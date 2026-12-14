// ---------- the Suburb House: two floors of hand-made rooms snapped onto a grid, the same on every machine for a seed ----------
// The ground floor and the upper floor are each 3 by 2 cells of 4 m. The hall (front middle) holds the stairs and the front
// door; the kitchen sits on the back row and has the back door with the cat flap, which is the crew's way in and out.
// Every other room is dealt from a deck by the seed, and the doors between rooms come from a random spanning tree, so
// every room can be reached. One door on the way to the treat may be locked (Arlo squeezes under it; anyone else climbs
// through the vent beside it), the pantry has a heavy door (Biscuit sits on its plate, or two cats, or a pushed sack),
// and the wardrobe is tall (Zip climbs it; the others hop up a stack of boxes).
//   const H = buildHouse(seed, { physics, TEST }); scene.add(H.root);
import * as THREE from 'three';
import { mergeStatic } from './kit/quality.js';
import { lib } from './kit/assets.js';
import { PAINT } from './look.js';

export const CELL = 4, STOREY = 2.8, WALL_H = 2.6, COLS = 3, ROWS = 2;
const IN = 1.9; // a room's inner wall face, from its centre

export function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const shuffle = (a, R) => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(R() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };

// a box whose texture is laid in metres, so wallpaper and floorboards never stretch
function boxGeo(w, h, d) {
  const g = new THREE.BoxGeometry(w, h, d), uv = g.attributes.uv, dims = [[d, h], [d, h], [w, d], [w, d], [w, h], [w, h]];
  for (let f = 0; f < 6; f++) for (let k = 0; k < 4; k++) { const i = f * 4 + k; uv.setXY(i, uv.getX(i) * dims[f][0], uv.getY(i) * dims[f][1]); }
  return g;
}

const ROOM_LOOK = {
  hall: { floor: 'wood', wall: ['#e8f0ff', '#d8e4fb', '#8fb2ff'] }, landing: { floor: 'wood', wall: ['#e8f0ff', '#d8e4fb', '#8fb2ff'] },
  kitchen: { floor: 'tiles', wall: ['#ffe9c7', '#fbdcae', '#ff9fc0'] }, living: { floor: 'wood', wall: ['#e7f6e9', '#d3ecd7', '#ffb35a'] },
  dining: { floor: 'wood', wall: ['#fff1dc', '#f6e1c0', '#c98d55'] }, laundry: { floor: 'tiles', wall: ['#e4f6f6', '#d0eeee', '#7fc6b9'] },
  bath0: { floor: 'tiles', wall: ['#e4f2ff', '#d2e6fb', '#7fb6ff'] }, bath: { floor: 'tiles', wall: ['#e4f2ff', '#d2e6fb', '#7fb6ff'] },
  bedroom: { floor: 'wood', wall: ['#ffe4ef', '#fbd2e2', '#ff7ab8'] }, kids: { floor: 'wood', wall: ['#fff7cf', '#fbeeb0', '#7fcf3a'] },
  study: { floor: 'wood', wall: ['#efe6ff', '#e2d6fb', '#b04ae0'] }, closet: { floor: 'wood', wall: ['#f3ece2', '#e8ddcf', '#c9b79e'] },
};
// what a room's furniture is drawn as when the library model is missing (and in the tests)
const C = { wood: 0xb07a4a, dark: 0x6b4a33, white: 0xf7f4ee, teal: 0x7fc6b9, pink: 0xff9fc0, blue: 0x5b8fd8, grey: 0x9aa3b2, cream: 0xfff4e6, green: 0x7fcf3a, card: 0xd8a868 };

export function buildHouse(seed, { physics, TEST = false } = {}) {
  const R = rng(seed ^ 0x5eed), root = new THREE.Group(), lvl = new THREE.Group(), live = new THREE.Group(); root.add(live);
  const H = { root, seed, rooms: [], doors: [], plates: [], lamps: [], climbs: [], items: [], sacks: [], nodes: [], adj: [], models: [] };
  H.bodies = []; const solidBox = o => { const b = physics.staticBox(o); H.bodies.push(b); return b; };
  H.dispose = () => { if (physics) for (const b of H.bodies) physics.world.removeRigidBody(b); root.removeFromParent(); };
  const mats = new Map(), M = (key, make) => { if (!mats.has(key)) mats.set(key, make()); return mats.get(key); };
  const solid = c => M('c' + c, () => new THREE.MeshStandardMaterial({ color: c }));
  const tex = (kind, cols) => M(kind + cols.join(), () => { const t = kind === 'wood' ? PAINT.wood([1, 4], cols[0]) : kind === 'tiles' ? PAINT.tiles([1, 1], ...cols) : PAINT.wallpaper([1, 1], ...cols); return new THREE.MeshStandardMaterial({ color: 0xffffff, map: t }); });
  const woodFloor = c => tex('wood', [c || '#c98d55']);
  // one static box: drawn (merged later) and solid
  const box = (w, h, d, x, y, z, mat, { collide = true, cast = true, group = lvl, rotY = 0 } = {}) => {
    const m = new THREE.Mesh(boxGeo(w, h, d), mat); m.position.set(x, y + h / 2, z); m.rotation.y = rotY; m.castShadow = cast && w * h * d > 0.002; m.receiveShadow = true; group.add(m);
    if (collide && physics) m.userData.body = solidBox({ size: [w, h, d], pos: [x, y + h / 2, z], rot: [0, rotY, 0] });
    return m;
  };
  // a wall from a to b along x (axis 'x', at z = at) or along z, with holes { c, w, y0, y1 } measured along the wall
  const wall = (axis, at, a, b, y0, h, t, mat, holes = []) => {
    const put = (s, e, lo, hi) => { if (e - s < 0.01 || hi - lo < 0.01) return; const mid = (s + e) / 2, len = e - s; axis === 'x' ? box(len, hi - lo, t, mid, lo, at, mat) : box(t, hi - lo, len, at, lo, mid, mat); };
    const hs = holes.map(o => ({ s: o.c - o.w / 2, e: o.c + o.w / 2, lo: y0 + o.y0, hi: y0 + o.y1 })).sort((p, q) => p.s - q.s);
    let cur = a; for (const o of hs) { put(cur, o.s, y0, y0 + h); put(o.s, o.e, y0, o.lo); put(o.s, o.e, o.hi, y0 + h); cur = o.e; } put(cur, b, y0, y0 + h);
  };
  const glassM = M('glass', () => { const m = new THREE.MeshStandardMaterial({ color: 0xbfe0ff, transparent: true, opacity: 0.28 }); m.userData.noLine = 1; return m; });

  // ----- the plan: which room goes in which cell, and which walls have doorways -----
  const cellAt = (f, c, r) => H.rooms.find(o => o.f === f && o.c === c && o.r === r);
  const kc = Math.floor(R() * 3);
  const groundDeck = shuffle(['living', 'dining', 'laundry', 'bath0'], R), upperDeck = shuffle(['bedroom', 'bath', 'study', 'kids', 'closet'], R);
  for (let f = 0; f < 2; f++) for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
    const type = f === 0 ? (c === 1 && r === 1 ? 'hall' : c === kc && r === 0 ? 'kitchen' : groundDeck.pop()) : (c === 1 && r === 1 ? 'landing' : upperDeck.pop());
    const x = -CELL * 1.5 + CELL * c + CELL / 2, z = -CELL + CELL * r + CELL / 2, y = f * STOREY;
    H.rooms.push({ i: H.rooms.length, f, c, r, type, x, y, z, sides: { N: 'ext', S: 'ext', W: 'ext', E: 'ext' }, used: new Set() });
  }
  for (const o of H.rooms) { if (o.r === 0) o.sides.S = 'wall'; if (o.r === 1) o.sides.N = 'wall'; if (o.c > 0) o.sides.W = 'wall'; if (o.c < 2) o.sides.E = 'wall'; }
  // edges between neighbours on a floor; the hall's and the landing's back walls stay solid (the stairs run along them)
  const edges = [];
  for (const f of [0, 1]) for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
    const a = cellAt(f, c, r);
    if (c < 2) edges.push({ a, b: cellAt(f, c + 1, r), axis: 'z', kind: 'wall' });
    if (r === 0) edges.push({ a, b: cellAt(f, c, 1), axis: 'x', kind: 'wall', fixed: c === 1 });
  }
  // a random spanning tree from the hall (and from the landing) makes every room reachable; a few extra doorways make loops
  for (const f of [0, 1]) {
    const start = cellAt(f, 1, 1), seen = new Set([start]), fe = shuffle(edges.filter(e => e.a.f === f), R);
    let grew = true; while (grew) { grew = false; for (const e of fe) { if (e.kind !== 'wall' || e.fixed) continue; const ina = seen.has(e.a), inb = seen.has(e.b); if (ina !== inb) { e.kind = 'open'; e.tree = true; e.parent = ina ? e.a : e.b; e.child = ina ? e.b : e.a; seen.add(e.child); grew = true; } } }
    for (const e of fe) if (e.kind === 'wall' && !e.fixed && R() < 0.35) e.kind = 'open';
  }
  // the treat: in the pantry, on top of the study wardrobe, or on the owner's nightstand
  const spot = ['pantry', 'wardrobe', 'nightstand'][Math.floor(R() * 3)]; H.spot = spot;
  if (spot === 'wardrobe') { const study = H.rooms.find(o => o.type === 'study'), e = edges.find(e => e.tree && e.child === study);
    if (e) { // lock the way in, and wall up any loop doorway into the study or the rooms behind it
      e.kind = 'locked'; const behind = new Set([study]); let grew = true; while (grew) { grew = false; for (const x of edges) if (x.tree && behind.has(x.parent) && !behind.has(x.child)) { behind.add(x.child); grew = true; } }
      for (const x of edges) if (!x.tree && x.kind === 'open' && behind.has(x.a) !== behind.has(x.b)) x.kind = 'wall';
    } }
  else { const cand = edges.filter(e => e.tree && e.kind === 'open' && e.a.f === 1 && e.child.type !== 'bedroom'); if (cand.length) cand[Math.floor(R() * cand.length)].kind = 'locked'; } // a locked shortcut upstairs, for Arlo
  for (const e of edges) {
    const [sa, sb] = e.axis === 'z' ? ['E', 'W'] : ['S', 'N'];
    if (e.kind !== 'wall') { e.a.sides[sa] = 'door'; e.b.sides[sb] = 'door'; }
    if (e.kind === 'locked') { e.a.used.add(sa === 'E' ? 'SE' : 'SE'); e.b.used.add(sb === 'W' ? 'SW' : 'NE'); }
  }
  const hall = cellAt(0, 1, 1), landing = cellAt(1, 1, 1), kitchen = cellAt(0, kc, 0);
  hall.sides.S = 'front'; kitchen.sides.N = 'back'; hall.sides.N = landing.sides.N = 'stairs'; hall.used.add('NW').add('NE'); landing.used.add('NW').add('NE');

  // ----- floors, ceilings, the roof -----
  const X0 = -CELL * 1.5, X1 = CELL * 1.5, Z0 = -CELL, Z1 = CELL; H.bounds = { x0: X0, x1: X1, z0: Z0, z1: Z1, y1: STOREY * 2 };
  for (const o of H.rooms) {
    const L = ROOM_LOOK[o.type], fm = L.floor === 'tiles' ? tex('tiles', o.type === 'kitchen' ? ['#f4ead8', '#8fd1c4'] : ['#ffffff', '#cfe6f6']) : woodFloor(o.type === 'kids' ? '#d9a46c' : '#c98d55');
    o.wallM = tex('paper', L.wall);
    if (o.type === 'landing') { // the floor around the stairwell (x -1.6..1.9, z 0.1..1.1 from the hall's middle... in world: the back strip)
      const hx0 = o.x - 1.6, hx1 = o.x + 1.9, hz0 = o.z - 1.9, hz1 = o.z - 0.9;
      box(CELL, 0.2, (o.z + 2) - hz1, o.x, o.y - 0.2, (hz1 + o.z + 2) / 2, fm); box(hx0 - (o.x - 2), 0.2, hz1 - (o.z - 2), (o.x - 2 + hx0) / 2, o.y - 0.2, (o.z - 2 + hz1) / 2, fm);
      box((o.x + 2) - hx1, 0.2, hz1 - (o.z - 2), (hx1 + o.x + 2) / 2, o.y - 0.2, (o.z - 2 + hz1) / 2, fm); box(hx1 - hx0, 0.2, hz0 - (o.z - 2), (hx0 + hx1) / 2, o.y - 0.2, (o.z - 2 + hz0) / 2, fm);
      H.hole = { x0: hx0, x1: hx1, z0: hz0, z1: hz1 };
    } else box(CELL, 0.2, CELL, o.x, o.y - 0.2, o.z, fm, { cast: o.f === 1 });
  }
  box(X1 - X0 + 0.4, 0.2, Z1 - Z0 + 0.4, 0, STOREY * 2 - 0.2, 0, solid(0xf2e8dc)); // the roof
  // the backyard: grass, a fence, a couple of bushes
  const yardZ0 = Z0 - 5.5; box(X1 - X0 + 3, 0.2, Z0 - yardZ0, 0, -0.2, (Z0 + yardZ0) / 2, M('grass', () => new THREE.MeshStandardMaterial({ color: 0x4f8a4a })), { cast: false });
  const fenceM = solid(0xd9b48a); box(X1 - X0 + 3, 1.1, 0.08, 0, 0, yardZ0, fenceM); box(0.08, 1.1, Z0 - yardZ0, X0 - 1.5, 0, (Z0 + yardZ0) / 2, fenceM); box(0.08, 1.1, Z0 - yardZ0, X1 + 1.5, 0, (Z0 + yardZ0) / 2, fenceM);
  for (const [x, z, s] of [[X0 + 0.2, yardZ0 + 0.8, 0.7], [X1 - 0.6, yardZ0 + 1.0, 0.9], [X0 + 2.5, yardZ0 + 0.6, 0.5]]) { const b = new THREE.Mesh(new THREE.SphereGeometry(s, 14, 10), solid(0x3f7a3a)); b.position.set(x, s * 0.7, z); b.castShadow = true; lvl.add(b); }
  box(X1 - X0 + 3, 0.2, 2, 0, -0.2, Z1 + 1, solid(0x8a8a8a), { cast: false }); // the front path

  // ----- walls: the outside with windows, the front door and the back door; inside with doorways and vents -----
  const extM = M('ext', () => new THREE.MeshStandardMaterial({ color: 0xffe0b8 }));
  const frameM = solid(0xfff8ee), doorM = solid(0xc98d55), flapM = solid(0x8a5a3a);
  for (const f of [0, 1]) {
    const y0 = f * STOREY, h = f === 0 ? STOREY : WALL_H;
    for (const side of ['N', 'S', 'W', 'E']) {
      for (const o of H.rooms.filter(o => o.f === f && o.sides[side] !== undefined && (side === 'N' ? o.r === 0 : side === 'S' ? o.r === 1 : side === 'W' ? o.c === 0 : o.c === 2))) {
        const axis = side === 'N' || side === 'S' ? 'x' : 'z', at = side === 'N' ? Z0 : side === 'S' ? Z1 : side === 'W' ? X0 : X1, mid = axis === 'x' ? o.x : o.z;
        const holes = [];
        if (o.sides[side] === 'back') holes.push({ c: mid, w: 0.9, y0: 0, y1: 2.1 });
        else if (o.sides[side] !== 'front') holes.push({ c: mid, w: 1.1, y0: 0.95, y1: 2.0 });
        wall(axis, at, mid - 2.1, mid + 2.1, y0, h, 0.2, extM, holes);
        if (o.sides[side] === 'ext') {
          axis === 'x' ? box(1.1, 1.05, 0.04, mid, y0 + 0.95, at, glassM, { cast: false }) : box(0.04, 1.05, 1.1, at, y0 + 0.95, mid, glassM, { cast: false });
          axis === 'x' ? box(1.25, 0.06, 0.3, mid, y0 + 0.92, at + (side === 'N' ? 0.12 : -0.12), frameM) : box(0.3, 0.06, 1.25, at + (side === 'W' ? 0.12 : -0.12), y0 + 0.92, mid, frameM); // a sill cats can sit on
          o.window = { side, mid };
        }
        if (o.sides[side] === 'front') box(0.95, 2.1, 0.06, o.x, 0, Z1 - 0.13, doorM, { collide: false }); // the front door, shut
        if (o.sides[side] === 'back') { // the back door, with the cat flap
          const zd = Z0;
          box(0.24, 2.1, 0.06, o.x - 0.33, 0, zd, doorM); box(0.24, 2.1, 0.06, o.x + 0.33, 0, zd, doorM); box(0.42, 1.62, 0.06, o.x, 0.48, zd, doorM);
          const flap = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.44, 0.02), flapM); flap.geometry.translate(0, -0.22, 0); flap.position.set(o.x, 0.47, zd); live.add(flap);
          H.flap = { x: o.x, z: zd, mesh: flap };
        }
      }
    }
    // interior walls
    for (const e of edges.filter(e => e.a.f === f)) {
      const axis = e.axis === 'z' ? 'z' : 'x', at = e.axis === 'z' ? e.a.x + 2 : e.a.z + 2, mid = e.axis === 'z' ? e.a.z : e.a.x, holes = [];
      if (e.kind !== 'wall') holes.push({ c: mid, w: 0.9, y0: 0, y1: 2.1 });
      if (e.kind === 'locked') holes.push({ c: mid + 1.35, w: 0.45, y0: 0.6, y1: 1.05 });
      wall(axis, at, mid - 2, mid + 2, y0, h, 0.16, e.a.wallM, holes);
      // the other room's wallpaper on its side of the wall: a thin skin
      if (e.b.wallM !== e.a.wallM) { const skin = (s, en, lo, hi) => { if (en - s < 0.01) return; const m2 = (s + en) / 2; axis === 'x' ? box(en - s, hi - lo, 0.01, m2, lo, at + 0.085, e.b.wallM, { collide: false, cast: false }) : box(0.01, hi - lo, en - s, at + 0.085, lo, m2, e.b.wallM, { collide: false, cast: false }); };
        let cur = mid - 2; for (const o of holes.sort((p, q) => p.c - q.c)) { skin(cur, o.c - o.w / 2, y0, y0 + h); skin(o.c - o.w / 2, o.c + o.w / 2, y0, y0 + o.y0); skin(o.c - o.w / 2, o.c + o.w / 2, y0 + o.y1, y0 + h); cur = o.c + o.w / 2; } skin(cur, mid + 2, y0, y0 + h); }
      if (e.kind !== 'wall') H.nodes.push({ x: axis === 'x' ? mid : at, y: y0, z: axis === 'x' ? at : mid, f, door: e }), e.node = H.nodes.length - 1;
      if (e.kind === 'locked') {
        const pv = new THREE.Group(), panel = new THREE.Mesh(new THREE.BoxGeometry(0.88, 2.02, 0.05), solid(0xd88a5a)); panel.castShadow = true;
        const hx = axis === 'x' ? mid - 0.44 : at, hz = axis === 'x' ? at : mid - 0.44; pv.position.set(hx, y0 + 0.08, hz); panel.position.set(0.44, 1.01, 0); pv.add(panel);
        const knob = new THREE.Mesh(new THREE.SphereGeometry(0.035, 10, 8), solid(0xffd24a)); knob.position.set(0.8, 1.0, 0.05); pv.add(knob);
        if (axis === 'z') pv.rotation.y = -Math.PI / 2; live.add(pv);
        const body = physics ? solidBox({ size: axis === 'x' ? [0.9, 2.1, 0.06] : [0.06, 2.1, 0.9], pos: [axis === 'x' ? mid : at, y0 + 1.05, axis === 'x' ? at : mid] }) : null;
        H.doors.push({ i: H.doors.length, kind: 'locked', x: axis === 'x' ? mid : at, y: y0, z: axis === 'x' ? at : mid, axis, pivot: pv, body, open: false, a: e.a, b: e.b });
        for (const [o, side] of [[e.a, e.axis === 'z' ? 'E' : 'S'], [e.b, e.axis === 'z' ? 'W' : 'N']]) { const p = atWall(o, side, 1.35, 0.55, 0.5); box(p.sx, 0.58, p.sz, p.x, o.y, p.z, solid(C.wood)); }
      }
    }
  }
  // ----- the stairs: in the hall, rising along the back wall toward the landing -----
  {
    const o = hall, n = 14, run = 3.2 / n, rise = STOREY / n, z = o.z - 1.4, sm = woodFloor('#b07a4a');
    for (let i = 0; i < n; i++) box(run + 0.01, rise * (i + 1), 0.9, o.x + 1.6 - run * (i + 0.5), 0, z, sm, { collide: false });
    const ang = Math.atan2(STOREY, 3.2), len = Math.hypot(3.2, STOREY);
    if (physics) solidBox({ size: [len, 0.1, 0.9], pos: [o.x, STOREY / 2 - 0.06, z], rot: [0, 0, -ang] });
    const railM = solid(0xfff8ee); box(3.4, 0.9, 0.06, landing.x + 0.15, landing.y, H.hole.z1, railM); box(0.06, 0.9, 1.0, H.hole.x1, landing.y, z, railM);
    H.stairs = { bottom: { x: o.x + 1.75, y: 0, z }, top: { x: o.x - 1.8, y: STOREY, z } };
  }

  // ----- furniture: corners (1.1 m square, clear of every doorway) and doorless walls -----
  function atWall(o, side, along, w, d) { // the centre of a piece of w (along the wall) by d (into the room), its back against the wall
    const s = { N: [along, -IN + d / 2, w, d, 0], S: [along, IN - d / 2, w, d, Math.PI], W: [-IN + d / 2, along, d, w, Math.PI / 2], E: [IN - d / 2, along, d, w, -Math.PI / 2] }[side];
    return { x: o.x + s[0], z: o.z + s[1], sx: s[2], sz: s[3], rot: s[4] };
  }
  const corners = o => ['NW', 'NE', 'SW', 'SE'].filter(k => !o.used.has(k));
  const sideCorners = s => s === 'N' || s === 'S' ? [s + 'W', s + 'E'] : ['N' + s, 'S' + s];
  const freeSides = o => ['N', 'S', 'W', 'E'].filter(s => (o.sides[s] === 'ext' || o.sides[s] === 'wall') && !o.used.has(s) && sideCorners(s).every(c => !o.used.has(c)));
  const takeCorner = o => { const cs = corners(o); if (!cs.length) return null; const k = cs[Math.floor(R() * cs.length)]; o.used.add(k); return k; };
  const takeSide = o => { const ss = freeSides(o); if (!ss.length) return null; const s = ss[Math.floor(R() * ss.length)]; o.used.add(s); for (const c of sideCorners(s)) o.used.add(c); return s; };
  // a corner piece stands against the corner's N or S wall
  const inCorner = (o, k, w, d) => atWall(o, k[0], k[1] === 'W' ? -1.35 : 1.35, w, d);
  // one piece of furniture: a solid box, drawn as a library model when it loads (a coloured box until then, and in the tests)
  function piece(o, p, h, color, model, { y0 = 0, items = 0, kinds, climb = 0, keepBox = false } = {}) {
    const y = o.y + y0, m = box(p.sx, h, p.sz, p.x, y, p.z, solid(color), { group: model && !TEST ? live : lvl });
    if (model && !TEST) H.models.push({ path: 'kenney-furniture/' + model + '.glb', box: m, size: [p.sx, h, p.sz], rot: p.rot, keepBox, f: o.f });
    const top = y + h;
    for (let i = 0; i < items; i++) H.items.push([kinds[Math.floor(R() * kinds.length)], p.x + (R() - 0.5) * Math.max(0, p.sx - 0.2), top, p.z + (R() - 0.5) * Math.max(0, p.sz - 0.2)]);
    if (climb) H.climbs.push({ x: p.x, z: p.z, y, top, r: Math.max(p.sx, p.sz) / 2 + 0.45, f: o.f });
    return { ...p, y, top };
  }
  const lamp = (o, x, z, y0, on, floorLamp = true) => {
    const y = o.y + y0, hgt = floorLamp ? 1.4 : 0.35, g = new THREE.Group(); g.position.set(x, y, z); live.add(g);
    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.02, hgt, 6), solid(0x2a2228)); pole.position.y = hgt / 2; g.add(pole);
    const shadeM = new THREE.MeshStandardMaterial({ color: 0xffd9a0, emissive: 0xffb15a, emissiveIntensity: on ? 0.9 : 0 }); shadeM.userData.noLine = 1;
    const shade = new THREE.Mesh(new THREE.CylinderGeometry(floorLamp ? 0.14 : 0.1, floorLamp ? 0.22 : 0.15, floorLamp ? 0.26 : 0.18, 14, 1, true), shadeM); shade.position.y = hgt; shade.material.side = THREE.DoubleSide; g.add(shade);
    const pw = floorLamp ? 6 : 1.4, light = new THREE.PointLight(0xffb066, on ? pw : 0, floorLamp ? 6 : 5, floorLamp ? 1.6 : 1.3); // a table lamp sits right by a wall: softer, so it glows and does not wash the wall out light.position.y = hgt; g.add(light);
    if (floorLamp && physics) solidBox({ size: [0.12, hgt, 0.12], pos: [x, y + hgt / 2, z] });
    H.lamps.push({ i: H.lamps.length, x, y, z, f: o.f, on, light, shadeM, pw, r: floorLamp ? 2.4 : 2, room: o.i });
  };
  const KITCHEN_THINGS = ['glass', 'mug', 'plate', 'wine', 'ketchup', 'carton', 'apple', 'banana', 'cup', 'can'], SHELF_THINGS = ['mug', 'glass', 'bowl', 'plant', 'cup', 'wine'], TABLE_THINGS = ['plate', 'glass', 'cup', 'apple', 'mug'];

  for (const o of H.rooms) {
    const t = o.type, side = () => takeSide(o), corner = () => takeCorner(o);
    if (t === 'kitchen') {
      for (const a of [-1.25, 1.25]) piece(o, atWall(o, 'N', a, 1.3, 0.6), 0.9, C.teal, null, { items: 3, kinds: KITCHEN_THINGS });
      o.used.add('NW').add('NE');
      let k = corner(); if (k) { // the pantry: a tall cupboard with a heavy door, its plate on the floor in front
        const p = inCorner(o, k, 1.0, 0.7), into = k[0] === 'N' ? 1 : -1, y = o.y;
        box(1.0, 0.06, 0.7, p.x, y + 1.95, p.z, solid(C.wood)); box(0.06, 2.0, 0.7, p.x - 0.47, y, p.z, solid(C.wood)); box(0.06, 2.0, 0.7, p.x + 0.47, y, p.z, solid(C.wood));
        const backZ = p.z - into * 0.33; box(1.0, 2.0, 0.06, p.x, y, backZ, solid(C.wood));
        const door = new THREE.Mesh(new THREE.BoxGeometry(0.9, 1.9, 0.05), solid(0x5f9f92)); door.position.set(p.x, y + 0.95, p.z + into * 0.36); door.castShadow = true; live.add(door);
        const body = physics ? solidBox({ size: [0.9, 1.9, 0.05], pos: [p.x, y + 0.95, p.z + into * 0.36] }) : null;
        H.doors.push({ i: H.doors.length, kind: 'heavy', x: p.x, y, z: p.z + into * 0.36, mesh: door, body, open: false, home: door.position.clone() });
        const plateM = new THREE.Mesh(new THREE.BoxGeometry(0.62, 0.025, 0.5), new THREE.MeshStandardMaterial({ color: 0xffd23f, emissive: 0x6a4a00 })); plateM.position.set(p.x, y + 0.012, p.z + into * 0.72); plateM.receiveShadow = true; live.add(plateM);
        H.plates.push({ x: p.x, y, z: p.z + into * 0.72, w: 0.62, d: 0.5, door: H.doors.length - 1, mesh: plateM });
        H.sacks.push({ x: p.x + (k[1] === 'W' ? 0.8 : -0.8), y, z: p.z + into * 1.0 }); // a flour sack: shove it onto the plate
        H.pantry = { x: p.x, y: y + 0.04, z: p.z };
      }
      k = corner(); if (k) piece(o, inCorner(o, k, 0.8, 0.7), 1.85, C.cream, 'kitchenFridge', { items: 1, kinds: ['plant', 'wine'] });
    } else if (t === 'living') {
      const s = side(); if (s) piece(o, atWall(o, s, 0, 2.0, 0.85), 0.45, C.blue, 'loungeSofaLong');
      let k = corner(); if (k) piece(o, inCorner(o, k, 1.0, 0.5), 0.55, C.dark, 'cabinetTelevision', { items: 2, kinds: SHELF_THINGS });
      k = corner(); if (k) { const p = piece(o, inCorner(o, k, 0.9, 0.35), 1.8, C.wood, 'bookcaseOpen', { items: 2, kinds: SHELF_THINGS, climb: 1 }); }
      k = corner(); if (k) { const p = inCorner(o, k, 0.4, 0.4); lamp(o, p.x, p.z, 0, true); }
      piece(o, { x: o.x + (R() < 0.5 ? -0.6 : 0.6), z: o.z + 0.55, sx: 0.9, sz: 0.5, rot: 0 }, 0.4, C.wood, 'tableCoffee', { items: 2, kinds: TABLE_THINGS });
    } else if (t === 'dining') {
      const s = side(); const p = s ? atWall(o, s, 0, 1.5, 0.85) : { x: o.x + 0.8, z: o.z + 0.8, sx: 1.1, sz: 0.8, rot: 0 };
      piece(o, { ...p, x: p.x + (s === 'W' ? 0.25 : s === 'E' ? -0.25 : 0), z: p.z + (s === 'N' ? 0.25 : s === 'S' ? -0.25 : 0) }, 0.75, C.wood, 'table', { items: 4, kinds: TABLE_THINGS });
      let k = corner(); if (k) piece(o, inCorner(o, k, 1.1, 0.45), 0.9, C.dark, 'sideTableDrawers', { items: 2, kinds: SHELF_THINGS });
      k = corner(); if (k) piece(o, inCorner(o, k, 0.6, 0.6), 0.9, C.green, 'pottedPlant');
    } else if (t === 'laundry') {
      let k = corner(); if (k) piece(o, inCorner(o, k, 1.1, 0.65), 0.9, C.white, 'washer', { items: 2, kinds: ['carton', 'can', 'cup'] });
      k = corner(); if (k) piece(o, inCorner(o, k, 1.0, 0.4), 1.4, C.wood, 'bookcaseClosed', { items: 2, kinds: ['carton', 'can', 'bowl'], climb: 1 });
      k = corner(); if (k) piece(o, inCorner(o, k, 0.5, 0.5), 0.45, C.card, 'cardboardBoxOpen');
    } else if (t === 'bath0' || t === 'bath') {
      const s = side(); if (s) piece(o, atWall(o, s, 0, 1.6, 0.75), 0.55, C.white, 'bathtub');
      let k = corner(); if (k) piece(o, inCorner(o, k, 0.45, 0.65), 0.45, C.white, 'toilet');
      k = corner(); if (k) piece(o, inCorner(o, k, 0.7, 0.5), 0.85, C.white, 'bathroomSink', { items: 2, kinds: ['cup', 'glass'] });
      if (t === 'bath') H.bath = { x: o.x, y: o.y + 0.6, z: o.z, room: o.i };
    } else if (t === 'bedroom') {
      const s = side() || 'N', p = atWall(o, s, 0, 1.5, 2.0); piece(o, p, 0.5, C.pink, 'bedDouble');
      const ns = atWall(o, s, 1.1, 0.45, 0.45), nsT = piece(o, ns, 0.55, C.wood, 'cabinetBedDrawer');
      const al = s === 'N' || s === 'S' ? [0.12, 0] : [0, 0.12]; lamp(o, ns.x + al[0], ns.z + al[1], 0.55, true, false);
      const head = atWall(o, s, 0, 1.5, 0.5); H.bed = { x: head.x, y: o.y + 0.55, z: head.z, foot: p, side: s, room: o.i };
      H.nightstand = { x: ns.x - al[0], y: o.y + 0.56, z: ns.z - al[1] };
      let k = corner(); if (k) piece(o, inCorner(o, k, 1.0, 0.55), 1.9, C.wood, 'bookcaseClosedDoors', { climb: 1 });
    } else if (t === 'kids') {
      let k = corner(); if (k) piece(o, inCorner(o, k, 1.0, 1.0), 0.45, C.green, 'bedSingle', { items: 1, kinds: ['cup'] });
      k = corner(); if (k) piece(o, inCorner(o, k, 0.8, 0.45), 1.2, C.wood, 'bookcaseOpenLow', { items: 2, kinds: SHELF_THINGS, climb: 1 });
      k = corner(); if (k) { const p = inCorner(o, k, 0.3, 0.3); lamp(o, p.x, p.z, 0, R() < 0.5); }
    } else if (t === 'study') {
      let k = corner(); if (k) { // the wardrobe, with a stair of boxes beside it for cats who can't climb
        const p = inCorner(o, k, 0.9, 0.6), wd = piece(o, p, 2.0, C.dark, null, { climb: 1 }), into = k[0] === 'N' ? 1 : -1, sx = k[1] === 'W' ? 1 : -1;
        H.wardrobe = { x: p.x, y: o.y + 2.0, z: p.z };
        [1.45, 0.95, 0.45].forEach((h, j) => box(0.5, h, 0.4, p.x, o.y, p.z + into * (0.5 + 0.4 * j), solid(C.card)));
      }
      k = corner(); if (k) piece(o, inCorner(o, k, 1.1, 0.6), 0.75, C.wood, 'desk', { items: 2, kinds: ['mug', 'cup', 'plant'] });
      k = corner(); if (k) { const p = inCorner(o, k, 0.3, 0.3); lamp(o, p.x, p.z, 0, false); }
    } else if (t === 'closet') {
      for (let n = 0; n < 3; n++) { const k = corner(); if (!k) break; const p = inCorner(o, k, 0.6, 0.6); piece(o, p, 0.5, C.card, 'cardboardBoxClosed'); if (R() < 0.6) piece(o, { ...p, sx: 0.45, sz: 0.45 }, 0.45, C.card, 'cardboardBoxClosed', { y0: 0.5, items: 1, kinds: ['plant', 'bowl'] }); }
    } else if (t === 'hall') {
      const k = corner(); if (k) piece(o, inCorner(o, k, 0.9, 0.4), 0.8, C.wood, 'sideTable', { items: 2, kinds: ['plant', 'bowl'] });
    } else if (t === 'landing') {
      const k = corner(); if (k) { const p = inCorner(o, k, 0.45, 0.45); piece(o, p, 0.6, C.wood, 'sideTable'); lamp(o, p.x, p.z, 0.6, true, false); }
    }
  }
  // the treat's three homes
  H.treat = spot === 'pantry' && H.pantry ? { ...H.pantry } : spot === 'wardrobe' && H.wardrobe ? { ...H.wardrobe } : { ...H.nightstand };

  // ----- the owner's map: room middles, doorways and the stairs -----
  for (const o of H.rooms) { o.node = H.nodes.length; H.nodes.push({ x: o.x, y: o.y, z: o.z + (o.type === 'hall' || o.type === 'landing' ? 0.7 : 0), f: o.f, room: o.i }); }
  H.adj = H.nodes.map(() => []);
  const link = (a, b) => { H.adj[a].push(b); H.adj[b].push(a); };
  for (const e of edges) if (e.node != null) { link(e.node, e.a.node); link(e.node, e.b.node); }
  const sb = H.nodes.push({ ...H.stairs.bottom, f: 0 }) - 1, st = H.nodes.push({ ...H.stairs.top, f: 1 }) - 1, stl = H.nodes.push({ x: H.stairs.top.x, y: STOREY, z: H.stairs.top.z + 0.9, f: 1 }) - 1;
  const hb = H.nodes.push({ x: hall.x + 1.75, y: 0, z: hall.z - 0.5, f: 0 }) - 1;
  H.adj.push([], [], [], []); H.stairNodes = [sb, st, stl, hb]; link(hall.node, hb); link(hb, sb); link(sb, st); link(st, stl); link(stl, landing.node);
  H.roomAt = (x, y, z) => { const f = y > STOREY - 0.5 ? 1 : 0; return H.rooms.find(o => o.f === f && Math.abs(x - o.x) <= 2 && Math.abs(z - o.z) <= 2) || null; };
  H.path = (from, to) => { // node indices, by breadth-first search
    const prev = new Map([[from, -1]]), q = [from]; while (q.length) { const n = q.shift(); if (n === to) break; for (const m of H.adj[n]) if (!prev.has(m)) { prev.set(m, n); q.push(m); } }
    if (!prev.has(to)) return [from]; const out = []; for (let n = to; n !== -1; n = prev.get(n)) out.unshift(n); return out;
  };
  H.nodeOf = (x, y, z) => { const o = H.roomAt(x, y, z); return o ? o.node : hall.node; };
  H.lit = (x, y, z) => H.lamps.some(l => l.on && Math.abs(l.y - y) < 2.2 && Math.hypot(l.x - x, l.z - z) < l.r);
  H.setLamp = (i, on) => { const l = H.lamps[i]; if (!l || l.on === on) return; l.on = on; l.light.intensity = on ? l.pw : 0; l.shadeM.emissiveIntensity = on ? 0.9 : 0; };
  H.setDoor = (i, open) => {
    const d = H.doors[i]; if (!d || d.open === open) return; d.open = open;
    if (d.body) d.body.collider(0).setEnabled(!open);
    if (d.kind === 'locked') d.target = open ? -Math.PI * 0.55 : 0; else d.target = open ? 1.75 : 0;
  };
  H.animate = dt => {
    for (const d of H.doors) { if (d.target == null) continue; if (d.kind === 'locked') { const base = d.axis === 'z' ? -Math.PI / 2 : 0, cur = d.pivot.rotation.y - base; d.pivot.rotation.y = base + cur + (d.target - cur) * Math.min(1, dt * 6); } else d.mesh.position.y = d.home.y + (d.mesh.position.y - d.home.y + ((d.target) - (d.mesh.position.y - d.home.y)) * Math.min(1, dt * 4)); }
  };
  H.spawns = [0, 1, 2, 3].map(i => [H.flap.x + (i - 1.5) * 0.5, 0.02, Z0 - 2.8 - (i % 2) * 0.4]);
  H.exitZ = Z0 - 0.25;

  const merged = mergeStatic(lvl); merged.traverse(o => { if (o.isMesh) o.receiveShadow = true; }); root.add(merged); H.level = merged;
  // library models for the big pieces: each scaled into its box
  // They cast no shadows, and once all are in, each floor's furniture is merged into one mesh per colour (far fewer draw calls)
  const fur = H.fur = [new THREE.Group(), new THREE.Group()]; root.add(fur[0], fur[1]);
  const jobs = TEST ? [] : H.models.map(it => lib(it.path).then(obj => {
    const b = new THREE.Box3().setFromObject(obj), s = b.getSize(new THREE.Vector3());
    const turned = Math.abs(Math.sin(it.rot)) > 0.5, [w, h, d] = turned ? [it.size[2], it.size[1], it.size[0]] : it.size;
    obj.scale.set(w / s.x, h / s.y, d / s.z); obj.rotation.y = it.rot; obj.updateMatrixWorld(true);
    const b2 = new THREE.Box3().setFromObject(obj), c = b2.getCenter(new THREE.Vector3()); obj.position.set(it.box.position.x - c.x, it.box.position.y - it.size[1] / 2 - b2.min.y, it.box.position.z - c.z);
    obj.traverse(o => { if (o.isMesh) { o.castShadow = false; o.receiveShadow = true; } }); fur[it.f].add(obj); if (!it.keepBox) it.box.visible = false;
  }).catch(() => { }));
  if (jobs.length) Promise.all(jobs).then(() => {
    for (const g of fur) {
      const shared = new Map(); // the same colour in two models is the same material
      g.traverse(o => { if (!o.isMesh || Array.isArray(o.material)) return; const m = o.material, k = [m.type, m.color ? m.color.getHex() : 0, m.map ? m.map.uuid : '', m.transparent ? m.opacity : 1, m.side].join('|'); if (!shared.has(k)) shared.set(k, m); o.material = shared.get(k); });
      const one = mergeStatic(g); one.traverse(o => { if (o.isMesh) { o.castShadow = false; o.receiveShadow = true; } }); g.clear(); g.add(one);
    }
  });
  return H;
}
