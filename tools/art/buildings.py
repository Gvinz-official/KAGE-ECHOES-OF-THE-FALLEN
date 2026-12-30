"""Крупные предметы: дома, деревья, помосты, очаг, трон-залы. Рисует world.py."""
import math, random
import numpy as np
from rig import ang, ramp, mix
from thing import Mat, make, wood, stone, iron, cloth

DARK = (12, 9, 20)


def lattice(c, x0, y0, x1, y1, step_x, step_y, frame, colors, light):
    """Бумажное окно: свет, решётка, рама."""
    v = 1 - np.hypot((c.x - (x0 + x1) / 2) / (x1 - x0), (c.y - (y0 + y1) / 2) / (y1 - y0)) * 1.25 if light else (y1 - c.y) / (y1 - y0)
    c.shade(c.area(x0, y0, x1, y1), v, colors)
    t = .5 if c.fine else 1
    x = x0 + step_x
    while x < x1 - 1: c.rect(x, y0, x + t, y1, frame[0]); x += step_x
    y = y0 + step_y
    while y < y1 - 1: c.rect(x0, y, x1, y + t, frame[0]); y += step_y
    for a in ((x0 - 2, y0 - 2, x1 + 2, y0), (x0 - 2, y1, x1 + 2, y1 + 2), (x0 - 2, y0 - 2, x0, y1 + 2), (x1, y0 - 2, x1 + 2, y1 + 2)): c.box(*a, frame, base=1.3, r=1)


def planks(c, x0, x1, y0, y1, step, mat, seed=3):
    r = random.Random(seed); x = x0
    while x < x1:
        e = min(x + step, x1); c.box(x, y0, e, y1, mat, base=r.uniform(.45, 1.05), r=.9, axis='y')
        if c.fine:
            for y in (y0 + 5, y1 - 5): c.rect(x + step / 2 - .5, y, x + step / 2, y + .5, mat[0])
        x = e


def noren(c, x0, y0, x1, y1, mat, parts, crest):
    """Полотнища над входом; низ рваный."""
    w = (x1 - x0) / parts; r = random.Random(int(x0 + y1))
    for i in range(parts):
        a, b = x0 + i * w, x0 + (i + 1) * w; low = [y1 - r.uniform(0, 5) for _ in range(4)]
        c.poly([(a, y0), (b, y0), (b, low[0]), (a + w * .7, low[1]), (a + w * .4, low[2] + 2), (a, low[3])], mat, base=1.3, round_=2, folds=[((a + w * .35, y0 + 3), (a + w * .3, y1 - 6), .4), ((a + w * .72, y0 + 2), (a + w * .76, y1 - 5), 2)])
    x, y = (x0 + x1) / 2, y0 + (y1 - y0) * .42; m = np.hypot(c.x - x, c.y - y)
    c._put((m < 5.6) & (m > 4.2 + .5 * c.fine), crest, False)
    if c.fine: c.spot(x, y, 1.6, 1.6, crest); [c.line(ang((x, y), a, 1.5), ang((x, y), a, 4.4), crest) for a in (30, 150, 270)]


def house(c):
    wall, beam = wood((30, 22, 33), (62, 48, 58), (92, 72, 78)), wood((22, 16, 27), (54, 40, 48), (104, 80, 78)); red = cloth((46, 15, 28), (102, 34, 46), (146, 58, 62))
    planks(c, 10, 182, 3, 80, 6, wall)
    for y in (22, 45): c.rect(10, y, 182, y + (.5 if c.fine else 1), wall[0])
    lattice(c, 58, 14, 95, 66, 9, 12, beam, [(66, 57, 76), (82, 72, 92), (102, 92, 108)], False)
    for hole in ([(68, 40), (71, 38.6), (75, 38), (74, 44), (75, 49), (69, 50), (70, 45)], [(86, 28), (93, 27), (94, 33), (92, 37), (90, 31)], [(60, 57), (66, 56), (64, 61)]):
        c.flat(hole, DARK)
        if c.fine: c.line(hole[0], hole[1], (138, 126, 140)); c.line(hole[1], hole[2], (138, 126, 140))
    if c.fine: [c.line(a, b, (60, 50, 70)) for a, b in (((75, 44), (82, 47)), ((78, 20), (84, 26)), ((90, 37), (88, 46)))]
    c.rect(102, 14, 138, 80, DARK)  # тёмный проход, створка сошла с петель
    c.shade(c.area(114, 50, 138, 80), (c.y - 50) / 46, [DARK, (24, 18, 32), (34, 26, 42)])
    c.poly([(102, 14), (113, 14), (123, 80), (102, 80)], wall, base=1.1, round_=1.4, axis='y', folds=[((107, 15), (112, 79), 0), ((103, 40), (117, 40), .2), ((103, 43), (118, 43), 2)])
    c.box(125, 60, 135, 62, wall, r=1)
    c.rect(146, 18, 173, 45, DARK)
    if c.fine: c.shade(c.area(146, 30, 173, 45), (c.y - 30) / 30, [DARK, (26, 20, 36)])
    for a in ((144, 16, 175, 18), (144, 44, 175, 46), (144, 16, 146, 46), (173, 16, 175, 46)): c.box(*a, beam, base=1.2, r=1)
    for y, t in ((22, -2), (32, 3)): c.poly([(142, y), (177, y + t), (177, y + t + 4.4), (142, y + 4.4)], beam, base=1.7, round_=1.6); [c.rect(x, y + 1.6, x + 1, y + 2.6, (22, 16, 26)) for x in (145, 173)]
    noren(c, 16, 20, 47, 51, red, 4, (178, 138, 102))
    for x in (10, 52, 96, 138, 177): c.box(x, 0, x + 5, 80, beam, base=1.2, r=2, axis='y')
    c.box(10, 66, 182, 70, beam, base=1.2, r=1.6); c.box(0, 0, 192, 5, beam, base=1.3, r=1.8)
    if c.fine:
        for x in (11.5, 53.5, 97.5, 139.5, 178.5): c.spot(x + 1, 68, .8, .8, (112, 92, 92)); c.spot(x + 1, 67.8, .4, .4, (160, 138, 130))
        r = random.Random(4)
        for x in range(3, 190, 7): c.rect(x, 5, x + 3, 6.5 + r.random(), (26, 19, 30))  # торцы стропил
        for _ in range(26): x = r.uniform(10, 180); c.line((x, 80), (x + r.uniform(-1.5, 1.5), 80 - r.uniform(2, 6)), r.choice([(52, 48, 60), (70, 62, 70)]))
    c.tint((.62, .62, .74))


