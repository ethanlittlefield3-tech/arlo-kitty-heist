"""python3 render.py [fight boss calm title win lose signals]: makes the music into ../music/*.ogg"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import moods
from kit import ceiling, db, lufs, save_ogg, true_peak

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'music')
RAW = os.environ.get('RAW', '/tmp/music_raw')

LOUD = dict(fight=-17.6, boss=-17.2, calm=-23.4, title=-21.0, win=-17.5, lose=-19.5, signals=-18.5)
ONE = dict(task_new=-23.0, task_done=-20.5, wave_start=-18.5, boss_start=-17.0)
LEAD = 13824       # silence before every ending and signal (0.288 s): music.gd starts them early, so the first hit lands on the beat
# how the stems sit against each other before the whole is set to its loudness (dB)
BALANCE = dict(fight_drums=2, fight_bass=4, fight_metal=4, fight_brass=1, boss_steps=2, boss_low=2.5, boss_metal=4, boss_brass=0, calm_pad=0, calm_walk=2)


def make(name):
    t0 = time.time()
    stems = moods.ALL[name]()
    stems = {k: v * db(BALANCE.get(k, 0)) for k, v in stems.items()}
    loop = name not in ('win', 'lose', 'signals')
    os.makedirs(RAW, exist_ok=True)
    lines = []
    if loop:
        total = sum(stems.values())
        g = db(LOUD[name] - lufs(total))
        total = total * g
        held = ceiling(total, -1.8)
        ride = np.where(np.abs(total) > 1e-6, held / np.where(np.abs(total) > 1e-6, total, 1), 1.0)
        ride = np.min(ride, axis=0)
        for k in stems:
            stems[k] = ceiling(stems[k] * g * ride, -1.8)
        total = sum(stems.values())
        lines.append(f'{name:8s} sum {lufs(total):6.1f} LUFS  peak {true_peak(total):5.1f} dBTP')
    else:
        for k in stems:
            stems[k] = ceiling(stems[k] * db(ONE.get(k, LOUD[name]) - lufs(stems[k])), -1.8, loop=False)
    for k, v in stems.items():
        np.save(os.path.join(RAW, k + '.npy'), v.astype(np.float32))
        save_ogg(os.path.join(OUT, k + '.ogg'), v if loop else np.pad(v, ((0, 0), (LEAD, 0))), 5.5 if loop else 6)
        lines.append(f'  {k:12s} {lufs(v):6.1f} LUFS  peak {true_peak(v):5.1f} dBTP  {v.shape[1] / 48000:.3f} s')
    lines.append(f'  {time.time() - t0:.0f} s')
    return '\n'.join(lines)


if __name__ == '__main__':
    names = sys.argv[1:] or list(moods.ALL)
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(make, names):
            print(r, flush=True)
