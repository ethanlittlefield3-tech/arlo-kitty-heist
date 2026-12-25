"""Surfaces that begin as photographs: Poly Haven's, free for any use (CC0), named in city/CREDITS.md.
The packs themselves are not in the repository. Put their pictures in one folder each and say where:
    PACKS=/tmp/packs  with  /tmp/packs/<name>/textures/<name>_diff_2k.jpg and so on.
A photograph gives the grain; the colour is set here, so that concrete, brick, steel and asphalt stay
apart in the evening light, and so is how strongly it stands out."""
import os, numpy as np, cv2
PACKS = os.environ.get('PACKS', '/tmp/packs')

def _exr(p):
    import OpenEXR
    with OpenEXR.File(p) as f:
        ch = f.channels()
        for k in ('RGB', 'RGBA'):
            if k in ch: return np.asarray(ch[k].pixels)[..., :3].astype(np.float32)
        if all(c in ch for c in 'RGB'): return np.stack([np.asarray(ch[c].pixels) for c in 'RGB'], -1).astype(np.float32)
        return np.asarray(next(iter(ch.values())).pixels).astype(np.float32)

def have(name): return os.path.isdir(f'{PACKS}/{name}/textures')

def read(name, size):
    """Colour (sRGB), normal x and y (-1..1, green up), roughness, height (its own mean 0, spread 1)."""
    out = {}
    for kind in ('diff', 'nor_gl', 'rough', 'disp'):
        for end in ('2k.exr', '2k.jpg', '2k.png', '4k.exr', '4k.jpg', '4k.png'):
            p = f'{PACKS}/{name}/textures/{name}_{kind}_{end}'
            if not os.path.exists(p): continue
            if p.endswith('.exr'): a = _exr(p)
            else:
                a = cv2.imread(p, cv2.IMREAD_UNCHANGED); top = 65535.0 if a.dtype == np.uint16 else 255.0
                a = (a[..., :3][..., ::-1] if a.ndim == 3 else a).astype(np.float32) / top
            if a.shape[0] != size: a = cv2.resize(a, (size, size), interpolation=cv2.INTER_AREA if a.shape[0] > size else cv2.INTER_CUBIC)
            out[kind] = a; break
    one = lambda a: a if a.ndim == 2 else a[..., 0]
    h = one(out['disp']); h = (h - h.mean()) / (h.std() + 1e-6)
    return np.clip(out['diff'], 0, 1), out['nor_gl'][..., :2] * 2 - 1, one(out['rough']), h

def grade(c, base, sat=1.0, contrast=1.0):
    """The photograph's own light and dark, brought to one mean colour."""
    g = c.mean(-1, keepdims=True); d = g + (c - g) * sat
    m = d.mean((0, 1)); rel = np.maximum(d / m, 1e-3) ** contrast
    rel /= rel.mean((0, 1)); return np.asarray(base, np.float32) * rel

def shade(h, k=1.0, radii=(6, 24)):
    """Shade in the cracks, from the height."""
    ao = np.ones_like(h); s = h.shape[0] / 1024
    for r in radii: ao -= np.clip((cv2.GaussianBlur(cv2.copyMakeBorder(h, 96, 96, 96, 96, cv2.BORDER_WRAP), (0, 0), r * s)[96:-96, 96:-96] - h) * .16 * k, 0, .42)
    return ao

def done(alb, nxy, rough, ao, mask=None, bump=1.0):
    n = nxy * bump; l = np.sqrt((n ** 2).sum(-1, keepdims=True)); n = n * np.minimum(1.0, .92 / np.maximum(l, 1e-6))
    if mask is None: mask = np.zeros_like(rough)
    return np.clip(alb, 0, 1), np.stack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5], -1), np.stack([np.clip(ao, .15, 1), np.clip(rough, .03, 1), np.clip(mask, 0, 1)], -1)