def townhouse(c):
    wall, beam = wood((34, 22, 38), (62, 42, 58), (92, 62, 76)), wood((22, 14, 27), (62, 40, 50), (118, 76, 78)); tile = stone((38, 20, 36), (84, 46, 62), (138, 82, 88)); red = cloth((70, 14, 30), (152, 36, 50), (206, 72, 70))
    LIT, OFF = [(150, 62, 54), (206, 104, 64), (244, 158, 88), (255, 204, 130)], [(26, 20, 34), (38, 30, 46), (50, 40, 58)]
    planks(c, 8, 152, 14, 128, 5, wall, 8)
    for a, lit in (((20, 28, 57, 51), 1), ((66, 28, 95, 51), 0), ((104, 28, 141, 51), 1), ((18, 84, 61, 113), 0), ((108, 84, 143, 113), 1)): lattice(c, *a, 6, 8, beam, LIT if lit else OFF, lit)
    if c.fine:  # кто-то стоит у окна
        shade = (128, 56, 50); c.spot(131, 95, 3, 3.4, shade); c.flat([(125, 113), (127, 101), (131, 98), (135, 101), (138, 113)], shade); c.line((136, 104), (140, 96), shade)
        for x in range(108, 143, 6): c.rect(x, 84, x + .5, 113, beam[0])
        c.box(18, 53, 60, 55, beam, base=1.6, r=1); c.box(102, 53, 143, 55, beam, base=1.6, r=1)
    c.rect(70, 82, 101, 128, (13, 9, 18)); c.shade(c.area(70, 100, 101, 128), (c.y - 98) / 60, [(13, 9, 18), (40, 22, 32)])
    for x in (8, 62, 102, 148): c.box(x, 16, x + 4, 128, beam, base=1.2, r=1.8, axis='y')
    c.box(68, 80, 103, 84, beam, base=1.5, r=1.4); noren(c, 70, 84, 101, 103, red, 3, (232, 188, 128))
    for y0 in (0, 60):  # черепичные навесы
        c.poly([(0, y0 + 16), (12, y0 + 4), (147, y0 + 4), (159, y0 + 16)], tile, base=.9, round_=1.4, axis='x')
        for i in range(27):
            t = i / 26; a, b = (mix(12, 147, t), y0 + 5), (mix(1.5, 157.5, t), y0 + 16)
            if c.fine: c.capsule(a, b, .8, 1.3, tile, shade=-.1); c.spot(b[0], y0 + 15.8, 1.3, 1.3, tile[2]); c.spot(b[0], y0 + 15.8, .5, .5, tile[0])
            elif i % 2 == 0: c.line(a, b, tile[0])
        if c.fine:
            for k in (8, 11.5): c.shade(c.area(0, y0 + k, 160, y0 + k + .5) & c.a, c.x * 0, [tile[0], tile[0]])
        c.box(10, y0 + 2, 149, y0 + 5, tile, base=2, r=1.4); c.box(1, y0 + 17, 159, y0 + 18.5, beam, base=.4, r=1)
        for x in (10, 146): c.ellipse((x + 1.5, y0 + 3.5), 2.4, 2.4, tile)
    c.box(8, 122, 152, 128, stone((22, 16, 28), (52, 38, 52), (82, 62, 76)), r=2)
    c.tint((.68, .62, .72))


def limb(c, p, q, w0, w1, bark):
    if w0 < 1.5: c.line(p, q, bark[1])
    else: c.capsule(p, q, w0 / 2, max(.5, w1 / 2), bark, sep=False)


def grow(c, x, y, l, a, w, bark, least, chance, shrink, spread, ends, k=0):
    if k > least[0] or l < 4: ends.append((x, y, a)); return
    ex, ey = x + math.cos(a) * l, y + math.sin(a) * l; mid = ((x + ex) / 2 + math.sin(k * 2.1 + x) * l * .06, (y + ey) / 2)
    limb(c, (x, y), mid, w, w * .82, bark); limb(c, mid, (ex, ey), w * .82, w * .64, bark)
    for s in (-1, 1):
        if k == 0 or random.random() < chance: grow(c, ex, ey, l * random.uniform(*shrink), a + s * random.uniform(*spread), w * .62, bark, least, chance, shrink, spread, ends, k + 1)


