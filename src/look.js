// ---------- the look: storybook toon by day (Ethan's pick), the night version comes with the heists ----------
// Every lit material is swapped for a MeshToonMaterial with three flat bands, and an outline pass draws soft ink lines.
//   const look = createLook(renderer, scene); look.apply(obj) after making things (look.sweep() catches late loads);
//   look.render(scene, cam, quality.level) in place of renderer.render.
import * as THREE from 'three';
import { OutlineEffect } from 'three/addons/effects/OutlineEffect.js';

export const INK = [0.16, 0.1, 0.08];

function bands(steps) {
  const d = new Uint8Array(steps.length * 4); steps.forEach((v, i) => d.set([v, v, v, 255], i * 4));
  const t = new THREE.DataTexture(d, steps.length, 1, THREE.RGBAFormat); t.minFilter = t.magFilter = THREE.NearestFilter; t.needsUpdate = true; return t;
}
export const GRADIENTS = { day: bands([120, 200, 255]), night: bands([70, 150, 255]) };

// painted textures drawn on a canvas, so the rooms match the cats instead of looking like photos
function paint(w, h, draw, rep = [1, 1]) {
  const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(...rep); t.anisotropy = 4; return t;
}
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
export const PAINT = {
  tiles: (rep, a = '#f4ead8', b = '#8fd1c4') => paint(128, 128, (g, w, h) => {
    const n = 2, s = w / n; for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) { g.fillStyle = (i + j) % 2 ? a : b; g.fillRect(i * s, j * s, s, s); }
    g.strokeStyle = 'rgba(120,100,70,.25)'; g.lineWidth = 3; for (let i = 0; i <= n; i++) { g.beginPath(); g.moveTo(i * s, 0); g.lineTo(i * s, h); g.stroke(); g.beginPath(); g.moveTo(0, i * s); g.lineTo(w, i * s); g.stroke(); }
  }, rep),
  wallpaper: (rep, base = '#ffe9c7', stripe = '#fbdcae', dot = '#ff9fc0') => paint(128, 128, (g, w, h) => {
    g.fillStyle = base; g.fillRect(0, 0, w, h); g.fillStyle = stripe; for (let x = 0; x < w; x += 32) g.fillRect(x, 0, 14, h);
    g.fillStyle = dot; for (let y = 16; y < h; y += 64) for (let x = 23; x < w; x += 64) { g.beginPath(); g.arc(x, y, 4, 0, 7); g.fill(); g.beginPath(); g.arc(x + 32, y + 32, 4, 0, 7); g.fill(); }
  }, rep),
  wood: (rep, base = '#c98d55') => paint(256, 64, (g, w, h) => {
    g.fillStyle = base; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 26; i++) { g.strokeStyle = `rgba(110,60,25,${0.12 + rnd() * 0.18})`; g.lineWidth = 1 + rnd() * 2; const y = rnd() * h; g.beginPath(); g.moveTo(0, y); g.bezierCurveTo(w * 0.3, y + rnd() * 8 - 4, w * 0.6, y + rnd() * 8 - 4, w, y); g.stroke(); }
    g.fillStyle = 'rgba(90,50,20,.35)'; for (let x = 64; x < w; x += 64) g.fillRect(x, 0, 2, h);
  }, rep),
  sky: () => paint(256, 256, (g, w, h) => {
    const gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, '#6cc3ff'); gr.addColorStop(1, '#d4f0ff'); g.fillStyle = gr; g.fillRect(0, 0, w, h);
    g.fillStyle = '#fff'; for (const [x, y, r] of [[60, 70, 22], [85, 62, 28], [112, 72, 20], [180, 110, 18], [200, 102, 24]]) { g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); }
    g.fillStyle = '#5bb04a'; for (let x = 0; x < w; x += 22) { g.beginPath(); g.arc(x + 11, h - 30, 26, 0, 7); g.fill(); } g.fillRect(0, h - 30, w, 30);
  }),
};

export function createLook(renderer, scene, { time = 'day' } = {}) {
  const outline = new OutlineEffect(renderer, { defaultThickness: 0.0042, defaultColor: INK, defaultAlpha: 1 });
  const made = new Map(), noLine = { visible: false };
  const toon = src => {
    if (src.userData.toon) return src;
    if (made.has(src)) return made.get(src);
    let m = src;
    if (src.isMeshStandardMaterial || src.isMeshPhongMaterial || src.isMeshLambertMaterial) {
      m = new THREE.MeshToonMaterial({
        color: src.color.clone(), map: src.map, vertexColors: src.vertexColors, transparent: src.transparent, opacity: src.opacity, side: src.side,
        emissive: src.emissive ? src.emissive.clone() : 0x000000, emissiveIntensity: src.emissiveIntensity ?? 1, alphaTest: src.alphaTest, gradientMap: GRADIENTS[time],
      });
      m.name = src.name;
    }
    m.userData.toon = 1;
    // no ink lines round glass, flat cards, eyes and whiskers: they blob up
    if (src.transparent || src.isMeshBasicMaterial || src.isLineBasicMaterial || src.userData.noLine) m.userData.outlineParameters = noLine;
    made.set(src, m); return m;
  };
  const L = {
    outline,
    apply(obj) { obj.traverse(o => { if (!o.material) return; o.material = Array.isArray(o.material) ? o.material.map(toon) : toon(o.material); }); return obj; },
    sweep: () => L.apply(scene),
    render(scn, cam, level) {
      renderer.info.autoReset = false; renderer.info.reset();
      if (level === 'low') renderer.render(scn, cam); else outline.render(scn, cam);
      return renderer.info.render.calls;
    },
  };
  return L;
}
