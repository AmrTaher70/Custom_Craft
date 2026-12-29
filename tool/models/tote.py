"""Makes the model of the tote bag, with the cloth tools of garments.py.

    python tote.py ../../assets/models

Sizes are in centimetres here and metres in the file. They are chosen to look
right on screen. They are not real product measurements.
"""
import sys
from pathlib import Path

import numpy as np

from garments import Garment, Piece, bezier, export, line, seg

VERSION = 1
HALF, HIGH = 19.0, 42.0

# What is inside: height, half width, half depth, centre z. Below the first height
# there is nothing: the tools would go on for ever, so that goes far to the side.
FILLING = [
    (0.6, 0.1, 0.1, 500), (0.7, 17.6, 0.4, 0), (4, 17.8, 2.2, 0), (14, 17.4, 3.5, 0), (26, 17.5, 3.3, 0),
    (36, 17.9, 2.3, 0), (42, 18.2, 1.5, 0)]


# The cloth tools expect at least one. This one is far below the bag.
NO_LIMBS = [[0, -99, 0, 0, -100, 0, 1, 1, 0.1]]


def side(name, h, facing):
    """The front or the back. The back is drawn as seen from behind."""
    r = line((HALF, 0), (HALF, HIGH))
    l = line((-HALF, HIGH), (-HALF, 0))
    b, t = line((-HALF, 0), (HALF, 0)), line((HALF, HIGH), (-HALF, HIGH))
    filling = np.array(FILLING)

    def place(q):
        turn = q[:, 0] / HALF * np.pi / 2
        a, d = (np.interp(q[:, 1], filling[:, 0], filling[:, k]) for k in (1, 2))
        return np.c_[facing * a * np.sin(turn), q[:, 1], facing * d * np.cos(turn)]

    return Piece(name, {k: (c, seg(c, h)) for k, c in dict(bottom=b, right=r, top=t, left=l).items()}, h, place)


def handle(name, h, width=2.6, apart=8.0, sewn=5.0, rise=27.0):
    """A band that goes up from the bag, round and down again, and its middle line."""
    low, high = HIGH - sewn, HIGH + rise
    up = bezier((-apart, low), (-apart, HIGH + rise * 0.62), (-apart * 0.8, high), (0, high), 120)
    path = np.vstack([up, (up * [-1, 1])[::-1][1:]])
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    total = along[-1]
    # Seen from outside, the path runs to the right, and up in the piece is outwards.
    n = seg(line((0, 0), (total, 0)), h)
    piece = Piece(name, {
        'low': (line((0, 0), (total, 0)), n), 'end': (line((total, 0), (total, width)), 2),
        'high': (line((total, width), (0, width)), n), 'start': (line((0, width), (0, 0)), 2)}, h, None)

    def at(q):
        p = np.c_[np.interp(q[:, 0], along, path[:, 0]), np.interp(q[:, 0], along, path[:, 1])]
        step = 0.2
        ahead, behind = np.clip(q[:, 0] + step, 0, total), np.clip(q[:, 0] - step, 0, total)
        t = np.c_[np.interp(ahead, along, path[:, 0]) - np.interp(behind, along, path[:, 0]),
                  np.interp(ahead, along, path[:, 1]) - np.interp(behind, along, path[:, 1])]
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        return p + np.c_[-t[:, 1], t[:, 0]] * (q[:, 1] - width / 2)[:, None]

    piece.at = at
    piece.place = lambda q: np.c_[at(q), np.zeros(len(q))]
    return piece


def tote(h=1.25):
    seams = [(('front', 'right'), ('back', 'left'), True), (('front', 'left'), ('back', 'right'), True),
             (('front', 'bottom'), ('back', 'bottom'), True)]
    bag = Garment([side('front', h, 1), side('back', h, -1)], seams, NO_LIMBS, FILLING)
    bag.drape(steps=160, gravity=0, gap=0.25)
    # The seams run straight. The simulation leaves small steps in them.
    for edge in ('left', 'bottom', 'right'):
        ids = bag.weld[bag.ids('front', edge)]
        for _ in range(30):
            bag.x[ids[1:-1]] = (bag.x[ids[:-2]] + 2 * bag.x[ids[1:-1]] + bag.x[ids[2:]]) / 4

    straps = [handle('strap_f', h), handle('strap_b', h)]
    whole = Garment([side('front', h, 1), side('back', h, -1), *straps], seams, NO_LIMBS, FILLING)
    for name, piece in bag.pieces.items():
        a, b = bag.start[name], whole.start[name]
        n = len(piece.flat)
        whole.x[whole.weld[b:b + n]] = bag.x[bag.weld[a:a + n]]
    for piece, name, facing in zip(straps, ('front', 'back'), (1, -1)):
        q = piece.at(piece.flat)
        on, normal = bag.on_surface(name, np.c_[q[:, 0], np.minimum(q[:, 1], HIGH - 0.1)])
        # Sewn to the cloth at first. Further up it goes back to its own shape.
        above = np.maximum(q[:, 1] - HIGH, 0)
        free = np.clip(above / 27, 0, 1)[:, None]
        x = (on + normal * 0.35) * (1 - free) + np.c_[facing * q[:, 0], np.full((len(q), 1), HIGH), np.full((len(q), 1), facing * 0.9)] * free
        x[:, 1] += above
        s = whole.start[piece.name]
        whole.x[whole.weld[s:s + len(x)]] = x
    return whole


if __name__ == '__main__':
    export(tote(), Path(sys.argv[1]) / 'tote.glb', VERSION)
