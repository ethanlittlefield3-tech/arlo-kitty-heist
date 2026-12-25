"""Reads the tune back out of the finished sound: which note is on top at each step, against what was written."""
import os, sys
import numpy as np
from kit import BAR, S16, SR, hz, midi
from score import THEME, CALL, ASK, CLOSE, stretch, move
RAW = os.environ.get('RAW', '/tmp/music_raw')
N = ['C','C#','D','Eb','E','F','F#','G','Ab','A','Bb','B']
def strength(m, a, b, note):
    seg = m[int(a):int(b)]
    w = np.hanning(len(seg)); t = np.arange(len(seg))/SR
    return sum(abs(np.sum(seg*w*np.exp(-2j*np.pi*hz(note)*h*t)))/len(seg)*2/h**.3 for h in (1,2,3))
def follow(name, part, bar, lo, hi, shift=0):
    x = np.load(f'{RAW}/{name}.npy').astype(float).mean(axis=0)
    ok = 0; out = []
    for s, d, n in part:
        a = bar*BAR + s*S16 + .25*d*S16; b = bar*BAR + s*S16 + .95*d*S16
        cand = range(lo, hi+1)
        v = [strength(x, a, b, c) for c in cand]
        got = lo + int(np.argmax(v)); want = midi(n) + shift
        good = got % 12 == want % 12; ok += good
        out.append(f'{N[want%12]}{"" if good else "(" + N[got%12] + ")"}')
    print(f'{name:12s} bar {bar:2d}: {" ".join(out)}   {ok}/{len(part)}')
follow('fight_brass', THEME, 8, midi('A3'), midi('D5'))
follow('fight_brass', CALL, 4, midi('A3'), midi('D5'))
follow('fight_metal', CALL, 0, midi('A3'), midi('D5'))
follow('boss_brass', stretch(CALL,2)+move(stretch(ASK,2),64), 16, midi('A2'), midi('D4'), -12)
follow('title', stretch(CALL,2)+move(stretch(ASK,2),64)+move(stretch(CALL,2),128)+move(stretch(CLOSE,2),192), 0, midi('A3'), midi('D5'))
follow('title', stretch(CALL,2)+move(stretch(ASK,2),64)+move(stretch(CALL,2),128)+move(stretch(CLOSE,2),192), 16, midi('A3'), midi('D5'))
follow('calm_pad', CALL, 4, midi('A3'), midi('D5'))
follow('calm_pad', CLOSE, 24, midi('A3'), midi('D5'))
follow('calm_pad', ASK, 12, midi('A3'), midi('D5'))
# out-of-key energy: how much of the sound sits on notes nobody wrote
def chroma(name):
    x = np.load(f'{RAW}/{name}.npy').astype(float).mean(axis=0)
    X = np.abs(np.fft.rfft(x))**2; f = np.fft.rfftfreq(len(x), 1/SR)
    m = (f > 100) & (f < 2000)
    pc = 69 + 12*np.log2(f[m]/440); cents = np.abs(pc - np.round(pc))*100
    c = np.bincount((np.round(pc).astype(int) % 12), X[m], 12); c /= c.sum()
    print(f'{name:12s}', ' '.join(f'{N[i]}{100*c[i]:.0f}' for i in np.argsort(-c)[:8]), f'  in tune (within 25 cents): {100*np.sum(X[m]*(cents<25))/np.sum(X[m]):.0f}%')
for n in ('fight_bass','fight_metal','fight_brass','boss_low','boss_brass','calm_pad','calm_walk','title'): chroma(n)
