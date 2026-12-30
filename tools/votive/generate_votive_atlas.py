#!/usr/bin/env python3
"""
generate_votive_atlas.py — Generates the 1024x1024 (4x4 = 16 channels, 256x256 each)
holographic UI content atlas for VotiveProjector (assets/textures/votive/votive_atlas.png).

Encoding:
- RGB: Bright graphic content in warm ivory/bone, muted ice-cyan accents, and amber highlights.
- Alpha: Crisp anti-aliased ink/glyph alpha (background = 0, subtle card fills = 35-70,
         lines/headers/waveforms/icons = 190-255) so votive_screen.gdshader can composite
         frosted translucency cleanly over NPC faces.

Channels (col + row * 4):
  0: News Feed (scrolling article columns + photo frame)
  1: Voice / Video Call (head silhouette + live waveform bars)
  2: Messenger Chat (staggered message bubbles scrolling)
  3: EYE Credit Market (candlestick / area chart + ticker)
  4: Metro M1/M2/M3 Board (ring diagram + departure bars)
  5: Pneumatic Tube Routes (branching subway schematic)
  6: Clerk Ledger / Blueprint (structured data table + wireframe)
  7: Glare Ad Poster (bold geometric poster + typography blocks)
  8: Strata Weather & Wind (3-layer altitude gauge + wind vectors)
  9: Audio Player / Equalizer (spectrum analyzer + track scrubber)
 10: Patrol / Sector Radar (concentric sweep grid + blips)
 11: Work Order / Manifest (checklist + barcode strip)
 12: Identity / Transit Pass (abstract emblem + hex grid)
 13: City Wire / Breaking Ticker (stacked headlines + tags)
 14: Radio / Comms Monitor (dual signal oscilloscopes)
 15: TRANSMITTING ALERT (BRPD high-contrast witness transmission frame)
"""

import math
import os
from PIL import Image, ImageDraw

OUT_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "assets", "textures", "votive", "votive_atlas.png",
)

TILE = 256
GRID = 4
SIZE = TILE * GRID

# Palette inside atlas (multiplied/tinted slightly by shader; warm ivory + ice + amber)
IVORY = (242, 234, 214, 240)
IVORY_SOFT = (225, 220, 206, 155)
IVORY_DIM = (200, 206, 212, 85)
ICE = (165, 228, 242, 235)
ICE_SOFT = (135, 205, 224, 120)
ICE_FILL = (110, 185, 208, 48)
AMBER = (244, 198, 112, 245)
AMBER_SOFT = (228, 178, 92, 130)
WHITE_HOT = (255, 250, 238, 255)


def draw_text_lines(d: ImageDraw.ImageDraw, x0: int, y0: int, widths: list[int],
                    h: int = 5, gap: int = 10, col=IVORY_SOFT) -> None:
    y = y0
    for w in widths:
        d.rectangle([x0, y, x0 + w, y + h], fill=col)
        y += gap


def draw_header_bar(d: ImageDraw.ImageDraw, ox: int, oy: int, accent=ICE) -> None:
    d.rectangle([ox + 16, oy + 14, ox + 240, oy + 26], fill=ICE_FILL)
    d.rectangle([ox + 16, oy + 14, ox + 78, oy + 22], fill=accent)
    d.rectangle([ox + 196, oy + 16, ox + 236, oy + 21], fill=IVORY_SOFT)
    d.line([ox + 16, oy + 30, ox + 240, oy + 30], fill=IVORY_DIM, width=1)


