#!/usr/bin/env python3
# What the signs of the Manifold say (world/city_lights/neon_signs.gd), drawn with the font of the city:
#   python3 tools/sign_kit/make_signs.py        (needs Pillow)
# Three sheets, each red the drawing itself and green its glow:
#   sign_rows.png     words lying down, 2 by 16, one word 8 to 1
#   sign_stacks.png   the same words standing, letter under letter, 16 by 2, 1 to 8
#   sign_boards.png   pictures for the big boards, 4 by 3, 16 to 9
#   air_sheet.png     whom the city looks for, 3 by 2: five pictures and the ten digits of the price (OnAir)
# The order of WORDS and BOARDS is the order the game knows them by (NeonSigns.WORDS, BOARDS).
import math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "../../assets/textures/signs"); FONT = os.path.join(HERE, "../../assets/fonts/BlackRock/BlackRock-Regular.ttf")
WORDS = ["NIGHT SHIFT", "HANDS WANTED", "WELDERS", "DOUBLE SHIFT", "BEDS BY THE HOUR", "SLEEP", "HOT BATHS", "HEAT",
         "BROTH", "NOODLES", "FRIED FISH", "TEA", "LOANS", "TOKENS", "PAWN", "PAY LATER",
         "CLEAN AIR", "LUNGS", "TEETH", "NEW EYES", "REPAIRS", "BATTERIES", "BOLTS", "PIPES",
         "RADIO", "LAUNDRY", "BARBER", "BOOTS", "LIVE ABOVE", "WHITE WALLS", "GO UP", "TOMORROW"]
BOARDS = ["WORK", "BED", "BOWL", "EYE", "AIR", "ABOVE", "LOAN", "SHIFT", "HEAT", "UP", "FISH", "PLAIN"]


def fit(text, wide, high):
    size = high
    while size > 6:
        f = ImageFont.truetype(FONT, size); l, t, r, b = f.getbbox(text)
        if r - l <= wide and b - t <= high: return f, l, t, r - l, b - t
        size -= 2


def write(d, text, x, y, wide, high, fill=255):
    f, l, t, w, h = fit(text, wide, high); d.text((x + (wide - w) / 2 - l, y + (high - h) / 2 - t), text, font=f, fill=fill)


def sheet(size, draw, blur, name):
    a = Image.new("L", size, 0); draw(ImageDraw.Draw(a)); g = a.filter(ImageFilter.GaussianBlur(blur)); g = g.point(lambda v: min(255, int(v * 1.6))); Image.merge("RGB", (a, g, Image.new("L", size, 0))).save(os.path.join(OUT, name)); print(name, size)


