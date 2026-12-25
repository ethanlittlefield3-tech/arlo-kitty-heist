"""Menus: concrete and steel, like the title they stand in. Short, dry, and never the same twice where they come often."""
import numpy as np
from dsp import *
from maker import sound
from breaking import ROCK, boom, close, gone, norm, rain
from exo import CATCH, LOWS, TIN
from real import CLANG, DEEP, IRON, STONE, big, dense, felt, pick, rec


def bell(t, f, long=0.5):
    """A small steel bar: a clear tone that does not ask for attention."""
    return norm(modes(t, [f, f * 1.003, f * 2.756, f * 5.40], [long, long, long * 0.35, long * 0.12], [1.0, 0.6, 0.22, 0.08]))


@sound("ui/move", n=6, lufs=-28, push=3)
def move(i):
    """A chip off the wall."""
    t = 0.09
    return close(mix((gone(hp(rec(pick(["metal_01", "tools_01", "key_open_02"], i), 1.8 + 0.12 * i), 500), 0.035), 0), (knock(0.06, 520, 330, 0.004, 0.025), -6)), t)


@sound("ui/pick", n=3, lufs=-20, push=5)
def pick_(i):
    """A bolt goes home in stone."""
    t = 0.5
    y = mix((gone(dense(rec(pick(IRON, i), 1.0), 6), 0.16, 0.005), 0), (gone(rec(pick(CATCH, i), 0.75), 0.08), -2, 0.028), (knock(0.25, 240, 98, 0.012, 0.1), -1), (slap(0.06, 1500, 9000, 0.02), -7),
            (bell(t, 293.7, 0.34), -9, 0.004), (bell(t, 440.0, 0.30), -11, 0.004))
    return drive(close(y, t, 0.4), 4)


@sound("ui/back", n=3, lufs=-22, push=4)
def back_(i):
    """And out again."""
    t = 0.36
    y = mix((gone(rec(pick(CATCH, i + 1), 0.85), 0.07), 0), (gone(dense(rec(pick(IRON, i + 2), 1.25), 5), 0.12, 0.004), -3, 0.045), (knock(0.2, 200, 82, 0.012, 0.08), -3, 0.045), (bell(t, 220.0, 0.24), -11, 0.045))
    return drive(close(y, t, 0.4), 3)


@sound("ui/slide", n=6, lufs=-30, push=2)
def slide(i):
    """One tooth of a ratchet."""
    return close(mix((gone(hp(rec(pick(["switch_02", "tools_01"], i), 2.0 + 0.1 * i), 700), 0.02), 0), (knock(0.04, 700, 480, 0.003, 0.015), -9)), 0.05)


@sound("ui/start", n=1, lufs=-15, push=6)
def start(i):
    """It begins: one blow, and a chord of steel that stands behind it."""
    t = 2.6
    y = mix((boom(0, 2.2, 1.4, 0.7), -9), (gone(dense(big(IRON[0], ((0.40, 2), (0.66, 0))), 9), 0.7, 0.03), 0), (gone(dense(rec(DEEP[1], 0.42), 9), 0.8, 0.04), 0), (gone(dense(big(ROCK[0], ((0.4, 0), (0.8, -2))), 9), 0.6, 0.03), -2), (slap(0.2, 700, 9000, 0.05), -5),
            (bell(t, 146.8, 2.2), -7), (bell(t, 220.0, 1.9), -9), (bell(t, 293.7, 1.6), -11), (bell(t, 440.0, 1.2), -15),
            (norm(rain(1.4, STONE, env(1.4, (0, 0), (0.1, 26), (1.4, 0)), (0.5, 1.3))) * env(1.4, (0, 1), (1.4, 0.1)), -13, 0.06))
    return drive(felt(close(in_room(y, "street", -18), t, 0.5), -5, -5), 4)


@sound("ui/say", n=3, lufs=-26, push=3)
def say(i):
    """A radio opens: a key, a breath of noise."""
    t = 0.17
    y = mix((gone(rec("switch_02", 1.35 + 0.1 * i), 0.04), 0), (norm(bp(white(0.11), 1100, 3400, 2)) * env(0.11, (0, 0), (0.006, 1), (0.07, 0.6), (0.11, 0)), -7, 0.014), (gone(rec("switch_02", 1.7), 0.03), -7, 0.115))
    return close(y, t)
