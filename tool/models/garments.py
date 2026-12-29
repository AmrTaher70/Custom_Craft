"""Makes the T-shirt and hoodie models from flat pattern pieces.

The pieces are meshed flat, sewn together, and draped over a simple body shape
with a small cloth simulation. Because every piece starts flat, its flat shape is
also its texture map, so prints keep one scale everywhere and nothing overlaps.

    pip install numpy scipy numba
    python garments.py ../../assets/models

Sizes are in centimetres here and metres in the files. They are chosen to look
right on screen. They are not real product measurements.
"""
import json
import math
import struct
import sys
from pathlib import Path

import numba as nb
import numpy as np
from scipy.spatial import Delaunay

# ---------------------------------------------------------------- pattern pieces


def bezier(p0, p1, p2, p3, n=60):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t**2 * p2 + t**3 * p3


def line(a, b):
    return np.array([a, b], float)


def length(c):
    return np.linalg.norm(np.diff(c, axis=0), axis=1).sum()


def cross2(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def resample(c, n):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    t = np.linspace(0, s[-1], n + 1)
    return np.c_[np.interp(t, s, c[:, 0]), np.interp(t, s, c[:, 1])]


def mirror(c):
    return (c * [-1, 1])[::-1]


def inside(p, poly):
    x, y = p[:, 0], p[:, 1]
    r = np.zeros(len(p), bool)
    a, b = poly, np.roll(poly, -1, axis=0)
    for (x0, y0), (x1, y1) in zip(a, b):
        hit = (y0 > y) != (y1 > y)
        if hit.any():
            r ^= hit & (x < (x1 - x0) * (y - y0) / ((y1 - y0) or 1e-9) + x0)
    return r


class Piece:
    """A flat piece. `edges` go round it counter-clockwise: name -> (curve, segments)."""

    def __init__(self, name, edges, h, place, part=None):
        self.name, self.place, self.part = name, place, part or name
        self.edge = {}
        pts = []
        for key, (curve, n) in edges.items():
            r = resample(curve, n)
            self.edge[key] = list(range(len(pts), len(pts) + n)) + [None]
            pts += list(r[:-1])
        keys = list(self.edge)
        for i, k in enumerate(keys):
            self.edge[k][-1] = self.edge[keys[(i + 1) % len(keys)]][0]
        b = np.array(pts)
        lo, hi = b.min(0), b.max(0)
        # Rows are centred so the piece is meshed the same on its left and right.
        rows = []
        dy = h * math.sqrt(3) / 2
        ny = int((hi[1] - lo[1]) / dy) + 1
        cx = (lo[0] + hi[0]) / 2
        nx = int((hi[0] - lo[0]) / h / 2) + 2
        for j in range(ny + 1):
            off = 0.5 * (j % 2)
            for i in range(-nx, nx + 1):
                rows.append((cx + (i + off) * h, lo[1] + (j + 0.5) * dy))
        g = np.array(rows)
        g = g[inside(g, b)]
        a, c = b, np.roll(b, -1, axis=0)
        ab = c - a
        d = np.full(len(g), 1e9)
        for q, v in zip(a, ab):
            t = np.clip(((g - q) @ v) / (v @ v), 0, 1)
            d = np.minimum(d, np.linalg.norm(g - q - t[:, None] * v, axis=1))
        g = g[d > h * 0.55]
        self.flat = np.vstack([b, g])
        tri = Delaunay(self.flat).simplices
        cen = self.flat[tri].mean(1)
        tri = tri[inside(cen, b)]
        p = self.flat[tri]
        area = cross2(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        tri = tri[np.abs(area) > 1e-3]
        area = area[np.abs(area) > 1e-3]
        tri[area < 0] = tri[area < 0][:, ::-1]
        self.tri = tri


# -------------------------------------------------------------------- body shape


@nb.njit(cache=True)
def capsule(px, py, pz, a, b, ra, rb):
    ab = b - a
    t = ((px - a[0]) * ab[0] + (py - a[1]) * ab[1] + (pz - a[2]) * ab[2]) / (ab @ ab)
    t = min(1.0, max(0.0, t))
    dx, dy, dz = px - a[0] - t * ab[0], py - a[1] - t * ab[1], pz - a[2] - t * ab[2]
    return math.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)


@nb.njit(cache=True)
def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * 0.25


@nb.njit(cache=True)
def body(px, py, pz, caps, torso, head):
    # Torso: an ellipse at every height.
    y = min(max(py, torso[0, 0]), torso[-1, 0])
    a = np.interp(y, torso[:, 0], torso[:, 1])
    b = np.interp(y, torso[:, 0], torso[:, 2])
    cz = np.interp(y, torso[:, 0], torso[:, 3])
    q = math.sqrt((px / a) ** 2 + ((pz - cz) / b) ** 2)
    d = (q - 1) * min(a, b) if q < 1 else (q - 1) * math.sqrt(px * px + (pz - cz) ** 2) / max(q, 1e-6)
    over = py - torso[-1, 0]
    if over > 0:
        d = math.sqrt(max(d, 0.0) ** 2 + over * over) if d > 0 else max(d, over)
    for c in caps:
        d = smin(d, capsule(px, py, pz, c[0:3], c[3:6], c[6], c[7]), c[8])
    if head[3] > 0:
        ex, ey, ez = px / head[3], (py - head[1]) / head[4], (pz - head[2]) / head[5]
        q = math.sqrt(ex * ex + ey * ey + ez * ez)
        d = min(d, (q - 1) * head[3])
    return d


# ------------------------------------------------------------------------- cloth


@nb.njit(cache=True)
def simulate(x, w, e, rest, comp, caps, torso, head, steps, sub, gravity, grip, gap):
    v = np.zeros_like(x)
    dt = 1 / 60 / sub
    lam = np.zeros(len(e))
    for step in range(steps):
        damp = 0.985 if step < steps * 0.7 else 0.95
        for _ in range(sub):
            old = x.copy()
            for i in range(len(x)):
                if w[i] > 0:
                    v[i, 1] -= gravity * dt
                    x[i] += v[i] * dt
            lam[:] = 0
            for k in range(len(e)):
                i, j = e[k, 0], e[k, 1]
                d = x[i] - x[j]
                l = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2) + 1e-9
                c = l - rest[k]
                # Kinks only push apart: cloth folds easily but does not collapse.
                if comp[k] > 1e-5 and c > 0:
                    continue
                al = comp[k] / (dt * dt)
                dl = -c / (w[i] + w[j] + al)
                x[i] += w[i] * dl * d / l
                x[j] -= w[j] * dl * d / l
            for i in range(len(x)):
                p = x[i]
                d = body(p[0], p[1], p[2], caps, torso, head) - gap
                if d < 0:
                    h = 0.05
                    n = np.array([
                        body(p[0] + h, p[1], p[2], caps, torso, head) - body(p[0] - h, p[1], p[2], caps, torso, head),
                        body(p[0], p[1] + h, p[2], caps, torso, head) - body(p[0], p[1] - h, p[2], caps, torso, head),
                        body(p[0], p[1], p[2] + h, caps, torso, head) - body(p[0], p[1], p[2] - h, caps, torso, head)])
                    n /= math.sqrt(n @ n) + 1e-9
                    push = min(-d, 0.6)
                    x[i] += n * push
                    m = x[i] - old[i]
                    t = m - n * (m @ n)
                    tl = math.sqrt(t @ t) + 1e-9
                    x[i] -= t * min(1.0, grip * push / tl + 0.02)
            for i in range(len(x)):
                v[i] = (x[i] - old[i]) / dt * (damp ** (1 / sub))
                s = math.sqrt(v[i] @ v[i])
                if s > 300:
                    v[i] *= 300 / s
    return x