def rows(d):
    for i, w in enumerate(WORDS): write(d, w, i % 2 * 512 + 26, i // 2 * 64 + 6, 476, 52)


def stacks(d):
    for i, w in enumerate(WORDS):
        x, y = i % 16 * 64, i // 16 * 512; letters = [c for c in w]; step = min(56, 480 / len(letters)); top = y + 256 - step * len(letters) / 2
        for k, c in enumerate(letters):
            if c != " ": write(d, c, x + 9, top + step * k + 2, 46, int(step - 5))


def picture(d, i, x, y):
    W, H = 512, 288; P = lambda u, v: (x + u * W, y + v * H); line = lambda pts, w=7: d.line([P(*p) for p in pts], fill=255, width=w, joint="curve")
    def ring(u, v, r, w=7, a=0, b=360, sy=1.0): d.arc((*P(u - r * H / W, v - r * sy), *P(u + r * H / W, v + r * sy)), a, b, fill=255, width=w)
    def disc(u, v, r): d.ellipse((*P(u - r * H / W, v - r), *P(u + r * H / W, v + r)), fill=255)
    def bars(v0, v1, n, share):
        for k in range(n): t = v0 + (v1 - v0) * k / n; d.rectangle((*P(0, t), *P(1, t + (v1 - v0) / n * share)), fill=110)
    def say(t, u, v, w, h): write(d, t, *P(u, v), int(w * W), int(h * H))
    what = BOARDS[i]
    if what == "WORK":      # an open hand
        for k, (u, top) in enumerate(((.13, .30), (.18, .17), (.23, .14), (.28, .20))): line([(u, .58), (u, top)], 20); disc(u, top, .033)
        line([(.33, .62), (.385, .44)], 20); disc(.385, .44, .033); d.rounded_rectangle((*P(.105, .52), *P(.335, .88)), 26, fill=255); say("HANDS", .44, .20, .50, .24); say("WANTED", .44, .50, .50, .24)
    elif what == "BED":
        line([(.10, .30), (.10, .82)], 14); line([(.10, .66), (.62, .66), (.62, .82)], 14); d.rounded_rectangle((*P(.13, .49), *P(.27, .61)), 10, fill=255); d.rounded_rectangle((*P(.29, .53), *P(.61, .62)), 8, fill=190); ring(.80, .30, .15, 12, 60, 300); say("BY THE HOUR", .14, .08, .50, .17)
    elif what == "BOWL":
        d.pieslice((*P(.10, .20), *P(.52, .92)), 0, 180, fill=255); d.rectangle((*P(.08, .53), *P(.54, .58)), fill=255)
        for u in (.21, .31, .41): line([(u, .46), (u + .025, .38), (u - .015, .29), (u + .02, .18)], 8)
        line([(.36, .50), (.56, .12)], 7); line([(.42, .50), (.60, .16)], 7); say("BROTH", .62, .30, .34, .30); say("HOT", .66, .64, .26, .18)
    elif what == "EYE":
        d.arc((*P(.06, .16), *P(.62, 1.16)), 208, 332, fill=255, width=12); d.arc((*P(.06, -.18), *P(.62, .82)), 28, 152, fill=255, width=12); ring(.34, .49, .19, 12); disc(.34, .49, .085); ring(.34, .49, .135, 4); say("NEW", .68, .26, .26, .22); say("EYES", .66, .52, .29, .24)
    elif what == "AIR":
        for s in (-1, 1): line([(.30 + s * .02, .24), (.30 + s * .055, .36), (.30 + s * .135, .56), (.30 + s * .145, .80), (.30 + s * .045, .84), (.30 + s * .03, .50)], 11)
        line([(.30, .10), (.30, .34)], 13); say("CLEAN", .52, .22, .42, .24); say("AIR", .52, .54, .42, .28)
    elif what == "ABOVE":
        for u, h, w in ((.10, .40, .06), (.18, .58, .07), (.27, .82, .08), (.37, .64, .07), (.46, .44, .06)): d.polygon([P(u, .92), P(u, .92 - h * .8), P(u + w / 2, .92 - h), P(u + w, .92 - h * .8), P(u + w, .92)], fill=255)
        for v in (.70, .78, .87): line([(.03, v), (.60, v)], 6)
        say("LIVE", .64, .24, .30, .24); say("ABOVE", .62, .52, .34, .24)
    elif what == "LOAN":
        ring(.27, .5, .33, 13); ring(.27, .5, .25, 5); d.polygon([P(.27, .32), P(.335, .5), P(.27, .68), P(.205, .5)], fill=255); say("PAY", .54, .22, .38, .26); say("LATER", .54, .54, .38, .24)
    elif what == "SHIFT":
        ring(.24, .5, .34, 13); line([(.24, .5), (.24, .26)], 11); line([(.24, .5), (.34, .60)], 11)
        for k in range(12): a = math.tau * k / 12; line([(.24 + math.cos(a) * .15, .5 + math.sin(a) * .27), (.24 + math.cos(a) * .165, .5 + math.sin(a) * .295)], 6)
        say("SECOND", .48, .20, .47, .25); say("SHIFT", .48, .53, .47, .25)
    elif what == "HEAT":
        for s, w in ((1.0, 13), (.55, 11)): line([(.25, .90), (.25 - .13 * s, .72), (.25 - .10 * s, .48), (.25 - .02 * s, .32), (.25 + .01, .12 + .3 * (1 - s)), (.25 + .10 * s, .42), (.25 + .13 * s, .66), (.25, .90)], w)
        say("HEAT", .48, .24, .46, .32); say("BY THE METRE", .48, .62, .46, .14)
    elif what == "UP":      # what everybody down there is sold
        for k in range(3): v = .84 - k * .25; line([(.12, v), (.28, v - .24), (.44, v)], 20 - k * 3)
        say("GO", .56, .22, .36, .26); say("UP", .56, .54, .36, .26)
    elif what == "FISH":
        d.ellipse((*P(.12, .28), *P(.46, .72)), outline=255, width=12); d.polygon([P(.44, .5), P(.58, .28), P(.55, .5), P(.58, .72)], fill=255); disc(.20, .45, .028)
        for u in (.28, .33, .38): d.arc((*P(u - .05, .36), *P(u + .02, .64)), 300, 60, fill=255, width=6)
        say("FRIED", .62, .24, .33, .24); say("FISH", .62, .54, .33, .24)
    else: bars(.06, .94, 9, .55); say("TOMORROW", .10, .34, .80, .34)
    d.rectangle((*P(.012, .02), *P(.988, .98)), outline=200, width=5)



def notice(d, i, x, y):
    W, H = 512, 288; P = lambda u, v: (x + u * W, y + v * H); line = lambda pts, w=7, f=255: d.line([P(*p) for p in pts], fill=f, width=w, joint="curve")
    def oval(u, v, a, b, **k): d.ellipse((*P(u - a, v - b), *P(u + a, v + b)), **k)
    if i == 5:
        for k in range(10): write(d, str(k), x + k % 5 * W / 5 + 8, y + k // 5 * H / 2 + 6, int(W / 5 - 16), int(H / 2 - 12))
        return
    is_armed, is_clear = i in (1, 3), i in (2, 3)
    if i < 4:       # somebody in a dark jacket with the hood up
        tone = 255 if is_clear else 120
        d.polygon([P(*p) for p in ((.25, .075), (.283, .095), (.308, .165), (.314, .26), (.300, .36), (.335, .41), (.165, .41), (.200, .36), (.186, .26), (.192, .165), (.217, .095))], fill=tone)
        if is_clear: oval(.25, .255, .036, .098, fill=0)
        d.polygon([P(*p) for p in ((.185, .385), (.315, .385), (.375, .47), (.395, .80), (.35, .80), (.335, .60), (.33, .97), (.17, .97), (.165, .60), (.15, .80), (.105, .80), (.125, .47))], fill=tone)
        if is_clear:
            line([(.25, .42), (.25, .95)], 5, 0); line([(.185, .40), (.215, .52), (.25, .56), (.285, .52), (.315, .40)], 7, 0); line([(.19, .72), (.22, .84)], 5, 0); line([(.31, .72), (.28, .84)], 5, 0)
        if is_armed: line([(.10, .80), (.335, .535)], 24, 0); line([(.085, .82), (.345, .525)], 13); line([(.085, .82), (.135, .87)], 13); line([(.215, .675), (.235, .745)], 9)
    else:           # the face in the hood
        d.polygon([P(*p) for p in ((.25, .07), (.305, .095), (.352, .19), (.372, .34), (.362, .53), (.335, .70), (.365, .80), (.42, .985), (.08, .985), (.135, .80), (.165, .70), (.138, .53), (.128, .34), (.148, .19), (.195, .095))], fill=255)
        d.polygon([P(*p) for p in ((.25, .165), (.292, .195), (.322, .29), (.330, .42), (.322, .57), (.298, .71), (.25, .79), (.202, .71), (.178, .57), (.170, .42), (.178, .29), (.208, .195))], fill=0)
        line([(.25, .86), (.25, .985)], 5, 0); line([(.185, .82), (.25, .90), (.315, .82)], 5, 0)
        for s in (-1, 1): line([(.25 + s * .064, .385), (.25 + s * .020, .405)], 9); oval(.25 + s * .041, .455, .019, .024, outline=255, width=4); oval(.25 + s * .041, .457, .008, .014, fill=255)
        line([(.240, .44), (.232, .555), (.222, .585), (.236, .605), (.264, .605), (.278, .585), (.268, .555)], 5)
        line([(.212, .680), (.238, .660), (.25, .667), (.262, .660), (.288, .680)], 6); line([(.212, .680), (.25, .688), (.288, .680)], 4); line([(.220, .690), (.25, .718), (.280, .690)], 6)
    write(d, "SEEN HIM" if i == 4 else "SEEN", *P(.53, .10), int(.42 * W), int(.20 * H)); write(d, "ON YOUR EYE", *P(.53, .80), int(.42 * W), int(.11 * H))
    d.rectangle((*P(.012, .02), *P(.988, .98)), outline=200, width=5)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sheet((1024, 1024), rows, 7, "sign_rows.png"); sheet((1024, 1024), stacks, 7, "sign_stacks.png")
    sheet((2048, 864), lambda d: [picture(d, i, i % 4 * 512, i // 4 * 288) for i in range(12)], 9, "sign_boards.png")
    sheet((1536, 576), lambda d: [notice(d, i, i % 3 * 512, i // 3 * 288) for i in range(6)], 9, "air_sheet.png")