def roots(c, x, y, half, bark):
    for d, r in ((-half, 2.2), (half, 2.2), (-half * .55, 2.8), (half * .5, 2.8)): c.capsule((x + d * .25, y - 14), (x + d, y - 1), 4.2, r * .7, bark, sep=False)


def dead_tree(c):
    random.seed(6); bark = wood((22, 18, 32), (62, 54, 76), (104, 94, 122)); ends = []
    roots(c, 63, 112, 14, bark); grow(c, 62, 106, 30, -1.66, 10, bark, (6,), .9, (.62, .82), (.25, .7), ends)
    if c.fine:
        for x, y, a in ends: [c.line((x, y), ang((x, y), math.degrees(a) + d, 4), bark[1]) for d in (-28, 22)]
        c.spot(62, 92, 1.7, 2.8, (16, 12, 24)); c.spot(62.6, 91.6, .8, 1.8, (8, 6, 14))  # дупло


def sakura(c):
    bark = wood((30, 21, 36), (74, 56, 78), (122, 98, 122)); ends = []
    roots(c, 77, 128, 16, bark); grow(c, 76, 118, 32, -1.62, 11, bark, (5,), 1, (.66, .84), (.3, .75), ends)
    r = random.Random(9)
    for color, dy, n in (((96, 46, 84), 3, 5), ((160, 84, 122), 0, 5), ((222, 146, 172), -2, 3), ((250, 206, 214), -4, 1)):
        for x, y, _ in ends:
            for _ in range(n):
                px, py, s = x + random.gauss(0, 7), y + random.gauss(0, 5) + dy, random.randint(1, 3)
                if not c.fine: c.spot(px, py, s + .4, s * .8 + .4, color); continue
                c.spot(px, py, s * .8 + .3, s * .6 + .3, color)
                for _ in range(3 + s):  # отдельные цветки по краю облака
                    a = r.uniform(0, 360); q = ang((px, py), a, s + .3); k = r.uniform(.88, 1.12); c.spot(*q, .75, .65, tuple(min(255, int(v * k)) for v in color))