class Garment:
    def __init__(self, pieces, seams, caps, torso, head=(0, 0, 0, 0, 0, 0)):
        self.pieces = {p.name: p for p in pieces}
        self.start = {}
        n = 0
        for p in pieces:
            self.start[p.name] = n
            n += len(p.flat)
        parent = list(range(n))

        def find(i):
            while parent[i] != i:
                parent[i] = parent[parent[i]]
                i = parent[i]
            return i

        for (pa, ea), (pb, eb), flip in seams:
            a = self.ids(pa, ea)
            b = self.ids(pb, eb)
            if flip:
                b = b[::-1]
            assert len(a) == len(b), (pa, ea, len(a), pb, eb, len(b))
            for i, j in zip(a, b):
                parent[find(i)] = find(j)
        root = np.array([find(i) for i in range(n)])
        uniq, self.weld = np.unique(root, return_inverse=True)
        pos = np.zeros((len(uniq), 3))
        cnt = np.zeros(len(uniq))
        edges, rest, comp = {}, [], []
        for p in pieces:
            s = self.start[p.name]
            ids = self.weld[s:s + len(p.flat)]
            np.add.at(pos, ids, p.place(p.flat))
            np.add.at(cnt, ids, 1)
            opp = {}
            for t in p.tri:
                for k in range(3):
                    i, j, o = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
                    opp.setdefault((min(i, j), max(i, j)), []).append(o)
            stretch = getattr(p, 'stretch', (1, 1))
            f = p.flat * stretch
            for (i, j), os in opp.items():
                key = (ids[i], ids[j])
                if key[0] == key[1]:
                    continue
                edges[(min(key), max(key), 0)] = (np.linalg.norm(f[i] - f[j]), 0)
                if len(os) == 2:
                    k2 = (ids[os[0]], ids[os[1]])
                    edges.setdefault((min(k2), max(k2), 1), (np.linalg.norm(f[os[0]] - f[os[1]]) * 0.985, p.stiff if hasattr(p, 'stiff') else 2e-4))
        pos /= cnt[:, None]
        rng = np.random.default_rng(3)
        ks = list(edges)
        rng.shuffle(ks)
        self.e = np.array([k[:2] for k in ks], np.int64)
        self.rest = np.array([edges[tuple(k)][0] for k in ks])
        self.comp = np.array([edges[tuple(k)][1] for k in ks])
        self.x = pos + rng.normal(0, 0.05, pos.shape)
        self.args = (np.array(caps, float), np.array(torso, float), np.array(head, float))

    def ids(self, piece, edge):
        p = self.pieces[piece]
        return [self.start[piece] + i for i in p.edge[edge]]

    def drape(self, steps=260, sub=12, gravity=500, grip=0.6, gap=0.5):
        w = np.ones(len(self.x))
        self.x = simulate(self.x, w, self.e, self.rest, self.comp, *self.args, 60, sub, 0.0, grip, gap)
        self.x = simulate(self.x, w, self.e, self.rest, self.comp, *self.args, steps, sub, gravity, grip, gap)
        # One light smoothing pass takes out single-triangle noise, not the folds.
        for _ in range(2):
            acc, c = np.zeros_like(self.x), np.zeros(len(self.x))
            m = self.comp < 1e-5
            for a, b in ((0, 1), (1, 0)):
                np.add.at(acc, self.e[m, a], self.x[self.e[m, b]])
                np.add.at(c, self.e[m, a], 1)
            self.x = self.x * 0.6 + acc / c[:, None] * 0.4
        l = np.linalg.norm(self.x[self.e[m, 0]] - self.x[self.e[m, 1]], axis=1) / self.rest[m]
        print('stretch p1/p50/p99', np.percentile(l, [1, 50, 99]).round(3), 'min y', self.x[:, 1].min().round(1))

    def straighten(self, ids, rounds=12, closed=False):
        """Takes the small steps out of a seam or an edge that runs through `ids`."""
        ids = list(dict.fromkeys(self.weld[ids]))
        a, b, c = (np.roll(ids, 1), ids, np.roll(ids, -1)) if closed else (ids[:-2], ids[1:-1], ids[2:])
        for _ in range(rounds):
            self.x[b] = (self.x[a] + 2 * self.x[b] + self.x[c]) / 4

    def normals(self):
        n = np.zeros_like(self.x)
        for p in self.pieces.values():
            t = self.weld[self.start[p.name] + p.tri]
            a, b, c = self.x[t[:, 0]], self.x[t[:, 1]], self.x[t[:, 2]]
            f = np.cross(b - a, c - a)
            for k in range(3):
                np.add.at(n, t[:, k], f)
        return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)

    def on_surface(self, piece, q):
        """Position and normal on a draped piece at flat points `q`."""
        p = self.pieces[piece]
        nrm = self.normals()
        t = p.flat[p.tri]
        out, no = [], []
        for pt in q:
            a, b, c = t[:, 0], t[:, 1], t[:, 2]
            d = cross2(b - a, c - a)
            u = cross2(b - pt, c - pt) / d
            v = cross2(c - pt, a - pt) / d
            k = np.argmax(np.minimum(np.minimum(u, v), 1 - u - v))
            bc = np.array([u[k], v[k], 1 - u[k] - v[k]])
            ids = self.weld[self.start[piece] + p.tri[k]]
            out.append(bc @ self.x[ids])
            n = bc @ nrm[ids]
            no.append(n / np.linalg.norm(n))
        return np.array(out), np.array(no)


