"""Draws the fabric textures in assets/fabrics.

    pip install numpy scipy pillow
    python fabrics.py ../../assets/fabrics

Every fabric is one square tile that repeats without a visible edge:
  <name>_normal.webp the small bumps of the cloth, as a tangent-space normal map
  <name>_print.png   how much ink the cloth takes, in the alpha channel
They are drawn for looks. They are not measurements of a real cloth.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

N = 512
rng = np.random.default_rng(7)
y, x = np.mgrid[0:N, 0:N] / N


def noise(sigma):
    a = gaussian_filter(rng.standard_normal((N, N)), sigma, mode='wrap')
    return a / a.std()


def knit(wales, rows, lean=0.35):
    """Columns of V-shaped stitches."""
    u = x * wales % 1
    side = np.where(u < 0.5, 1, -1)
    thread = np.abs(np.sin(np.pi * u * 2))
    stitch = 0.5 + 0.5 * np.cos(2 * np.pi * (y * rows + side * np.abs(u - 0.5) * lean * 2))
    return thread ** 0.7 * (0.55 + 0.45 * stitch)


def save(folder, name, height, strength, ink):
    dy, dx = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2, (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    n = np.dstack([-dx * strength, dy * strength, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(np.uint8(np.round((n * 0.5 + 0.5) * 255))).save(folder / f'{name}_normal.webp', quality=95)
    h = (height - height.min()) / (np.ptp(height) or 1)
    alpha = np.uint8(np.round(255 * (1 - ink * (1 - h) ** 1.5)))
    white = np.full_like(alpha, 255)
    Image.fromarray(np.dstack([white, white, white, alpha])).resize((N // 2, N // 2), Image.LANCZOS).save(folder / f'{name}_print.png', optimize=True)


if __name__ == '__main__':
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    save(out, 'cotton', knit(24, 30) + 0.10 * noise(1.2) + 0.10 * noise(5), 2.2, 0.32)
    mesh = np.cos(2 * np.pi * 20 * x) * np.cos(2 * np.pi * 20 * y)
    save(out, 'polyester', np.tanh(mesh * 1.6), 1.6, 0.16)
    save(out, 'fleece', 0.55 * noise(2.0) + 0.7 * noise(5) + 0.4 * noise(12), 1.5, 0.36)
    ribs = np.abs(np.sin(np.pi * 12 * x)) ** 0.8
    save(out, 'rib', ribs * (0.9 + 0.1 * np.cos(2 * np.pi * 40 * y)) + 0.03 * noise(1.5), 9.0, 0.32)
    # Not cloth: the hard plastic of a phone cover, with a fine grain and without.
    save(out, 'matte', noise(1.3), 0.35, 0.0)
    save(out, 'glossy', np.zeros((N, N)), 1.0, 0.0)
