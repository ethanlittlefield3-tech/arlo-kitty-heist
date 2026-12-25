"""Slow stains: R blotches, G streaks that run down, B fine specks."""
import numpy as np, os, sys
os.environ['N'] = '1024'
from PIL import Image
sys.argv = [sys.argv[0], sys.argv[1]]
import textures as T
from scipy.ndimage import gaussian_filter
n = lambda v: np.clip((v - np.percentile(v, 1)) / (np.percentile(v, 99) - np.percentile(v, 1)), 0, 1)
r = n(T.noise(5, 1, 60, 1.25)); g = n(T.noise(6, 3, 300, .85, ax=1, ay=22.0) + .5 * T.noise(7, 1, 9, 1)); b = n(T.noise(8, 20, 300, .45))
Image.fromarray((np.stack([r, g, b], -1) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(sys.argv[1] + '/grime.png')