# -------------------------------------------------------------------- placements


def wrap(front, y0, half, a=25.0, b=17.0, top=52.0, high=74.0):
    s = 1 if front else -1

    def f(q):
        # A back piece is drawn as seen from behind, so its x runs the other way.
        ang = q[:, 0] / half * math.pi / 2
        y = q[:, 1] + y0
        k = np.clip((q[:, 1] - top) / (high - top), 0, 1)
        depth = b * (1 - 0.75 * k)
        return np.c_[s * a * np.sin(ang), y, s * depth * np.cos(ang)]

    return f


def tube(side, joint, direction, half, radius, top, cuff):
    d = np.array(direction, float)
    d[0] *= side
    d /= np.linalg.norm(d)
    fwd = np.array([0, 0, 1.0])
    up = np.cross(fwd, d) * side
    j = np.array(joint, float) * [side, 1, 1]

    def f(q):
        # The piece narrows to the cuff; it has to close round the arm at every height.
        ang = q[:, 0] / np.minimum(half, cuff + (half - cuff) * q[:, 1] / (top - 12.2)) * math.pi
        along = top - q[:, 1]
        return j + along[:, None] * d + radius * (np.cos(ang)[:, None] * up - np.sin(ang)[:, None] * fwd * side)

    return f


def ring(center, a, b, total, rise=1.0, slope=0.0):
    def f(q):
        ang = (q[:, 0] / total) * 2 * math.pi
        return np.c_[center[0] + a * np.sin(ang), center[1] + rise * q[:, 1] - slope * np.cos(ang), center[2] + b * np.cos(ang)]

    return f


def limb_ring(side, center, direction, r, total):
    d = np.array(direction, float)
    d[0] *= side
    d /= np.linalg.norm(d)
    fwd = np.array([0, 0, 1.0])
    up = np.cross(fwd, d) * side
    c = np.array(center, float) * [side, 1, 1]

    def f(q):
        ang = q[:, 0] / total * 2 * math.pi
        return c + -q[:, 1][:, None] * d + r * (np.cos(ang)[:, None] * up - np.sin(ang)[:, None] * fwd * side)

    return f


# ---------------------------------------------------------------------- products


def seg(c, h):
    return max(2, round(length(c) / h))


def bodice(h, half, hem_y, arm_y, tip, neck, drop_f, drop_b, scoop, shape=None):
    """Front and back outlines, counter-clockwise from the bottom left.

    `shape` is the half width at the hem, the half width at the waist, and the
    height of the waist. Without it the sides are straight.
    """
    arm = bezier((half, arm_y), (half - scoop, arm_y + 2.0), (tip[0] - 2.4, arm_y + 8), tip)
    sh = line(tip, neck)
    side = line((half, hem_y), (half, arm_y))
    if shape:
        hem_half, waist, waist_y = shape
        low, high = (waist_y - hem_y) / 2, (arm_y - waist_y) / 2
        side = np.vstack([bezier((hem_half, hem_y), (hem_half, hem_y + low), (waist, waist_y - low), (waist, waist_y)),
                          bezier((waist, waist_y), (waist, waist_y + high), (half, arm_y - high), (half, arm_y))[1:]])
    n = {k: seg(c, h) for k, c in dict(arm=arm, sh=sh, side=side).items()}
    out = []
    for drop in (drop_f, drop_b):
        nk = bezier(neck, (neck[0] - 0.4, neck[1] - drop * 0.72), (neck[0] * 0.55, neck[1] - drop), (0, neck[1] - drop))
        nn = seg(nk, h * 0.8)
        out.append({
            'hem': (line((-side[0][0], hem_y), side[0]), seg(line((-half, 0), (half, 0)), h)),
            'side_r': (side, n['side']),
            'arm_r': (arm, n['arm']),
            'sh_r': (sh, n['sh']),
            'neck_r': (nk, nn),
            'neck_l': (mirror(nk), nn),
            'sh_l': (mirror(sh), n['sh']),
            'arm_l': (mirror(arm), n['arm']),
            'side_l': (mirror(side), n['side']),
        })
    return out, length(arm), n


def sleeve(h, arm_len, n_arm, cuff, total, cap):
    """Flat sleeve, cuff at y = 0. The cap is as long as the two armholes it is sewn to."""
    lo, hi = 10.0, 40.0
    y1 = total - cap

    def half_cap(b):
        return bezier((b, y1), (b * 0.62, y1 + 0.3), (b * 0.52, total), (0, total))

    for _ in range(40):
        b = (lo + hi) / 2
        if length(half_cap(b)) < arm_len * 1.02:
            lo = b
        else:
            hi = b
    c = half_cap(b)
    under = line((cuff, 0), (b, y1))
    ns = seg(under, h)
    nc = 2 * max(6, round(cuff / h))
    return {
        'cuff': (line((-cuff, 0), (cuff, 0)), nc),
        'under_r': (under, ns),
        'cap_r': (c, n_arm),
        'cap_l': (mirror(c), n_arm),
        'under_l': (mirror(under), ns),
    }, b, nc


def band(total, height, parts, h):
    """A strip: `parts` are the segment counts of the pieces its lower edge is sewn to."""
    n = sum(parts)
    e, x = {}, 0.0
    for i, k in enumerate(parts):
        e[f'low{i}'] = (line((x, 0), (x + total * k / n, 0)), k)
        x += total * k / n
    ny = max(2, round(height / h))
    e['end_r'] = (line((total, 0), (total, height)), ny)
    e['high'] = (line((total, height), (0, height)), n)
    e['end_l'] = (line((0, height), (0, 0)), ny)
    return e


TORSO = [  # height, half width, half depth, centre z
    (-30, 17.5, 12.0, 0), (0, 17.5, 12.0, 0), (12, 16.5, 11.5, 0), (25, 15.2, 10.6, 0.3), (40, 17.0, 12.2, 0.4),
    (50, 17.6, 12.4, 0.2), (58, 16.8, 10.5, -0.6), (64, 14, 7.5, -1.4)]


# A woman's shape for the fitted cuts.
TORSO_WOMAN = [
    (-30, 16.5, 11.5, 0), (2, 17.0, 11.6, 0), (12, 16.8, 11.4, 0), (22, 14.6, 9.8, 0.1), (31, 12.6, 8.9, 0.3), (40, 13.8, 10.2, 0.9),
    (47, 15.0, 12.0, 1.3), (54, 15.2, 10.8, 0.6), (60, 14.6, 8.8, -0.7), (64, 12.4, 6.8, -1.4)]

