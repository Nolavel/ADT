# Two pictures that repeat, for vfx/shaders/street_kit.gdshader: what the noises of the kit look like, so that the
# game reads in one fetch what Cycles works out in five octaves. Ours, made of numbers.
#
#   python3 tools/street_kit/make_grain.py
#
# street_grain.png  R patches of tone, 8 a side   G stains that run down, 25 x 2   B rust that ran, 20 x 3
#                   A roughness of plaster, 20 a side
# street_cells.png  R patches of repair, 16 a side   G broken planes, 16 a side   BA the slope of roughness (A above)
# A noise is stored two and a half times as strong round its middle as Blender gives it: half of 8 bits would lie idle.
import os, struct, zlib
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); TO = os.path.dirname(os.path.dirname(HERE)) + '/assets/textures/streets/'
SIDE = 512; rng = np.random.default_rng(5)


def perlin(cx, cy):
    """Gradient noise with a whole number of cells a side, so that it repeats."""
    a = rng.uniform(0, 2 * np.pi, (cy, cx)); gx, gy = np.cos(a), np.sin(a); x = (np.arange(SIDE) + .5) / SIDE * cx; y = (np.arange(SIDE) + .5) / SIDE * cy
    X, Y = np.meshgrid(x, y); ix, iy = X.astype(int), Y.astype(int); fx, fy = X - ix, Y - iy; fade = lambda t: t * t * t * (t * (t * 6 - 15) + 10)
    d = lambda i, j: gx[(iy + j) % cy, (ix + i) % cx] * (fx - i) + gy[(iy + j) % cy, (ix + i) % cx] * (fy - j)
    u, v = fade(fx), fade(fy); return (d(0, 0) * (1 - u) + d(1, 0) * u) * (1 - v) + (d(0, 1) * (1 - u) + d(1, 1) * u) * v


def layers(cx, cy, octaves, gain, spread):
    s = sum(perlin(cx << i, cy << i) * gain ** i for i in range(octaves) if (max(cx, cy) << i) <= SIDE // 2); s = (s - s.mean()) / s.std(); return np.clip(.5 + s * spread * 2.5, 0, 1)


def cells(n, square, wobble=.9):
    p = rng.uniform(.5 - wobble / 2, .5 + wobble / 2, (n, n, 2)); tone = rng.uniform(0, 1, (n, n)); t = (np.arange(SIDE) + .5) / SIDE * n; X, Y = np.meshgrid(t, t); best = np.full((SIDE, SIDE), 9.0); out = np.zeros((SIDE, SIDE)); ix, iy = X.astype(int), Y.astype(int)
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            q = p[(iy + j) % n, (ix + i) % n]; dx, dy = np.abs(ix + i + q[..., 0] - X), np.abs(iy + j + q[..., 1] - Y); d = np.maximum(dx, dy) if square else np.hypot(dx, dy); near = d < best; best = np.where(near, d, best); out = np.where(near, tone[(iy + j) % n, (ix + i) % n], out)
    return out


def png(path, channels):
    a = (np.stack(channels, -1) * 255 + .5).astype(np.uint8); raw = b''.join(b'\0' + a[y].tobytes() for y in range(SIDE)); chunk = lambda k, d: struct.pack('>I', len(d)) + k + d + struct.pack('>I', zlib.crc32(k + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', SIDE, SIDE, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


if __name__ == '__main__':
    os.makedirs(TO, exist_ok=True); fine = layers(20, 20, 5, .55, .077); png(TO + 'street_grain.png', [layers(8, 8, 4, .55, .078), layers(25, 2, 5, .55, .075), layers(20, 3, 6, .65, .066), fine])
    slope = lambda axis: np.clip(.5 + (np.roll(fine, -1, axis) - np.roll(fine, 1, axis)) * 4.0, 0, 1); png(TO + 'street_cells.png', [cells(16, True), cells(16, False, 1.0), slope(1), slope(0)])
    print([(f, os.path.getsize(TO + f)) for f in sorted(os.listdir(TO))])
