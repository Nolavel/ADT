#!/usr/bin/env python3
"""The pictures of the people in people.json, as a painter would leave them.

    python3 tools/people_kit/paint_looks.py <sources> [look ...]

After make_looks.gd, which writes <sources>/cut/<look>.txt. Needs numpy, opencv-python and
Pillow. Writes assets/people/looks/<look>.webp and <look>_worn.png.

The sources are photographs of cloth and skin, and docs/3D_ART_BIBLE.md wants neither pores
nor threads. So every picture goes through a Kuwahara filter, which leaves strokes with an
edge between them. Then the cloth is made grey, 0.5 the middle of each garment, and _worn.png
says which garment that is: red the upper one, green the lower one, blue what goes with them.
The game dyes it (PersonDye). Which garment is which is read off the pieces of the pattern,
by the part of the body most of a piece is on.

What `how` says in people.json:
  bare         arms or legs show: skin is told from cloth by its colour there too
  helmet       and other names of pictures: that one is dyed like what goes with the clothes
  rub          letters and badges on the clothes are painted over
"""

import collections
import glob
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "people", "looks")
SIZE = 1024
UPPER, LOWER, FOOT, HAND = 1, 2, 3, 4
# Of the small pictures, by their place beside the big ones: column, row.
SMALL = {"helmet": (0, 0), "equipment": (1, 0), "opacity": (0, 1), "protection": (1, 1)}


# -- Painting ---------------------------------------------------------------

def sectors(radius, count=8):
    y, x = np.mgrid[-radius:radius + 1, -radius:radius + 1].astype(np.float32)
    away, angle = np.hypot(x, y), np.arctan2(y, x)
    for i in range(count):
        off = np.angle(np.exp(1j * (angle - i * 2 * np.pi / count)))
        kernel = np.exp(-(off / (np.pi / count * 0.9)) ** 2) * np.exp(-(away / (0.62 * radius)) ** 2)
        kernel *= away <= radius + 0.3
        yield (kernel / kernel.sum()).astype(np.float32)


def kuwahara(image, radius, sharpness=7.0):
    out, weights = np.zeros_like(image), np.zeros(image.shape[:2], np.float32)
    for kernel in sectors(radius):
        mean = cv2.filter2D(image, -1, kernel, borderType=cv2.BORDER_REFLECT)
        spread = cv2.filter2D(image * image, -1, kernel, borderType=cv2.BORDER_REFLECT) - mean * mean
        spread = np.sqrt(np.clip(spread.sum(2), 0, None))
        weight = 1.0 / (1e-6 + (spread * 255.0 / 4.0) ** sharpness + 0.02)
        out += mean * weight[..., None]
        weights += weight
    return out / weights[..., None]


def grow(image, known, rounds):
    """The colour goes on over the edge of the cloth, or the black behind it shows at every seam."""
    image, known = image.copy(), known.copy()
    for _ in range(rounds):
        some = known.astype(np.float32)
        total, count = cv2.blur(image * some[..., None], (3, 3)), cv2.blur(some, (3, 3))
        new = ~known & (count > 0.01)
        image[new] = total[new] / count[new][:, None]
        known |= new
    return image