# A baby, at twice its size so that the numbers stay close to the others. Below the
# first height there is nothing, see tote.py.
TORSO_BABY = [
    (0.9, 0.1, 0.1, 500), (1.0, 5.0, 6.0, 0), (4, 11.0, 9.0, 0), (9, 15.6, 11.8, -0.3), (16, 17.2, 13.2, 0), (28, 17.4, 14.0, 0.8),
    (40, 16.8, 12.8, 0.6), (50, 16.4, 12.0, 0.2), (58, 15.8, 10.4, -0.4), (64, 13.6, 7.6, -1.0)]


def arms(down, r=5.0, reach=60, full=0.0, wide=17.0):
    d = np.array([math.cos(math.radians(down)), -math.sin(math.radians(down)), 0])
    out = []
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        sh = np.array([wide, 63.8, -0.6])
        el = sh + d * 29
        wr = el + d * (reach - 29)
        # The last number is how softly a limb runs into the rest. The elbow would bulge.
        out += [[*(sh * f), *(el * f), r + 0.6 + full, r - 0.4 + full, 5.0], [*(el * f), *(wr * f), r - 0.4 + full, r - 2.0, 0.1]]
        out.append([*(np.array([3.5, 68.2, -1.6]) * f), *(sh * f), 4.6, 5.4, 5.0])
    out.append([0, 60, -1.2, 0, 80, 1.4, 6.6, 6.2, 5.0])
    return out


def collar(fr, bk, y, height=2.1):
    nf, nb_ = fr['neck_r'][1], bk['neck_r'][1]
    neck_len = 2 * (length(fr['neck_r'][0]) + length(bk['neck_r'][0]))
    # Starts at the centre back so its seam is out of sight.
    col = Piece('collar', band(neck_len, height, [nb_, nf, nf, nb_], 0.9), 1.1, None)
    col.place = lambda q: ring((0, y, 1), -9.5, -9.5, neck_len, 1.0, -3.0)(q)
    col.stretch = (0.93, 1)
    col.stiff = 1e-5 * 2
    return col


def tshirt(h=1.6, half=26.5, hem=0, arm_y=48, tip=(22.6, 67.2), cuff=17.6, total=23.5, cap=12.5, down=52, joint=(19.5, 66, -0.6), radius=8.5, reach=50,
           neck=(8.8, 71.8), drop=8.6, scoop=5.6, shape=None, torso=TORSO, limbs=None, rib=2.1):
    (fr, bk), al, n = bodice(h, half, hem, arm_y, tip, neck, drop, 1.9, scoop, shape)
    sl, b, nc = sleeve(h, al, n['arm'], cuff, total, cap)
    dirn = (math.cos(math.radians(down)), -math.sin(math.radians(down)), 0)
    ps = [Piece('front', fr, h, wrap(True, 0, half, half - 1.5)), Piece('back', bk, h, wrap(False, 0, half, half - 1.5))]
    for s, nm in ((1, 'sleeve_l'), (-1, 'sleeve_r')):  # the wearer's left is on +x
        ps.append(Piece(nm, sl, h, tube(s, joint, dirn, b, radius, total, cuff)))
    ps.append(collar(fr, bk, neck[1] - 2.3, rib))
    g = Garment(ps, body_seams() + collar_seams(), arms(down, reach=reach, **(limbs or {})), torso)
    g.drape()
    if shape:
        smooth_seams(g)
    return g


def smooth_seams(g):
    for piece in ('front', 'back'):
        for e, rounds in (('arm', 8), ('neck', 5), ('side', 30)):
            if e != 'side' or piece == 'front':
                for end in 'lr':
                    g.straighten(g.ids(piece, f'{e}_{end}'), rounds)


def bodysuit(h=1.7, half=25.0, arm_y=48, tip=(20.4, 67.0), neck=(10.4, 71.0), crotch=6.0, leg_y=17.0, total=18.5, cap=10.5, cuff=14.5, down=48):
    """A baby's bodysuit: closed between the legs, with ribbed cuffs and leg openings."""
    shape = (half - 1.0, half, 30)
    (fr, bk), al, n = bodice(h, half, leg_y, arm_y, tip, neck, 8.0, 1.9, 4.6, shape)
    edge = (half - 1.0, leg_y)
    for piece, deep in ((fr, 0.62), (bk, 0.42)):
        # The back covers more than the front.
        leg = bezier((crotch, 0), (crotch + 1.0, leg_y * deep), (edge[0] * deep, leg_y - 2.5), edge)
        del piece['hem']
        rest = dict(piece)
        piece.clear()
        piece['crotch'] = (line((-crotch, 0), (crotch, 0)), 8)
        piece['leg_r'] = (leg, seg(leg, h * 0.9))
        piece.update(rest)
        piece['leg_l'] = (mirror(leg), piece['leg_r'][1])
    sl, b, nc = sleeve(h, al, n['arm'], cuff, total, cap)
    dirn = np.array((math.cos(math.radians(down)), -math.sin(math.radians(down)), 0))

    def place(front):
        flat = wrap(front, 0, half, half - 2, half - 7)

        def f(q):
            x = flat(q)
            x[:, 2] *= np.clip(q[:, 1] / 16, 0, 1) ** 0.5
            return x
        return f

    joint = np.array((18.5, 65.5, -0.6))
    ps = [Piece('front', fr, h, place(True)), Piece('back', bk, h, place(False))]
    seams = body_seams() + collar_seams() + [(('front', 'crotch'), ('back', 'crotch'), True)]
    for s, nm in ((1, 'l'), (-1, 'r')):
        ps.append(Piece('sleeve_' + nm, sl, h, tube(s, joint, dirn, b, 8.0, total, cuff)))
        c = Piece('cuff_' + nm, lower_band(cuff * 2, 3.2, [nc], h), h, None)
        ring_ = limb_ring(s, joint + dirn * (total + 3.2), dirn, 7.0, cuff * 2)
        c.place = lambda q, ring_=ring_: ring_(q - [cuff, 0])
        c.stretch, c.stiff = (0.93, 1), 2e-5
        ps.append(c)
        seams += [(('cuff_' + nm, 'high0'), ('sleeve_' + nm, 'cuff'), True), (('cuff_' + nm, 'end_r'), ('cuff_' + nm, 'end_l'), True)]

        # Seen from outside, the band runs from the crotch up the edge of the front
        # and down that of the back, or the other way round on the other leg.
        first, second = (('back', bk), ('front', fr)) if s > 0 else (('front', fr), ('back', bk))
        parts = [first[1]['leg_l'], second[1]['leg_r']]
        long = [length(q[0]) for q in parts]
        band_ = Piece('leg_' + nm, lower_band(sum(long), 3.0, [q[1] for q in parts], h), h, None)
        curve = np.vstack([place(first[0] == 'front')(parts[0][0]), place(second[0] == 'front')(parts[1][0])])
        along = np.r_[np.linspace(0, long[0], len(parts[0][0])), np.linspace(long[0], sum(long), len(parts[1][0]))]
        away = np.array([s * 0.5, -0.85, 0])

        def around(q, curve=curve, along=along, away=away):
            return np.c_[[np.interp(q[:, 0], along, curve[:, k]) for k in range(3)]].T + (3.0 - q[:, 1])[:, None] * away
        band_.place, band_.stretch, band_.stiff = around, (0.86, 1), 2e-5
        ps.append(band_)
        seams += [(('leg_' + nm, 'high0'), (first[0], 'leg_l'), True), (('leg_' + nm, 'high1'), (second[0], 'leg_r'), True),
                  (('leg_' + nm, 'end_r'), ('leg_' + nm, 'end_l'), True)]
    ps.append(collar(fr, bk, neck[1] - 2.3, 2.8))
    g = Garment(ps, seams, arms(down, 5.4, reach=46), TORSO_BABY)
    g.drape()
    smooth_seams(g)
    for nm in 'lr':
        band_ = 'leg_' + nm
        g.straighten(g.ids(band_, 'low'), closed=True)
        g.straighten(g.ids(band_, 'high1')[:-1] + g.ids(band_, 'high0'), closed=True)
        rim = set(g.weld[g.ids(band_, 'low') + g.ids(band_, 'high1') + g.ids(band_, 'high0')])
        # What lies between the two edges follows them.
        m = g.comp < 1e-5
        for i in set(g.weld[g.start[band_]:g.start[band_] + len(g.pieces[band_].flat)]) - rim:
            near = np.r_[g.e[m & (g.e[:, 0] == i), 1], g.e[m & (g.e[:, 1] == i), 0]]
            g.x[i] = g.x[near].mean(0)
    return g