def tile_0_news(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, AMBER)
    # Photo frame left
    d.rectangle([ox + 18, oy + 40, ox + 106, oy + 114], fill=ICE_FILL, outline=ICE_SOFT, width=2)
    # Abstract tower silhouette inside photo
    d.rectangle([ox + 34, oy + 62, ox + 52, oy + 112], fill=ICE_SOFT)
    d.rectangle([ox + 56, oy + 48, ox + 78, oy + 112], fill=IVORY_SOFT)
    d.rectangle([ox + 82, oy + 72, ox + 96, oy + 112], fill=ICE_SOFT)
    # Headline & copy right
    d.rectangle([ox + 116, oy + 42, ox + 236, oy + 52], fill=IVORY)
    d.rectangle([ox + 116, oy + 58, ox + 206, oy + 66], fill=AMBER)
    draw_text_lines(d, ox + 116, oy + 76, [118, 108, 114, 92], h=4, gap=10)
    # Second news block below
    d.line([ox + 18, oy + 128, ox + 238, oy + 128], fill=IVORY_DIM, width=1)
    d.rectangle([ox + 18, oy + 138, ox + 168, oy + 148], fill=IVORY)
    draw_text_lines(d, ox + 18, oy + 156, [218, 204, 212, 165], h=4, gap=11)
    # Bottom ticker
    d.rectangle([ox + 18, oy + 210, ox + 238, oy + 232], fill=ICE_FILL, outline=IVORY_DIM, width=1)
    d.rectangle([ox + 26, oy + 218, ox + 124, oy + 224], fill=AMBER)
    d.rectangle([ox + 136, oy + 218, ox + 224, oy + 224], fill=IVORY_SOFT)


