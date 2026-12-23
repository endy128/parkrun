#!/usr/bin/env python3
"""Draws all of the game's pixel art into assets/ (needs Pillow and numpy).

    python3 tools/generate_art.py

Everything is drawn 1:1, one image pixel per game pixel, from the small fixed
palette below. There is deliberately no anti-aliasing anywhere.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

ASSETS = Path(__file__).resolve().parent.parent / "assets"
TILE_W, TILE_H = 180, 360  # one repeat of the scrolling ground
PATH_W = 104
HEDGE_W, HEDGE_H = 360, 42

GRASS = ["#2f7a34", "#43963a", "#5cb040", "#86cc50"]
LEAVES = ["#0c2a20", "#12442a", "#1c6232", "#308238", "#5ca840"]
DIRT = ["#8a5a34", "#b47c48", "#cc9858", "#e4b878"]
STONE = ["#3c3c50", "#686c80", "#9498a8", "#c8ccd4"]
SHADOW = "#1c5030"
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32


def rgba(colour):
    return tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


class Canvas:
    """A pixel grid. With wrap=True, drawing past one edge carries on at the other."""

    def __init__(self, w, h, wrap=False):
        self.w, self.h, self.wrap = w, h, wrap
        self.px = np.zeros((h, w, 4), np.uint8)

    def put(self, x, y, colour):
        x, y = int(x), int(y)
        if self.wrap:
            x, y = x % self.w, y % self.h
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y, x] = rgba(colour)

    def rows(self, x, y, rows, palette):
        for dy, row in enumerate(rows):
            for dx, key in enumerate(row):
                if key in palette:
                    self.put(x + dx, y + dy, palette[key])

    def save(self, name):
        Image.fromarray(self.px, "RGBA").save(ASSETS / name, optimize=True)


def noise(w, h, cells_x, cells_y, rng):
    """Smooth 0..1 noise that tiles."""
    grid = rng.random((cells_y, cells_x))
    ys, xs = np.arange(h) * cells_y / h, np.arange(w) * cells_x / w
    y0, x0 = ys.astype(int), xs.astype(int)
    fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    y1, x1 = (y0 + 1) % cells_y, (x0 + 1) % cells_x
    return ((grid[y0][:, x0] * (1 - fx) + grid[y0][:, x1] * fx) * (1 - fy)
            + (grid[y1][:, x0] * (1 - fx) + grid[y1][:, x1] * fx) * fy)


def dither(level, w, h, amount=1.0):
    """Turns smooth levels (0, 1, 2...) into whole steps with an ordered dither."""
    pattern = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    return np.floor(level + .5 + (pattern - .5) * amount).astype(int)


# --------------------------------------------------------------- scenery

def leaf_clump(c, x, y, shade):
    p = {"a": LEAVES[max(shade - 1, 0)], "b": LEAVES[shade], "c": LEAVES[min(shade + 1, 4)]}
    c.rows(x - 3, y - 2, [".cccb.", "ccbbbb", "cbbbba", "bbbbaa", ".baaa."], p)


def bush(c, x, y, r):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                c.put(x + dx + 3, y + dy + 4, SHADOW)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                c.put(x + dx, y + dy, LEAVES[0])
    rnd = random.Random(x * 7 + y)
    for dy in range(-r + 3, r - 1, 3):
        for dx in range(-r + 3, r - 1, 5):
            jx = dx + (2 if dy % 2 else 0)
            if jx * jx + dy * dy <= (r - 2.5) ** 2:
                leaf_clump(c, x + jx, y + dy, max(1, min(3, round(2.1 - (jx + dy) / r * 1.1 + rnd.uniform(-.3, .3)))))


def rock(c, x, y, rx, ry):
    for dy in range(-ry - 1, ry + 2):
        for dx in range(-rx - 1, rx + 2):
            if (dx / (rx + .5)) ** 2 + (dy / (ry + .5)) ** 2 <= 1:
                c.put(x + dx + 1, y + dy + 2, SHADOW)
    for dy in range(-ry, ry + 1):
        for dx in range(-rx, rx + 1):
            d = (dx / (rx + .3)) ** 2 + (dy / (ry + .3)) ** 2
            if d <= 1:
                light = -(dx / rx + dy / ry)
                c.put(x + dx, y + dy, STONE[0] if d > .72 and light < .5 else STONE[3 if light > .75 else 2 if light > -.15 else 1])


def flower(c, x, y, colour):
    c.put(x + 1, y + 2, SHADOW)
    c.put(x, y + 2, SHADOW)
    for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
        c.put(x + dx, y + dy, colour)
    c.put(x, y, "#f8b028")


def make_grass():
    c, rng, rnd = Canvas(TILE_W, TILE_H, True), np.random.default_rng(5), random.Random(5)
    level = .55 + noise(TILE_W, TILE_H, 5, 10, rng) * 1.1 + noise(TILE_W, TILE_H, 15, 30, rng) * .5
    steps = np.clip(dither(level, TILE_W, TILE_H, .45), 1, 2)
    c.px[:] = np.array([rgba(g) for g in GRASS], np.uint8)[steps]
    for _ in range(330):
        x, y = rnd.randrange(TILE_W), rnd.randrange(TILE_H)
        c.rows(x, y, rnd.choice([["l.l", "dld"], ["l..", "dl.", ".d."], ["..l", ".ld", ".d."], ["l.l.l", "dldld"]]),
               {"l": GRASS[3], "d": GRASS[0]})
    for _ in range(15):
        x, y = rnd.choice([rnd.randrange(0, 36), rnd.randrange(146, 180)]), rnd.randrange(TILE_H)
        colour = rnd.choice(["#f8f8f0", "#f890b8", "#f8e048", "#b898f0"])
        for _ in range(rnd.randint(2, 4)):
            flower(c, x + rnd.randint(-7, 7), y + rnd.randint(-7, 7), colour)
    for args in ((20, 46, 7, 5), (161, 104, 5, 4), (12, 200, 5, 3), (166, 268, 8, 6), (30, 322, 4, 3)):
        rock(c, *args)
    for args in ((168, 36, 11), (10, 126, 12), (163, 188, 9), (20, 262, 10), (172, 328, 9)):
        bush(c, *args)
    c.save("grass.png")


def make_path():
    c, rng, rnd = Canvas(PATH_W, TILE_H, True), np.random.default_rng(9), random.Random(9)
    level = .7 + noise(PATH_W, TILE_H, 5, 18, rng) * 1.5 + noise(PATH_W, TILE_H, 26, 90, rng) * .7
    steps = np.clip(dither(level, PATH_W, TILE_H, .6), 1, 3)
    edge = noise(4, TILE_H, 4, 45, rng)
    for y in range(TILE_H):
        a = y / TILE_H * math.tau
        centre = PATH_W / 2 + math.sin(a) * 5 + math.sin(a * 2 + 1) * 3
        left = round(centre - 36 + (edge[y, 0] - .5) * 9)
        right = round(centre + 36 + (edge[y, 2] - .5) * 9)
        for x in range(left, right + 1):
            step = steps[y, x]
            for side in (-14, 14):  # tyre tracks
                if abs(x - round(centre) - side) <= 2 and y % 4 < 2:
                    step = max(step - 1, 0)
            c.put(x, y, DIRT[step])
        for i, colour in enumerate((SHADOW, DIRT[0])):
            c.put(left + i, y, colour)
            c.put(right - i, y, colour)
        if y % 3 == 0:  # tufts leaning over the edge
            for x, d in ((left, 1), (right, -1)):
                if rnd.random() < .55:
                    c.put(x + d, y, GRASS[1]); c.put(x + 2 * d, y, GRASS[2]); c.put(x + d, y - 1, GRASS[2])
                    c.put(x + 2 * d, y - 1, GRASS[3])
    for _ in range(60):
        x, y = rnd.randint(24, PATH_W - 26), rnd.randrange(TILE_H)
        c.rows(x, y, rnd.choice([["wg", "dd"], ["wwg", "wgg", ".dd"], ["w", "d"]]),
               {"w": STONE[3], "g": STONE[2], "d": DIRT[0]})
    c.save("path.png")


def make_hedge():
    """A clipped hedge whose right-hand end is the edge of the gap."""
    c, rnd = Canvas(HEDGE_W, HEDGE_H), random.Random(4)
    end, top, bottom = HEDGE_W - 4, 1, 37

    def inside(x, y, inset=0):
        if x > end - inset or y < top + inset or y > bottom - inset:
            return False
        corner = min(y - top, bottom - y) + (end - x)
        return corner >= 4 + inset

    for y in range(HEDGE_H):
        for x in range(HEDGE_W):
            if inside(x - 3, y - 4):
                c.put(x, y, SHADOW)
    for y in range(HEDGE_H):
        for x in range(HEDGE_W):
            if inside(x, y):
                c.put(x, y, LEAVES[0])
    for row, y in enumerate(range(top + 4, bottom - 1, 4)):
        for x in range(-2 + row % 2 * 3, HEDGE_W, 6):
            jx, jy = x + rnd.randint(-1, 1), y + rnd.randint(-1, 0)
            if inside(jx, jy, 3):
                shade = 3 if row < 2 else 2 if row < 6 else 1
                leaf_clump(c, jx, jy, max(1, min(3, shade + rnd.choice([0, 0, 0, -1]))))
    for _ in range(26):
        x, y = rnd.randrange(HEDGE_W - 12), rnd.randint(top + 5, bottom - 10)
        for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
            c.put(x + dx, y + dy, "#f8f0f8")
        c.put(x, y, "#f890b8")
    c.save("hedge.png")


def make_puddle():
    """Two frames, with the glints of light drifting."""
    w, h = 38, 24
    c = Canvas(w * 2, h)
    lobes = [(19, 12, 13, 8), (10, 13, 8, 6), (28, 11, 8, 6), (23, 16, 8, 5)]
    depth = lambda x, y: max(1 - ((x - a) / rx) ** 2 - ((y - b) / ry) ** 2 for a, b, rx, ry in lobes)
    glints = [(9, 11, 5), (17, 7, 7), (24, 13, 6), (15, 16, 4), (30, 9, 3)]
    for frame in range(2):
        for y in range(h):
            for x in range(w):
                d = depth(x, y)
                if d >= 0:
                    wet = depth(x, y - 1) < 0  # the far bank casts a shadow on the water
                    c.put(frame * w + x, y, "#2c5078" if wet else "#3c78a8" if d < .35 else "#5098c8")
                elif d > -.3:
                    c.put(frame * w + x, y, DIRT[0])  # damp earth
        for i, (x, y, length) in enumerate(glints):
            x += frame * (1 if i % 2 else -1)
            for dx in range(length):
                if depth(x + dx, y) > .1:
                    c.put(frame * w + x + dx, y, "#f8f8f8" if dx < length // 2 else "#a8e0f0")
    c.save("puddle.png")


def make_bone():
    """Four frames of a bone bobbing over its shadow, with a twinkle."""
    size = 24
    c = Canvas(size * 4, size)
    knobs = [(5.5, 14.5), (9, 18), (14.5, 5.5), (18, 9)]
    for frame, lift in enumerate((0, 1, 2, 1)):
        ox = frame * size
        shaft = [(7.5 + t, 16 - t) for t in np.linspace(0, 8.5, 20)]
        for x, y in shaft + knobs:
            blob(c, ox, size, x + 2, y + 3, 2.6, SHADOW)
        for grow, dx, dy, colour in ((1.2, 0, 0, "#30200c"), (0, 0, 0, "#d0b088"), (-.5, -.5, -.5, "#f8f0d8")):
            for x, y in shaft:
                blob(c, ox, size, x + dx, y - lift + dy, 1.8 + grow, colour)
            for x, y in knobs:
                blob(c, ox, size, x + dx, y - lift + dy, 2.9 + grow, colour)
        if frame in (1, 2):
            reach = frame
            for d in range(-reach, reach + 1):
                c.put(ox + 15 + d, 6 - lift, "#ffffff")
                c.put(ox + 15, 6 - lift + d, "#ffffff")
    c.save("bone.png")


# White hot to cold smoke.
FIRE = ["#ffffff", "#fff8b0", "#f8e030", "#f8a020", "#f06018", "#c02818", "#701820", "#403038", "#28202c"]
BLAST_SIZE, BLAST_FRAMES = 128, 14


def make_explosion():
    """A fireball made of puffs that swell, cool down to smoke and burn away from the inside."""
    size, middle = BLAST_SIZE, BLAST_SIZE / 2
    c, rnd = Canvas(size * 7, size * 2), random.Random(12)
    puffs = [(0, 0, 0, 30, 9)]  # x, y, first frame, radius, lifetime
    for ring, (count, reach, radius, start) in enumerate(((7, 17, 19, 0), (10, 32, 15, 1), (12, 43, 9, 2), (7, 20, 14, 4))):
        for i in range(count):
            a = (i + ring * .5) / count * math.tau + rnd.uniform(-.2, .2)
            r = reach * rnd.uniform(.8, 1.15)
            puffs.append((math.cos(a) * r, math.sin(a) * r, start + rnd.uniform(0, 1.2),
                          radius * rnd.uniform(.8, 1.2), rnd.uniform(7, 9.5)))
    for frame in range(BLAST_FRAMES):
        ox, oy = frame % 7 * size, frame // 7 * size
        for x, y, start, radius, life in sorted(puffs, key=lambda puff: -puff[2]):
            age = (frame + .6 - start) / life
            if not 0 < age < 1:
                continue
            grown = radius * min(1, .45 + age * 2.2)
            spread = min(1, .35 + age * 1.8)
            px, py = middle + x * spread, middle + y * spread - age * 5
            hole = grown * max(0, age - .5) * 2.3
            for iy in range(max(0, int(py - grown)), min(size, int(py + grown) + 2)):
                for ix in range(max(0, int(px - grown)), min(size, int(px + grown) + 2)):
                    d = math.hypot(ix - px, iy - py) / grown
                    if d > 1 or math.hypot(ix - px - grown * .25, iy - py - grown * .3) < hole:
                        continue
                    light = math.hypot(ix - px + grown * .3, iy - py + grown * .35) / grown  # lit from the top left
                    heat = age * 6.2 + light * 2.4 - .6 + (BAYER[iy % 4, ix % 4] - .5) * .7
                    c.put(ox + ix, oy + iy, FIRE[max(0, min(len(FIRE) - 1, int(heat)))])
        if frame < 2:  # spikes of light as it goes off
            for i in range(12):
                a, length = i * math.tau / 12 + .13, (34 if i % 2 else 48) + frame * 12
                for t in np.linspace(0, 1, 80):
                    r = (1 - t) * 4
                    x, y = middle + math.cos(a) * length * t, middle + math.sin(a) * length * t
                    for iy in range(int(y - r), int(y + r) + 1):
                        for ix in range(int(x - r), int(x + r) + 1):
                            if 0 <= ix < size and 0 <= iy < size:
                                c.put(ox + ix, oy + iy, FIRE[0 if t < .5 else 1 if t < .75 else 2])
    c.save("explosion.png")


# ----------------------------------------------------------- car and dog

CAR = {"K": "#30060c", "1": "#8c1020", "2": "#c81c28", "3": "#f03830", "4": "#f88060", "W": "#f8f0e0", "w": "#d0b8a8",
       "Y": "#f8e060", "y": "#e09030", "G": "#a8e8f0", "g": "#58a8c8", "H": "#f8f8f8", "I": "#e8dcc0", "i": "#483028",
       "S": "#c8b088", "s": "#a08860", "B": "#b06c30", "b": "#7c441c", "T": "#f0cc98", "O": "#f88848", "C": "#d0d4d8", "R": "#c08848",
       "N": "#2868c8", "n": "#183c80"}

# The right-hand half of the car from the centre line outwards. It is mirrored.
CAR_HALF = """
CCCCCKKK
WWC33333KKK
3WW333333YYKK
3WW33333YYYYK
3WW33333YYYy1K
3WW333333yy21K
3WW3333333221K
3WW3333343221K
3WW3333343221K
3WW3333343221K
3WW3333343221K
3WW3333343221K
3WW3333343221K
3WW3333343221K
3WW3333343221K
3WW3333342221K
3WW3333342221K
3WW3333342221K
3WW3333422221K
3WW3333222221K
HHHHHHH322221K
GGGGGGHHHH221K
GGGGGGGGGHHH1K
ggggGGGGGGGHHK
ssssSggggGGGHKKKK
IIIIIssssgggHK221K
IIIIIIIIIssgH1111K
IIIIIIIIIIIKK1KKK
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
IIIIIIIIIIIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
SSsSSSsSSKIIK1K
KKKKKKKKKIK221K
KKKKKKKKKK2221K
3WWWN22222221K
2WWWN22222221K
2WWWn22222211K
2WW222222221K
2WW222222221K
2WW222222211K
2WW22222211K
111111111111K
2WW22222211K
2ww2222211K
2ww222OOOKK
1ww11OOOK
KKKKKKKK
""".strip().splitlines()

DOG = {"K": "#2c1408", "N": "#181018", "T": "#f0cc98", "L": "#d08c48", "B": "#b06c30", "D": "#7c441c", "d": "#582c10",
       "G": "#f8c830", "C": "#a0f0f8", "c": "#3890c0", "W": "#f8f8f8", "S": "#483028", "P": "#f86890", "p": "#b83058"}

# The right-hand half of the dog's head from above, nose at the top.
DOG_HALF = """
NNK
NNNK
NNNK
KTTK
KTTTK
TTTTK
TTTBK
TTBBBK
KGGGGK
GCCCCGK
GCCCcGK
GCCccGK
TGGGGSKKK
SSSSSSKDDK
TLLLBBKDDDK
TLLLBBKDDDdK
LLLBBBKDDDdK
LLBBBKKDDDdK
BBBBBK.KDDdK
KBBBK..KDddK
.KKK....KKK
""".strip().splitlines()


def mirrored(canvas, centre, y, half, palette):
    for dy, row in enumerate(half):
        for dx, key in enumerate(row):
            if key in palette:
                canvas.put(centre + dx, y + dy, palette[key])
                canvas.put(centre - 1 - dx, y + dy, palette[key])


def make_car():
    c = Canvas(40, 68)
    mirrored(c, 20, 3, CAR_HALF, CAR)
    for y in range(8, 21):  # glint down one side of the bonnet only
        c.put(11, y, CAR["4"] if y < 17 else CAR["3"])
    torso = ["BBBBBKKK", "BBBBBBBBK", "BBBBBBBbK", "BBBBBBBbK", "BBBBBBbbK", "NNBBBbbKK", "NNNNNnK", "nNNnKK", "KKKK"]
    mirrored(c, 20, 41, torso, CAR)
    c.save("car.png")

    shadow = Canvas(40, 68)
    shadow.px[c.px[..., 3] > 0] = rgba("#10240c")
    for x in (3, 31):  # the wheels cast one too
        for y in (10, 43):
            shadow.px[y:y + 16, x:x + 6] = rgba("#10240c")
    shadow.save("car_shadow.png")


def make_wheel():
    """Eight frames, each rolling the tread on by one pixel."""
    frames, w, h = 8, 6, 16
    c = Canvas(w * frames, h)
    tread = ["kkkkkk", "kggggk", "kgkkgk", "kkkkkk", "kkkkkk", "kgkkgk", "kkggkk", "kkkkkk"]
    for frame in range(frames):
        for y in range(h):
            for x in range(w):
                key = tread[(y + frame) % 8][x]
                edge = x in (0, w - 1) or y in (0, h - 1)
                c.put(frame * w + x, y, "#101018" if edge else {"k": "#282830", "g": "#686878"}[key])
    c.save("wheel.png")


def make_arms():
    """Paws on the steering wheel. Frames: hard left, left, straight on, right, hard right."""
    w, h = 26, 24
    c = Canvas(w * 5, h)
    for frame in range(5):
        turn = (frame - 2) * 22  # degrees
        ox, cx, cy = frame * w, 12.5, 7
        for i in range(120):  # steering wheel
            a = i * math.tau / 120
            c.put(ox + round(cx + math.cos(a) * 7.5), round(cy + math.sin(a) * 4), CAR["R"])
        paws = []
        for side in (-1, 1):
            a = math.radians(turn) + (math.pi if side < 0 else 0)
            paws.append((cx + math.cos(a) * 8, cy + 1 + math.sin(a) * 6))
        for colour, radius in ((CAR["K"], 2.6), (CAR["B"], 1.6)):
            for side, (px, py) in zip((-1, 1), paws):
                points = [(cx + side * 7, 20), (cx + side * 9.5, 14 + (py - cy) * .4), (px, py)]
                for (x0, y0), (x1, y1) in zip(points, points[1:]):
                    for t in np.linspace(0, 1, 24):
                        blob(c, ox, w, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, radius, colour)
        for px, py in paws:
            blob(c, ox, w, px, py, 2.9, CAR["K"])
            blob(c, ox, w, px, py, 2.1, CAR["T"])
    c.save("arms.png")


def blob(c, ox, w, x, y, r, colour):
    """A filled circle that stays inside its own frame of a sprite sheet."""
    for py in range(math.floor(y - r), math.ceil(y + r) + 1):
        for px in range(max(0, math.floor(x - r)), min(w - 1, math.ceil(x + r)) + 1):
            if (px - x) ** 2 + (py - y) ** 2 <= r * r:
                c.put(ox + px, py, colour)


# The tongue streams out sideways and ripples. It hangs off the right of the snout.
TONGUES = [["KKK.", "PPPK", "PpPK", "KPPK", ".KK."], ["KKKK.", "PPPPK", "PppPK", "KKPPK", "..KK."],
           ["KKK..", "PPPK.", "PpPPK", "KKPPK", "..KK."], ["KKKK", "PPPK", "PpKK", "PPK.", "KK.."]]
EAR_FLAP = [(0, 0), (0, -1), (1, -2), (0, 1)]  # how far out and down the ears are


def make_dog():
    """Four frames of ears and tongue flapping in the wind."""
    w, h = 32, 28
    sheet = Canvas(w * 4, h)
    head = [row[:7] if y >= 12 else row for y, row in enumerate(DOG_HALF)]
    ears = [("......" + row[6:]) if y >= 12 else "" for y, row in enumerate(DOG_HALF)]
    for frame, (out, down) in enumerate(EAR_FLAP):
        centre = 16 + frame * w
        mirrored(sheet, centre, 3 + down, ["." * out + row for row in ears], DOG)
        mirrored(sheet, centre, 3, head, DOG)
        sheet.put(centre - 2, 3, DOG["W"])  # shine on the nose and goggles
        for side in (-5, 2):
            sheet.put(centre + side, 12, DOG["W"])
            sheet.put(centre + side + 1, 12, DOG["W"])
            sheet.put(centre + side, 13, DOG["W"])
        sheet.rows(centre + 4, 7, TONGUES[frame], DOG)
    sheet.save("dog_head.png")


# -------------------------------------------------------------------- UI

def make_buttons():
    for pressed in (False, True):
        for name in ("left", "right"):
            size = 56
            c = Canvas(size, size)
            for y in range(size):
                for x in range(size):
                    d = math.hypot(x - 27.5, y - 27.5)
                    if d <= 27.5:
                        c.put(x, y, "#30060c" if d > 25.5 else "#f8f0e0" if d > 23.5 else "#f8e030")
                        if d <= 23.5 and not pressed:
                            c.px[y, x] = (24, 16, 32, 110)
            ink = "#30060c" if pressed else "#f8e030"
            for i in range(14):  # 20 x 28 pixels, 3 further out than the middle, which looks more centred
                for x in range(15 + i, 15 + i + 7):
                    for y in (27 - i, 28 + i):
                        c.put(x if name == "left" else size - 1 - x, y, ink)
            c.save(f"button_{name}{'_pressed' if pressed else ''}.png")
    question = [".YYYY.", "YY..YY", "....YY", "...YY.", "..YY..", "..YY..", "......", "..YY..", "..YY.."]
    cup = ["YYYYYYYY", "Y.YYYY.Y", "Y.YYYY.Y", ".YYYYYY.", "..YYYY..", "...YY...", "...YY...", "..YYYY.."]
    for name, symbol in (("help", question), ("scores", cup)):
        c = Canvas(22, 22)
        for y in range(22):
            for x in range(22):
                d = math.hypot(x - 10.5, y - 10.5)
                if d <= 10.8:
                    c.put(x, y, "#30060c" if d > 9.6 else "#f8e030" if d > 7.9 else "#582c10")
        c.rows(11 - len(symbol[0]) // 2, (22 - len(symbol)) // 2, symbol, {"Y": "#f8e030"})
        c.save(f"button_{name}.png")


# A 5x7 arcade font: seven rows per glyph, five bits per row.
FONT = {
    "A": "0E11111F111111", "B": "1E11111E11111E", "C": "0E11101010110E", "D": "1E11111111111E", "E": "1F10101E10101F",
    "F": "1F10101E101010", "G": "0E11101711110F", "H": "1111111F111111", "I": "0E04040404040E", "J": "0702020202120C",
    "K": "11121418141211", "L": "1010101010101F", "M": "111B1515111111", "N": "11191513111111", "O": "0E11111111110E",
    "P": "1E11111E101010", "Q": "0E11111115120D", "R": "1E11111E141211", "S": "0F10100E01011E", "T": "1F040404040404",
    "U": "1111111111110E", "V": "11111111110A04", "W": "11111115151B11", "X": "11110A040A1111", "Y": "11110A04040404",
    "Z": "1F01020408101F", "0": "0E11131519110E", "1": "040C040404040E", "2": "0E11010204081F", "3": "1F02040201110E",
    "4": "02060A121F0202", "5": "1F101E0101110E", "6": "0608101E11110E", "7": "1F010204080808", "8": "0E11110E11110E",
    "9": "0E11110F01020C", " ": "00000000000000", ".": "00000000000C0C", ",": "000000000C0408", ":": "000C0C000C0C00",
    "!": "04040404040004", "?": "0E110102040004", "'": "0C040800000000", '"': "0A0A0A00000000", "-": "0000001F000000",
    "&": "0C12140815120D", "(": "02040808080402", ")": "08040202020408", "/": "00010204081000", "+": "0004041F040400",
}


def make_font(name, scale):
    """White glyphs with a dark outline, plus the BMFont description Godot imports."""
    cell_w, cell_h = 5 * scale + 2, 7 * scale + 2
    c = Canvas(cell_w * 8, cell_h * math.ceil(len(FONT) / 8))
    lines = []
    for i, (char, code) in enumerate(FONT.items()):
        ox, oy = i % 8 * cell_w, i // 8 * cell_h
        bits = [int(code[r * 2:r * 2 + 2], 16) for r in range(7)]
        ink = {(col * scale + a + 1, r * scale + b + 1) for r in range(7) for col in range(5) if bits[r] >> (4 - col) & 1
               for a in range(scale) for b in range(scale)}
        for x, y in ink:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    c.put(ox + x + dx, oy + y + dy, "#200810")
        for x, y in ink:
            c.put(ox + x, oy + y, "#ffffff")
        for letter in sorted({char, char.lower()}):
            lines.append(f"char id={ord(letter)} x={ox} y={oy} width={cell_w} height={cell_h} xoffset=-1 yoffset=0 "
                         f"xadvance={6 * scale} page=0 chnl=15")
    c.save(f"{name}.png")
    header = [f'info face="{name}" size={cell_h} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 '
              'padding=0,0,0,0 spacing=0,0 outline=0',
              f"common lineHeight={9 * scale + 1} base={7 * scale + 1} scaleW={c.w} scaleH={c.h} pages=1 packed=0 "
              "alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0",
              f'page id=0 file="{name}.png"', f"chars count={len(lines)}"]
    (ASSETS / f"{name}.fnt").write_text("\n".join(header + lines) + "\n")


if __name__ == "__main__":
    make_grass()
    make_path()
    make_hedge()
    make_puddle()
    make_bone()
    make_explosion()
    make_car()
    make_wheel()
    make_arms()
    make_dog()
    make_buttons()
    make_font("font_small", 1)
    make_font("font_big", 2)