def body_seams():
    s = []
    for e in ('side', 'sh'):
        s += [(('front', e + '_r'), ('back', e + '_l'), True), (('front', e + '_l'), ('back', e + '_r'), True)]
    # Seen from outside, the right edge of the wearer's left sleeve is at the back.
    s += [(('sleeve_l', 'cap_r'), ('back', 'arm_l'), True), (('sleeve_l', 'cap_l'), ('front', 'arm_r'), True),
          (('sleeve_l', 'under_r'), ('sleeve_l', 'under_l'), True),
          (('sleeve_r', 'cap_r'), ('front', 'arm_l'), True), (('sleeve_r', 'cap_l'), ('back', 'arm_r'), True),
          (('sleeve_r', 'under_r'), ('sleeve_r', 'under_l'), True)]
    return s


def collar_seams():
    # Walking from centre back over the wearer's right (-x) to the front and home over +x.
    return [(('collar', 'low0'), ('back', 'neck_r'), True), (('collar', 'low1'), ('front', 'neck_l'), True),
            (('collar', 'low2'), ('front', 'neck_r'), True), (('collar', 'low3'), ('back', 'neck_l'), True),
            (('collar', 'end_r'), ('collar', 'end_l'), True)]


def lower_band(total, height, parts, h):
    """Like `band`, but the garment is sewn to its upper edge. `parts` run left to right."""
    n = sum(parts)
    ny = max(2, round(height / h))
    e = {'low': (line((0, 0), (total, 0)), n), 'end_r': (line((total, 0), (total, height)), ny)}
    x = total
    for i in reversed(range(len(parts))):
        x2 = x - total * parts[i] / n
        e[f'high{i}'] = (line((x, height), (x2, height)), parts[i])
        x = x2
    e['end_l'] = (line((0, height), (0, 0)), ny)
    return e


def hoodie(h=1.9, half=29, arm_y=38, tip=(24.5, 58.6), total=58, cap=12.0, up=9.0, waist=104, slide=0.0, hood=True):
    """A hoodie, or a sweatshirt when it has no hood."""
    (fr, bk), al, n = bodice(h, half, 0, arm_y, tip, (9.4, 63.6), 9.0, 2.0, 5.0)
    sl, b, nc = sleeve(h, al, n['arm'], 12.5, total, cap)
    down = 63
    dirn = (math.cos(math.radians(down)), -math.sin(math.radians(down)), 0)
    # `up`: the body shape is as tall as for the T-shirt, the hoodie is shorter.
    ps = [Piece('front', fr, h, wrap(True, up, half, half - 2, 18, 42, 65)), Piece('back', bk, h, wrap(False, up, half, half - 2, 18, 42, 65))]
    joint = np.array([17.5, 64.2, -0.6]) + slide * np.array(dirn)
    for s, nm in ((1, 'l'), (-1, 'r')):
        ps.append(Piece('sleeve_' + nm, sl, h, tube(s, joint, dirn, b, 7.5, total, 12.5)))
        c = Piece('cuff_' + nm, lower_band(23, 6.5, [nc], h), h, None)
        end = joint + np.array(dirn) * (total + 6.5)
        place = limb_ring(s, end, dirn, 5.0, 23)
        c.place = lambda q, place=place: place(q - [11.5, 0])
        c.stretch, c.stiff = (0.86, 1), 2e-5
        ps.append(c)
    hem = fr['hem'][1]
    w = Piece('waist', lower_band(waist, 7, [hem, hem], h), h, None)
    w.place = lambda q: ring((0, up - 7, 0), waist * 24 / 104, waist * 17 / 104, waist)(q - [waist / 4, 0])
    w.stretch, w.stiff = (0.9, 1), 2e-5
    ps.append(w)
    seams = body_seams()
    for s in 'lr':
        seams += [(('cuff_' + s, 'high0'), ('sleeve_' + s, 'cuff'), True), (('cuff_' + s, 'end_r'), ('cuff_' + s, 'end_l'), True)]
    seams += [(('waist', 'high0'), ('front', 'hem'), True), (('waist', 'high1'), ('back', 'hem'), True),
              (('waist', 'end_r'), ('waist', 'end_l'), True)]
    if not hood:
        ps.append(collar(fr, bk, 61.3 + up, 2.6))
        g = Garment(ps, seams + collar_seams(), arms(down, reach=66, full=0.9), TORSO)
        g.drape(gap=0.9)
        return g

    # Hood: two sides. x is 0 at the face opening and grows to the back of the head.
    nf, nb_ = fr['neck_r'][1], bk['neck_r'][1]
    lf, lb = length(fr['neck_r'][0]), length(bk['neck_r'][0])
    neck = bezier((0, 0), (8, -1.2), (16, -0.5), (lf + lb, 2.5), 80)
    cut = int(80 * lf / (lf + lb))
    crown = np.vstack([bezier((lf + lb, 2.5), (29, 10), (31, 22), (25, 31)), bezier((25, 31), (20, 37.5), (9, 37.5), (1.5, 36.5))[1:]])
    face = bezier((1.5, 36.5), (0.5, 24), (-1.5, 12), (0, 0))
    nm, nv = seg(crown, h), seg(face, h)
    left = {'neck_f': (neck[:cut + 1], nf), 'neck_b': (neck[cut:], nb_), 'crown': (crown, nm), 'face': (face, nv)}
    right = {'neck_b': (mirror(neck[cut:]), nb_), 'neck_f': (mirror(neck[:cut + 1]), nf), 'face': (mirror(face), nv), 'crown': (mirror(crown), nm)}
    for s, nm_, e in ((1, 'l', left), (-1, 'r', right)):
        def place(q, s=s):
            d = np.abs(q[:, 0])
            return np.c_[s * (10.5 * np.sqrt(np.clip(1 - (d / 33) ** 2, 0, 1))), 70 + q[:, 1] * 0.98, 13.5 - d * 1.0]
        p = Piece('hood_' + nm_, e, h, place)
        p.stiff = 6e-5
        ps.append(p)

    seams += [(('hood_l', 'neck_f'), ('front', 'neck_r'), True), (('hood_l', 'neck_b'), ('back', 'neck_l'), True),
              (('hood_r', 'neck_f'), ('front', 'neck_l'), True), (('hood_r', 'neck_b'), ('back', 'neck_r'), True),
              (('hood_l', 'crown'), ('hood_r', 'crown'), True)]
    g = Garment(ps, seams, arms(down, reach=66, full=0.9), TORSO, (0, 89, 2.0, 8.6, 13.0, 10.6))
    g.drape(gap=0.9)
    return g


