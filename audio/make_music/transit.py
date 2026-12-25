"""Does the recorded tour keep the bar line through every change? Onsets of the recording against the grid."""
import sys
import numpy as np
from kit import BAR, BEAT, SR, S16, load_any, lufs, loud_blocks, true_peak
from scipy import signal
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from check import spec
x = load_any('/tmp/music_test.wav')
print('length', x.shape[1]/SR, 'peak', true_peak(x), 'lufs', lufs(x))
fig, ax = plt.subplots(2, 1, figsize=(16, 6)); spec(ax[0], x, 'tour')
b = loud_blocks(x, .4, .1); ax[1].plot(np.arange(len(b))*.1, b); ax[1].set_ylim(-60, -8); ax[1].grid(); ax[1].set_xlim(0, x.shape[1]/SR)
plt.tight_layout(); plt.savefig('/tmp/tour.png', dpi=80)
# onset envelope (energy rise under 3 kHz) folded on the sixteenth grid for several windows
m = x.mean(axis=0)
hop = 96
f, t, S = signal.stft(m, SR, nperseg=1024, noverlap=1024-hop)
flux = np.maximum(np.diff(np.abs(S)**.5, axis=1), 0).sum(axis=0)
tt = t[1:]
def phase(a, b):
    i = (tt >= a) & (tt < b)
    fl = flux[i]; ti = tt[i]
    pk, _ = signal.find_peaks(fl, height=np.percentile(fl, 97), distance=20)
    p = (ti[pk] % (S16/SR)) / (S16/SR)
    c = np.exp(2j*np.pi*p) @ fl[pk] / np.sum(fl[pk])
    return np.angle(c)/(2*np.pi)*(S16/SR)*1000, abs(c), len(pk)
for a, b in ((2,6),(9,14),(14,20),(24,30),(30,36),(47,52),(52,56),(58,64)):
    ph, r, k = phase(a, b); print(f'{a:3d}-{b:3d} s: grid phase {ph:6.1f} ms  strength {r:.2f}  onsets {k}')