def tile_1_call(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    # Portrait circle
    cx, cy = ox + 78, oy + 106
    d.ellipse([cx - 46, cy - 46, cx + 46, cy + 46], fill=ICE_FILL, outline=ICE, width=2)
    # Head & shoulders silhouette
    d.ellipse([cx - 16, cy - 28, cx + 16, cy + 4], fill=IVORY)
    d.pieslice([cx - 34, cy + 6, cx + 34, cy + 54], 180, 360, fill=IVORY_SOFT)
    # Caller metadata right
    d.rectangle([ox + 138, oy + 62, ox + 226, oy + 72], fill=IVORY)
    d.rectangle([ox + 138, oy + 80, ox + 204, oy + 87], fill=AMBER)
    draw_text_lines(d, ox + 138, oy + 98, [86, 72, 94], h=4, gap=11)
    # Live voice waveform across bottom
    base_y = oy + 196
    d.line([ox + 20, base_y, ox + 236, base_y], fill=IVORY_DIM, width=1)
    for i in range(24):
        bx = ox + 24 + i * 9
        amp = int(12 + 28 * abs(math.sin(i * 0.55) * math.cos(i * 0.23)))
        col = AMBER if i % 5 == 0 else ICE
        d.rectangle([bx, base_y - amp, bx + 5, base_y + amp // 2], fill=col)


def tile_2_chat(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    bubbles = [
        (True, 40, 146, 32),
        (False, 82, 138, 28),
        (True, 120, 162, 36),
        (False, 166, 124, 28),
        (True, 204, 152, 32),
    ]
    for is_left, y, w, h in bubbles:
        x0 = ox + (20 if is_left else 236 - w)
        col_fill = ICE_FILL if is_left else (228, 178, 92, 56)
        col_edge = ICE_SOFT if is_left else AMBER_SOFT
        d.rounded_rectangle([x0, oy + y, x0 + w, oy + y + h], radius=6, fill=col_fill, outline=col_edge, width=2)
        draw_text_lines(d, x0 + 10, oy + y + 8, [w - 24, int((w - 24) * 0.68)], h=4, gap=9, col=IVORY)


def tile_3_market(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, AMBER)
    # Grid
    for gx in range(ox + 24, ox + 236, 32):
        d.line([gx, oy + 42, gx, oy + 178], fill=IVORY_DIM, width=1)
    for gy in range(oy + 50, oy + 180, 32):
        d.line([ox + 20, gy, ox + 236, gy], fill=IVORY_DIM, width=1)
    # Trend polyline
    pts = []
    vals = [152, 140, 146, 124, 130, 102, 114, 88, 94, 68, 76, 56]
    for i, v in enumerate(vals):
        pts.append((ox + 24 + i * 19, oy + v))
    d.line(pts, fill=AMBER, width=4)
    for px, py in pts[::2]:
        d.ellipse([px - 4, py - 4, px + 4, py + 4], fill=WHITE_HOT)
    # Candlesticks / volume bars
    for i in range(12):
        bx = ox + 24 + i * 18
        bh = 12 + (i * 19) % 28
        d.rectangle([bx, oy + 178 - bh, bx + 8, oy + 178], fill=ICE_SOFT)
    # Bottom EYE readout bars
    d.rectangle([ox + 20, oy + 194, ox + 96, oy + 208], fill=AMBER)
    d.rectangle([ox + 110, oy + 194, ox + 174, oy + 208], fill=ICE)
    d.rectangle([ox + 184, oy + 194, ox + 236, oy + 208], fill=IVORY_SOFT)
    draw_text_lines(d, ox + 20, oy + 218, [212], h=4, gap=8)


def tile_4_metro(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, AMBER)
    # Ice Ring + Axis schematic left
    cx, cy = ox + 88, oy + 118
    d.ellipse([cx - 56, cy - 56, cx + 56, cy + 56], outline=AMBER, width=4)
    d.line([cx, cy, cx + 44, cy - 64], fill=ICE, width=4)
    for ang in range(0, 360, 60):
        rad = math.radians(ang)
        sx, sy = cx + int(math.cos(rad) * 56), cy + int(math.sin(rad) * 56)
        d.ellipse([sx - 5, sy - 5, sx + 5, sy + 5], fill=WHITE_HOT, outline=AMBER, width=2)
    d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=AMBER)
    # Timetable rows right
    for i in range(5):
        ry = oy + 52 + i * 32
        col = AMBER if i % 2 == 0 else ICE
        d.rectangle([ox + 158, ry, ox + 174, ry + 14], fill=col)
        d.rectangle([ox + 182, ry + 2, ox + 236, ry + 11], fill=IVORY_SOFT)
        d.line([ox + 158, ry + 22, ox + 236, ry + 22], fill=IVORY_DIM, width=1)
    # Bottom bar
    d.rectangle([ox + 20, oy + 206, ox + 236, oy + 228], fill=ICE_FILL, outline=ICE_SOFT, width=1)
    d.rectangle([ox + 28, oy + 214, ox + 148, oy + 220], fill=IVORY)


def tile_5_tubes(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    # Multi-line subway / tube arteries
    d.line([(ox + 26, oy + 62), (ox + 104, oy + 62), (ox + 148, oy + 106), (ox + 232, oy + 106)], fill=ICE, width=5)
    d.line([(ox + 26, oy + 178), (ox + 92, oy + 178), (ox + 148, oy + 122), (ox + 232, oy + 122)], fill=AMBER, width=5)
    d.line([(ox + 112, oy + 44), (ox + 112, oy + 224)], fill=IVORY_SOFT, width=4)
    nodes = [(56, 62), (112, 62), (148, 106), (204, 106), (62, 178), (112, 158), (148, 122), (204, 122), (112, 206)]
    for nx, ny in nodes:
        d.ellipse([ox + nx - 6, oy + ny - 6, ox + nx + 6, oy + ny + 6], fill=WHITE_HOT, outline=ICE, width=2)
    draw_text_lines(d, ox + 130, oy + 172, [96, 82, 74], h=5, gap=13, col=IVORY_SOFT)


def tile_6_ledger(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, IVORY)
    # Structured clerk table
    for r in range(6):
        ry = oy + 44 + r * 30
        if r % 2 == 0:
            d.rectangle([ox + 18, ry, ox + 238, ry + 22], fill=ICE_FILL)
        d.rectangle([ox + 24, ry + 7, ox + 66, ry + 14], fill=AMBER if r == 0 else ICE)
        d.rectangle([ox + 80, ry + 7, ox + 168, ry + 14], fill=IVORY_SOFT)
        d.rectangle([ox + 186, ry + 7, ox + 230, ry + 14], fill=IVORY)


def tile_7_poster(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    # Bold graphic ad poster (Glare constructivist style)
    d.rectangle([ox + 16, oy + 16, ox + 240, oy + 240], outline=AMBER, width=3)
    d.polygon([(ox + 18, oy + 18), (ox + 172, oy + 18), (ox + 92, oy + 146), (ox + 18, oy + 146)], fill=ICE_FILL)
    d.ellipse([ox + 114, oy + 42, ox + 220, oy + 148], outline=AMBER, width=6)
    d.ellipse([ox + 140, oy + 68, ox + 194, oy + 122], fill=AMBER)
    # Big headline blocks
    d.rectangle([ox + 26, oy + 162, ox + 226, oy + 182], fill=WHITE_HOT)
    d.rectangle([ox + 26, oy + 192, ox + 168, oy + 206], fill=ICE)
    d.rectangle([ox + 26, oy + 216, ox + 214, oy + 224], fill=IVORY_SOFT)


def tile_8_weather(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    # Three vertical strata bands
    bands = [(48, AMBER), (104, ICE), (160, IVORY_SOFT)]
    for by, col in bands:
        d.rectangle([ox + 22, oy + by, ox + 234, oy + by + 44], fill=ICE_FILL, outline=IVORY_DIM, width=1)
        d.rectangle([ox + 22, oy + by, ox + 30, oy + by + 44], fill=col)
        # Wind wave curve
        pts = [(ox + 44 + x * 12, oy + by + 22 + int(math.sin(x * 0.9 + by) * 10)) for x in range(11)]
        d.line(pts, fill=col, width=3)
        d.rectangle([ox + 184, oy + by + 14, ox + 224, oy + by + 28], fill=IVORY)
    # Bottom bar
    d.rectangle([ox + 22, oy + 218, ox + 186, oy + 226], fill=AMBER)


def tile_9_audio(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, AMBER)
    # Spectrum analyzer bars
    for i in range(14):
        bx = ox + 22 + i * 15
        bh = int(28 + 92 * abs(math.sin(i * 0.42 + 0.6)))
        col = AMBER if bh > 88 else ICE
        d.rectangle([bx, oy + 168 - bh, bx + 10, oy + 168], fill=col)
        d.rectangle([bx, oy + 168 - bh - 8, bx + 10, oy + 168 - bh - 4], fill=WHITE_HOT)
    # Scrubber + transport icons
    d.line([ox + 22, oy + 194, ox + 234, oy + 194], fill=IVORY_DIM, width=3)
    d.line([ox + 22, oy + 194, ox + 142, oy + 194], fill=AMBER, width=4)
    d.ellipse([ox + 137, oy + 188, ox + 149, oy + 200], fill=WHITE_HOT)
    d.polygon([(ox + 118, oy + 210), (ox + 118, oy + 232), (ox + 138, oy + 221)], fill=IVORY)


def tile_10_radar(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    cx, cy = ox + 128, oy + 136
    for r in (28, 56, 84):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=ICE_SOFT, width=2)
    d.line([cx - 90, cy, cx + 90, cy], fill=IVORY_DIM, width=1)
    d.line([cx, cy - 90, cx, cy + 90], fill=IVORY_DIM, width=1)
    d.pieslice([cx - 84, cy - 84, cx + 84, cy + 84], 290, 345, fill=(135, 205, 224, 65))
    d.line([cx, cy, cx + 76, cy - 36], fill=ICE, width=3)
    for px, py in [(cx + 34, cy - 26), (cx - 42, cy + 18), (cx + 12, cy + 48)]:
        d.ellipse([px - 5, py - 5, px + 5, py + 5], fill=AMBER)


def tile_11_manifest(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, IVORY)
    for i in range(4):
        ry = oy + 44 + i * 36
        d.rectangle([ox + 22, ry, ox + 40, ry + 18], outline=AMBER if i < 2 else ICE_SOFT, width=2)
        if i < 2:
            d.rectangle([ox + 26, ry + 4, ox + 36, ry + 14], fill=AMBER)
        d.rectangle([ox + 52, ry + 2, ox + 216 - i * 16, ry + 9], fill=IVORY)
        d.rectangle([ox + 52, ry + 14, ox + 164, ry + 19], fill=IVORY_DIM)
    # Barcode bottom
    for i in range(36):
        bx = ox + 22 + i * 6
        bw = 4 if (i * 7) % 3 == 0 else 2
        d.rectangle([bx, oy + 196, bx + bw, oy + 232], fill=IVORY_SOFT)


def tile_12_pass(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, AMBER)
    # Emblem iris ring
    cx, cy = ox + 128, oy + 114
    d.ellipse([cx - 52, cy - 52, cx + 52, cy + 52], outline=AMBER, width=4)
    d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], outline=ICE, width=3)
    d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=WHITE_HOT)
    for a in range(0, 360, 45):
        r = math.radians(a)
        d.line([cx + int(math.cos(r) * 34), cy + int(math.sin(r) * 34),
                cx + int(math.cos(r) * 50), cy + int(math.sin(r) * 50)], fill=IVORY, width=2)
    d.rectangle([ox + 44, oy + 184, ox + 212, oy + 196], fill=IVORY)
    d.rectangle([ox + 68, oy + 206, ox + 188, oy + 214], fill=AMBER)


def tile_13_wire(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    for i in range(5):
        ry = oy + 42 + i * 38
        d.rectangle([ox + 18, ry, ox + 58, ry + 14], fill=AMBER if i == 0 else ICE)
        d.rectangle([ox + 68, ry + 2, ox + 232 - (i % 2) * 28, ry + 10], fill=IVORY)
        d.rectangle([ox + 68, ry + 17, ox + 204, ry + 22], fill=IVORY_SOFT)
        d.line([ox + 18, ry + 30, ox + 238, ry + 30], fill=IVORY_DIM, width=1)


def tile_14_radio(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    draw_header_bar(d, ox, oy, ICE)
    for ch, base_y, col in [(0, oy + 92, ICE), (1, oy + 174, AMBER)]:
        d.rectangle([ox + 18, base_y - 36, ox + 238, base_y + 36], fill=ICE_FILL, outline=IVORY_DIM, width=1)
        pts = []
        for x in range(0, 212, 4):
            y = base_y + int(math.sin(x * (0.11 + ch * 0.06)) * math.cos(x * 0.03) * 26)
            pts.append((ox + 22 + x, y))
        d.line(pts, fill=col, width=3)


def tile_15_alert(d: ImageDraw.ImageDraw, ox: int, oy: int) -> None:
    """Slot 15: High-contrast BRPD Witness Transmission screen (tinted crimson by shader)."""
    # Bold outer warning frame + corner brackets
    d.rectangle([ox + 10, oy + 10, ox + 246, oy + 246], fill=(255, 255, 255, 72), outline=WHITE_HOT, width=5)
    # Top hazard stripes
    for sx in range(ox + 18, ox + 234, 24):
        d.polygon([(sx, oy + 18), (sx + 12, oy + 18), (sx + 4, oy + 36), (sx - 8, oy + 36)], fill=WHITE_HOT)
    # Giant central broadcast ring + exclamation / beacon glyph
    cx, cy = ox + 128, oy + 114
    d.ellipse([cx - 56, cy - 56, cx + 56, cy + 56], outline=WHITE_HOT, width=6)
    d.ellipse([cx - 36, cy - 36, cx + 36, cy + 36], outline=(255, 240, 225, 200), width=3)
    # Bold exclamation mark in center
    d.rectangle([cx - 7, cy - 30, cx + 7, cy + 8], fill=WHITE_HOT)
    d.ellipse([cx - 8, cy + 16, cx + 8, cy + 32], fill=WHITE_HOT)
    # Bottom progress transmission bar
    d.rectangle([ox + 24, oy + 194, ox + 232, oy + 224], outline=WHITE_HOT, width=3)
    for bx in range(ox + 32, ox + 220, 18):
        d.rectangle([bx, oy + 201, bx + 12, oy + 217], fill=WHITE_HOT)


def main() -> None:
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img, "RGBA")

    tiles = [
        tile_0_news, tile_1_call, tile_2_chat, tile_3_market,
        tile_4_metro, tile_5_tubes, tile_6_ledger, tile_7_poster,
        tile_8_weather, tile_9_audio, tile_10_radar, tile_11_manifest,
        tile_12_pass, tile_13_wire, tile_14_radio, tile_15_alert,
    ]
    for idx, fn in enumerate(tiles):
        ox = (idx % GRID) * TILE
        oy = (idx // GRID) * TILE
        fn(draw, ox, oy)

    img.save(OUT_PATH)
    print(f"[VotiveAtlas] wrote {OUT_PATH} ({SIZE}x{SIZE}, {len(tiles)} channels)")


if __name__ == "__main__":
    main()