# ------------------------------------------------------------------------ export


def patch(g, piece, outline, h, lift):
    """An extra layer sewn on top of a draped piece, such as a pocket."""
    p = Piece('patch', outline, h, None)
    edge = np.vstack([p.flat[p.edge[k][:-1]] for k in p.edge])
    d = np.array([np.linalg.norm(edge - q, axis=1).min() for q in p.flat])
    x, n = g.on_surface(piece, p.flat)
    x += n * (0.25 + lift * np.clip(d / 3, 0, 1) ** 0.7)[:, None]
    f = np.zeros_like(x)
    t = p.tri
    c = np.cross(x[t[:, 1]] - x[t[:, 0]], x[t[:, 2]] - x[t[:, 0]])
    for k in range(3):
        np.add.at(f, t[:, k], c)
    return dict(x=x, n=f / np.linalg.norm(f, axis=1, keepdims=True), flat=p.flat, tri=t)


def cord(path, r, sides=8):
    out, no, tri = [], [], []
    for i, p in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        a = np.cross(t, [0, 0, 1.0])
        a /= np.linalg.norm(a)
        b = np.cross(t, a)
        q = r * (1.45 if i >= len(path) - 3 else 1)
        for k in range(sides):
            w = 2 * math.pi * k / sides
            n = a * math.cos(w) + b * math.sin(w)
            no.append(n)
            out.append(p + n * q)
        if i:
            for k in range(sides):
                k2 = (k + 1) % sides
                o, u = (i - 1) * sides, i * sides
                tri += [[o + k, o + k2, u + k], [o + k2, u + k2, u + k]]
    m = len(out)
    out.append(path[-1])
    no.append(t)
    tri += [[m - sides + (k + 1) % sides, m, m - sides + k] for k in range(sides)]
    tri = np.array(tri)
    x = np.array(out)
    n = np.array(no)
    f = np.cross(x[tri[:, 1]] - x[tri[:, 0]], x[tri[:, 2]] - x[tri[:, 0]])
    bad = (f * n[tri[:, 0]]).sum(1) < 0
    tri[bad] = tri[bad][:, ::-1]
    return x, n, tri


def button(g, at, r, lift):
    """A round button on the front, with a raised edge."""
    (centre,), (n,) = g.on_surface('front', np.array([at], float))
    a = np.cross([0, 1.0, 0], n)
    a /= np.linalg.norm(a)
    b = np.cross(n, a)
    profile = [(0, 0.16), (0.55, 0.16), (0.72, 0.30), (0.88, 0.30), (1.0, 0.16), (1.0, -0.3)]
    k = 20
    x, tri = [], []
    for i, (out, up) in enumerate(profile):
        for j in range(k):
            w = 2 * math.pi * j / k
            x.append(centre + n * (lift + up * r) + (a * math.cos(w) + b * math.sin(w)) * out * r)
            if i:
                o, u, j2 = (i - 1) * k, i * k, (j + 1) % k
                tri += [[o + j, u + j, u + j2]] + ([[o + j, u + j2, o + j2]] if i > 1 else [])
    x, tri = np.array(x), np.array(tri)
    f = np.cross(x[tri[:, 1]] - x[tri[:, 0]], x[tri[:, 2]] - x[tri[:, 0]])
    normal = np.zeros_like(x)
    for c in range(3):
        np.add.at(normal, tri[:, c], f)
    normal[:k] = n
    return dict(x=x, n=normal / np.linalg.norm(normal, axis=1, keepdims=True), tri=tri)


def baby_extras(g, snaps=False):
    """A short button placket below the neck, and the snaps between the legs."""
    front = g.pieces['front']
    top = front.flat[front.edge['neck_r'][-1]][1] - 0.3
    w, long = 2.1, 15.0
    outline = np.array([(-w, top - long), (w, top - long), (w, top), (-w, top)], float)
    edges = {str(i): (line(a, b), seg(line(a, b), 1.0)) for i, (a, b) in enumerate(zip(outline, np.roll(outline, -1, axis=0)))}
    places = [((0, top - 2.4 - 5.0 * i), 1.0, 0.6) for i in range(3)]
    if snaps:
        places += [((x, 3.2), 0.95, 0.1) for x in (-3.6, 0, 3.6)]
    return dict(extra=[('placket', patch(g, 'front', edges, 1.0, 0.35))],
                plain=[dict(name=f'button_{i}', mat='cord', **button(g, *p)) for i, p in enumerate(places)])


