"""Makes the model of the phone cover.

    python cover.py ../../assets/models

It is a cover for no particular phone. Sizes are in centimetres here and metres in
the file, chosen to look right on screen. They are not measured from a real phone, so
nothing can be cut or printed by them.

The outside is one sheet that is bent round the edges. It is meshed flat, and its flat
shape is its texture map, so that a print runs over the edge without a break.
"""
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import Delaunay

from garments import cross2, export, inside

VERSION = 1
WIDE, HIGH, DEEP = 7.5, 15.2, 1.05  # outside
CORNER, EDGE, THICK = 1.25, 0.38, 0.16

# The opening for the cameras, at the top left as seen from outside.
CAMERA = dict(x=-1.66, y=5.5, w=2.9, h=2.9, r=0.8)
LIP, LIP_WIDE = 0.10, 0.22

BEND = EDGE * math.pi / 2
REACH = BEND + DEEP - EDGE  # from where the edge starts to bend, to the rim


def rounded(x, y, w, h, r, step):
    """Points round a rectangle with round corners, counter-clockwise, and their outward directions."""
    p, n = [], []
    for k, (cx, cy) in enumerate([(w / 2 - r, h / 2 - r), (r - w / 2, h / 2 - r), (r - w / 2, r - h / 2), (w / 2 - r, r - h / 2)]):
        arc = max(6, round(r * math.pi / 2 / step))
        for a in np.linspace(k, k + 1, arc + 1) * math.pi / 2:
            n.append((math.cos(a), math.sin(a)))
            p.append((x + cx + r * n[-1][0], y + cy + r * n[-1][1]))
        run = (h if k % 2 else w) - 2 * r
        d = np.array([(-1, 0), (0, -1), (1, 0), (0, 1)][k], float)
        m = max(1, round(run / step))
        for i in range(1, m):
            p.append(tuple(np.array(p[-1]) + d * run / m))
            n.append(n[-1])
    return np.array(p), np.array(n)


def outline_distance(q, w, h, r, x=0.0, y=0.0):
    """How far `q` is outside a rectangle with round corners, and the way out."""
    c = q - [x, y]
    core = np.clip(c, [r - w / 2, r - h / 2], [w / 2 - r, h / 2 - r])
    d = c - core
    long = np.linalg.norm(d, axis=1)
    return long - r, d / (long[:, None] + 1e-9)


def slot(middle, long, wide):
    """An opening in the lower wall, as a rounded shape on the flat sheet."""
    y = -(HIGH / 2 - EDGE) - BEND - middle
    return dict(x=0.0, y=y, w=long, h=wide, r=wide / 2 - 1e-3)


PORT = slot(0.34, 1.35, 0.42)
# Keys that stand out a little: the side, the height of the middle and the length.
KEYS = [(-1, 3.35, 1.1), (-1, 1.95, 1.1), (1, 2.7, 1.6)]


def bend(q):
    """The place of the flat points `q` on the cover."""
    w, h, r = WIDE - 2 * EDGE, HIGH - 2 * EDGE, CORNER - EDGE
    s, out = outline_distance(q, w, h, r)
    s = np.maximum(s, 0)
    turn = np.minimum(s / EDGE, math.pi / 2)
    far, drop = EDGE * np.sin(turn), EDGE * (1 - np.cos(turn)) + np.maximum(s - BEND, 0)
    # The rim round the cameras, which keeps the glass off the table.
    d = outline_distance(q, **{k: CAMERA[k] for k in 'whrxy'})[0]
    lip = LIP * np.clip((LIP_WIDE + 0.12 - d) / 0.12, 0, 1)
    for side, y, long in KEYS:
        on = (q[:, 0] * side > 0) & (np.abs(out[:, 0]) > 0.99)
        a = np.maximum(np.abs(q[:, 1] - y) - long / 2, 0)
        b = np.maximum(np.abs(s - BEND - 0.2) - 0.09, 0)
        far += on * 0.07 * np.clip(1.4 - np.hypot(a, b) / 0.09, 0, 1)
    base = q - out * s[:, None]
    return np.c_[base + out * far[:, None], lip - drop]


class Sheet:
    """What `export` needs to know of a draped garment, for a stiff sheet."""

    def __init__(self, flat, tri, x):
        self.flat, self.tri, self.x = flat, tri, x
        self.pieces, self.start, self.weld = {'front': self}, {'front': 0}, np.arange(len(flat))

    def normals(self):
        t, n = self.x[self.tri], np.zeros_like(self.x)
        f = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        for k in range(3):
            np.add.at(n, self.tri[:, k], f)
        return n / np.linalg.norm(n, axis=1, keepdims=True)


def cover():
    points, step = [], 0.2
    # Rings along the edge, where the sheet bends.
    ring, out = rounded(0, 0, WIDE - 2 * EDGE, HIGH - 2 * EDGE, CORNER - EDGE, 0.16)
    offsets = [*np.linspace(0, BEND, 6), *np.linspace(BEND, REACH, 6)[1:]]
    points += [ring + out * s for s in offsets]
    holes = []
    for hole, rings in ((CAMERA, (0, 0.05, 0.12, LIP_WIDE, LIP_WIDE + 0.04, LIP_WIDE + 0.08, LIP_WIDE + 0.12)), (PORT, (0, 0.05))):
        p, n = rounded(hole['x'], hole['y'], hole['w'], hole['h'], hole['r'], 0.12)
        holes.append(p)
        points += [p + n * s for s in rings]
    # An even net between them.
    g = np.array([((i + 0.5 * (j % 2)) * 0.4, j * 0.4 * math.sqrt(0.75)) for j in range(-22, 23) for i in range(-10, 11)])
    free = outline_distance(g, WIDE - 2 * EDGE, HIGH - 2 * EDGE, CORNER - EDGE)[0] < -step
    free &= outline_distance(g, **{k: CAMERA[k] for k in 'whrxy'})[0] > LIP_WIDE + 0.12 + step
    points.append(g[free])
    # The rings of the wall must not run through the opening for the plug.
    flat = np.vstack(points)
    near = outline_distance(flat, **{k: PORT[k] for k in 'whrxy'})[0]
    own = np.zeros(len(flat), bool)
    count = [len(p) for p in points]
    first = sum(count[:-3])
    own[first:first + count[-3] + count[-2]] = True
    flat = flat[own | (near > 0.09)]
    tri = Delaunay(flat).simplices
    middle = flat[tri].mean(1)
    keep = inside(middle, points[len(offsets) - 1])
    for hole in holes:
        keep &= ~inside(middle, hole)
    p = flat[tri]
    area = cross2(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    tri[area < 0] = tri[area < 0][:, ::-1]
    tri = tri[keep & (np.abs(area) > 1e-6)]
    used, tri = np.unique(tri, return_inverse=True)
    flat = flat[used]
    return Sheet(flat, tri.reshape(-1, 3), bend(flat))


if __name__ == '__main__':
    export(cover(), Path(sys.argv[1]) / 'phone_cover.glb', VERSION, thick=THICK)
