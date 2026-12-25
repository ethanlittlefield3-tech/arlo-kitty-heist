"""Every piece of music in the game. Run render.py, not this."""
import numpy as np

import kit
from instruments import (bass, beam, bowed, brass, cable, chain, drum, dropped_steel, giant_step, gravel, horn, pad, pile,
                         rise, slab, steam, tick, wrench)
from kit import BAR, BEAT, S16, SR, Tape, ceiling, db, hz, lufs, make_room, midi, ring, rng, squeeze, tone
from score import ASK, CALL, CHORD, CLOSE, GROOVE, THEME, THEME_CHORDS, hits, move, stretch

STEP = S16 / SR

YARD = make_room(1.9, [(90, .7), (250, 1.0), (900, 1.25), (3000, 1.0), (8000, .55)], 'yard', 0.009,
                 [(31, .32, -.7), (47, .27, .8), (83, .2, .3), (121, .17, -.5), (188, .1, .6)], build=0.012)
STREET = make_room(4.6, [(90, 1.6), (250, 2.6), (900, 3.0), (3000, 2.0), (8000, .9)], 'street', 0.028,
                   [(62, .2, -.8), (97, .18, .8), (171, .12, -.4), (263, .08, .5)], build=0.05)


def chord_notes(name, low, count):
    """The chord's notes going up from the note number `low`."""
    pcs = [midi(n + '4') % 12 for n in CHORD[name]]
    out = []
    m = low
    while len(out) < count:
        if m % 12 in pcs:
            out.append(m)
        m += 1
    return out


def root(name, octave):
    n = CHORD[name][0]
    return midi(n + str(octave))


def bar_chords(ch):
    return [(0, 16, ch)] if isinstance(ch, str) else [(0, 8, ch[0]), (8, 8, ch[1])]


def play_drums(tape, bars, letters, seed, soft=1.0, first=0):
    """The groove with small human differences, a different hit each time."""
    r = rng(seed, 'drums')
    for i, c in enumerate(letters):
        b = first + i
        if c == '-':
            continue
        g = GROOVE[c]
        for s, v in hits(g['K']):
            v *= r.uniform(.94, 1.0)
            tape.step(pile(round(v, 1), int(r.integers(0, 5)), s == 0 and b % 2 == 0), b, s, 0.72 * soft, 0.0)
        for s, v in hits(g['S']):
            late = 0.004 + r.normal() * 0.0015
            tape.step(slab(round(max(v, .2), 1), int(r.integers(0, 6))), b, s, 0.5 * soft, 0.05 * r.normal(), late)
            if s == 12 and v > .8:
                tape.step(beam('D5' if b % 2 == 0 else 'A4', .7, b % 4, .16), b, s, .20 * soft, .15, late)
        if c == 'f':
            seq = [(8, 98.0, .8), (10, 98.0, .55), (11, 87.3, .9), (12, 73.4, .85), (13, 87.3, .5), (14, 73.4, .95), (15, 65.4, 1.0)]
            for s, f, v in seq:
                tape.step(drum(f, round(v, 2), s, .4), b, s, 0.62 * soft, (s - 11.5) / 6)


# ---------------------------------------------------------------- fight