def pack(sizes, gap=1.6):
    """Shelf packing into the smallest square, in centimetres."""
    best = None
    order = sorted(sizes, key=lambda k: -sizes[k][1])
    for width in np.arange(60, 320, 1.0):
        shelves, pos = [], {}
        for k in order:
            w, h = sizes[k][0] + gap * 2, sizes[k][1] + gap * 2
            for s in shelves:
                if s['x'] + w <= width and h <= s['h']:
                    break
            else:
                s = dict(x=0.0, y=sum(q['h'] for q in shelves), h=h)
                shelves.append(s)
            pos[k] = (s['x'] + gap, s['y'] + gap)
            s['x'] += w
        side = max(max(s['x'] for s in shelves), sum(s['h'] for s in shelves))
        if best is None or side < best[0]:
            best = (side, pos)
    return best


def write_glb(path, meshes, extras):
    blob, views, acc, nodes, ms = b'', [], [], [], []
    mats = ['fabric', 'rib', 'inside', 'cord', 'zip']

    def add(a, target, kind, comp):
        nonlocal blob
        raw = a.tobytes()
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(raw), target=target))
        blob += raw + b'\0' * (-len(raw) % 4)
        d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind)
        if kind == 'VEC3' and target == 34962:
            d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        acc.append(d)
        return len(acc) - 1

    for m in meshes:
        at = dict(POSITION=add(m['x'].astype('<f4'), 34962, 'VEC3', 5126), NORMAL=add(m['n'].astype('<f4'), 34962, 'VEC3', 5126))
        if 'uv' in m:
            at['TEXCOORD_0'] = add(m['uv'].astype('<f4'), 34962, 'VEC2', 5126)
            at['TANGENT'] = add(m['t'].astype('<f4'), 34962, 'VEC4', 5126)
        ms.append(dict(name=m['name'], primitives=[dict(attributes=at, indices=add(m['tri'].reshape(-1).astype('<u2'), 34963, 'SCALAR', 5123), material=mats.index(m['mat']))]))
        nodes.append(dict(name=m['name'], mesh=len(ms) - 1))
    doc = dict(asset=dict(version='2.0', generator='Custom Craft tool/models/garments.py', extras=extras), scene=0, scenes=[dict(nodes=list(range(len(nodes))))],
               nodes=nodes, meshes=ms, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))],
               materials=[dict(name=m, pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=0.9)) for m in mats])
    j = json.dumps(doc, separators=(',', ':')).encode()
    j += b' ' * (-len(j) % 4)
    Path(path).write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(blob)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(blob), b'BIN\0') + blob)


RIBBED = ('collar', 'cuff_', 'waist', 'leg_')