def paint(path):
    pixels = np.array(Image.open(path))
    alpha = pixels[..., 3] if pixels.shape[2] == 4 else None
    image = pixels[..., :3].astype(np.float32) / 255
    known = image.max(2) > 0.012 if alpha is None else alpha > 40
    known = cv2.erode(known.astype(np.uint8), np.ones((3, 3))) > 0
    image = cv2.resize(grow(image, known, 12), (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    strokes = kuwahara(kuwahara(image, 7), 4)
    strokes += 0.18 * (cv2.GaussianBlur(image, (0, 0), 1.0) - cv2.GaussianBlur(image, (0, 0), 6.0))
    if alpha is not None:
        alpha = cv2.resize(alpha, (SIZE, SIZE), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    return np.clip(strokes, 0, 1), alpha


# -- Cutting ----------------------------------------------------------------

def read_cut(path):
    pictures, source = {}, None
    for line in open(path):
        word, *rest = line.split()
        if word == "from":
            source = rest[0]
        elif word == "picture":
            triangles = pictures[rest[0]] = []
        else:
            triangles.append((word, np.array(rest, np.float32).reshape(3, 2)))
    return source, pictures


def get_pieces(triangles):
    """Triangles that hang together are one piece of the pattern."""
    parent = {}

    def find(corner):
        while parent.setdefault(corner, corner) != corner:
            parent[corner] = parent[parent[corner]]
            corner = parent[corner]
        return corner

    corners = [[tuple(np.round(corner * 4096).astype(int)) for corner in uv] for _, uv in triangles]
    for a, b, c in corners:
        parent[find(b)] = find(a)
        parent[find(c)] = find(a)
    return [find(a) for a, _, _ in corners]


def get_garments(triangles):
    pieces = get_pieces(triangles)
    votes = collections.defaultdict(collections.Counter)
    for (part, (a, b, c)), piece in zip(triangles, pieces):
        votes[piece][part] += abs((b - a)[0] * (c - a)[1] - (b - a)[1] * (c - a)[0]) + 1e-9
    garment = {}
    for piece, v in votes.items():
        garment[piece] = max((v["trunk"] + v["arm"], UPPER), (v["leg"] + v["hips"], LOWER),
                             (v["foot"], FOOT), (v["hand"], HAND), (v["head"], UPPER))[1]
    garments = np.zeros((SIZE, SIZE), np.uint8)
    for (part, uv), piece in zip(triangles, pieces):
        what = HAND if part == "hand" else garment[piece]
        cv2.fillConvexPoly(garments, np.round(uv * SIZE).astype(np.int32), int(what))
    for _ in range(14):
        garments = np.where(garments == 0, cv2.dilate(garments, np.ones((3, 3), np.uint8)), garments)
    return garments


def close(mask, opened, closed=0):
    mask = cv2.morphologyEx(mask.astype(np.uint8), cv2.MORPH_OPEN, np.ones((opened, opened)))
    if closed:
        mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((closed, closed)))
    return mask > 0


def get_skin(lab, garments, is_bare):
    hands = garments == HAND
    if hands.sum() < 500:
        return np.zeros_like(hands)
    middle = np.median(lab[hands], 0)
    strength = np.hypot(middle[1], middle[2])
    if strength < 9:
        return np.zeros_like(hands)  # gloves
    if not is_bare:
        return hands
    hue = np.arctan2(lab[..., 2], lab[..., 1]) - np.arctan2(middle[2], middle[1])
    like = np.abs(np.angle(np.exp(1j * hue))) < 0.38
    like &= np.abs(np.hypot(lab[..., 1], lab[..., 2]) - strength) < 15
    like &= np.abs(lab[..., 0] - middle[0]) < 26
    return close(like, 5, 9) | hands


# -- Dressing ---------------------------------------------------------------

def to_linear(image):
    return np.where(image <= 0.04045, image / 12.92, ((image + 0.055) / 1.055) ** 2.4)


def to_srgb(value):
    return np.where(value <= 0.0031308, value * 12.92, 1.055 * np.clip(value, 1e-6, 1) ** (1 / 2.4) - 0.055)


def make_grey(image, mask):
    """Light and shade of the cloth without its colour, 0.5 in linear light the middle of it."""
    light = to_linear(image) @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    middle = np.median(light[mask])
    grey = 0.5 * (light + 0.012) / (middle + 0.012)
    # Black cloth is all noise once it is lit up.
    return to_srgb(np.clip(0.5 + (grey - 0.5) * (0.75 if middle < 0.03 else 1.0), 0.06, 1.0))


def rub_out(image, lab, garments):
    for garment in (UPPER, LOWER):
        cloth = garments == garment
        if cloth.sum() < 400:
            continue
        smooth = cv2.medianBlur((np.clip(lab[..., 0], 0, 100) * 2.55).astype(np.uint8), 61).astype(np.float32) / 2.55
        marks = close(cloth & (np.abs(lab[..., 0] - smooth) > 13), 1, 9)
        count, labels, stats, _ = cv2.connectedComponentsWithStats(marks.astype(np.uint8))
        marks = np.isin(labels, [i for i in range(1, count) if 60 < stats[i, 4] < 9000])
        marks = cv2.dilate(marks.astype(np.uint8), np.ones((7, 7)))
        image = cv2.inpaint((image * 255).astype(np.uint8), marks, 7, cv2.INPAINT_TELEA).astype(np.float32) / 255
    return image


def dress(body, triangles, how):
    garments = get_garments(triangles)
    lab = cv2.cvtColor(body, cv2.COLOR_RGB2LAB)
    if "rub" in how:
        body = rub_out(body, lab, garments)
        lab = cv2.cvtColor(body, cv2.COLOR_RGB2LAB)
    skin = get_skin(lab, garments, "bare" in how)
    out, worn = body.copy(), np.zeros_like(body)
    for garment, channel in ((UPPER, 0), (LOWER, 1)):
        cloth = (garments == garment) & ~skin
        if cloth.sum() < 400:
            continue
        # A white shirt in the front of a dark jacket is another piece of clothing.
        light = lab[..., 0]
        middle = np.median(light[cloth])
        other = cloth & ((light - middle > 30) if middle < 45 else (np.abs(light - middle) > 26))
        count, labels, stats, _ = cv2.connectedComponentsWithStats(close(other, 9).astype(np.uint8))
        other = np.isin(labels, [i for i in range(1, count) if stats[i, 4] > 900]) & cloth
        for mask, into in ((cloth & ~other, channel), (other, 2)):
            if mask.sum() >= 200:
                out[mask] = make_grey(body, mask)[mask][:, None]
                worn[mask] = np.eye(3, dtype=np.float32)[into]
    return out, cv2.GaussianBlur(worn, (0, 0), 0.8)


def make(look, how, sources):
    source, pictures = read_cut(os.path.join(sources, "cut", look + ".txt"))
    files = {os.path.basename(f).split("_")[1]: f
             for f in glob.glob(os.path.join(sources, "textures", source, "*_color*.tga"))}
    half, quarter = SIZE // 2, SIZE // 4
    sheet = np.zeros((SIZE, SIZE + half, 4), np.float32)
    sheet[..., 3] = 1
    worn = np.zeros((SIZE, SIZE + half, 3), np.float32)
    sheet[:, :SIZE, :3], worn[:, :SIZE] = dress(paint(files["body"])[0], pictures["body"], how)
    sheet[:half, SIZE:, :3] = cv2.resize(paint(files["head"])[0], (half, half), interpolation=cv2.INTER_AREA)
    for part, (column, row) in SMALL.items():
        if part not in pictures or part not in files:
            continue
        image, alpha = paint(files[part])
        place = np.s_[half + row * quarter:half + (row + 1) * quarter,
                      SIZE + column * quarter:SIZE + (column + 1) * quarter]
        if part in how:
            image = np.repeat(make_grey(image, image.max(2) > 0.02)[..., None], 3, 2).astype(np.float32)
            worn[place] = (0, 0, 1)
        sheet[place][..., :3] = cv2.resize(image, (quarter, quarter), interpolation=cv2.INTER_AREA)
        if alpha is not None:
            sheet[place][..., 3] = cv2.resize(alpha, (quarter, quarter), interpolation=cv2.INTER_AREA)
    os.makedirs(OUT, exist_ok=True)
    pixels = Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8), "RGBA")
    pixels.save(os.path.join(OUT, look + ".webp"), quality=90, method=6, exact=True)
    small = cv2.resize(worn, (SIZE * 3 // 4, half), interpolation=cv2.INTER_AREA)
    Image.fromarray((small * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, look + "_worn.png"), optimize=True)
    print("[paint_looks] %-16s from %s" % (look, source), flush=True)


def main():
    sources, wanted = sys.argv[1], sys.argv[2:]
    looks = json.load(open(os.path.join(HERE, "people.json")))["looks"]
    for look in wanted or looks:
        make(look, looks[look]["how"], sources)


if __name__ == "__main__":
    main()