def fight():
    bars = 32
    dr, ba, me, br = (Tape(bars) for _ in range(4))
    dr_far, me_far, br_far = Tape(bars), Tape(bars), Tape(bars)

    # drums ------------------------------------------------------------------
    letters = 'abac' 'abaf' 'abac' 'ebax' 'hhic' 'abaf' 'ebec' 'abff'
    play_drums(dr, bars, letters, 'fight')
    r = rng('fight big drums')
    for b in range(bars):
        # the big drum answers at the end of every second bar, and lands on the first of every eight
        if b % 8 == 0:
            dr.step(drum(55.0, 1.0, b, .8), b, 0, 0.75)
            dr_far.step(dropped_steel(b // 8, 1.0), b, 0, 0.5, -.25 if b % 16 else .3)
        if b % 2 == 1 and letters[b] not in 'fx':
            for s, f, v in ((13, 82.4, .5), (14, 73.4, .75), (15, 73.4, .45)):
                dr.step(drum(f, v, s + b % 3, .35), b, s, 0.5, .35)
        if letters[b] in 'abce':
            for s in ((2, 10) if b % 4 < 2 else (2, 7, 10)):
                dr.step(gravel(int(r.integers(0, 9)), round(r.uniform(.6, .9), 1), .16), b, s, 0.5, -.3, r.normal() * .003)
        if letters[b] == 'x':
            for s, v in ((14, .7), (15, .9)):
                dr.step(slab(v, s), b, s, 0.42, .1)
    dr.step(steam(.5, 1), 15, 8, .8, .3)

    # bass -------------------------------------------------------------------
    riff = {
        0: [(0, 2.4, 'D2', 1), (3, 2.2, 'D2', .85), (6, 1.4, 'D3', .8), (8, 1.6, 'D2', .95), (10, 1.7, 'F2', .9), (12, 1.5, 'D2', .7), (14, 1.8, 'C2', .9)],
        1: [(0, 2.4, 'D2', 1), (3, 2.2, 'D2', .85), (6, 1.6, 'G2', .9), (8, 1.6, 'G#2', .95), (10, 1.7, 'G2', .85), (12, 1.8, 'F2', .9), (14, 1.8, 'C2', .9)],
        2: [(0, 2.4, 'D2', 1), (3, 2.2, 'D2', .85), (6, 1.4, 'D3', .8), (8, 1.6, 'D2', .95), (10, 1.7, 'A2', .9), (12, 1.5, 'G2', .85), (14, 1.8, 'F2', .9)],
        3: [(0, 3.6, 'F2', 1), (4, 1.4, 'F2', .7), (6, 1.8, 'G2', .95), (8, 3.6, 'G2', 1), (12, 1.6, 'C2', .9), (14, 1.8, 'C2', .95)],
        'x': [(0, 5.0, 'D2', 1), (6, 1.6, 'D2', 1), (14, .8, 'C2', .9), (15, .9, 'C#2', .9)],
    }
    order = [0, 1, 0, 3, 0, 1, 2, 3]
    r = rng('fight bass')

    def play_bass(b, notes):
        for s, d, n, v in notes:
            slide = 'G2' if n == 'G#2' else None
            ba.step(bass(n, d * STEP * .92, v * r.uniform(.94, 1.03), r.uniform(.85, 1.15), int(r.integers(0, 4)), slide), b, s, .62)

    def root_bass(b, chord, busy):
        for s0, d0, ch in bar_chords(chord):
            lo = root(ch, 2)
            if lo > midi('A2'):
                lo -= 12
            pat = [(0, 2.4, 0, 1), (3, 1.6, 0, .8), (6, 1.5, 12, .8), (8, 1.6, 0, .95), (10, 1.6, 0, .75), (11, .8, 12, .6), (14, 1.8, 7, .85)]
            if not busy:
                pat = [(0, 5.4, 0, 1), (6, 1.6, 0, .85), (8, 3.2, 0, .95), (12, 1.6, 12, .7), (14, 1.6, 7, .8)]
            for s, d, up, v in pat:
                if s0 <= s < s0 + d0:
                    n = lo + up
                    if d0 == 8 and up == 7:
                        n = lo
                    ba.step(bass(n, d * STEP * .92, v, r.uniform(.8, 1.1), int(r.integers(0, 4))), b, s, .62)

    lift = ['Gm', 'Dm', 'Bb', 'F', 'Gm', 'Dm', 'Eb', 'A']
    for b in range(bars):
        k = b % 8
        if b == 15:
            play_bass(b, riff['x'])
        elif b in (16, 17, 18):                                       # the break: one long note a bar, sliding up into the next
            play_bass(b, [(0, 9.5, 'D2', .95), (10, 1.6, ['F2', 'G2', 'A2'][b - 16], .8), (12, 3.4, ['C2', 'C2', 'A2'][b - 16], .85)])
        elif b < 8 or 16 <= b < 24:
            play_bass(b, riff[order[k]])
        elif b < 16:
            root_bass(b, THEME_CHORDS[k], True)
        else:
            root_bass(b, lift[k], k % 2 == 1)

    # metal and cable ----------------------------------------------------------
    r = rng('fight metal')
    ticks = ['7..4..7.4..7..4.', '7.34..7.4.37..4.', '7..4..7.4..7.24.', '6..5..7..4..7.4.']
    for b in range(bars):
        k = b % 8
        gap = letters[b] == 'x'
        thin = b in (16, 17)
        for s, v in hits(ticks[(b + b // 8) % 4]):
            if (gap and s > 6) or (thin and s % 8):
                continue
            me.step(tick(int(r.integers(0, 24)), round(v * r.uniform(.8, 1), 2), 1.0 if s % 8 else .84), b, s, .34, .45 if s % 3 else .15, r.normal() * .0025)
        for s in (2, 6, 10, 14):
            if not (gap and s > 6) and not thin:
                me.step(chain(int(r.integers(0, 12)), round(r.uniform(.65, 1), 1)), b, s, .42, -.5, r.normal() * .004)
        if k in (3, 7) and not gap and letters[b] != 'f':
            me.step(steam(.3, b % 5), b, 14, .7, .6)
    # the crew hammers the tune on hung steel in the riff parts
    for b0 in (0, 4, 16, 20):
        part = CALL if b0 % 8 == 0 else [(0, 6, 'D4'), (6, 6, 'A4'), (12, 4, 'C5'), (16, 6, 'A4'), (22, 2, 'G4'), (24, 8, 'A4')]
        for s, d, n in part:
            v = .95 if d > 4 else .8
            me.step(beam(n, v, s % 5, .85 if d < 8 else 1.6), b0, s, .32, -.2)
            me_far.step(beam(n, v, s % 5, .8), b0, s, .16, .4)
        # two men, one a sixteenth behind the other: ka-clang
        for s in (15, 31):
            me.step(beam('D3', .6, s, .5), b0 + 2, s % 16, .24, .5) if s < 16 else me.step(beam('A3', .6, s, .5), b0 + 3, s % 16, .24, .5)
    # wrench for fills
    me.step(wrench(4 * STEP, 0, True), 7, 12, .5, .35)
    me.step(wrench(6 * STEP, 1, False), 23, 10, .5, -.4)
    me.step(wrench(8 * STEP, 2, True), 31, 8, .5, .2)
    # cable arpeggio
    arp_a = [(0, 0, .9), (3, 2, .7), (5, 1, .55), (6, 3, .85), (8, 2, .7), (11, 4, .8), (13, 3, .55), (14, 2, .75)]
    arp_b = [(0, 0, .9), (2, 1, .5), (3, 3, .75), (6, 2, .8), (8, 4, .7), (10, 3, .5), (11, 2, .75), (14, 1, .7), (15, 2, .4)]
    for b in range(bars):
        k = b % 8
        ch = THEME_CHORDS[k] if 8 <= b < 16 else lift[k] if b >= 24 else ['Dm', 'Dm', 'Dm', ('F', 'G'), 'Dm', 'Dm', 'Bb', ('F', 'G')][k]
        if letters[b] == 'x':
            ch = 'Dm'
        for s0, d0, name in bar_chords(ch):
            notes = chord_notes(name, midi('A3') if b % 16 < 8 else midi('D4'), 5)
            for s, i, v in (arp_a if (b // 2) % 2 == 0 else arp_b):
                if s0 <= s < s0 + d0 and not (letters[b] == 'x' and s > 6) and not (thin and s not in (0, 6, 11)):
                    me.step(cable(notes[i], 1.6 * STEP, round(v * r.uniform(.85, 1), 2), .3, i, .9), b, s, .30, [-.55, .55, -.3, .3, 0][i], r.normal() * .002)

    # brass and the tune -------------------------------------------------------
    def blow(tape, part, bar, octs, gain, vel, dark=0.0, growl=0.0, vib=0.4):
        for s, d, n in part:
            for o, g in octs:
                hold = d * STEP * (.93 if d > 2 else .8)
                x = brass(midi(n) + 12 * o, hold, vel * (1.0 if d > 2 else .85), s % 7 + o, .05 if d < 4 else .07, dark, growl, vib if d >= 6 else 0)
                tape.step(x, bar, s, gain * g)

    def stab(b, s, notes, d=1.6, v=.9, g=.4):
        for n in notes:
            br.step(brass(n, d * STEP, v, s, .03, .1, 0, 0, .12), b, s, g / len(notes) ** .5)

    # riff parts: short answers, low growl
    for b0 in (0, 16):
        for b in (2, 6):
            stab(b0 + b, 0, ['D3', 'A3', 'D4'])
            stab(b0 + b, 6, ['D3', 'A3', 'F4'])
            stab(b0 + b, 12, ['C3', 'G3', 'E4'], 2.6)
        stab(b0 + 3, 0, ['F3', 'C4', 'F4'], 3.4)
        stab(b0 + 3, 6, ['G3', 'D4', 'G4'], 4.4)
        for s, ns, d in ((0, ['F3', 'A3', 'C4'], 5), (6, ['G3', 'B3', 'D4'], 5), (12, ['C4', 'E4', 'G4'], 3.6)):
            stab(b0 + 7, s, ns, d, .8 + s * .012)
        for b in (0, 4):
            br.step(brass('D2', 14 * STEP, .75, b, .25, .3, .45, 0, .5), b0 + b, 0, .42)
    blow(br, CALL, 4, [(0, 1.0), (-1, .8)], .30, .72)
    blow(br, CALL, 20, [(0, 1.0), (-1, .8), (1, .25)], .30, .8)
    # the whole tune, in octaves with a middle voice
    blow(br, THEME[:-1] + [(118, 3, 'D4')], 8, [(0, 1.0), (-1, .85)], .36, .92)
    dr.step(beam('D4', 1.0, 2, 2.2), 15, 6, .34, .2)
    dr.step(beam('A3', .8, 3, 2.2), 15, 6, .22, -.2)
    for k, ch in enumerate(THEME_CHORDS):
        for s0, d0, name in bar_chords(ch):
            for n in chord_notes(name, midi('F3'), 3):
                br.step(brass(n, (d0 - .8 if k < 7 else 8) * STEP, .5, n % 5, .12, .45, 0, .3), 8 + k, s0, .15)
    # the lift: long notes over moving chords, the tune's first half on top, twice as slow
    slowcall = [(0, 12, 'D5'), (12, 12, 'A4'), (24, 8, 'G4'), (32, 12, 'F4'), (44, 4, 'C5'), (48, 14, 'A4')]
    slowask = [(0, 12, 'D5'), (12, 12, 'Bb4'), (24, 8, 'A4'), (32, 12, 'G4'), (44, 4, 'Bb4'), (48, 14, 'A4')]
    blow(br, slowcall, 24, [(0, 1.0), (-1, .8)], .31, .9)
    blow(br, slowask, 28, [(0, 1.0), (-1, .8)], .31, .95)
    for k, ch in enumerate(lift):
        for n in chord_notes(ch, midi('D3'), 4):
            br.step(brass(n, 15.2 * STEP, .55, n % 5, .16, .4, 0, .3), 24 + k, 0, .15)
        br.step(bowed(chord_notes(ch, midi('A4'), 1)[0], 15 * STEP, .6, k, .2, .5), 24 + k, 0, .22)
    for b, d in ((7, 8), (23, 8), (31, 16)):
        br_far.step(rise(d * STEP, b), b, 16 - d, .22)

    # rooms and tone -------------------------------------------------------------
    drums = dr.x + 0.30 * ring(dr.x * .9 + dr_far.x * 1.2, YARD) + dr_far.x
    drums = tone(drums, [(20, -30), (34, -8), (56, -3), (110, 0), (240, 0), (420, 2.5), (900, 2.5), (2600, 0), (5000, 1), (12000, 1), (20000, -3)])
    drums = squeeze(drums, -14, 2.6, .012, .12, 2.0)
    low = squeeze(ba.x, -13, 3.0, .006, .1, 1.0)
    low = squeeze(low, -26, 1.9, .004, .13, 0.0, key=dr.x)                       # the pile driver pushes the bass down
    low = tone(low, [(20, -30), (36, -6), (60, 0), (120, 1), (260, -2.5), (420, -1.5), (900, 1), (2000, -1), (4000, -8), (9000, -20)])
    metal = me.x + 0.34 * ring(me.x + me_far.x, YARD) + .10 * ring(me.x, STREET)
    metal = tone(metal, [(20, -40), (120, -14), (260, -5), (500, -1), (1200, 0), (2800, -3), (5200, -1), (9000, -.5), (16000, -4)])
    horns = br.x * .85 + 0.30 * ring(br.x, STREET) + 0.12 * ring(br.x, YARD) + br_far.x
    horns = tone(horns, [(20, -30), (70, -6), (130, 0), (260, -3), (520, 0), (1100, 1), (2700, -2.5), (6000, -1), (14000, -6)])
    horns = squeeze(horns, -16, 2.0, .02, .2, 1.0)
    return dict(fight_drums=drums, fight_bass=low, fight_metal=metal, fight_brass=horns)


# ---------------------------------------------------------------- the Landlord

def boss():
    bars = 32
    st, lo, me, br = (Tape(bars) for _ in range(4))
    me_far, lo_far = Tape(bars), Tape(bars)
    r = rng('boss')
    chords = ['Dm', 'Dm', 'Eb', 'Dm', 'Dm', 'Dm', 'Eb', 'Csus', 'Dm', 'Dm', 'Eb', 'Dm', 'Bb', 'Gm', 'Eb', 'A',
              'Dm', 'Dm', 'Bb', 'Bb', 'F', 'F', 'Gm', 'A', 'Dm', 'Dm', 'Bb', 'Bb', 'C', 'C', 'Dm', 'Asus']
    # giant steps: left, right, and the ground answering
    letters = 'hihi' 'hihf' 'hi-i' 'hihf' 'hihi' 'hi-f' 'hihi' 'hiff'
    for b in range(bars):
        st.step(giant_step(b % 3, 1.0), b, 0, .62, -.12)
        if letters[b] == '-':
            continue
        if b % 4 != 3:
            st.step(giant_step(3 + b % 3, .8), b, 8, .46, .14)
        g = GROOVE[letters[b]]
        for s, v in hits(g['K'])[1:]:
            st.step(pile(round(v, 1), int(r.integers(0, 5))), b, s, .5)
        if letters[b] != 'f':
            for s, v in hits(g['S']):
                st.step(slab(round(v, 1), int(r.integers(0, 6))), b, s, .52, .05, .005)
        else:
            for s, f, v in ((6, 110., .5), (8, 98., .8), (9, 98., .4), (10, 87.3, .85), (11, 87.3, .45), (12, 73.4, .9), (13, 73.4, .5), (14, 65.4, .95), (15, 58.3, 1.)):
                st.step(drum(f, v, s, .45), b, s, .62, (s - 11) / 7)
        for s, f, v in ((3, 73.4, .45), (6, 65.4, .6), (11, 73.4, .4), (14, 82.4, .5)):
            if letters[b] != 'f' and (b + s) % 3:
                st.step(drum(f, v, s + b % 2, .4), b, s, .45, .35 if s % 2 else -.35)
        if b % 8 == 0:
            st.step(dropped_steel(10 + b // 8, 1.0), b, 0, .5, .2)

    # low: growling bass on the steps, the horn
    for b in range(bars):
        ch = chords[b]
        n0 = root(ch, 2)
        if n0 > midi('A2'):
            n0 -= 12
        if ch == 'Eb':
            pat = [(0, 5, n0, 1), (6, 1.6, n0, .8), (8, 4, n0, .95), (14, 1.8, midi('D2'), .9)]
        elif b % 4 == 3:
            pat = [(0, 5, n0, 1), (6, 1.6, n0, .85), (8, 1.6, n0, .9), (10, 1.6, n0 + (3 if ch == 'Dm' else 0), .85), (12, 1.6, n0 + (5 if ch == 'Dm' else 0), .9), (14, 1.8, midi('C2') if ch != 'A' else midi('C#2'), .95)]
        else:
            pat = [(0, 5, n0, 1), (6, 1.6, n0, .85), (8, 5, n0, .95), (14, 1.7, n0 + 12, .7)]
        for s, d, n, v in pat:
            lo.step(bass(n, d * STEP * .95, v, .8, int(r.integers(0, 4))), b, s, .62)
        lo.step(brass(n0, 15 * STEP, .62, b % 4, .3, .55, .5, 0, .5), b, 0, .30)
    for b, ns in ((0, ('D2', 'A2')), (8, ('D2', 'A2')), (14, ('Eb2', 'Bb2')), (24, ('D2', 'A2'))):
        lo_far.step(horn(ns, 7.2 * STEP if b != 24 else 12 * STEP, 1.0, b), b, 0, .55)
    for b in range(0, bars, 4):
        for k, nt in enumerate(('D3', 'A3')):
            lo.step(bowed(nt, 62 * STEP, .5, b + k, 2.0, 2.0, 1.0), b, 0, .16)

    # metal: frantic on the sixteenths, but it breathes
    pats = ['7.47.4.74.7.47.4', '7..47.4.7.47..45', '7.47.4.74.7.4...', '7..47.4.747.4747']
    for b in range(bars):
        if letters[b] == '-':                                          # only a slow clock while he stands still
            for s in (0, 4, 8, 12):
                me.step(beam('Eb5' if chords[b] == 'Eb' else 'D5', .55, s, .9), b, s, .16, .4)
            continue
        for s, v in hits(pats[b % 4]):
            me.step(tick(int(r.integers(0, 24)), round(v * r.uniform(.75, 1), 2), .9), b, s, .30, .4 if s % 3 else -.2, r.normal() * .002)
        for s in (4, 12):
            me.step(chain(int(r.integers(0, 12)), .9, 1.4), b, s, .5, -.5)
        ch = chords[b]
        notes = chord_notes(ch, midi('D4'), 4)
        seq = [0, None, 1, 2, None, 1, None, 3, 2, None, 1, 2, None, 3, 2, 1] if b % 2 == 0 else [0, None, 2, 1, None, 2, 3, None, 2, None, 3, 2, 1, None, 2, 3]
        for s, i in enumerate(seq):
            if i is not None:
                me.step(cable(notes[i], 1.3 * STEP, round(r.uniform(.55, .8) + (.15 if s % 4 == 0 else 0), 2), .28, i, .8), b, s, .27, [-.6, .6, -.25, .25][i])
        if b % 8 in (2, 6):
            me.step(beam('Eb4' if ch == 'Eb' else 'D4', .9, b, 1.8), b, 0, .34, .3)
            me.step(beam('Eb3' if ch == 'Eb' else 'D3', .9, b, 1.8), b, 6, .3, -.3)
        if b % 8 == 7:
            me.step(wrench(8 * STEP, 5 + b, True), b, 8, .5, .3)
    for b in (16, 24):                                                   # the tune hammered on top of the low brass
        for s, d, n in stretch(CALL, 2):
            me.step(beam(midi(n) + 12, .8, s % 5, 1.6), b, s, .16, .25)
            me_far.step(beam(midi(n) + 12, .8, s % 5, 1.6), b, s, .16, -.4)

    # brass: a two-note threat, then the tune twice as slow
    def blow(part, bar, octs, gain, vel, dark=.15, growl=.25):
        for s, d, n in part:
            for o, g in octs:
                br.step(brass(midi(n) + 12 * o, d * STEP * .94, vel, s % 7 + o, .09, dark, growl if o < 0 else 0, .5, .3), bar, s, gain * g)
    threat = [(0, 14, 'D3'), (16, 14, 'D3'), (32, 15, 'Eb3'), (48, 10, 'D3')]
    for b in (0, 8):
        blow(threat, b, [(0, 1.0), (-1, .8)], .40, .85)
        blow([(0, 14, 'A3'), (16, 14, 'A3'), (32, 15, 'Bb3'), (48, 10, 'A3')], b, [(0, .7)], .36, .8)
    blow([(0, 6, 'D3'), (6, 6, 'A3'), (12, 4, 'G3'), (16, 14, 'F3'), (32, 14, 'Eb3'), (48, 14, 'F3')], 4, [(0, 1.0), (-1, .8)], .40, .9)
    blow([(0, 14, 'F3'), (16, 14, 'G3'), (32, 14, 'G3'), (48, 15, 'A3')], 12, [(0, 1.0), (-1, .7), (1, .4)], .38, .95)
    slow2 = stretch(CALL, 2) + move(stretch(ASK, 2), 64)
    blow(slow2, 16, [(-1, 1.0), (0, .75), (-2, .5)], .36, .95)
    last = stretch(CALL, 2) + move(stretch(CLOSE, 2)[:-1], 64) + [(64 + 44, 18, 'D4')]
    blow(last, 24, [(-1, 1.0), (0, .8), (-2, .5)], .37, 1.0)
    for b in range(16, 32):
        for n in chord_notes(chords[b], midi('A3'), 3):
            br.step(brass(n, 15 * STEP, .55, n % 5, .2, .4, 0, .3), b, 0, .13)
    for b, d in ((7, 16), (15, 16), (31, 16)):
        br.step(rise(d * STEP, b), b, 0, .22)

    steps = st.x + .34 * ring(st.x, YARD) + .10 * ring(st.x, STREET)
    steps = tone(steps, [(20, -28), (32, -7), (56, -3), (110, 0), (240, 0), (420, 2.5), (900, 2.5), (2600, 0), (5000, 1), (12000, 0), (20000, -4)])
    steps = squeeze(steps, -14, 2.4, .015, .16, 1.5)
    low = lo.x + .5 * lo_far.x + .5 * ring(lo_far.x, STREET) + .1 * ring(lo.x, YARD)
    low = squeeze(low, -24, 1.7, .006, .2, 0, key=st.x)
    low = tone(low, [(20, -30), (36, -5), (60, 0), (120, .5), (260, -4), (420, -2), (900, .5), (2000, -2), (4000, -8), (9000, -18)])
    metal = me.x + .3 * ring(me.x + me_far.x, YARD) + .16 * ring(me.x + me_far.x, STREET)
    metal = tone(metal, [(20, -40), (120, -14), (260, -5), (500, -1), (1200, 0), (2800, -3), (5200, -1), (9000, -1), (16000, -5)])
    horns = br.x * .85 + .34 * ring(br.x, STREET) + .1 * ring(br.x, YARD)
    horns = tone(horns, [(20, -30), (60, -5), (110, 0), (260, -3), (520, 0), (1100, 1), (2700, -2), (6000, -1), (14000, -6)])
    horns = squeeze(horns, -16, 2.0, .02, .25, 1.0)
    return dict(boss_steps=steps, boss_low=low, boss_metal=metal, boss_brass=horns)


# ---------------------------------------------------------------- calm and title

CALM = ['Dm9', 'G', 'Bbmaj7', 'Fmaj7', 'Dm9', 'G', 'Bbmaj7', 'A7sus', 'Gm9', 'C', 'Fmaj7', 'Bbmaj7', 'Dm9', 'G', 'Gm9', 'A7sus']      # two bars each


def voicing(name, k):
    """Close voices that move little from chord to chord."""
    return {
        'Dm9': ['D3', 'F3', 'A3', 'C4', 'E4'], 'G': ['D3', 'G3', 'B3', 'D4', 'G4'], 'Bbmaj7': ['Bb2', 'F3', 'A3', 'D4', 'F4'],
        'Fmaj7': ['C3', 'F3', 'A3', 'C4', 'E4'], 'A7sus': ['A2', 'E3', 'G3', 'D4', 'E4'], 'Gm9': ['G2', 'D3', 'Bb3', 'D4', 'A4'],
        'C': ['C3', 'G3', 'C4', 'E4', 'G4'], 'Dadd9': ['D3', 'A3', 'D4', 'E4', 'F#4'],
    }[name]


def calm():
    bars = 32
    pa, pu = Tape(bars), Tape(bars)
    pa_far, pu_far = Tape(bars), Tape(bars)
    r = rng('calm')
    for i, ch in enumerate(CALM):
        b = i * 2
        pa.step(pad(voicing(ch, i), 31 * STEP, .62, i, 1.3, 2.4, 820 + 260 * (i % 4 == 1)), b, 0, .46 if b in (4, 12, 20, 24) else .56)
        lo = root(ch, 2)
        if lo > midi('A2'):
            lo -= 12
        # a soft bass: two long notes, a pick-up
        for s, d, v in ((0, 11, .6), (14, 2, .4), (16, 10, .55)):
            pa.step(bass(lo if s != 14 else lo + 7, d * STEP, v, .16, i % 4), b + s // 16, s % 16, .30)
        if i % 4 in (1, 3):
            pa.step(bowed(voicing(ch, i)[-1], 28 * STEP, .5, i, 1.6, 2.2, .7), b, 2, .20)
    # the tune on a cable, twice, with a long echo; and once only its first half
    for b0, part, g in ((4, CALL, .80), (12, ASK, .74), (20, CALL[:3], .68), (24, CLOSE, .74)):
        for s, d, n in part:
            x = cable(n, d * STEP, .72, .4, s % 4, 3.2)
            pa.step(x, b0, s, g, -.15)
            pa.step(beam(n, .5, s % 4, 1.8, .5), b0, s, g * .22, .2)
            for e in range(1, 5):                                          # echoes on dotted eighths
                pa_far.step(x, b0, s + 6 * e, g * .5 * .62 ** e, (-1) ** e * .6)
    # the site far away
    for b, s, n, v in ((1, 8, 'D4', .5), (3, 14, 'A3', .4), (6, 11, 'G4', .35), (9, 8, 'D4', .5), (11, 6, 'F4', .35), (15, 3, 'A3', .5), (17, 8, 'D4', .45),
                       (19, 14, 'C4', .35), (22, 11, 'A3', .4), (25, 6, 'G4', .4), (29, 8, 'D4', .5), (31, 3, 'A3', .4)):
        pa_far.step(beam(n, v, b % 5, 2.0), b, s, .34, r.uniform(-.8, .8))
    for b in (0, 8, 16, 24):
        pa_far.step(drum(55.0, .8, b, .9), b, 0, .42)

    # the walking layer, comes in when you move
    pats = ['5..3..4.2..4..3.', '5..3..4....4..2.', '5..3..4.2..4.23.', '5.....4.3..4....']
    for b in range(bars):
        ch = CALM[b // 2]
        for s, v in hits(pats[b % 4]):
            pu.step(tick(int(r.integers(0, 24)), round(v, 2), .72), b, s, .26, .35 if s % 2 else -.35, r.normal() * .003)
        for s in ((4, 12) if b % 4 != 3 else (4, 11, 14)):
            pu.step(gravel(int(r.integers(0, 9)), .8, .15), b, s, .42, .1, .004)
        pu.step(pile(.7, b % 5), b, 0, .40)
        pu.step(pile(.5, b % 5), b, 6 if b % 2 == 0 else 10, .34)
        if b % 4 == 3:
            pu.step(drum(73.4, .6, b, .4), b, 14, .36, .3)
        notes = [midi(x) for x in voicing(ch, 0)[1:]]
        for s, i, v in ((0, 0, .6), (3, 2, .45), (6, 1, .5), (8, 3, .5), (11, 2, .5), (14, 1, .4)):
            if (b % 4 == 3 and s > 8) or r.uniform() < .08:
                continue
            x = cable(notes[i], 1.8 * STEP, round(v * r.uniform(.8, 1), 2), .55, i, 1.0)
            pu.step(x, b, s, .30, [-.5, .5, -.2, .3][i], r.normal() * .003)
            pu_far.step(x, b, s + 6, .12, [.5, -.5, .4, -.3][i])
    base = pa.x + .40 * ring(pa.x + pa_far.x * 1.2, STREET) + .5 * pa_far.x
    base = tone(base, [(20, -30), (40, -10), (90, -1), (220, -4), (400, -2), (900, 0), (2800, -1), (7000, 0), (15000, -4)])
    walk = pu.x + .25 * ring(pu.x + pu_far.x, YARD) + .22 * ring(pu.x + pu_far.x, STREET)
    walk = tone(walk, [(20, -30), (40, -9), (90, -2), (240, -3), (420, -2), (1000, 0), (2800, -2), (6000, -1), (15000, -4)])
    return dict(calm_pad=base, calm_walk=walk)


def title():
    bars = 32
    a, far = Tape(bars), Tape(bars)
    tch = ['Dm9', 'Bbmaj7', 'Fmaj7', ('Gm9', 'A7sus'), 'Dm9', 'Bbmaj7', 'C', 'Dm9']          # two bars each, twice round
    for i in range(16):
        ch = tch[i % 8]
        v = .42 if i < 8 else .62
        if isinstance(ch, tuple):
            for q in (0, 1):
                a.step(pad(voicing(ch[q], i), 15.5 * STEP, v, 40 + i + 20 * q, .9, 1.6, 640 if i < 8 else 980), i * 2 + q, 0, .62)
            ch = ch[0]
        else:
            a.step(pad(voicing(ch, i), 31 * STEP, v, 40 + i, 1.6, 2.6, 640 if i < 8 else 980), i * 2, 0, .62)
        if i >= 8 or i % 2 == 0:
            lo = root(ch, 2)
            if lo > midi('A2'):
                lo -= 12
            a.step(bass(lo, 26 * STEP, .55, .12, i % 4), i * 2, 0, .28)
    slow1 = stretch(CALL, 2) + move(stretch(ASK, 2), 64) + move(stretch(CALL, 2), 128) + move(stretch(CLOSE, 2), 192)
    # first the tune bare: a bow on steel, and a hammer far off doubling the long notes
    for s, d, n in slow1:
        a.step(bowed(n, d * STEP * .97, .8, s % 9, .16 if d > 4 else .06, .8, .6), 0, s, .44)
        if d >= 8:
            far.step(beam(midi(n), .7, s % 5, 2.6), 0, s, .24, .4 if s % 8 else -.4)
    # then the brass takes it, the bow an octave up
    for s, d, n in slow1:
        for o, g in ((0, .8), (-1, 1.0)):
            a.step(brass(midi(n) + 12 * o, d * STEP * .96, .6, s % 7 + o, .16, .35, 0, .6, .4), 16, s, .34 * g)
        a.step(bowed(midi(n) + 12, d * STEP * .97, .5, s % 9 + 20, .3, .9, .5), 16, s, .20)
    for b in range(0, bars, 2):
        far.step(giant_step(b % 3, .7) if b % 8 == 0 else drum(55.0, .8, b, .9), b, 0, .42 if b < 16 else .55)
        if b >= 16 and b % 4 == 2:
            far.step(drum(65.4, .6, b, .6), b, 12, .4, .2)
            far.step(drum(73.4, .7, b, .6), b, 14, .4, -.2)
    for b, s, n in ((3, 8, 'A3'), (7, 6, 'D4'), (11, 8, 'A3'), (15, 3, 'D4'), (15, 6, 'A4')):
        far.step(beam(n, .6, b, 2.4), b, s, .22, .6)
    a.step(rise(16 * STEP, 'title'), 15, 0, .16)
    x = a.x * .9 + .46 * ring(a.x * .8 + far.x, STREET) + .45 * far.x + .2 * ring(far.x, YARD)
    x = tone(x, [(20, -30), (36, -9), (80, -1), (220, -2), (400, -1.5), (900, 0), (2800, -1.5), (7000, 0), (15000, -4)])
    return dict(title=squeeze(x, -18, 1.8, .03, .3, 1.0))


# ---------------------------------------------------------------- endings and signals (these do not loop)

def shot(bars, tail=3.0):
    return Tape(samples=int(bars * BAR + tail * SR), wrap=False)


def finish_shot(dry, far=None, wet=.35, yard=.2, end=1.2):
    from kit import reverb_once
    n = dry.n
    src = dry.x if far is None else dry.x + far.x
    y = dry.x + wet * reverb_once(src, STREET)[:, :n] + yard * reverb_once(src, YARD)[:, :n]
    if far is not None:
        y += .5 * far.x
    k = int(end * SR)
    y[:, -k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 1.5
    return y


def blow_to(t, part, bar, octs, gain, vel, dark=0.0, growl=0.0, vib=.5, rel=.3):
    for s, d, n in part:
        for o, g in octs:
            t.step(brass(midi(n) + 12 * o, d * STEP * .94, vel, s % 7 + o, .05 if d < 4 else .08, dark, growl, vib if d >= 6 else 0, rel), bar, s, gain * g)


def win():
    t = shot(5, 1.4)
    major = [(0, 6, 'D4'), (6, 6, 'A4'), (12, 4, 'B4'), (16, 6, 'D5'), (22, 2, 'E5'), (24, 40, 'F#5')]
    blow_to(t, major, 0, [(0, .9), (-1, 1.0)], .36, .95)
    for b, names, d in ((0, ['D3', 'F#3', 'A3'], 12), (0.75, ['G2', 'B3', 'D4'], 4), (1, ['B2', 'F#3', 'D4'], 6), (1.375, ['A2', 'C#4', 'E4'], 2), (1.5, ['D2', 'A2', 'D3', 'F#3', 'A3', 'D4'], 40)):
        for n in names:
            t.add(brass(n, d * STEP * .95, .7, midi(n) % 5, .09, .25, 0, .4, .6), b * BAR, .22)
    for s in (0, 6, 12, 16, 22):
        t.step(pile(1.0, s % 5, True), 0, s, .7)
        t.step(drum(73.4, .9, s, .5), 0, s, .5)
    for s in (24, 30, 36, 40, 44, 46, 48):
        t.step(drum([65.4, 73.4, 82.4][s % 3], .8 if s < 40 else .6, s, .5), 0, s, .5, (s - 34) / 14)
    t.step(giant_step(1, 1.0), 1, 8, .6)
    t.step(dropped_steel(31), 1, 8, .7, .2)
    t.step(dropped_steel(32), 3, 0, .4, -.3)
    for i, n in enumerate(('D4', 'A4', 'D5', 'E5', 'F#5', 'A5', 'D6')):
        t.step(cable(n, .4, .8, .3, i, 2.6), 2, i * 2, .36, (-1) ** i * .5)
        t.step(beam(n, .7, i, 2.2), 2, i * 2, .14, (-1) ** i * -.4)
    t.step(pad(['D3', 'A3', 'D4', 'E4', 'F#4'], 40 * STEP, .7, 91, .8, 2.6, 1100), 1, 8, .6)
    return dict(win=finish_shot(t, end=2.4))


def lose():
    t = shot(3.5, 3.0)
    fall = [(0, 6, 'D4'), (6, 6, 'A3'), (12, 4, 'G3'), (16, 8, 'F3'), (24, 4, 'Eb3'), (28, 24, 'D3')]
    blow_to(t, fall, 0, [(0, .9), (-1, 1.0)], .36, .7, .35, .2)
    for s in (0, 12, 28):
        t.step(giant_step(s % 3, 1.0 if s else .8), 0, s, .55)
    for n in ('D3', 'F3', 'Ab3', 'C4'):
        t.step(bowed(n, 26 * STEP, .6, 7, .4, 1.6, 1.0), 1, 12, .26)
    t.step(beam('D3', .8, 3, 2.6), 1, 12, .4, .2)
    t.step(beam('Eb4', .6, 4, 2.6), 1, 15, .22, -.4)
    y = finish_shot(t, end=2.2)
    # the power goes: the last seconds run down in pitch
    n = y.shape[1]
    a = int(1.75 * BAR)
    k = n - a
    x = np.arange(k) / k
    pos = a + np.cumsum(1.0 - 0.42 * np.clip((x - .12) / .7, 0, 1) ** 1.6)
    z = y.copy()
    for c in range(2):
        z[c, a:] = np.interp(np.minimum(pos, n - 1), np.arange(n), y[c])
    m = int(1.2 * SR)
    z[:, -m:] *= np.linspace(1, 0, m) ** 1.5
    return dict(lose=z)


def signals():
    out = {}
    t = shot(.5, 1.4)                                             # a new task: two taps and an open fifth
    for s, n, g in ((0, 'D4', .5), (3, 'A4', .55)):
        t.step(cable(n, .35, .8, .3, s, 2.0), 0, s, .55 * g * 2, -.2 + s * .1)
        t.step(beam(n, .7, s, 1.2), 0, s, .26, .2)
    t.step(tick(3, .9), 0, 0, .3)
    out['task_new'] = finish_shot(t, wet=.3, end=.8)
    t = shot(1, 1.8)                                              # done: the end of the tune, F C D, and the light comes on
    for s, d, n in ((0, 4, 'F4'), (4, 2, 'C4'), (6, 8, 'D4')):
        t.step(cable(n, d * STEP, .85, .3, s, 2.2), 0, s, .6, -.1)
        t.step(beam(midi(n) + 12, .7, s, 1.5), 0, s, .2, .3)
        t.step(brass(midi(n) - 12, d * STEP, .6, s, .06, .3, 0, 0, .4), 0, s, .30)
    for n in ('A3', 'D4', 'F#4', 'A4'):
        t.step(brass(n, 9 * STEP, .5, 4, .1, .35, 0, .3, .6), 0, 6, .14)
    t.step(pile(.9, 2, True), 0, 6, .5)
    t.step(drum(73.4, .8, 2, .5), 0, 6, .4)
    out['task_done'] = finish_shot(t, wet=.3, end=1.0)
    t = shot(1.5, 1.8)                                            # they are coming: pile, pile, slab and a low call
    for s, v in ((0, 1.0), (3, .8), (6, 1.0)):
        t.step(pile(v, s % 5, s == 6), 0, s, .75)
        t.step(drum(65.4, v, s, .5), 0, s, .5)
    t.step(slab(1.0, 2), 0, 8, .5)
    t.step(beam('D3', 1.0, 1, 1.8), 0, 8, .4, .3)
    blow_to(t, [(0, 6, 'D3'), (6, 14, 'A3')], 0, [(0, 1.0), (-1, .9)], .42, .95, .05, .2)
    t.step(dropped_steel(40, .8), 0, 8, .4, -.2)
    out['wave_start'] = finish_shot(t, wet=.32, end=1.0)
    t = shot(3, 3.0)                                              # the Landlord
    t.step(giant_step(0, 1.0), 0, 0, .75)
    t.step(horn(('D2', 'A2'), 15 * STEP, 1.0, 3), 0, 2, .75)
    t.step(giant_step(1, 1.0), 1, 4, .75)
    t.step(dropped_steel(41), 1, 4, .5, .2)
    t.step(horn(('Eb2', 'Bb2'), 10 * STEP, 1.0, 4), 1, 6, .7)
    t.step(giant_step(2, 1.0), 2, 4, .8)
    blow_to(t, [(36, 14, 'D3')], 0, [(0, 1.0), (-1, 1.0), (-.0, .5)], .4, 1.0, .05, .4)
    for s, f in ((26, 98.), (28, 87.3), (30, 73.4), (32, 73.4), (33, 73.4), (34, 65.4), (35, 58.3)):
        t.step(drum(f, .6 + (s - 26) * .04, s, .45), 0, s, .5, (s - 31) / 8)
    out['boss_start'] = finish_shot(t, wet=.4, end=1.8)
    return out


ALL = dict(fight=fight, boss=boss, calm=calm, title=title, win=win, lose=lose, signals=signals)