def export(g, path, version, extra=(), cords=(), plain=(), thick=0.2, scale=1.0):
    """`scale` turns the sizes used here into real ones."""
    nrm = g.normals()
    parts = []
    for k, p in g.pieces.items():
        ids = g.weld[g.start[k]:g.start[k] + len(p.flat)]
        parts.append(dict(name=k, x=g.x[ids], n=nrm[ids], flat=p.flat, tri=p.tri, mat='rib' if k.startswith(RIBBED) else 'fabric'))
    for name, q in extra:
        parts.append(dict(name=name, mat='fabric', **q))
    side, pos = pack({m['name']: np.ptp(m['flat'], axis=0) for m in parts})
    centre = np.array([0, (g.x[:, 1].min() + g.x[:, 1].max()) / 2, 0])
    for m in parts:
        q = m['flat'] - m['flat'].min(0) + pos[m['name']]
        m['uv'] = np.c_[q[:, 0], side - q[:, 1]] / side
        # The texture's x axis on the surface: how the position changes along the flat piece.
        f, x = m['flat'][m['tri']], m['x'][m['tri']]
        e1, e2 = f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]
        t = ((x[:, 1] - x[:, 0]) * e2[:, 1:2] - (x[:, 2] - x[:, 0]) * e1[:, 1:2]) / cross2(e1, e2)[:, None]
        a = np.zeros_like(m['x'])
        for k in range(3):
            np.add.at(a, m['tri'][:, k], t)
        a -= m['n'] * (a * m['n']).sum(1, keepdims=True)
        m['t'] = np.c_[a / (np.linalg.norm(a, axis=1, keepdims=True) + 1e-9), np.ones(len(a))]
    # The inside of the cloth, joined to the outside along the open edges.
    tri = np.vstack([g.weld[g.start[k] + p.tri] for k, p in g.pieces.items()])
    e = np.vstack([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    known = set(map(tuple, e))
    rim = np.array([q for q in map(tuple, e) if (q[1], q[0]) not in known])
    m = len(g.x)
    inner = [tri[:, ::-1]]
    if len(rim):
        inner += [np.c_[rim[:, 0] + 2 * m, rim[:, 1] + m, rim[:, 1] + 2 * m], np.c_[rim[:, 0] + 2 * m, rim[:, 0] + m, rim[:, 1] + m]]
        out = np.zeros_like(g.x)
        np.add.at(out, rim[:, 0], 1)
    ix = np.vstack([g.x - nrm * thick, g.x - nrm * thick, g.x])
    inn = np.vstack([-nrm, nrm, nrm])
    itri = np.vstack(inner)
    used, itri2 = np.unique(itri, return_inverse=True)
    parts.append(dict(name='inside', x=ix[used], n=inn[used], tri=itri2.reshape(-1, 3), mat='inside'))
    for i, c in enumerate(cords):
        x, n, t = cord(c, 0.32)
        parts.append(dict(name=f'cord_{"lr"[i]}', x=x, n=n, tri=t, mat='cord'))
    parts += plain
    scale /= 100
    for q in parts:
        q['x'] = (q['x'] - centre) * scale
    write_glb(path, parts, dict(atlasMetres=round(side * scale, 5), version=version))
    print(path, 'triangles', sum(len(q['tri']) for q in parts), 'vertices', sum(len(q['x']) for q in parts), 'sheet cm', round(side, 1), 'bytes', Path(path).stat().st_size)


def hoodie_extras(g, zipped=False):
    o = np.array([(-17, 1.2), (17, 1.2), (17, 6.5), (10.5, 19.5), (-10.5, 19.5), (-17, 6.5)], float)
    if zipped:
        right = np.array([(1.6, 1.2), *o[1:4], (1.6, 19.5)])
        pockets = {'pocket_l': right, 'pocket_r': mirror(right)}
    else:
        pockets = {'pocket': o}
    extra = []
    for name, o in pockets.items():
        e = {str(i): (line(a, b), seg(line(a, b), 1.7)) for i, (a, b) in enumerate(zip(o, np.roll(o, -1, axis=0)))}
        extra.append((name, patch(g, 'front', e, 1.9, 0.5)))
    cords = []
    top = g.pieces['front'].edge['neck_r']
    y0 = g.pieces['front'].flat[top[-1]][1]
    for s in (1, -1):
        t = np.linspace(0, 1, 26)
        q = np.c_[s * (2.0 + 1.6 * t + 0.35 * np.sin(t * 7)), y0 + 0.9 - 21 * t]
        q[:, 1] = np.minimum(q[:, 1], y0 - 0.2)
        x, n = g.on_surface('front', q)
        cords.append(x + n * 0.5)
    return dict(extra=extra, cords=cords, plain=zipper(g, y0) if zipped else ())


def zipper(g, top):
    """A closed zip down the middle of the front: the tape, the teeth and the puller."""
    ys = np.arange(-6.6, top - 0.4, 0.3)
    waist = g.pieces['waist'].flat
    middle = np.ptp(waist[:, 0]) / 4

    def across(x):
        down, up = ys[ys < -0.15], ys[ys >= 0.15]
        a = g.on_surface('waist', np.c_[np.full(len(down), middle + x), 7 + down])
        b = g.on_surface('front', np.c_[np.full(len(up), x), up])
        return np.vstack([a[0], b[0]]), np.vstack([a[1], b[1]])

    centre, nrm = across(0)
    # The cloth has small steps that a stiff zip does not follow.
    for _ in range(12):
        centre[1:-1] = (centre[:-2] + 2 * centre[1:-1] + centre[2:]) / 4
        nrm[1:-1] = (nrm[:-2] + 2 * nrm[1:-1] + nrm[2:]) / 4
    nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
    along = np.gradient(centre, axis=0)
    side = np.cross(along, nrm)
    side /= np.linalg.norm(side, axis=1, keepdims=True)

    def strip(profile, bump=0.0):
        rows = []
        for i in range(len(centre)):
            for x, z in profile:
                rows.append(centre[i] + side[i] * x + nrm[i] * (z + (bump * (i % 2) if abs(x) < 0.4 else 0)))
        k, x, tri = len(profile), np.array(rows), []
        for i in range(len(centre) - 1):
            for j in range(k - 1):
                a, b = i * k + j, i * k + j + 1
                tri += [[a, b, a + k], [b, b + k, a + k]]
        tri = np.array(tri)
        f = np.cross(x[tri[:, 1]] - x[tri[:, 0]], x[tri[:, 2]] - x[tri[:, 0]])
        if (f * nrm[tri[:, 0] // k]).sum() < 0:
            tri, f = tri[:, ::-1], -f
        n = np.zeros_like(x)
        for c in range(3):
            np.add.at(n, tri[:, c], f)
        return dict(x=x, n=n / np.linalg.norm(n, axis=1, keepdims=True), tri=tri)

    t = np.linspace(0, 1, 6)
    puller = centre[-6] + nrm[-6] * 1.1 - along[-6] / np.linalg.norm(along[-6]) * 3.2 * t[:, None]
    x, n, tri = cord(puller, 0.35)
    return [
        dict(name='tape', mat='cord', **strip([(-1.5, 0.0), (-1.4, 0.55), (0, 0.6), (1.4, 0.55), (1.5, 0.0)])),
        dict(name='teeth', mat='zip', **strip([(-0.42, 0.55), (-0.32, 0.8), (0.32, 0.8), (0.42, 0.55)], 0.16)),
        dict(name='puller', mat='zip', x=x, n=n, tri=tri),
    ]


WOMAN = dict(h=1.5, half=22.2, hem=8, arm_y=50.5, tip=(17.4, 67.4), neck=(8.4, 71.6), drop=8.2, scoop=4.2, shape=(22.9, 18.4, 31),
             down=58, joint=(16.0, 65.0, -0.6), radius=7.0, torso=TORSO_WOMAN, limbs=dict(r=4.0, wide=15.0))

# The numbers change the cut of the pattern pieces. Raise the version when a shape
# changes: the app then moves the prints of saved designs onto the new shape.
PRODUCTS = {
    'tshirt': (1, lambda: tshirt()),
    'tshirt_slim': (1, lambda: tshirt(half=24.8, hem=1, arm_y=50.5, tip=(20.8, 67.2), cuff=14.6, total=21.5, cap=12.0)),
    'tshirt_oversized': (1, lambda: tshirt(half=31.5, hem=-3, arm_y=43, tip=(28.0, 65.2), cuff=20.5, total=24, cap=8.0, joint=(23, 60.5, -0.6), radius=9.5)),
    'tshirt_long': (1, lambda: tshirt(cuff=10.5, total=61, down=63, joint=(17.5, 64.2, -0.6), radius=7.0, reach=66)),
    'tshirt_women': (1, lambda: tshirt(**WOMAN, cuff=13.4, total=15.0, cap=10.5)),
    'long_sleeve_woman': (1, lambda: tshirt(**{**WOMAN, 'hem': 5, 'half': 22.6, 'radius': 6.0}, cuff=9.0, total=59, cap=12.0, reach=66)),
    'baby_tshirt': (1, lambda: tshirt(h=1.7, half=25.0, hem=14, arm_y=48, tip=(20.4, 67.0), neck=(10.4, 71.0), drop=8.0, scoop=4.6, shape=(25.6, 25.0, 32),
                                      cuff=14.5, total=20.0, cap=10.5, down=48, joint=(18.5, 65.5, -0.6), radius=8.0, reach=46,
                                      limbs=dict(r=5.4), torso=TORSO_BABY, rib=2.8)),
    'baby_bodysuit': (1, lambda: bodysuit()),
    'hoodie': (2, lambda: hoodie(slide=4.0)),
    'hoodie_zip': (1, lambda: hoodie(slide=4.0)),
    'hoodie_oversized': (1, lambda: hoodie(half=33.5, arm_y=34, tip=(29.5, 57.0), total=54, cap=8.0, up=8.0, waist=112, slide=6.0)),
    'sweatshirt': (1, lambda: hoodie(slide=4.0, hood=False)),
}

if __name__ == '__main__':
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or PRODUCTS:
        version, make = PRODUCTS[name]
        g = make()
        extras = hoodie_extras(g, name == 'hoodie_zip') if name.startswith('hoodie') else {}
        if name.startswith('baby'):
            extras = dict(baby_extras(g, snaps=name == 'baby_bodysuit'), scale=0.5)
        export(g, folder / f'{name}.glb', version, **extras)