def bamboo(c):
    for x, top, col in ((10, 0, (34, 48, 62)), (38, 4, (30, 42, 56)), (24, 10, (44, 64, 74)), (50, 16, (52, 76, 82))):
        lean = random.uniform(-.04, .04); mat = Mat(ramp(tuple(v // 2 for v in col), tuple(min(255, v + 12) for v in col), tuple(min(255, v + 46) for v in col))); at = lambda y: x + 1.8 + (112 - y) * lean
        y = 112
        while y > top:
            e = max(top, y - 16 + (112 - y) * .02); c.capsule((at(y), y), (at(e), e + .6), 1.75, 1.65, mat)
            c.line((at(e) - 2, e), (at(e) + 2, e), mat[3] if c.fine else mat[0])
            if c.fine: c.line((at(e) - 2, e + .6), (at(e) + 2, e + .6), mat[0])
            y = e
        for _ in range(9):
            y = random.randint(top + 2, 70); s = random.choice([-1, 1]); q = (at(y) + s * random.randint(5, 10), y + random.randint(2, 7)); leaf = random.choice([(44, 70, 76), (66, 98, 96), (34, 52, 62)])
            c.line((at(y), y), q, leaf)
            if c.fine:
                for t, d in ((.45, 4), (.75, 5), (1, 4)):
                    p = mix((at(y), y), q, t); e = (p[0] + s * d, p[1] + d * .55); c.flat([p, (p[0] + s * d * .5, p[1] - .2), e, (p[0] + s * d * .4, p[1] + 1.5)], leaf); c.line(p, e, tuple(min(255, v + 22) for v in leaf))


def snow_pine(c):
    trunk = wood((30, 26, 42), (70, 62, 84), (110, 102, 130)); c.capsule((40, 94), (40, 128), 2.8, 3.4, trunk)
    green = Mat(ramp((14, 28, 44), (32, 60, 78), (58, 98, 112)), 'cloth'); snow = Mat(ramp((132, 158, 196), (206, 224, 242), (250, 253, 255))); r = random.Random(12)
    for i in reversed(range(6)):
        y = 18 + i * 15; w = 12 + i * 5; n = 4 + i
        def edge(half, top, low, deep):
            pts = [(40, top)]
            for k in range(-n, n + 1): x = 40 + half * k / n; b = low + (1 - abs(k) / n) * 3; pts += [(x, b + deep * (.5 + .5 * ((k * 5 + i) % 3) / 2)), (x + half / n * .5, b - deep * .4)]
            return pts[:-1]
        c.poly(edge(w, y - 16, y + 6, 4.5), green, base=.8, round_=3, axis='y')
        if c.fine:
            for _ in range(20 + i * 6): t = r.uniform(-1, 1); x = 40 + w * t * .92; b = y + 7 + (1 - abs(t)) * 3; c.line((x, b - 5), (x + t * 2.4, b + r.uniform(0, 2.4)), r.choice([green[1], green[2], green[0]]))
        c.poly(edge(w * .8, y - 17, y - 2, 3.4), snow, base=1.5, round_=4)
        if c.fine:
            for _ in range(8 + i * 3): t = r.uniform(-.75, .75); c.line((40 + w * t * .8, y - 3 + r.uniform(-3, 2)), (40 + w * t * .8 + t * 2, y + 1), snow[0])


def timber(c):
    w, metal = wood((32, 22, 32), (88, 64, 66), (140, 106, 90)), iron((30, 30, 46), (86, 88, 116), (150, 154, 188))
    for x in (6, 78): c.box(x, 12, x + 12, 96, w, base=1, r=2.6, axis='y')
    for x, t in ((18, 1), (78, -1)): c.poly([(x, 13), (x + t * 6, 13), (x + t * 17, 13), (x, 33), (x, 26)], w, base=1.1, round_=2)
    c.box(0, 2, 96, 14, w, base=1.1, r=2.6)
    for x in (12, 84):
        c.box(x - 7, 11, x + 7, 15, metal, r=1.4); c.box(x - 7, 84, x + 7, 88, metal, r=1.4)
        for y in (13, 86): [c.spot(x + d, y, .9, .9, metal[3]) for d in (-4.5, 4.5)]
    if c.fine:
        for x, y in ((3, 8), (93, 8)):  # годовые кольца на торцах
            for k in (3.4, 2.2, 1): m = np.hypot(c.x - x, c.y - y); c._put((m < k) & (m > k - .6), w[0] if k != 2.2 else w[2], False)
        for x, y, h in ((10, 30, 22), (14.5, 52, 18), (82, 40, 26), (87, 26, 14)): c.line((x, y), (x + .8, y + h), w[0]); c.line((x + .5, y + 1), (x + 1.3, y + h - 1), w[2])
        c.line((34, 14), (35, 30), (120, 104, 92)); c.poly([(32, 30), (38, 30), (38.5, 37), (31.5, 37)], metal, round_=1.4); c.rect(33, 31, 37, 36, (244, 170, 88)); c.rect(34, 32, 36, 35, (255, 230, 170))  # лампа


def furnace(c):
    r = random.Random(3); tones = [stone((34, 26, 38), (72, 56, 68), (108, 84, 92)), stone((30, 22, 36), (60, 46, 62), (94, 72, 82)), stone((40, 26, 34), (84, 60, 66), (122, 90, 92))]
    c.flat([(4, 12), (92, 12), (96, 96), (0, 96)], (20, 15, 24))
    for row in range(14):
        y = 12 + row * 6; a, b = 4 - row * .3, 92 + row * .3; x = a - (row % 2) * 7
        while x < b:
            w = 13 + r.randint(-2, 2); p, q = max(x, a), min(x + w, b)
            if q - p > 1.5: c.box(p, y, q, y + 5.4, r.choice(tones), base=r.uniform(.8, 1.3), r=1.5)
            x += w + .6
    c.box(0, 5, 96, 13, stone((40, 30, 42), (96, 74, 82), (156, 122, 118)), base=1.3, r=2.6)
    c.tint((.8, .8, .86))  # кирпич темнее бойцов
    arch = lambda k: (np.hypot((c.x - 48) / (24 + k), (c.y - 66) / (30 + k)) < 1) & (c.y < 66) | (abs(c.x - 48) < 24 + k) & (c.y >= 66)
    for a in range(180, 361, 18):  # клинчатый свод
        p, q = (48 + math.cos(math.radians(a - 8)) * 25, 66 + math.sin(math.radians(a - 8)) * 31), (48 + math.cos(math.radians(a + 8)) * 25, 66 + math.sin(math.radians(a + 8)) * 31)
        s, t = (48 + math.cos(math.radians(a - 8)) * 32, 66 + math.sin(math.radians(a - 8)) * 38), (48 + math.cos(math.radians(a + 8)) * 32, 66 + math.sin(math.radians(a + 8)) * 38); c.poly([p, s, t, q], tones[2], base=1.5, round_=1.6)
    c._put(arch(0), (18, 10, 18))
    fire = (c.y - 44) / 52 - np.abs(c.x - 48) / 34 + np.sin(c.x * .8 + np.sin(c.y * .22) * 1.6) * .16 + np.sin(c.x * 1.7 - c.y * .3) * .06
    c.shade(arch(-1) & (fire > .04), fire * 1.05, [(74, 20, 30), (140, 36, 36), (212, 78, 42), (250, 146, 62), (255, 206, 118), (255, 238, 186)], glow=True)
    for x in range(26, 72, 8): c.capsule((x + .5, 60), (x + .5, 96), .9, .9, iron((20, 15, 26), (52, 40, 52), (110, 70, 64)))
    c.capsule((25, 74), (71, 74), 1, 1, iron((20, 15, 26), (52, 40, 52), (110, 70, 64)))
    if c.fine: [c.spot(r.uniform(32, 64), r.uniform(38, 58), .5, .5, (255, 180, 90), glow=True) for _ in range(12)]


def gold_screen(c):
    leaf = [ramp((112, 74, 42), (190, 138, 76), (232, 188, 112)), ramp((96, 62, 38), (164, 116, 64), (206, 160, 94))]; lac = wood((26, 9, 22), (70, 24, 42), (122, 46, 62)); r = random.Random(5)
    for i in range(4):
        x = i * 24
        c.box(x, 4, x + 23, 64, leaf[i % 2], base=1.5, r=1)
        for gx in range(4 * c.fine):  # листочки золота
            for gy in range(10): c.box(x + gx * 6, 4 + gy * 6, min(x + gx * 6 + 6, x + 23), min(4 + gy * 6 + 6, 64), Mat(leaf[i % 2], 'cloth'), base=r.uniform(1, 1.7), r=.5)
    c.shade(np.hypot(c.x - 67, c.y - 23) < 13, (c.y - 8) / 34, [(206, 58, 58), (178, 36, 48), (132, 24, 44)], dither=.6)
    c.shade((c.y > 57 + np.sin(c.x * .11) * 3) & (c.y < 64) & (c.x < 95), (c.y - 54) / 12, [(120, 84, 62), (78, 52, 58)])  # туман у земли
    ink = wood((26, 16, 32), (58, 38, 56), (92, 66, 80)); path = [(2, 63), (10, 48), (22, 38), (30, 27), (41, 33), (54, 41), (72, 46), (92, 58)]
    for k in range(7): c.capsule(path[k], path[k + 1], 3 - k * .36, 2.7 - k * .36, ink, sep=False)
    for x, y, w in ((28, 25, 9), (42, 32, 8), (16, 41, 8), (58, 39, 7), (74, 44, 6)):
        c.ellipse((x, y), w, 3.6, Mat(ramp((30, 28, 42), (58, 62, 70), (98, 108, 96))))
        if c.fine: [c.line((x + d, y - 1), (x + d * 1.12, y - 3.4 + abs(d) * .16), (112, 122, 106) if d % 2 else (44, 44, 56)) for d in range(-int(w) + 1, int(w))]
    if c.fine:
        for x, y in ((80, 14), (86, 11), (83, 18)): c.line((x - 3, y - 1), (x, y), ink[0]); c.line((x, y), (x + 3, y - 1.4), ink[0])  # журавли
    for x0 in range(0, 96, 24):
        for a in ((x0, 3, x0 + 23, 5), (x0, 62, x0 + 23, 64), (x0, 3, x0 + 1.5, 64), (x0 + 21.5, 3, x0 + 23, 64)): c.box(*a, lac, base=1.2, r=1)
        if c.fine:
            for x, y in ((x0, 3), (x0 + 20, 3), (x0, 61), (x0 + 20, 61)): c.box(x, y, x + 3, y + 3, Mat(ramp((104, 68, 36), (216, 166, 84), (255, 228, 146))), r=1)


def broken_pillar(c):
    red, gold = Mat(ramp((40, 11, 25), (128, 34, 48), (186, 70, 70)), 'wood'), iron((104, 68, 36), (216, 166, 84), (255, 228, 146))
    c.round_(8, 8, 24, 128, red)
    top = [(6, 0), (26, 0), (24, 20), (21, 17), (18, 13), (16, 18), (13, 23), (11, 16), (8, 13), (6, 14)]; c.cut(top)
    for a, b in zip(top[2:-1], top[3:]): c.line((a[0], a[1] + .6), (b[0], b[1] + .6), (212, 160, 128))
    if c.fine:
        for pts in ([(13, 23), (14, 33), (12, 41), (14, 52)], [(21, 17), (20, 26), (22, 37)], [(10, 115), (12, 104), (11, 96)]):
            for a, b in zip(pts, pts[1:]): c.line(a, b, (28, 8, 20)); c.line((a[0] + .6, a[1]), (b[0] + .6, b[1]), (178, 78, 76))
        for y in range(44, 112, 8): c.shade((np.abs(np.hypot(c.x - 16, c.y - y) - 3) < .3) & c.a, c.x * 0, [(156, 58, 60)] * 2)  # узор
    for y in (30, 116):
        c.round_(6, y, 26, y + 8, gold); c.rect(6, y, 26, y + (.5 if c.fine else 1), gold[3]); c.rect(6, y + 7.5 - .5 * (not c.fine), 26, y + 8, gold[0])
        if c.fine: [c.spot(x, y + 4, 1.1, 1.1, gold[0]) or c.spot(x, y + 3.8, .7, .7, gold[3]) for x in (9, 13.6, 18.4, 23)]


def puppet_stage(c):
    w, red, roof = wood((40, 22, 32), (112, 68, 58), (190, 130, 92)), cloth((66, 12, 28), (146, 32, 46), (204, 66, 64)), stone((62, 18, 32), (134, 46, 56), (206, 104, 82))
    c.box(2, 10, 94, 72, wood((26, 15, 28), (56, 32, 46), (84, 50, 60)), r=1.5, axis='y'); c.rect(10, 18, 86, 57, (17, 11, 25))
    d = np.hypot(c.x - 48, c.y - 36); c.shade(d < 14.5, 1 - d / 15, [(168, 84, 60), (214, 126, 76), (240, 168, 98), (255, 212, 146)])
    ink = (22, 13, 26)
    for x, f in ((41, 1), (55, -1)):  # две одинаковые куклы кланяются друг другу
        c.line((x, 18), (x, 36), (190, 40, 54)); c.line((x + 6 * f, 18), (x + 6 * f, 47), (190, 40, 54)); c.spot(x + f + .5, 38, 2.6, 2.6, ink); c.flat([(x - 2, 41), (x + 3, 41), (x + 5, 54), (x - 4, 54)], ink); c.line((x, 44), (x + 6 * f, 47), ink, width=2)
        if c.fine: c.spot(x - f * .6, 36.2, 1.3, 1, ink); c.line((x - f * 2.4, 35), (x + f, 36), (214, 170, 100)); c.line((x - 2.6, 46.5), (x + 3.6, 46.5), (120, 30, 42)); c.line((x - 3.4, 53), (x + 4.4, 53), (92, 52, 48))
    for s in (0, 1):
        m = lambda x: 96 - x if s else x
        for k in range(4):
            a, b = 10 + k * 5, 15.4 + k * 5; c.poly([(m(a), 18), (m(b), 18), (m(9 + b * .62), 40), (m(6 + b * .56), 57), (m(6 + a * .45), 57), (m(6 + a * .5), 40)], red, base=1.4 - .3 * (k % 2), round_=2.2)
        c.capsule((m(10), 42), (m(20), 40), 1, 1, Mat(ramp((130, 86, 44), (226, 176, 98))))
        if c.fine: c.line((m(18), 41), (m(18.6), 47), (226, 176, 98)); c.spot(m(18.6), 48, .9, 1.4, (226, 176, 98))
    if c.fine:
        for x in range(10, 86, 8): c.poly([(x, 18), (x + 8, 18), (x + 6, 22), (x + 4, 23.4), (x + 2, 22)], red, base=1.8, round_=1.6); c.line((x + 2, 22.4), (x + 6, 22.4), (226, 176, 98))
    c.poly([(0, 11), (8, 1), (88, 1), (96, 11)], roof, base=1.1, round_=1.6)
    if c.fine: [c.line((mix(8, 88, t), 2), (mix(1, 95, t), 10.5), roof[0] if i % 2 else roof[2]) for i, t in enumerate(np.linspace(0, 1, 33))]
    c.box(7, 0, 89, 2.4, roof, base=2, r=1); c.box(0, 10, 96, 12, Mat(ramp((130, 86, 44), (226, 176, 98), (255, 220, 150))), base=1.5, r=1)
    c.box(2, 57, 94, 61, w, base=1.6, r=1.6); c.box(2, 61, 94, 72, w, base=.7, r=1.5, folds=[((x, 62), (x, 71), 0) for x in range(13, 94, 11)])
    for x in (4, 88): c.box(x, 11, x + 4, 72, w, base=1, r=1.8, axis='y')


def frozen_monk(c):
    side = [(6, 71), (2, 40), (10, 14), (24, 2), (38, 8), (46, 30), (44, 71)]; c.poly(side, Mat(ramp((58, 92, 146), (96, 144, 198), (166, 212, 242))), base=1.2, round_=5)
    c.flat([(10, 71), (8, 42), (14, 18), (24, 8), (30, 71)], (110, 160, 210)); robe, skin = cloth((38, 46, 78), (62, 74, 112), (92, 110, 150)), ramp((52, 64, 100), (88, 104, 142), (116, 138, 172))
    c.poly([(11, 71), (14, 36), (18, 29), (24, 27), (30, 29), (34, 36), (37, 71)], robe, base=1, round_=4, folds=[((24, 48), (22, 70), .2), ((17, 44), (15, 70), .3), ((31, 44), (33, 70), .3), ((18, 32), (26, 44), 2), ((30, 31), (24, 42), .2)])
    c.ellipse((24, 21), 5.6, 6.4, skin); c.capsule((16, 40), (23, 44), 2.4, 1.8, robe); c.capsule((32, 40), (25, 44), 2.4, 1.8, robe); c.poly([(22, 45), (24, 38), (26, 45)], skin, round_=1.6)
    if c.fine: [c.line((x, 21.5), (x + 2, 21.8), (34, 42, 72)) for x in (21, 25)]; c.line((23, 25), (25.4, 25), (44, 54, 88)); [c.spot(*ang((24, 44), a, 4.6), .7, .7, (128, 92, 100)) for a in range(20, 170, 22)]
    haze = c.a & ((c.x + c.y * .5) % 23 < 5); c.rgb[haze] = c.rgb[haze] * .72 + np.array((186, 224, 248)) * .28  # блики льда поверх монаха
    for a, b, k in (((10, 14), (14, 44), 1), ((14, 44), (8, 70), 1), ((38, 8), (34, 34), 0), ((34, 34), (42, 60), 0), ((24, 2), (26, 14), 2), ((2, 40), (14, 44), 0), ((34, 34), (46, 30), 0)): c.line(a, b, ((150, 198, 236), (176, 218, 246), (220, 244, 255))[k])
    for a, b in zip(side[1:], side[2:-1]): c.line((a[0] + .6, a[1] + .6), (b[0] - .4, b[1] + .6), (240, 252, 255))
    if c.fine: [c.spot(x, y, r, r, (206, 234, 250)) for x, y, r in ((40, 50, .8), (38, 44, .5), (12, 56, .6), (41, 57, .5), (13, 30, .7))]; [c.line(a, b, (196, 230, 250)) for a, b in (((38, 62), (42, 68)), ((40, 66), (37, 70)), ((12, 60), (16, 66)))]
    c.capsule((4, 71), (45, 71), 1.8, 1.8, Mat(ramp((150, 176, 210), (224, 238, 250), (255, 255, 255))))


def prayer_flags(c):
    pole = wood((52, 40, 50), (112, 92, 96), (160, 136, 130)); rope = lambda t: (3.5 + t * 89, 8 + math.sin(t * math.pi) * 16)
    for x in (3.5, 92.5): c.capsule((x, 6), (x, 64), 1.3, 1.5, pole); c.ellipse((x, 4.6), 1.9, 1.9, Mat(ramp((104, 68, 36), (216, 166, 84), (255, 228, 146))))
    for i in range(30): c.line(rope(i / 30), rope((i + 1) / 30), (176, 180, 204))
    for i, col in enumerate(((62, 92, 160), (210, 220, 236), (172, 52, 60), (70, 124, 104), (206, 164, 84), (62, 92, 160), (210, 220, 236))):
        t = (5 + i * 12.2) / 89; (x, y), (u, v) = rope(t), rope(t + .095); mat = cloth(tuple(int(k * .5) for k in col), col)
        c.poly([(x, y), (u, v), (u + 2.4, v + 6), (u + 1.6, v + 12), (u - 3, v + 10.5), (x + 2.4, y + 13), (x + 1.6, y + 6)], mat, base=1.6, round_=2, folds=[((x + 3, y + 1), (x + 4.4, y + 11), .7), ((x + 6, y + 1), (x + 7.4, y + 10), 2.4)])
        if c.fine: [c.line((x + 3 + k * .3, y + 3 + k * 1.8), (x + 6.4 + k * .3, y + 3.2 + k * 1.8), mat[0]) for k in range(4)]


def prism(c, x, y, h, w, lean, cols):
    """Кристалл: три грани, светлые рёбра, у подробного — блики внутри. h < 0 растёт вниз."""
    s = 1 if h > 0 else -1; t = (x + lean, y - h); n = y - h + s * w * 1.6; k = lean * .8; v = np.clip((y - c.y) / h, 0, 1)
    def side(a, b, lo, hi): c.shade(c._mask([(x + a, y), (x + a + k, n), t, (x + b + k, n), (x + b, y)]), v if c.fine else v * 0 + .5, [lo, mix(lo, hi, .5), hi], dither=.7)
    side(-w, w, mix(cols[1], cols[0], .35), mix(cols[1], cols[2], .3)); side(-w, -w * .2, mix(cols[0], (0, 0, 0), .15), mix(cols[0], cols[1], .5))
    c.line((x - w * .2, y), (x - w * .2 + k, n), cols[2]); c.line((x - w * .2 + k, n), t, cols[2]); c.line((x + w, y), (x + w + k, n), cols[3]); c.line((x + w + k, n), t, cols[3])
    if c.fine:
        c.line((x - w + k, n), (x - w * .2 + k, n + s * w * .3), cols[2]); c.line((x - w * .2 + k, n + s * w * .3), (x + w + k, n), cols[2])
        if w > 3: c.line((x + w * .35 + k * .6, y - h * .6), (x + w * .35 + k * .3, y - h * .3), cols[3]); c.line((x + w * .6 + k * .7, y - h * .7), (x + w * .6 + k * .6, y - h * .55), cols[3])


def crystals(items, cols): return lambda c: [prism(c, x, y, h, w, l, cols) for x, y, h, w, l in items]


def lift(c):
    w, metal = wood((44, 30, 36), (112, 82, 72), (190, 150, 112)), iron((38, 38, 58), (92, 94, 126), (170, 174, 206))
    for x in range(6, 58, 11): c.box(x, 0, min(x + 11, 58), 8, w, base=1.2, r=1.5)
    c.box(0, 8, 64, 11, metal, r=1.2); c.rect(0, 0, 64, .5 if c.fine else 1, w[3])
    for x in (0, 58): c.box(x, 0, x + 6, 11, metal, base=1.2, r=1.8); c.spot(x + 3, 5.5, 1.2, 1.2, metal[0]); c.spot(x + 2.8, 5.2, .7, .7, (214, 218, 240))
    if c.fine: [c.spot(x + d, y, .5, .5, metal[2]) for x in range(6, 58, 11) for d in (2, 9) for y in (3, 6)]


def ice_ledge(c):
    ice = Mat(ramp((72, 118, 176), (138, 188, 228), (226, 246, 255)))
    for x in range(2, 47, 5): h = 3 + (x * 7) % 6; c.poly([(x - 2.4, 6), (x + .3, 6.6 + h), (x + 2.8, 6)], ice, base=1.2, round_=1.6)
    c.box(0, 0, 48, 7, ice, base=1.4, r=2.4)
    for x in (11, 29, 38): c.line((x, 1), (x + 3, 6), (86, 130, 188)); c.line((x + 1, 1), (x + 4, 6), (222, 244, 255))
    if c.fine: [c.line(a, b, (96, 142, 198)) for a, b in (((12.6, 3.6), (17, 5)), ((30, 3), (26, 5)), ((40, 4), (45, 3)))]; [c.spot(x, y, .5, .5, (232, 248, 255)) for x, y in ((6, 4), (21, 3), (34, 5), (45, 5))]
    c.capsule((0, .4), (48, .4), 1.4, 1.4, Mat(ramp((190, 214, 238), (240, 249, 255), (255, 255, 255))))


def door_planks(c):  # две доски, стыкуются по длине
    m = np.array(ramp((38, 24, 31), (88, 58, 55), (126, 86, 70)), float); k = c.x % 8; from thing import grain
    v = 1.3 - (k > 6) * .6 + (k < 2) * .6 + (grain('wood', c.w, c.h).T * 1.1 if c.fine else 0); v = np.clip(np.round(v * 2) / 2, 0, 3); lo = np.floor(v).astype(int); f = (v - lo)[..., None]
    c._put(c.x > 0, m[lo] * (1 - f) + m[np.minimum(lo + 1, 3)] * f, False); c._put(k < (.5 if c.fine else 1), (22, 13, 22), False)
    for x, y in ((3, 4), (12, 9), (5, 12), (11, 2)): c.line((x, y), (x, y + 3), (50, 31, 38))


def cracked_wall(c):  # кладка 16×32 стыкуется по высоте; трещины светятся в игре
    c.rect(0, 0, 16, 32, (16, 12, 24)); r = random.Random(7); m = stone((36, 28, 48), (76, 60, 88), (116, 94, 124))
    for y, h, cutx in ((0, 11, 9), (11, 10, 4), (21, 11, 12)):
        for a, b in ((0, cutx), (cutx, 16)): c.box(a + .5 * (a > 0), y + .5, b - .5 * (b < 16), y + h - .5, m, base=r.uniform(.8, 1.4), r=1.8)
    if c.fine: [c.line(a, b, (18, 13, 26)) for a, b in (((6, 1), (4, 6)), ((4, 6), (6, 10)), ((9, 13), (12, 17)), ((12, 17), (10, 20)), ((3, 23), (6, 28)))]


def scroll(found):
    def fn(c):
        w, silk = wood((54, 34, 42), (124, 82, 70), (178, 128, 98)), cloth((44, 20, 36), (92, 48, 66), (132, 78, 90)) if found else cloth((22, 17, 28), (44, 35, 52), (64, 52, 72))
        tones = [(166, 156, 160), (196, 188, 186), (212, 206, 200), (222, 216, 208)] if found else [(44, 40, 58), (54, 50, 70), (60, 56, 76), (66, 62, 82)]
        c.line((18, 0), (8, 5), (84, 54, 60)); c.line((18, 0), (28, 5), (84, 54, 60)); c.box(4, 6, 32, 54, silk, base=1.2, r=1.6)
        if c.fine: [c.spot(x, y, .6, .6, silk[3]) for y in (8, 50.5) for x in range(7, 31, 4)]
        edge = np.minimum(np.minimum(c.x - 5, 31 - c.x), np.minimum(c.y - 9, 49 - c.y)); c.shade(c.area(5, 9, 31, 49), edge / 5 + .2, tones, dither=.7)
        for y in (6, 54): c.capsule((2.4, y), (33.6, y), 1.6, 1.6, w); [c.ellipse((x, y), 1.4, 1.9, Mat(ramp((130, 86, 44), (226, 176, 98), (255, 220, 150)))) for x in (2, 34)]
        if not found: [c.line((x, y), (x + 4, y + 3), tones[0]) for x, y in ((12, 20), (22, 30), (15, 38))]
    return fn


def draw(group):
    m = lambda n, w, h, f, folder='props', power=.12: make(n, w, h, f, folder, power=power)
    if group == 'props': m('house', 192, 80, house, power=0); m('dead_tree', 128, 112, dead_tree, power=.2); m('bamboo', 64, 112, bamboo, power=0)
    if group == 'forest': m('sakura', 160, 128, sakura, power=.1)
    if group == 'city': m('townhouse', 160, 128, townhouse, power=0); m('puppet_stage', 96, 72, puppet_stage)
    if group == 'mines':
        m('timber', 96, 96, timber, power=.2); m('furnace', 96, 96, furnace); m('lift', 64, 11, lift, 'objects', 0)
        m('crystal_cluster', 64, 56, crystals([(x, 56, h, w, l) for x, h, w, l in ((14, 24, 5, -8), (50, 28, 5, 9), (24, 40, 7, -5), (41, 38, 6, 6), (32, 52, 8, 1), (20, 14, 4, -7), (46, 15, 4, 6))], [(38, 29, 86), (68, 54, 140), (110, 94, 184), (146, 132, 214)]))
        def emitter(c): c.box(4, 0, 28, 5, iron((36, 34, 52), (78, 76, 106), (130, 132, 166)), r=1.6); crystals([(9, 4, -10, 3, -3), (23, 4, -11, 3, 3), (16, 4, -18, 5, 0)], [(130, 116, 210), (196, 186, 255), (240, 236, 255), (255, 255, 255)])(c)
        m('light_crystal', 32, 24, emitter, 'objects'); m('falling_crystal', 20, 40, crystals([(5, 0, -18, 3, -1), (15, 0, -20, 3, 1), (10, 0, -39, 6, 0)], [(58, 42, 128), (104, 82, 206), (164, 144, 250), (206, 196, 255)]), 'objects')
    if group == 'snow': m('snow_pine', 80, 128, snow_pine, power=.1); m('frozen_monk', 48, 72, frozen_monk, power=.2); m('prayer_flags', 96, 64, prayer_flags); m('ice_ledge', 48, 16, ice_ledge, 'objects', 0)
    if group == 'empire': m('gold_screen', 96, 64, gold_screen); m('broken_pillar', 32, 128, broken_pillar, power=0)
    if group == 'objects': m('door_planks', 16, 16, door_planks, 'objects', 0); m('cracked_wall', 16, 32, cracked_wall, 'objects', 0)
    if group == 'memory': m('memory_scroll', 36, 58, scroll(True), 'objects'); m('memory_scroll_empty', 36, 58, scroll(False), 'objects')
