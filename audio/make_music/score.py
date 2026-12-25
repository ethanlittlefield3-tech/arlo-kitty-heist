"""What is played: the tune, the chords and the rhythm of the site.

The tune is six notes, D A G F C D, in the rhythm long long short, long short long (3+3+2 twice).
It is hammered on steel, plucked on a cable, bowed, and blown; every mood has it."""

# (start in sixteenths, length in sixteenths, note)
CALL = [(0, 6, 'D4'), (6, 6, 'A4'), (12, 4, 'G4'), (16, 6, 'F4'), (22, 2, 'C4'), (24, 8, 'D4')]
ASK = [(0, 6, 'D4'), (6, 6, 'A4'), (12, 4, 'C5'), (16, 6, 'Bb4'), (22, 2, 'G4'), (24, 8, 'A4')]
CLOSE = [(0, 6, 'E4'), (6, 6, 'F4'), (12, 4, 'G4'), (16, 4, 'F4'), (20, 2, 'E4'), (22, 10, 'D4')]


def move(part, by):
    return [(s + by, d, n) for s, d, n in part]


def stretch(part, k):
    return [(s * k, d * k, n) for s, d, n in part]


THEME = CALL + move(ASK, 32) + move(CALL, 64) + move(CLOSE, 96)              # eight bars

CHORD = {
    'Dm': ['D', 'F', 'A'], 'Dm9': ['D', 'F', 'A', 'C', 'E'], 'Bb': ['Bb', 'D', 'F'], 'Bbmaj7': ['Bb', 'D', 'F', 'A'],
    'F': ['F', 'A', 'C'], 'Fmaj7': ['F', 'A', 'C', 'E'], 'Gm': ['G', 'Bb', 'D'], 'Gm9': ['G', 'Bb', 'D', 'F', 'A'],
    'G': ['G', 'B', 'D'], 'C': ['C', 'E', 'G'], 'Csus': ['C', 'F', 'G'], 'A': ['A', 'C#', 'E'], 'Asus': ['A', 'D', 'E'],
    'A7sus': ['A', 'D', 'E', 'G'], 'Eb': ['Eb', 'G', 'Bb'], 'D5': ['D', 'A'], 'D': ['D', 'F#', 'A'], 'Dadd9': ['D', 'F#', 'A', 'E'],
}

THEME_CHORDS = ['Dm', 'Bb', 'F', ('Gm', 'A'), 'Dm', 'Bb', 'C', 'Dm']          # one a bar; a pair splits the bar


def hits(pattern):
    """'9..5' -> [(0, 1.0), (3, 0.6)]"""
    return [(i, (int(c) + 1) / 10) for i, c in enumerate(pattern) if c not in '. ']


# the site's groove: K pile driver, S slab. A letter is one bar.
GROOVE = {
    'a': dict(K='9.....8...7.....', S='....9..1....9...'),
    'b': dict(K='9..5..8...7..4..', S='....9.......9.1.'),
    'c': dict(K='9.....8...7.....', S='....9......5..7.'),        # the slab trips over the bar
    'e': dict(K='9.....8.8.......', S='....9.......9..3'),
    'f': dict(K='9..6..9.........', S='....9...........'),        # bar of a drum fill
    'x': dict(K='9.....9.........', S='....9...........'),        # everything stops; a beam rings
    'h': dict(K='9..........5..6.', S='........9.......'),        # half time
    'i': dict(K='9.....6....5....', S='........9.....2.'),
}
