"""Pictures and numbers for ears that are not there. python3 check.py sheet|stems|file <args>"""
import os
import sys

import numpy as np

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from scipy import signal

from kit import BAR, BEAT, S16, SR, load_any, loud_blocks, lufs, true_peak

RAW = os.environ.get('RAW', '/tmp/music_raw')


def spec(ax, x, title, bars=None, top=16000, lo=30):
    m = x.mean(axis=0) if x.ndim == 2 else x
    n = 4096
    f, t, S = signal.stft(m, SR, nperseg=n, noverlap=n // 2)
    P = 20 * np.log10(np.abs(S) + 1e-7)
    rows = np.geomspace(lo, top, 220)
    idx = np.clip(np.searchsorted(f, rows), 1, len(f) - 1)
    img = np.stack([P[max(i0, 1):max(i1, i0 + 1)].max(axis=0) for i0, i1 in zip(idx, np.append(idx[1:], idx[-1] + 1))])
    k = max(img.shape[1] // 1500, 1)
    img = img[:, :img.shape[1] // k * k].reshape(img.shape[0], -1, k).max(axis=2)
    ax.imshow(img, origin='lower', aspect='auto', extent=[0, len(m) / SR, 0, 220], vmin=-95, vmax=-25, cmap='magma')
    ticks = [50, 100, 200, 400, 1000, 2000, 4000, 8000]
    ax.set_yticks([220 * np.log(q / lo) / np.log(top / lo) for q in ticks], [str(q) for q in ticks], fontsize=6)
    if bars:
        for b in range(0, bars + 1, 4):
            ax.axvline(b * BAR / SR, color='w', lw=.3, alpha=.5)
    ax.set_title(title, fontsize=8, loc='left', pad=2)
    ax.tick_params(axis='x', labelsize=6)


def sheet(names, out, bars=None):
    fig, axs = plt.subplots(len(names), 1, figsize=(16, 2.6 * len(names)), squeeze=False)
    for ax, n in zip(axs[:, 0], names):
        x = np.load(os.path.join(RAW, n + '.npy')).astype(np.float64)
        spec(ax, x, f'{n}   {lufs(x if x.shape[0] == 2 else x[0]):.1f} LUFS', bars)
    plt.tight_layout()
    plt.savefig(out, dpi=80)
    print(out)


def bands(x):
    m = x.mean(axis=0)
    f, P = signal.welch(m, SR, nperseg=16384)
    edges = [30, 60, 120, 250, 500, 1000, 2000, 4000, 8000, 16000]
    return [10 * np.log10(np.sum(P[(f >= a) & (f < b)]) * (f[1] - f[0]) + 1e-14) for a, b in zip(edges[:-1], edges[1:])]


def laptop(x):
    """what is left on small speakers: nothing under about 150 Hz"""
    sos = signal.butter(4, 150, 'hp', fs=SR, output='sos')
    return lufs(signal.sosfilt(sos, x, axis=-1))


def table(names):
    print(f'{"":14s} LUFS   peak  laptop| 30    60    120   250   500   1k    2k    4k    8k    | width mono')
    tot = None
    for n in names:
        x = np.load(os.path.join(RAW, n + '.npy')).astype(np.float64)
        if x.shape[0] == 1:
            x = np.stack([x[0], x[0]])
        tot = x if tot is None else (tot + x if tot.shape == x.shape else tot)
        row(n, x)
    if len(names) > 1:
        row('SUM', tot)


def row(n, x):
    mid, side = x.mean(axis=0), (x[0] - x[1]) / 2
    w = np.sqrt(np.mean(side ** 2)) / (np.sqrt(np.mean(mid ** 2)) + 1e-9)
    mono = 10 * np.log10(np.mean(mid ** 2) / (np.mean(x ** 2) + 1e-12) + 1e-12)
    print(f'{n:14s} {lufs(x):6.1f} {true_peak(x):6.1f} {laptop(x):6.1f} | ' + ' '.join(f'{b:5.0f}' for b in bands(x)) + f' | {w:4.2f} {mono:5.1f}')


def zoom(names, a, b, out):
    fig, axs = plt.subplots(len(names), 1, figsize=(16, 2.6 * len(names)), squeeze=False)
    for ax, n in zip(axs[:, 0], names):
        x = np.load(os.path.join(RAW, n + '.npy')).astype(np.float64)[:, a * BAR:b * BAR]
        m = x.mean(axis=0)
        f, t, S = signal.stft(m, SR, nperseg=2048, noverlap=2048 - 256)
        P = 20 * np.log10(np.abs(S) + 1e-7)
        rows = np.geomspace(40, 14000, 200)
        idx = np.clip(np.searchsorted(f, rows), 1, len(f) - 1)
        ax.imshow(P[idx], origin='lower', aspect='auto', extent=[0, (b - a) * 16, 0, 200], vmin=-85, vmax=-20, cmap='magma')
        ticks = [50, 100, 200, 400, 1000, 2000, 4000, 8000]
        ax.set_yticks([200 * np.log(q / 40) / np.log(14000 / 40) for q in ticks], [str(q) for q in ticks], fontsize=6)
        ax.set_xticks(range(0, (b - a) * 16 + 1, 4)); ax.tick_params(axis='x', labelsize=6)
        env = np.max(np.abs(m[:len(m) // 480 * 480]).reshape(-1, 480), axis=1)
        ax.plot(np.arange(len(env)) * 480 / S16, env * 180, color='c', lw=.6)
        ax.set_title(n, fontsize=8, loc='left', pad=2)
    plt.tight_layout(); plt.savefig(out, dpi=80); print(out)


if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'sheet':
        sheet(sys.argv[3:], sys.argv[2], 32)
    elif cmd == 'plain':
        sheet(sys.argv[3:], sys.argv[2], None)
    elif cmd == 'table':
        table(sys.argv[2:])
    elif cmd == 'zoom':
        zoom(sys.argv[5:], int(sys.argv[3]), int(sys.argv[4]), sys.argv[2])
