"""Плитки и фоны. Запуск из корня: python3 tools/art/scenery.py [имя функции ...]

Всё, что стоит на заднем плане, сначала лепится как рельеф (карта высот) и
освещается с той стороны, где луна, а уже потом сводится к короткой палитре.
Поэтому камни, горы и крыши получаются объёмными, а не плоскими силуэтами.
"""
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from world import BAYER, T, THEMES, crystal, edge_tile, noise, platform, seed, tones, tree, tuft

BG = 'assets/backgrounds/'
SIZE = 128  # сторона куска фактуры: 8 на 8 клеток


# --- Общее --------------------------------------------------------------------
def fbm(h, w, scale, octaves=4, stretch=1.0):
    """Шум из крупных и мелких пятен, тоже бесшовный."""
    v = sum(noise(h, w, max(scale / 2 ** k, .6), stretch) * .52 ** k for k in range(octaves))
    lo, hi = np.percentile(v, 1), np.percentile(v, 99)
    return np.clip((v - lo) / (hi - lo), 0, 1)


def slope(height, side=1, step=1):
    """Насколько место повёрнуто к свету. side: 1 — свет справа сверху, -1 — слева."""
    return height - np.roll(height, (step, -side * step), (0, 1))


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def steps(v, n):
    """0..1 -> n ступеней с решёткой на границах."""
    return np.clip(np.floor(v * n + bayer(*v.shape)), 0, n) / n


def tint(rgb, color, amount, n=10):
    k = steps(np.clip(amount, 0, 1), n)[..., None]
    return rgb * (1 - k) + np.array(color, float) * k


def more(colors, n):
    """Плавная палитра из n тонов по нескольким опорным."""
    at = np.linspace(0, len(colors) - 1, n)
    return [tuple(int(np.interp(a, range(len(colors)), [c[k] for c in colors])) for k in range(3)) for a in at]


def save(name, rgb, alpha=None):
    a = np.clip(rgb, 0, 255).astype(np.uint8)
    if alpha is not None: a = np.dstack([a, np.clip(alpha, 0, 255).astype(np.uint8)])
    Image.fromarray(a).save(BG + name)


# --- Плитки -------------------------------------------------------------------
def stones(count, squash=1.3):
    """Дикий камень: высота рельефа, расстояние до шва, номер камня."""
    s = SIZE; pts = np.random.rand(count, 2) * s
    y, x = np.mgrid[0:s, 0:s] + .5
    x = x + (noise(s, s, 9) - .5) * 7; y = y + (noise(s, s, 9) - .5) * 7
    d = []
    for px, py in pts:
        dx, dy = np.abs(x - px) % s, np.abs(y - py) % s
        d.append(np.hypot(np.minimum(dx, s - dx), np.minimum(dy, s - dy) * squash))
    d = np.array(d); order = np.argsort(d, axis=0); near = np.take_along_axis(d, order[:2], 0)
    return near[1] - near[0], order[0]


def bricks(rows, wide):
    """Кладка: камни разной ширины, у некоторых сбиты углы."""
    s = SIZE; edge = np.zeros((s, s)); own = np.zeros((s, s), int); cuts = [0]
    while cuts[-1] < s: cuts.append(cuts[-1] + random.choice(rows))
    cuts[-1] = s
    if s - cuts[-2] < min(rows) - 2: cuts.pop(-2)
    n = 0
    for y0, y1 in zip(cuts, cuts[1:]):
        x = start = random.randrange(s)
        while x < start + s:
            w = min(random.randint(*wide), start + s - x)
            if start + s - x - w < wide[0] * .6: w = start + s - x
            n += 1
            for yy in range(y0, y1):
                xs = np.arange(w); e = np.minimum(np.minimum(xs, w - 1 - xs), min(yy - y0, y1 - 1 - yy))
                edge[yy, (x + xs) % s] = e; own[yy, (x + xs) % s] = n
            x += w
    return edge * 1.7 + (noise(s, s, 3) - .5) * 2.4, own


def masonry(edge, own, pal, crack, bevel=5.0, rough=1.0):
    s = SIZE; tone = np.random.rand(own.max() + 1)[own]
    tilt = (np.random.rand(own.max() + 1)[own] - .5); y, x = np.mgrid[0:s, 0:s]
    body = np.clip(edge / bevel, 0, 1) ** .6
    grain = fbm(s, s, 7, 4)
    height = body * 5 + grain * 5.5 * rough
    v = .34 + slope(height, -1) * .15 + (tone - .5) * .3 + (fbm(s, s, 34, 2) - .5) * .3 + tilt * (grain - .5) * .4
    chip = noise(s, s, 2.2) > .93; v = v - chip * .16
    line = np.abs(noise(s, s, 15) - .5) < .012; v = np.where(line & (noise(s, s, 18) > .55), v - .22, v)  # трещины
    out = tones(np.clip(v, 0, 1), more(pal, 7), .55).astype(float)
    seam = edge < 1.3; out[seam] = np.array(crack) * (1 + .25 * (grain[seam, None] - .5))
    return out, height, seam


def boards(pal=((24, 16, 25), (40, 27, 34), (56, 38, 42), (78, 53, 53))):
    s = SIZE; pal = more(list(pal), 7); v = np.zeros((s, s)); seam = np.zeros((s, s), bool); nail = seam.copy()
    y = 0
    while y < s:
        h = random.choice([7, 8, 9, 10]); h = s - y if s - y - h < 7 else h
        grain = noise(s, s, 1.3, 11)[:h]; ring = np.sin(noise(s, s, 12, 5)[:h] * 38)
        v[y:y + h] = .42 + random.uniform(-.13, .13) + (grain - .5) * .28 + ring * .07
        v[y + 1] += .2; v[y + h - 1] -= .14; seam[y] = True
        for joint in (random.randrange(s), random.randrange(s)):
            seam[y:y + h, joint] = True; v[y + 1:y + h, (joint + 1) % s] += .14
            for dx in (-3, 4): nail[y + h // 2, (joint + dx) % s] = True
        if random.random() < .6:  # сучок
            kx, ky = random.randrange(s), y + h // 2; v[ky - 1:ky + 2, [(kx + q) % s for q in range(-2, 3)]] -= .2
        y += h
    out = tones(np.clip(v, 0, 1), pal, .5); out[seam] = (14, 9, 17); out[nail] = (112, 90, 84)
    return out.astype(float)


def face(theme):
    """Фактура толщи для темы: общая кладка и своя примета места."""
    if theme == 1: return boards()
    if theme == 10: return boards(((20, 19, 30), (36, 32, 44), (54, 47, 58), (82, 70, 74)))  # борт корабля
    s = SIZE; b = bayer(s, s); pal, crack = PALS[theme]
    if theme in (0, 4, 7, 11): edge, own = bricks((10, 11, 12, 13, 15), (13, 27)) if theme != 7 else bricks((16, 16, 20), (26, 44))
    elif theme == 14: edge, own = bricks((12, 11, 13, 12), (26, 48))  # кладка ярусов
    elif theme == 13: edge, own = bricks((7, 6, 9, 7, 8), (46, 90))  # стопки листов
    else: edge, own = stones({2: 40, 3: 46, 5: 36, 6: 38, 8: 30, 9: 42, 12: 40}[theme])
    out, height, seam = masonry(edge, own, pal, crack, 5 if theme not in (7, 13) else 3, {0: 1, 2: 1.2, 3: 1, 4: .8, 5: 1.3, 6: 1, 7: .45, 8: 1.5, 9: 1.2, 11: .7, 12: 1.4, 13: .5, 14: .5}[theme])
    big = fbm(s, s, 24, 3); lit = slope(height, -1) > .1
    def spill(where, colors, soft=.2):
        """Пятно поверх камня: мох, снег, копоть; рельеф под ним виден."""
        k = np.clip(where / soft, 0, 1); m = k > b * .95 + .02
        out[m] = tones(np.clip(.45 + slope(height, -1) * .16 + (big - .5) * .5, 0, 1), colors, .6)[m]
    if theme == 0:
        spill(big - .74, [(15, 14, 25), (24, 23, 36), (34, 33, 48)])  # копоть
    elif theme == 2:
        glint = (noise(s, s, 1.2) > .985) & lit & ~seam; out[glint] = (104, 140, 200)
        spill(big - .8, [(20, 30, 54), (28, 46, 74), (44, 74, 108)])  # сырость
    elif theme == 3:
        spill((big - .62) * .7 + (np.roll(seam, 2, 0) | np.roll(seam, 3, 0) | np.roll(seam, 4, 0)) * .16 * (big > .4) + (noise(s, s, 2) - .5) * .16, [(16, 32, 35), (24, 48, 46), (37, 68, 56), (62, 98, 70)], .3)
        for _ in range(7):  # корни
            x, y = random.randrange(s), random.randrange(s)
            for q in range(random.randint(30, 80)):
                x += random.choice([-1, 0, 0, 1]); y += 1; out[y % s, x % s] = (64, 52, 50); out[y % s, (x + 1) % s] = (26, 20, 26)
    elif theme == 4:
        red = np.random.rand(own.max() + 1)[own] > .86; out[red & ~seam] = out[red & ~seam] * (1.42, .9, .95)
        spill(big - .8, [(18, 12, 25), (27, 18, 34), (38, 26, 44)])
    elif theme == 5:
        vein = np.abs(fbm(s, s, 26, 4) - .5); m = (vein < .03) & (fbm(s, s, 16, 3) > .56)
        out[m & (b < .7)] = (70, 54, 132); out[m & (vein < .012)] = (112, 94, 192); out[m & (vein < .005) & (b > .6)] = (206, 194, 255)
    elif theme == 6:
        spill((big - .5) * .8 + (np.roll(seam, 2, 0) | np.roll(seam, 3, 0)) * .24 - .13, [(56, 80, 118), (80, 110, 150), (112, 144, 180), (158, 188, 214)], .3)
    elif theme == 7:
        gold = (edge > 3.4) & (edge < 5.2) & (np.random.rand(own.max() + 1)[own] > .7); out[gold] = (92, 58, 48); out[gold & lit] = (156, 108, 66)
        spill(big - .84, [(11, 8, 17), (20, 14, 28), (30, 21, 38)])
    elif theme == 14:  # имена, высеченные в кладке; некоторые ещё светятся
        for i in range(20):
            x, y = random.randrange(s), random.randrange(s); c_ = (196, 140, 84) if i % 5 == 0 else (22, 22, 42)
            for q in range(random.randint(7, 16)):
                if random.random() < .68: out[(y + q) % s, x % s] = c_
        spill(big - .9, [(26, 26, 50), (36, 38, 66), (50, 52, 84)])
    elif theme == 13:  # строки туши и тёмные потёки
        for _ in range(16):
            x, y = random.randrange(s), random.randrange(s)
            for q in range(random.randint(8, 26)):
                if random.random() < .7: out[(y + q) % s, [x % s, (x + 1) % s]] = (48, 38, 72)
        spill(big - .8, [(28, 22, 48), (44, 36, 70), (66, 56, 98)])
    elif theme == 12: spill(big - .7, [(44, 78, 52), (76, 116, 62), (128, 164, 82)])  # тёплая земля и трава
    elif theme == 11: spill(big - .76, [(52, 72, 66), (84, 108, 82), (128, 150, 104)])  # тёплый камень и мох
    elif theme == 9:  # мокрый камень: водоросли, соль, ракушки в швах
        spill(big - .66, [(16, 34, 38), (28, 56, 54), (48, 84, 72)])
        for _ in range(26):
            x, y = random.randrange(s), random.randrange(s); out[y % s, x % s] = (150, 156, 150); out[y % s, (x + 1) % s] = (110, 118, 122); out[(y + 1) % s, x % s] = (84, 92, 104)
    elif theme == 8:  # земля: слои ила, корни риса, влажные пятна
        layer = np.abs(np.sin((np.mgrid[0:s, 0:s][0] + fbm(s, s, 30, 2) * 14) / 128 * math.tau * 3)) < .12; out[layer & (b < .6)] *= .78
        spill(big - .72, [(24, 20, 36), (36, 30, 50), (54, 46, 70)])
        for _ in range(9):
            x, y = random.randrange(s), random.randrange(s)
            for q in range(random.randint(14, 40)): x += random.choice([-1, 0, 0, 1]); y += 1; out[y % s, x % s] = (124, 96, 72)
    return np.clip(out, 0, 255)


PALS = [  # тона камня от тени к свету и цвет шва
    ([(17, 17, 29), (30, 30, 45), (46, 46, 64), (68, 68, 90), (100, 100, 124)], (10, 9, 18)), None,
    ([(14, 15, 30), (25, 27, 49), (39, 43, 71), (58, 65, 100), (86, 100, 142)], (8, 8, 18)),
    ([(13, 17, 25), (23, 30, 36), (36, 46, 50), (54, 66, 66), (82, 96, 88)], (8, 10, 16)),
    ([(19, 13, 26), (34, 24, 40), (52, 37, 55), (74, 53, 72), (108, 78, 92)], (11, 8, 17)),
    ([(17, 14, 28), (30, 26, 46), (45, 40, 66), (66, 60, 94), (98, 90, 134)], (9, 7, 17)),
    ([(19, 26, 46), (34, 46, 72), (52, 70, 102), (78, 102, 138), (118, 146, 180)], (11, 15, 29)),
    ([(14, 10, 21), (25, 18, 33), (38, 28, 46), (56, 40, 60), (84, 60, 78)], (7, 5, 12)),
    ([(22, 15, 26), (38, 26, 37), (56, 39, 48), (80, 57, 61), (112, 82, 78)], (15, 10, 20)),
    ([(10, 16, 27), (18, 28, 42), (30, 45, 60), (48, 68, 82), (80, 104, 112)], (5, 9, 18)),
    None,
    ([(40, 38, 56), (62, 58, 76), (88, 82, 96), (120, 110, 116), (160, 146, 140)], (28, 26, 42)),
    ([(46, 34, 40), (72, 54, 52), (102, 78, 64), (136, 106, 80), (176, 142, 102)], (34, 26, 36)),
    ([(74, 64, 84), (108, 96, 110), (146, 132, 136), (184, 170, 164), (222, 210, 196)], (40, 32, 58)),
    ([(26, 26, 48), (42, 42, 72), (62, 62, 98), (86, 86, 126), (118, 120, 162)], (14, 14, 30)),
]


def blade(theme, kind):
    """Тёмная трава и камни ПЕРЕД героем: низкие, чтобы не прятать ноги целиком."""
    im = Image.new('RGBA', (T, T)); d = ImageDraw.Draw(im); th = THEMES[theme]; dark = tuple(int(c * .55) for c in th['top'][0]); mid = tuple(int(c * .8) for c in th['top'][1])
    if theme in (0, 2, 3, 6, 8, 9, 11, 12, 13):
        for _ in range(7 + kind * 3):
            x, h, b = random.randint(0, 15), random.randint(2, 6), random.choice([-2, -1, 1, 2])
            d.line([x, 15, x + b // 2, 15 - h // 2, x + b, 15 - h], fill=random.choice([dark, dark, mid]))
    else:
        for _ in range(2 + kind):
            x, w, h = random.randint(1, 12), random.randint(2, 5), random.randint(1, 4)
            d.polygon([(x, 15), (x + 1, 15 - h), (x + w - 1, 15 - h), (x + w + 1, 15)], fill=dark); d.line([x + 1, 15 - h, x + w - 1, 15 - h], fill=mid)
    return np.array(im)


def tiles():
    """tiles.png — простые плитки для редактора, tiles_detail.png — то, что видно в игре.
    На тему 8 рядов: столбцы 0–7 фактура; 8–23 кромки (5 вариантов, ряды 0–4);
    ряд 5: столбцы 8–10 тень в толще, 11–13 трава перед героем; ряды 6–7: 8–17 мелочи."""
    seed(11); n = len(THEMES); rows = 8 * T
    base = np.zeros((T * n, T * 20, 4), np.uint8); det = np.zeros((rows * n, T * 24, 4), np.uint8)
    for r, th in enumerate(THEMES):
        th = dict(th); tex = face(r); o = r * rows; det[o:o + SIZE, :SIZE] = np.dstack([tex, np.full((SIZE, SIZE), 255)])
        for m in range(16):
            for v in range(5):
                under = tex[16:32, 16:32].astype(np.uint8); im, a = edge_tile(m, th, r, under); a = a.astype(float); im = im.astype(float)
                yy, xx = np.mgrid[0:T, 0:T]; shade = np.zeros((T, T))  # мягкая тень под кромкой: камень «уходит» под неё
                if m & 1: shade = np.maximum(shade, np.clip(1 - (yy - 4) / 6, 0, 1) * .5)
                if m & 4: shade = np.maximum(shade, np.clip(1 - (15 - yy) / 7, 0, 1) * .6)
                if m & 8: shade = np.maximum(shade, np.clip(1 - xx / 5, 0, 1) * .35)
                if m & 2: shade = np.maximum(shade, np.clip(1 - (15 - xx) / 5, 0, 1) * .35)
                shade = steps(shade, 6); soft = a < .5; im[soft] = (7, 6, 14); a = np.where(soft, shade, 1)
                det[o + v * T:o + v * T + T, (8 + m) * T:(9 + m) * T] = np.dstack([im, a * 255])
                if v == 0: base[r * T:r * T + T, m * T:m * T + T] = np.dstack([im * a[..., None] + under * (1 - a[..., None]), np.full((T, T), 255)])
        for k in range(3): base[r * T:r * T + T, (16 + k) * T:(17 + k) * T] = platform(k, th, r)
        for k, alpha in enumerate((70, 135, 195)): det[o + 5 * T:o + 6 * T, (8 + k) * T:(9 + k) * T] = (7, 6, 14, alpha)
        for k in range(3): det[o + 5 * T:o + 6 * T, (11 + k) * T:(12 + k) * T] = blade(r, k)
        for q in (6, 7):
            for k in range(10): det[o + q * T:o + q * T + T, (8 + k) * T:(9 + k) * T] = tuft(r, k)
    Image.fromarray(base).save('assets/tilesets/tiles.png'); Image.fromarray(det).save('assets/tilesets/tiles_detail.png')
    with open('resources/tilesets/tiles_detail.tres', 'w') as f:
        f.write('[gd_resource type="TileSet" format=3]\n\n[ext_resource type="Texture2D" path="res://assets/tilesets/tiles_detail.png" id="1"]\n\n[sub_resource type="TileSetAtlasSource" id="a"]\ntexture = ExtResource("1")\n')
        for y in range(8 * n):
            for x in range(24):
                if det[y * T:y * T + T, x * T:x * T + T, 3].any(): f.write(f'{x}:{y}/0 = 0\n')
        f.write('\n[resource]\nsources/0 = SubResource("a")\n')


# --- Небо ---------------------------------------------------------------------
def heaven(name, sd, stops, moon, halo, clouds, stars=170, power=1.0, craters=True, eclipse=None):
    """Небо с луной и подсвеченными ею облаками. moon: x, y, радиус, цвета."""
    seed(sd); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]; mx, my, mr, mc = moon
    im = tones((y / h) ** power + (fbm(h, w, 40, 2, 3) - .5) * .05, more(stops, 14), 1).astype(float)
    dx = (x - mx + w / 2) % w - w / 2; d = np.hypot(dx, y - my)
    im = tint(im, halo, np.exp(-np.clip(d - mr, 0, None) / (mr * 1.5)) * .62, 14)
    for _ in range(stars):
        sx, sy = random.randrange(w), int(random.random() ** 1.5 * 240)
        if d[sy, sx] > mr * 2:
            c = random.choice([(80, 84, 126), (128, 134, 178), (206, 212, 240)]); im[sy, sx] = c
            if c[0] > 200 and random.random() < .3: im[sy, [sx - 1, (sx + 1) % w]] = im[[max(sy - 1, 0), sy + 1], sx] = (92, 98, 142)
    disk = d < mr
    if eclipse: im[d < mr + 3] = eclipse; im[disk] = mc[0]
    else:
        ball = np.sqrt(np.clip(1 - (d / mr) ** 2, 0, 1)); f = fbm(h, w, mr * .32, 4)
        v = .3 + ball * .5 + (f - .5) * .75 + (slope(f, 1) * 1.6 if craters else 0) + (dx - (y - my)) / mr * .1
        im[disk] = tones(np.clip(v, 0, 1), more(mc, 8), .6)[disk]
    band = np.exp(-((y - clouds['y']) / clouds['h']) ** 2); den = fbm(h, w, 26, 5, 3.2) * band
    body = np.clip((den - clouds.get('cut', .5)) * 4, 0, 1)
    glow = np.exp(-d / 230) * .75; v = np.clip(.18 + slope(den, 1 if mx > w / 2 else -1, 2) * 3.2 * (1 + glow * 2) + glow * .5 + den * .15, 0, 1)
    m = body > bayer(h, w) * .9 + .05; im[m] = tones(v, more(clouds['pal'], 8), .8)[m]
    save(name, im)


def clouds():
    """Плывущий слой облаков: белёсый, цвет даёт сцена фона."""
    seed(6); h, w = 220, 960; y = np.mgrid[0:h, 0:w][0]
    den = fbm(h, w, 24, 5, 3.6) * np.sin(np.clip(y / h, 0, 1) * math.pi) ** .8
    v = np.clip(.45 + slope(den, 1, 2) * 3 + (den - .5) * .5, 0, 1); a = steps(np.clip((den - .46) * 3, 0, 1), 8)
    save('clouds.png', tones(v, more([(110, 110, 130), (180, 180, 200), (255, 255, 255)], 7), .8), a * 150)


def fog():
    seed(3); w, h = 960, 160; y = np.mgrid[0:h, 0:w][0] / h; n = fbm(h, w, 20, 4, 4)
    v = np.clip(n * 1.1 - .05, 0, 1) * np.sin(np.clip(y, 0, 1) * math.pi) ** 1.3
    out = tones(np.clip(.4 + slope(n, 1, 2) * 2.4, 0, 1), more([(104, 90, 136), (128, 112, 158), (166, 150, 192)], 5), .7)
    save('fog.png', out, steps(v, 9) * 100)


def rays():
    """Косые лучи: белый слой, цвет и силу даёт сцена."""
    seed(9); w, h = 960, 520; y, x = np.mgrid[0:h, 0:w]; u = (x + y * .5) % w; v = np.zeros((h, w))
    for _ in range(13):
        c, wd, p = random.uniform(0, w), random.uniform(9, 42), random.uniform(.3, 1); d = np.abs((u - c + w / 2) % w - w / 2); v += np.clip(1 - d / wd, 0, 1) * p
    v = np.clip(v, 0, 1) * np.clip(1 - y / h, 0, 1) ** .9
    save('rays.png', np.full((h, w, 3), 255.), steps(v, 12) * 120)


# --- Горы ---------------------------------------------------------------------
def peaks(name, sd, h, base, amp, pal, cap, haze, fade, pines=None, side=1, snow_line=26, cover=1.0):
    """Гряда: склоны с гранями, снег на вершинах, лес у подножия."""
    seed(sd); w = 960; xs = np.arange(w); ridge = np.full(w, float(base))
    for k, a in ((2, .4), (5, .42), (9, .2), (19, .09), (43, .04)):
        u = (xs / w * k + random.random()) % 1; ridge += (np.abs(u - .5) * 4 - 1) * amp * a
    ridge += (noise(4, w, 3)[0] - .5) * 5; y = np.mgrid[0:h, 0:w][0]; mask = y > ridge
    deep = y - ridge  # грани тянутся от гребня вниз, немного наискось
    f = fbm(h, w, 34, 5, .8); folds = 1 - np.abs(2 * f - 1); wide = np.gradient(np.convolve(np.r_[ridge[-8:], ridge, ridge[:8]], np.ones(17) / 17, 'valid'))
    facing = np.clip(wide * side, -1.2, 1.2) * np.exp(-np.clip(deep, 0, None) / 90)
    v = np.clip(.36 + facing * .26 + slope(folds, side, 2) * 2.3 + (f - .5) * .16, 0, 1)
    rgb = tones(v, more(pal, 9), .7).astype(float)
    line = snow_line + (fbm(h, w, 9, 3) - .5) * 40 - np.clip(ridge - base, -60, 200) * .55 + facing * 12
    s = mask & (deep < line * cover) & (v > .2); rgb[s] = tones(np.clip(v * 1.1 + .08, 0, 1), more(cap, 7), .7)[s]
    rgb = tint(rgb, haze, np.clip((y - fade[0]) / (fade[1] - fade[0]), 0, 1) ** 1.1 * fade[2], 14)
    im = np.dstack([rgb, mask * 255.])
    if pines:
        img = Image.fromarray(im.astype(np.uint8)); d = ImageDraw.Draw(img)
        for row, (py, size, body, rim) in enumerate(pines):
            hill = py + np.interp(xs, np.linspace(0, w, 9), [*(q := [random.uniform(-14, 14) for _ in range(8)]), q[0]])
            for i in range(int(w / (size * .42))):
                x = random.randrange(w); fir(d, x, hill[x] + 3, size * random.uniform(.6, 1.2), body, rim, w)
            for x in range(w): d.line([x, hill[x], x, h], fill=body)
        im = np.array(img).astype(float)
        for py, size, body, rim in pines: im[..., :3] = tint(im[..., :3], haze, np.clip((y - py - 10) / 110, 0, 1) * .85, 12)
    save(name, im[..., :3], im[..., 3])


def fir(d, x, y, h, body, rim, w):
    for off in (-w, 0, w):
        if not -h < x + off < w + h: continue
        for q in range(int(h)):
            u = q / h; r = (u * .3 * h) * (.55 + .45 * ((q % 5) / 4)) + .5; yy = y - h + q
            d.line([x + off - r, yy, x + off + r, yy], fill=body)
            if q % 5 == 4 or r > 2: d.point([(x + off + r, yy)], fill=rim)


# --- Дома ---------------------------------------------------------------------
class Sheet:
    """Полотно с полями по бокам: что вылезло за край, выйдет с другой стороны."""
    def __init__(s, w, h, m=190):
        s.w, s.h, s.m = w, h, m; s.im = Image.new('RGBA', (w + 2 * m, h)); s.d = ImageDraw.Draw(s.im); s.glow = Image.new('L', s.im.size); s.g = ImageDraw.Draw(s.glow)

    def rect(s, x0, y0, x1, y1, c): 
        if x1 >= x0 and y1 >= y0: s.d.rectangle([round(x0) + s.m, round(y0), round(x1) + s.m, round(y1)], fill=c); s.g.rectangle([round(x0) + s.m, round(y0), round(x1) + s.m, round(y1)], fill=0)  # заслонил свет

    def light(s, x0, y0, x1, y1, c, k=255): s.rect(x0, y0, x1, y1, c); s.g.rectangle([round(x0) + s.m, round(y0), round(x1) + s.m, round(y1)], fill=k)
    def line(s, pts, c, width=1): s.d.line([(x + s.m, y) for x, y in pts], fill=c, width=width)
    def poly(s, pts, c): s.d.polygon([(x + s.m, y) for x, y in pts], fill=c); s.g.polygon([(x + s.m, y) for x, y in pts], fill=0)
    def dot(s, x, y, c): s.d.point((round(x) + s.m, round(y)), fill=c)

    @staticmethod
    def _fold(a, w, m):
        out = a[:, m:m + w].copy()
        for part, at in ((a[:, :m], slice(w - m, w)), (a[:, m + w:], slice(0, m))):
            if a.ndim == 2: out[:, at] = np.maximum(out[:, at], part)
            else: k = part[..., 3] > 0; out[:, at][k] = part[k]
        return out

    def finish(s, name, haze, fade, rim, power=.5, side=1, warm=(255, 140, 70), glow=1.0, grain=9):
        a = s._fold(np.array(s.im), s.w, s.m).astype(float); rgb, al = a[..., :3], a[..., 3] > 0; h, w = al.shape; y = np.mgrid[0:h, 0:w][0]
        rgb = rgb * (1 + (fbm(h, w, 12, 4)[..., None] - .5) * grain / 24)  # потёртости
        edge = al & ~np.roll(al, (1, -side), (0, 1)); rgb[edge] = rgb[edge] * (1 - power) + np.array(rim) * power
        rgb = tint(rgb, haze, np.clip((y - fade[0]) / (fade[1] - fade[0]), 0, 1) * fade[2], 14)
        if glow:
            big = Image.fromarray(s._fold(np.array(s.glow), s.w, s.m)); tiled = Image.new('L', (w * 3, h)); [tiled.paste(big, (k * w, 0)) for k in range(3)]
            g = sum(np.array(tiled.filter(ImageFilter.GaussianBlur(r)))[:, w:2 * w] / 255. * k for r, k in ((4, .5), (13, .8))); rgb = rgb + steps(np.clip(g * glow, 0, .6), 14)[..., None] * np.array(warm) * .8
        save(name, rgb, al * 255.)


def tiled_roof(s, cx, y, w, h, p, k=1.0):
    """Изогнутая черепичная крыша: ряды черепицы, конёк, загнутые углы, тень под свесом."""
    hw = w / 2; over = 5 * k; dark, body, light, rim = p['roof']
    for x in range(int(-hw - over), int(hw + over) + 1):
        u = abs(x) / (hw + over); top = y - h * (1 if u < .3 else max(0, 1 - (u - .3) / .7) ** 1.7) - (max(0, u - .82) / .18) ** 2 * 5 * k; low = y - (max(0, u - .7) / .3) ** 2 * 6 * k
        turn = x / hw * .5 + .5; tile = (x + 999) % max(3, int(4 * k))
        for yy in range(int(top), int(low) + 1):
            t = yy - top; c = body if turn > .32 else dark
            if tile == 0: c = dark
            elif tile == 1 and turn > .45: c = light
            if int(low - yy) % max(3, int(4 * k)) == 0 and tile != 1: c = dark
            if t < 1: c = rim if x > -hw * .3 else light
            if yy >= int(low): c = light if tile else dark
            s.dot(cx + x, yy, c)
    s.rect(cx - hw * .32, y - h - 2 * k, cx + hw * .32, y - h, light); s.line([(cx - hw * .32, y - h - 2 * k), (cx + hw * .32, y - h - 2 * k)], rim)
    for t in (-1, 1): s.rect(cx + t * hw * .32 - 1.5 * k, y - h - 4 * k, cx + t * hw * .32 + 1.5 * k, y - h, body); s.dot(cx + t * hw * .32 + k, y - h - 4 * k, rim)


def storey(s, x0, y0, x1, y1, p, k=1.0, lit=.35, rail=True):
    """Этаж: столбы, бумажные окна, перила."""
    dark, mid, light = p['wall']; w = x1 - x0; s.rect(x0, y0, x1, y1, mid); s.rect(x0, y0, x0 + w * .22, y1, dark)
    n = max(2, round(w / (15 * k))); cell = w / n; top = y0 + (y1 - y0) * .3; low = y1 - (y1 - y0) * .2
    for q in range(n):
        a, b = x0 + q * cell + 2 * k, x0 + (q + 1) * cell - 2 * k
        if random.random() < .78:
            on = random.random() < lit and p['lit']
            if on: c = random.choice(p['lit']); s.light(a, top, b, low, c, 200); s.rect(a, top, b, top + (low - top) * .35, tuple(int(v * .82) for v in c))
            else: s.rect(a, top, b, low, p['paper']); s.rect(a, top, a + 1, low, dark)
            bars = max(2, round((b - a) / (4 * k)))
            for z in range(1, bars): s.line([(a + (b - a) * z / bars, top), (a + (b - a) * z / bars, low)], dark)
            s.line([(a, (top + low) / 2), (b, (top + low) / 2)], dark)
            if on and random.random() < .16: mxp = (a + b) / 2; s.rect(mxp - 2 * k, low - 7 * k, mxp + 2 * k, low, dark); s.rect(mxp - k, low - 10 * k, mxp + k, low - 7 * k, dark)  # чья-то тень
    for q in range(n + 1): s.rect(x0 + q * cell - k * .5, y0, x0 + q * cell + k * .5, y1, p['beam'][0]); s.line([(x0 + q * cell + k * .5 + .5, y0), (x0 + q * cell + k * .5 + .5, y1)], p['beam'][1])
    s.rect(x0, y0, x1, y0 + 3 * k, (8, 6, 14))  # тень от крыши
    if rail:
        s.line([(x0 - 3 * k, low + k), (x1 + 3 * k, low + k)], light); s.rect(x0 - 3 * k, y1 - k, x1 + 3 * k, y1, p['beam'][0]); s.line([(x0 - 3 * k, y1 - k), (x1 + 3 * k, y1 - k)], p['beam'][1])
        for q in np.arange(x0 - 3 * k, x1 + 3 * k, 4 * k): s.line([(q, low + k), (q, y1)], p['beam'][0])


def house(s, cx, y, w, floors, p, k=1.0, lit=.35, spire=False, shrink=.84, ruined=False):
    for q in range(floors):
        h = random.uniform(25, 31) * k; storey(s, cx - w * .4, y - h, cx + w * .4, y, p, k, lit, q > 0 or floors > 1)
        tiled_roof(s, cx, y - h + k, w, (11 if q < floors - 1 else 19) * k, p, k); y -= h + (7 if q < floors - 1 else 19) * k; w *= shrink
    if ruined:  # провал в крыше
        bx = cx + random.uniform(-.15, .25) * w; hole = [(bx - 9 * k, y - 4), (bx + 11 * k, y - 4), (bx + 6 * k, y + 9 * k), (bx + k, y + 6 * k), (bx - 3 * k, y + 12 * k)]; s.poly(hole, (0, 0, 0, 0))
        for t in (-4, 1, 6): s.line([(bx + t * k, y - 2 * k), (bx + t * k - 2, y + 10 * k)], p['beam'][0])
    if spire:
        s.line([(cx, y + 3), (cx, y - 26 * k)], p['roof'][2], max(1, int(k)))
        for z in range(5): r = (4.5 - z * .7) * k; s.line([(cx - r, y - (5 + z * 4) * k), (cx + r, y - (5 + z * 4) * k)], p['roof'][3])
    return y


def yard(s, base, p, h):
    """Земля под домами: бугры, забор, трава."""
    dark = p['ground']; w = s.w; ys = base + np.interp(np.arange(w), np.linspace(0, w, 13), [*(q := [random.uniform(-3, 5) for _ in range(12)]), q[0]])
    x = 0
    while x < w:
        if random.random() < .45:
            n = random.randint(4, 11)
            for q in range(n):
                if x + q * 7 < w: b = 15 + random.randint(-4, 2); s.rect(x + q * 7, base - b, x + q * 7 + 4, base + 4, p['beam'][0]); s.line([(x + q * 7 + 4, base - b), (x + q * 7 + 4, base + 4)], p['beam'][1])
            s.line([(x, base - 10), (min(x + n * 7, w), base - 9)], p['beam'][1]); x += n * 7
        x += random.randint(30, 130)
    for x in range(w):
        s.line([(x, ys[x]), (x, h)], dark)
        if random.random() < .7: s.line([(x, ys[x]), (x + random.randint(-2, 2), ys[x] - random.randint(2, 7))], random.choice([dark, p['beam'][1]]))


def dry_tree(s, x, y, l, body):
    tree(s.d, x + s.m, y, l, -1.57 + random.uniform(-.2, .2), l * .22, body)


def village():
    seed(14); s = Sheet(960, 300); p = dict(wall=[(38, 31, 60), (50, 41, 76), (74, 62, 104)], roof=[(38, 31, 62), (54, 45, 84), (72, 61, 106), (112, 98, 150)], beam=[(34, 28, 56), (68, 57, 98)], lit=[(150, 92, 90)], paper=(60, 50, 88), ground=(44, 36, 68))
    yard(s, 236, p, 300)
    for i in range(10):
        x = i * 96 + 48 + random.uniform(-14, 14)
        if random.random() < .55: dry_tree(s, x + 46, 240, 19, (40, 33, 62))
        if i == 3: house(s, x, 237, 72, 5, p, .74, .1, True)
        else: house(s, x, 238, random.uniform(60, 82), random.choice([1, 1, 2]), p, .82, .1, ruined=random.random() < .5)
    s.finish('village_far.png', (84, 66, 108), (190, 285, .8), (140, 126, 184), .5, glow=.5)
    seed(19); s = Sheet(960, 300); p = dict(wall=[(17, 14, 30), (27, 22, 42), (50, 42, 70)], roof=[(17, 15, 31), (30, 26, 48), (46, 40, 70), (98, 90, 138)], beam=[(13, 11, 24), (46, 37, 58)], lit=[(226, 134, 74), (204, 104, 58)], paper=(38, 33, 58), ground=(17, 14, 29))
    yard(s, 238, p, 300)
    for i in range(6):
        x = i * 160 + 80 + random.uniform(-12, 12)
        if i % 2: dry_tree(s, x + 78, 243, 31, (18, 15, 30))
        if i in (1, 4): house(s, x, 240, 108, 5, p, 1.08, .24, True)
        else: house(s, x, 241, random.uniform(110, 136), random.choice([1, 2]), p, 1.2, .3, ruined=i in (0, 3))
    s.finish('village_near.png', (52, 41, 74), (232, 300, .7), (132, 124, 180), .5)


def ash_sky():
    heaven('sky.png', 5, [(8, 8, 22), (14, 14, 34), (24, 22, 52), (42, 34, 72), (72, 51, 88), (116, 72, 92), (158, 96, 94)], (640, 92, 37, [(118, 118, 160), (176, 176, 206), (222, 222, 238), (252, 252, 255)]), (92, 92, 158), dict(y=165, h=95, cut=.46, pal=[(26, 23, 54), (46, 40, 82), (78, 68, 118), (132, 118, 168), (196, 184, 218)]))
    peaks('mountains.png', 8, 300, 116, 62, [(27, 24, 54), (44, 38, 78), (66, 57, 106), (100, 88, 144)], [(74, 70, 118), (124, 120, 172), (188, 186, 224)], (92, 70, 112), (120, 285, .92), [(206, 26, (42, 35, 70), (74, 64, 110)), (238, 34, (32, 27, 56), (62, 54, 94))])


# --- Лес ----------------------------------------------------------------------
def bamboo(name, sd, count, wide, pal, haze, amount, tufts, canopy, tall=520):
    """Стволы круглые, с коленцами; кроны густые и свисают сверху."""
    seed(sd); s = Sheet(960, tall, 60); d = s.d; ramp5 = more(pal, 5)
    def spray(x, y, k, tone):  # ветка с узкими листьями
        side = random.choice([-1, 1]); ex, ey = x + side * random.uniform(8, 24) * k, y - random.uniform(-4, 12) * k; s.line([(x, y), (ex, ey)], ramp5[1])
        for _ in range(7):
            lx, ly = x + (ex - x) * random.uniform(.4, 1.1), y + (ey - y) * random.uniform(.4, 1.1); l = random.uniform(6, 13) * k; a = random.uniform(.15, 1.25); dx, dy = math.cos(a) * l * random.choice([side, side, -side]), math.sin(a) * l; c = random.choice(tone)
            s.poly([(lx, ly), (lx + dx * .45 + 1, ly + dy * .35 - 1), (lx + dx, ly + dy), (lx + dx * .45, ly + dy * .6 + 1)], c)
    for _ in range(canopy): y = random.random() ** 1.6 * 120 - 14; spray(random.randrange(960), y, 1 + max(wide) / 18, ramp5[0:3])
    for i in range(count):
        x = (i + random.uniform(.1, .9)) * 960 / count; lean = random.uniform(-.07, .07); t = random.choice(wide); joint = random.randint(0, 40); gap = 34 + t * 3; phase = random.random() * 6
        for y in range(tall):
            cx = int(x + lean * (tall - y) * .8 + math.sin(y / 170 + phase) * t * .5); ring = (y + joint) % gap
            for q in range(t):
                u = (q + .5) / t; k = [0, 1, 2, 4, 3, 1][min(5, int(u * 6))] if t > 4 else [0, 2, 3, 2][min(3, int(u * 4))]
                if ring == 0: k = 4
                elif ring in (1, 2): k = 0
                elif ring < 7 and k > 0: k -= 1
                elif (q * 7 + y // 9 * 5 + i) % 23 == 0: k = max(0, k - 1)
                s.dot(cx + q, y, ramp5[k])
            if ring in (0, gap - 1): s.dot(cx - 1, y, ramp5[1]); s.dot(cx + t, y, ramp5[2])
        for _ in range(tufts): spray(x + lean * 300, random.randint(10, 300), 1 + t / 12, ramp5[1:4])
    s.finish(name, haze, (120, 430, amount), pal[-1], .35, glow=0, grain=6)


def grove():
    """Дальний холм с тропой, тории и фонарями: за бамбуком есть куда уходить."""
    seed(56); s = Sheet(960, 520); h = 520; xs = np.arange(960); hill = 292 + 16 * np.sin(xs / 960 * math.tau * 2 + 1) + 8 * np.sin(xs / 960 * math.tau * 5)
    c, rim = (40, 62, 76), (84, 112, 118)
    for _ in range(150):
        x = random.randrange(960); hh = random.uniform(90, 230); yy = hill[x] + 4; s.line([(x, yy), (x + random.uniform(-6, 6), yy - hh)], (44, 68, 82), random.choice([1, 1, 2]))
        for _ in range(4):  # ветки «облаками»: снизу тень, сверху свет
            ox, oy, r = random.uniform(-15, 15), random.uniform(-14, 34), random.uniform(9, 19); s.line([(x, yy - hh + oy + 8), (x + ox, yy - hh + oy)], (44, 68, 82))
            for q in range(int(r * 5)):
                a, k = random.random() * math.tau, random.random() ** .6; lx, ly = x + ox + math.cos(a) * r * k, yy - hh + oy + math.sin(a) * r * .42 * k; up = -math.sin(a) * k + random.uniform(-.4, .4); s.rect(lx, ly, lx + random.randint(1, 2), ly + 1, (62, 92, 98) if up > .5 else (48, 76, 86) if up > -.1 else (38, 62, 75))
    for x, k in ((250, 1.0), (560, .72), (840, 1.15)):  # тории
        y = hill[x] + 3; red, hi = (104, 58, 66), (150, 86, 84)
        for t in (-1, 1): s.rect(x + t * 22 * k - 2 * k, y - 48 * k, x + t * 22 * k + 2 * k, y, red); s.line([(x + t * 22 * k + 2 * k, y - 48 * k), (x + t * 22 * k + 2 * k, y)], hi)
        s.rect(x - 27 * k, y - 40 * k, x + 27 * k, y - 37 * k, red); s.poly([(x - 35 * k, y - 56 * k), (x, y - 51 * k), (x + 35 * k, y - 56 * k), (x + 32 * k, y - 48 * k), (x - 32 * k, y - 48 * k)], red); s.line([(x - 35 * k, y - 56 * k), (x, y - 51 * k), (x + 35 * k, y - 56 * k)], hi)
        for t in (-1, 1): lx = x + t * 40 * k; s.rect(lx - 2, y - 14, lx + 2, y + 3, (66, 84, 92)); s.rect(lx - 4, y - 21, lx + 4, y - 14, (78, 98, 104)); s.light(lx - 2, y - 19, lx + 2, y - 16, (238, 184, 116)); s.poly([(lx - 7, y - 21), (lx, y - 27), (lx + 7, y - 21)], (66, 84, 92))
    for x in range(960):
        s.line([(x, hill[x]), (x, h)], c)
        if random.random() < .8: s.line([(x, hill[x]), (x + random.randint(-3, 3), hill[x] - random.randint(2, 8))], random.choice([c, rim, (52, 80, 86)]))
    s.finish('forest_hill.png', (92, 116, 126), (230, 400, .8), (156, 190, 190), .35, -1, (255, 190, 120), 1.0)


def forest():
    heaven('forest_sky.png', 51, [(8, 12, 25), (12, 21, 37), (19, 35, 54), (32, 55, 72), (54, 78, 92), (88, 108, 118), (124, 142, 144)], (300, 96, 29, [(134, 160, 176), (186, 206, 214), (224, 238, 236), (250, 255, 250)]), (78, 120, 138), dict(y=190, h=100, cut=.47, pal=[(20, 36, 52), (36, 58, 74), (66, 92, 106), (118, 146, 152), (188, 212, 208)]))
    grove()
    bamboo('forest_far.png', 52, 40, (3, 4, 5), [(26, 46, 60), (36, 62, 74), (52, 84, 90), (82, 118, 114)], (92, 116, 126), .75, 2, 170)
    bamboo('forest_mid.png', 53, 19, (6, 7, 9), [(14, 28, 38), (22, 44, 52), (36, 66, 66), (68, 104, 86)], (62, 86, 98), .6, 3, 130)
    bamboo('forest_near.png', 54, 7, (12, 15, 18), [(7, 13, 22), (12, 24, 32), (20, 40, 44), (44, 74, 64)], (26, 42, 54), .5, 5, 80)


# --- Город --------------------------------------------------------------------
def lanterns(s, a, b, sag, k, red=(176, 42, 42)):
    n = 40; pts = [(a[0] + (b[0] - a[0]) * t / n, a[1] + (b[1] - a[1]) * t / n + math.sin(t / n * math.pi) * sag) for t in range(n + 1)]; s.line(pts, (60, 30, 46))
    for x, y in pts[4::8]:
        s.d.ellipse([x + s.m - 3 * k, y + 1, x + s.m + 3 * k, y + 8 * k], fill=red); s.light(x - 1.2 * k, y + 2 * k, x + 1.2 * k, y + 6 * k, (255, 190, 108)); s.line([(x - 2 * k, y + 1), (x + 2 * k, y + 1)], (40, 18, 30)); s.line([(x, y + 8 * k), (x, y + 11 * k)], (214, 120, 70))


def quarter(name, sd, p, base, step, floors, k, strings, haze, fade, rim, lit):
    seed(sd); s = Sheet(960, 420); tops = []; yard(s, base, p, 420); n = 960 // step
    for i in range(n):  # задние дома в просветах
        house(s, i * step + step * random.uniform(-.1, .1), base + 2, step * .7, random.randint(*floors), dict(p, wall=p['wall'][:1] * 2 + [p['wall'][1]], roof=[p['roof'][0], p['roof'][0], p['roof'][1], p['roof'][2]]), k * .85, lit * .5)
    for i in range(n):
        x = i * step + step / 2 + random.uniform(-.08, .08) * step; w = step * random.uniform(.8, .96); y = house(s, x, base + 3, w, random.randint(*floors), p, k, lit, random.random() < .3, random.uniform(.8, .92)); tops.append((x, y))
        if random.random() < .6:  # вывеска
            sx, sy = x + w * .43, base - random.uniform(24, 44) * k; s.rect(sx, sy - 16 * k, sx + 6 * k, sy + 4 * k, (112, 30, 40)); s.line([(sx, sy - 16 * k), (sx + 6 * k, sy - 16 * k)], (206, 110, 70)); [s.rect(sx + 2 * k, sy - (13 - z * 5) * k, sx + 4 * k, sy - (11 - z * 5) * k, (246, 190, 120)) for z in range(3)]
    for (a, b) in zip(tops, tops[1:]):
        if random.random() < strings: lanterns(s, (a[0], a[1] + 40 * k), (b[0], b[1] + 40 * k), 22 * k, k)
    s.finish(name, haze, fade, rim, .5, glow=1.15, warm=(255, 110, 56))


def city():
    heaven('city_sky.png', 71, [(9, 6, 18), (17, 10, 28), (30, 15, 40), (52, 22, 50), (84, 34, 58), (128, 52, 62), (172, 80, 70)], (660, 104, 34, [(8, 5, 14)]), (150, 54, 60), dict(y=165, h=105, cut=.45, pal=[(24, 11, 32), (46, 20, 46), (84, 34, 58), (144, 62, 68), (214, 112, 86)]), 60, eclipse=(226, 112, 82))
    quarter('city_back.png', 75, dict(wall=[(52, 27, 56), (60, 31, 62), (80, 42, 74)], roof=[(50, 25, 54), (62, 32, 64), (80, 42, 74), (126, 64, 84)], beam=[(46, 23, 50), (78, 40, 70)], lit=[(176, 84, 70)], paper=(68, 36, 66), ground=(52, 26, 54)), 326, 60, (4, 8), .55, .2, (104, 46, 66), (200, 350, .75), (170, 84, 90), .3)
    quarter('city_far.png', 72, dict(wall=[(30, 16, 38), (40, 21, 48), (62, 33, 60)], roof=[(29, 15, 37), (44, 22, 50), (62, 32, 60), (118, 56, 72)], beam=[(24, 12, 32), (64, 32, 52)], lit=[(214, 104, 70), (178, 74, 60)], paper=(48, 26, 52), ground=(32, 16, 38)), 332, 96, (3, 6), .84, .45, (74, 32, 54), (250, 400, .75), (164, 76, 78), .38)
    quarter('city_near.png', 73, dict(wall=[(14, 9, 22), (23, 14, 32), (46, 26, 44)], roof=[(14, 9, 23), (26, 15, 35), (42, 23, 46), (108, 50, 62)], beam=[(10, 6, 17), (50, 26, 38)], lit=[(250, 146, 78), (226, 108, 58), (186, 74, 52)], paper=(34, 20, 40), ground=(14, 8, 22)), 338, 192, (2, 4), 1.4, .8, (40, 18, 38), (320, 420, .7), (150, 66, 66), .42)


# --- Под землёй ---------------------------------------------------------------
def cavern(name, sd, pal, deep, crack, spark=None):
    """Стена пещеры с провалами, за которыми видна следующая пещера."""
    seed(sd); s = 512; old = globals()['SIZE']; globals()['SIZE'] = s
    edge, own = stones(110, 1.1); globals()['SIZE'] = old
    f = fbm(s, s, 40, 5); height = np.clip(edge / 12, 0, 1) ** .6 * 5 + f * 16
    v = np.clip(.3 + slope(height, 1) * .13 + (fbm(s, s, 70, 2) - .5) * .42 + (np.random.rand(own.max() + 1)[own] - .5) * .12, 0, 1); rgb = tones(v, more(pal, 9), .7).astype(float)
    rgb[edge < 1.1] = crack
    hole = fbm(s, s, 66, 6, .8); m = hole > .69; mist = np.clip(.1 + (hole - .69) * 2.4 + (fbm(s, s, 40, 3, 2) - .5) * .35, 0, 1); back = tones(mist, more(deep, 9), .9).astype(float)
    far = fbm(s, s, 30, 5, .7); st = far > .56; back[st] = tones(np.clip(mist * .45 + slope(far, 1) * 3, 0, 1), more(deep, 9), .8)[st]  # скалы за провалом
    for q, k in ((1, 1.7), (2, 1.35)): lip = ~m & np.roll(m, (-q, q), (0, 1)); rgb[lip] = rgb[lip] * .55  # край провала
    lip = ~m & np.roll(m, (1, -1), (0, 1)); rgb[lip] = np.array(pal[-1]) * .95
    if spark:
        b = bayer(s, s); vein = np.abs(fbm(s, s, 44, 5) - .5); k = (vein < .016) & (fbm(s, s, 30, 3) > .6) & ~m; rgb[k & (b < .7)] = spark[0]; rgb[k & (vein < .005)] = spark[1]
    save(name, rgb)


def column(s, cx, wd, pal):
    """Каменный столб: круглый, с наплывами."""
    h = s.h; L, R = noise(h, h, 22)[0], noise(h, h, 22)[1]; n = fbm(h, 256, 11, 4); r5 = more(pal, 8); b = bayer(h, 256)
    for y in range(h):
        a, c = cx - wd / 2 - L[y] * wd * .55, cx + wd / 2 + R[y] * wd * .55
        for x in range(int(a), int(c) + 1):
            u = (x - a) / max(c - a, 1); k = .1 + math.sin(u * math.pi * .72 + .1) * .3 + u * .28 + (n[y, x % 256] - n[y - 1, (x + 1) % 256]) * 2.6 + (n[y, x % 256] - .5) * .25
            if u > .95: k = .95
            if u < .06: k = 0
            s.dot(x, y, r5[int(max(0, min(6.99, k * 7 + b[y, x % 256] * .7)))])


def chain(s, x, c, rim):
    for y in range(0, s.h, 8): s.d.ellipse([x + s.m - 2, y, x + s.m + 2, y + 6], outline=c); s.dot(x + 2, y + 2, rim); s.line([(x, y + 6), (x, y + 8)], rim)


def spike(s, x, y, h, w, pal, down=True):
    for q in range(int(h)):
        r = w * (1 - q / h) ** 1.3 + .4; yy = y + q if down else y - q; s.rect(x - r, yy, x + r, yy, pal[1]); s.rect(x - r, yy, x - r * .3, yy, pal[0]); s.rect(x + r * .4, yy, x + r, yy, pal[2]); s.dot(x + r, yy, pal[3])


def under():
    cavern('cave_far.png', 21, [(9, 10, 23), (16, 18, 38), (26, 30, 58), (40, 48, 84), (62, 78, 120)], [(9, 14, 31), (15, 25, 49), (24, 41, 70), (40, 64, 96)], (6, 6, 15))
    seed(27); s = Sheet(640, 512, 120); pal = [(8, 8, 19), (14, 15, 31), (23, 26, 48), (40, 46, 78)]
    for x in (165, 440, 590): chain(s, x, (24, 26, 48), (44, 50, 82))
    for x, w in ((70, 40), (300, 62), (520, 30)): column(s, x, w, pal)
    for x, y, h, w in ((130, 0, 74, 7), (150, 0, 46, 5), (196, 0, 96, 8), (380, 0, 58, 6), (402, 0, 110, 9), (426, 0, 42, 5), (560, 0, 66, 6)): spike(s, x, y, h, w, pal)
    for x, h, w in ((22, 60, 9), (118, 84, 11), (236, 48, 8), (372, 96, 12), (470, 64, 9), (604, 74, 10)): spike(s, x, 511, h, w, pal, False)
    for x in (212, 456, 610):  # корни
        px, py = x, 0
        while py < 200 + x % 90: nx, ny = px + random.uniform(-4, 4), py + 9; s.line([(px, py), (nx, ny)], (30, 26, 44), 2); s.line([(px + 1, py), (nx + 1, ny)], (52, 46, 70)); px, py = nx, ny
    for x, y in ((92, 330), (318, 150), (330, 420), (530, 240)):  # светящиеся грибы на столбах
        for q in range(3): s.light(x + q * 7, y + q % 2 * 5, x + q * 7 + 4, y + q % 2 * 5 + 1, (92, 190, 226)); s.line([(x + q * 7 + 2, y + q % 2 * 5 + 2), (x + q * 7 + 2, y + q % 2 * 5 + 6)], (54, 78, 116))
    s.finish('cave_near.png', (16, 24, 46), (0, 512, .0), (54, 66, 104), .35, warm=(50, 130, 190), glow=.8)
    cavern('mines_far.png', 81, [(9, 7, 19), (17, 13, 33), (29, 23, 52), (47, 38, 80), (76, 62, 122)], [(14, 9, 33), (26, 17, 55), (43, 29, 84), (74, 54, 126)], (6, 4, 13), [(56, 43, 112), (104, 86, 178)])
    seed(83); s = Sheet(720, 512, 120); wood, lit, dk = (28, 20, 34), (62, 46, 64), (13, 9, 21)
    dim = [(26, 18, 58), (46, 34, 98), (84, 66, 160), (138, 118, 220)]
    for x, y, k in ((160, 512, 150), (190, 512, 100), (128, 512, 84), (560, 512, 170), (600, 512, 110), (528, 512, 90), (420, 0, -130), (446, 0, -84), (300, 0, -70), (700, 0, -110)): crystal(s.d, x + s.m, y, k, abs(k) * .13, random.randint(-20, 20), dim); crystal(s.g, x + s.m, y, k * .7, abs(k) * .05, 0, [110] * 4)
    def beam(x0, y0, x1, y1):
        s.rect(x0, y0, x1, y1, wood); along = x1 - x0 > y1 - y0
        for q in range(int((x1 - x0) if along else (y1 - y0))):  # волокна
            z = random.random(); 
            if z < .3: (s.dot(x0 + q, y0 + 2 + random.randrange(9), dk) if along else s.dot(x0 + 2 + random.randrange(11), y0 + q, dk))
            elif z > .85: (s.dot(x0 + q, y0 + 2 + random.randrange(9), (42, 31, 46)) if along else s.dot(x0 + 2 + random.randrange(11), y0 + q, (42, 31, 46)))
        s.line([(x0, y0), (x1, y0)] if along else [(x1, y0), (x1, y1)], lit); s.line([(x0, y1), (x1, y1)] if along else [(x0, y0), (x0, y1)], dk)
    for x in (330, 392, 566): chain(s, x, (42, 32, 60), (74, 60, 98))
    for x in (60, 236, 470, 652): beam(x, 0, x + 15, 511)
    for y, a, b in ((112, 52, 260), (368, 52, 260), (240, 462, 676)):
        for x, t in ((a + 23, 1), (b - 24, -1)): s.poly([(x, y + 12), (x + t * 36, y + 12), (x, y + 52), (x, y + 40), (x + t * 24, y + 12)], wood); s.line([(x + t * 36, y + 13), (x, y + 52)], lit)
        beam(a, y, b, y + 13); [s.rect(x, y + 4, x + 3, y + 8, (96, 82, 104)) for x in (a + 13, b - 16)]
        lx = (a + b) / 2; s.line([(lx, y + 13), (lx, y + 26)], (74, 60, 98)); s.rect(lx - 4, y + 26, lx + 4, y + 38, (50, 36, 40)); s.light(lx - 2, y + 28, lx + 2, y + 35, (246, 176, 98))
    s.finish('mines_near.png', (24, 16, 44), (0, 512, 0), (74, 58, 112), .3, warm=(120, 90, 220), glow=.7)


# --- Гора ---------------------------------------------------------------------
def snow():
    heaven('snow_sky.png', 91, [(9, 13, 31), (15, 23, 48), (26, 40, 74), (44, 64, 102), (74, 100, 134), (118, 146, 172), (164, 188, 202)], (250, 90, 32, [(150, 172, 200), (200, 218, 234), (236, 246, 252), (255, 255, 255)]), (108, 140, 186), dict(y=195, h=110, cut=.44, pal=[(40, 58, 92), (66, 90, 124), (104, 132, 162), (160, 186, 206), (226, 240, 248)]), 120)
    white = [(78, 104, 144), (110, 138, 174), (142, 168, 198), (174, 198, 220)]  # не белый: белы только платформы и снег под ногами
    peaks('snow_far.png', 92, 420, 124, 86, [(38, 54, 92), (58, 78, 120), (84, 108, 148), (124, 150, 184)], white, (132, 158, 184), (130, 380, .85), None, -1, 52, 1.5)
    peaks('snow_near.png', 95, 420, 176, 98, [(16, 22, 44), (28, 38, 66), (46, 62, 96), (78, 100, 138)], [(48, 66, 102), (72, 96, 134), (98, 124, 160), (130, 156, 188)], (62, 84, 118), (200, 420, .8), [(318, 38, (20, 28, 50), (112, 140, 176)), (352, 52, (13, 19, 38), (86, 112, 150))], -1, 34, 1.3)
    im = Image.open(BG + 'snow_near.png'); a = np.array(im)[..., 3]; seed(96); s = Sheet(960, 420)
    p = dict(wall=[(17, 20, 40), (28, 32, 56), (60, 70, 104)], roof=[(62, 82, 118), (86, 110, 146), (112, 138, 170), (156, 182, 208)], beam=[(13, 15, 31), (52, 58, 88)], lit=[(212, 146, 88), (186, 116, 74)], paper=(36, 43, 72), ground=(20, 26, 48))
    for x, k, n in ((180, 1.05, 3), (520, .8, 3), (800, 1.2, 4)):
        gy = int(np.argmax(a[:, max(0, x - 30):x + 30] > 0, axis=0).max()) + 10; house(s, x, gy, 84 * k, n, p, k, .5, True); s.rect(x - 36 * k, gy, x + 36 * k, gy + 9, (46, 58, 88)); s.poly([(x - 36 * k, gy + 9), (x + 36 * k, gy + 9), (x + 22 * k, gy + 40), (x - 18 * k, gy + 44)], (30, 40, 68)); s.line([(x - 36 * k, gy), (x + 36 * k, gy)], (140, 166, 194), 2)
        for q in np.arange(-30, 31, 12): s.rect(x + q * k, gy + 2, x + q * k + 2, gy + 24, (22, 28, 52))
    s.finish('tmp.png', (62, 84, 118), (330, 420, .5), (150, 176, 204), .3, -1, glow=.7)
    top = Image.open(BG + 'tmp.png'); im.alpha_composite(top); im.save(BG + 'snow_near.png'); __import__('os').remove(BG + 'tmp.png')


# --- Империя ------------------------------------------------------------------
def citadel(name, sd, p, base, count, k, haze, fade, rim, lit, tall):
    seed(sd); s = Sheet(960, 420); yard(s, base, p, 420); st = 960 / count
    for i in range(count): house(s, i * st, base + 2, st * .9, 2, p, k * .8, lit * .6)
    for i in range(count):
        x = i * st + st / 2; big = i % 2 == 0; w = min(st * (.76 if big else .9), 180)
        wall = 26 * k; s.poly([(x - w * .52, base + 4), (x - w * .43, base - wall), (x + w * .43, base - wall), (x + w * .52, base + 4)], p['wall'][1])  # каменное основание
        for r in range(int(wall / (6 * k)) + 1):
            for q in range(int(w / (11 * k))): qx = x - w * .43 + q * 11 * k + (r % 2) * 5 * k; s.line([(qx, base - wall + r * 6 * k), (qx + 8 * k, base - wall + r * 6 * k)], p['wall'][2]); s.line([(qx + 9 * k, base - wall + r * 6 * k), (qx + 9 * k, base - wall + r * 6 * k + 4 * k)], p['wall'][0])
        house(s, x, base - wall, w * .84, random.randint(*tall) if big else 2, p, k, lit, big, .8)
        for t in (-1, 1): bx = x + t * w * .46; s.rect(bx, base - wall - 26 * k, bx + 5 * k, base - wall + 8 * k, (122, 26, 42)); s.line([(bx, base - wall - 26 * k), (bx + 5 * k, base - wall - 26 * k)], (222, 160, 88))  # знамёна
    s.finish(name, haze, fade, rim, .55, glow=1.0, warm=(255, 96, 52))


def empire():
    heaven('empire_sky.png', 101, [(7, 5, 14), (14, 8, 24), (28, 12, 36), (52, 18, 46), (90, 28, 52), (138, 46, 54), (184, 76, 62)], (520, 128, 74, [(92, 16, 36), (146, 30, 46), (202, 54, 54), (238, 96, 74)]), (150, 34, 50), dict(y=185, h=95, cut=.46, pal=[(20, 8, 26), (44, 14, 38), (86, 24, 48), (150, 44, 56), (226, 92, 72)]), 60, .9)
    citadel('empire_far.png', 102, dict(wall=[(36, 14, 40), (46, 18, 46), (72, 28, 56)], roof=[(34, 13, 38), (50, 19, 48), (72, 28, 56), (140, 50, 64)], beam=[(30, 11, 34), (76, 28, 50)], lit=[(196, 82, 62)], paper=(56, 22, 50), ground=(38, 14, 40)), 334, 8, .74, (96, 28, 50), (220, 390, .75), (190, 64, 70), .3, (4, 6))
    citadel('empire_near.png', 104, dict(wall=[(11, 7, 18), (20, 11, 27), (44, 20, 38)], roof=[(12, 7, 19), (24, 12, 31), (42, 19, 41), (128, 44, 54)], beam=[(8, 5, 14), (64, 24, 34)], lit=[(250, 150, 80), (214, 86, 58)], paper=(32, 15, 32), ground=(11, 6, 17)), 384, 5, 1.32, (46, 14, 32), (350, 420, .6), (170, 50, 58), .34, (3, 5))


def last_heart():
    """Империя, из которой ушли цвет и луна: поле мечей в пустоте."""
    seed(131); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]; d = np.hypot(x - 520, y - 128)
    heaven('last_heart_sky.png', 131, [(8, 8, 11), (14, 14, 18), (26, 26, 31), (44, 44, 50), (70, 70, 77), (102, 102, 110), (138, 138, 146)], (520, 128, 72, [(8, 8, 11)]), (92, 92, 100), dict(y=180, h=90, cut=.48, pal=[(20, 20, 25), (38, 38, 44), (68, 68, 76), (114, 114, 122), (180, 180, 188)]), 70, eclipse=(176, 176, 186))
    for name, sd, pal, base, count, size, haze in (('last_heart_far.png', 132, [(58, 58, 65), (84, 84, 92), (118, 118, 128), (166, 166, 176)], 226, 100, 27, (118, 118, 126)), ('last_heart_near.png', 133, [(24, 24, 29), (42, 42, 48), (70, 70, 78), (142, 142, 152)], 262, 36, 54, (54, 54, 61))):
        seed(sd); s = Sheet(960, 420); xs = np.arange(960); ground = base + 9 * np.sin(xs / 960 * math.tau * 3) + 5 * np.sin(xs / 960 * math.tau * 7); t = size / 26
        for i in range(count):
            q = int((i + random.uniform(.1, .9)) * 960 / count) % 960; gy = ground[q] + 5; ln = size * random.uniform(.7, 1.3); lean = random.uniform(-.34, .34); at = lambda k, z=0: (q + lean * ln * k + z, gy - ln * k)
            s.line([at(0), at(.72)], pal[1], max(2, int(2 * t))); s.line([at(0, t), at(.7, t)], pal[3]); s.line([at(.05, -t * .6), at(.7, -t * .6)], pal[0]); s.line([at(.72, -3.4 * t), at(.72, 3.4 * t)], pal[2], max(1, int(1.5 * t))); s.line([at(.73), at(1)], pal[0], max(2, int(2.4 * t)))
            for z in range(3): s.dot(*at(.78 + z * .08), pal[2])
            if random.random() < .25: s.poly([at(.9), at(.6, 9 * t), at(.45, 12 * t), at(.7, 3 * t)], pal[1])  # лоскут на рукояти
        f = fbm(420, 960, 16, 4)
        for q in xs:
            for yy in range(int(ground[q]), 420): v = (f[yy, q] - f[yy - 1, (q + 1) % 960]) * 3.4 + .3 - (yy - ground[q]) / 500; s.dot(q, yy, pal[max(0, min(2, int(v * 3)))])
        s.finish(name, haze, (base, 420, .75), (190, 190, 200), .4, glow=0)


# --- Внутри -------------------------------------------------------------------
def panel(d, x0, y0, x1, y1, cols, power=1.0):
    """Плоскость со светом из середины."""
    w, h = x1 - x0 + 1, y1 - y0 + 1; y, x = np.mgrid[0:h, 0:w]; v = np.clip((1 - np.hypot((x - w / 2) / w, (y - h * .4) / h * 1.1) * 1.5) * power + (noise(max(h, 8), max(w, 8), 3)[:h, :w] - .5) * .1, 0, 1)
    d._image.paste(Image.fromarray(tones(v, more(cols, 8), .9)), (x0, y0))


def grainy(d, x0, y0, x1, y1, pal, vertical=True, round_=False):
    w, h = x1 - x0 + 1, y1 - y0 + 1; s = 128; n = noise(s, s, 1.3, .12 if vertical else 9); n = np.tile(n, (h // s + 1, w // s + 1))[:h, :w]; y, x = np.mgrid[0:h, 0:w]; u = (x / max(w - 1, 1)) if vertical else (1 - y / max(h - 1, 1))
    v = (np.sin(u * math.pi * .8 + .25) * .75 if round_ else .42 + (u - .5) * .3) + (n - .5) * .3; d._image.paste(Image.fromarray(tones(np.clip(v, 0, 1), more(pal, 7), .5)), (x0, y0))


def inside():
    seed(33); w, h = 512, 256; im = Image.new('RGB', (w, h), (17, 11, 19)); d = ImageDraw.Draw(im); d._image = im; wood = [(20, 13, 22), (40, 26, 33), (62, 42, 44), (96, 66, 60)]
    paper = [(38, 35, 62), (62, 58, 92), (92, 88, 126), (138, 134, 166)]
    for px in range(0, 512, 128):
        grainy(d, px + 10, 24, px + 127, 48, wood[:3], False); panel(d, px + 14, 54, px + 123, 176, paper, 1.0)
        for x in range(px + 14, px + 125, 18): d.line([x, 54, x, 176], fill=(24, 17, 29)); d.line([x + 1, 54, x + 1, 176], fill=(52, 42, 60))
        for y in range(54, 177, 24): d.line([px + 14, y, px + 123, y], fill=(24, 17, 29)); d.line([px + 14, y + 1, px + 123, y + 1], fill=(52, 42, 60))
        d.rectangle([px + 67, 54, px + 71, 176], fill=(34, 23, 31)); d.line([px + 71, 54, px + 71, 176], fill=(84, 60, 60))
        for y in range(180, 226, 11): grainy(d, px + 10, y, px + 127, y + 9, wood[:3], False)
    # тень бамбука за бумагой, прорехи, свиток, стойка с мечами
    for x, k in ((170, 1), (186, .7), (214, 1.2)):
        d.line([x, 176, x + 6 * k, 54], fill=(52, 50, 82), width=int(3 * k)); [d.polygon([(x + 5, y), (x + 5 + s * 14, y + 5), (x + 5 + s * 5, y + 5)], fill=(52, 50, 82)) for y, s in ((70, 1), (92, -1), (112, 1), (80, -1))]
    for hole in ([(66, 82), (76, 78), (73, 98), (64, 100)], [(448, 126), (460, 130), (452, 148), (446, 142)]): d.polygon(hole, fill=(16, 15, 34)); d.line(hole[:2], fill=(156, 152, 184))
    d.rectangle([300, 50, 334, 150], fill=(158, 146, 136)); d.rectangle([304, 56, 330, 144], fill=(188, 178, 164)); d.rectangle([297, 47, 337, 50], fill=(96, 66, 60)); d.rectangle([297, 150, 337, 154], fill=(96, 66, 60)); d.arc([306, 66, 328, 88], 20, 335, fill=(38, 26, 40), width=3); [d.line([317 + q, 98, 317 + q * 2, 128 - abs(q) * 5], fill=(38, 26, 40)) for q in (-3, 0, 3)]; d.rectangle([321, 132, 326, 138], fill=(154, 36, 48))
    d.rectangle([398, 62, 490, 172], fill=(30, 20, 28)); grainy(d, 400, 64, 488, 170, [(24, 16, 25), (40, 27, 34), (54, 37, 41)], False)
    for q, y in enumerate((82, 108, 134)):
        d.line([406, y + 3, 482, y - 1], fill=(14, 10, 18), width=4); d.line([406, y + 1, 482, y - 3], fill=[(60, 58, 90), (112, 34, 46), (48, 70, 66)][q], width=3); d.line([406, y, 482, y - 4], fill=(140, 130, 158)); d.line([406, y + 1, 424, y], fill=(98, 82, 76), width=4); d.rectangle([425, y - 4, 427, y + 4], fill=(196, 152, 88)); [d.rectangle([x, y - 2, x + 3, y + 8], fill=(84, 58, 54)) for x in (416, 468)]
    for px in range(0, 512, 128): grainy(d, px, 0, px + 9, 255, wood, True, True); d.line([px + 10, 24, px + 10, 230], fill=(10, 7, 14)); d.line([px + 11, 24, px + 11, 230], fill=(12, 8, 16))
    for y, t in ((10, 12), (226, 10)): grainy(d, 0, y, 511, y + t, wood, False); d.line([0, y, 511, y], fill=(118, 84, 74)); d.rectangle([0, y + t + 1, 511, y + t + 3], fill=(9, 6, 13))
    for px in range(0, 512, 128): d.rectangle([px + 2, 14, px + 7, 19], fill=(150, 116, 78))
    d.rectangle([0, 240, 511, 255], fill=(13, 9, 16)); im.save(BG + 'dojo.png')

    seed(107); w, h = 768, 384; im = Image.new('RGB', (w, h), (13, 8, 18)); d = ImageDraw.Draw(im); d._image = im; red = [(34, 9, 20), (74, 18, 32), (122, 34, 44), (178, 66, 60)]; gold, gl, gd = (176, 122, 64), (240, 196, 114), (92, 58, 40)
    for px in range(0, 768, 256):
        panel(d, px + 22, 34, px + 255, 330, [(17, 10, 22), (32, 18, 33), (52, 28, 44), (80, 42, 56)], 1.0)
        for x in range(px + 22, px + 256, 39): d.line([x, 34, x, 330], fill=(13, 8, 18)); d.line([x + 1, 34, x + 1, 330], fill=(70, 36, 50))
        for y in (34, 108, 256, 330): d.rectangle([px + 22, y, px + 255, y + 4], fill=(46, 16, 28)); d.line([px + 22, y, px + 255, y], fill=(120, 74, 56))
        cx, cy = px + 139, 182  # роспись: солнце, закрытое тенью, и облака
        for q in range(24): a = q * math.pi / 12; r0, r1 = 40, 58 if q % 2 else 50; d.line([cx + math.cos(a) * r0, cy + math.sin(a) * r0, cx + math.cos(a) * r1, cy + math.sin(a) * r1], fill=gold if q % 2 else gd, width=2)
        d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=(98, 28, 40), outline=gold, width=2); d.ellipse([cx - 24, cy - 30, cx + 32, cy + 26], fill=(12, 7, 17)); d.arc([cx - 34, cy - 34, cx + 34, cy + 34], 150, 250, fill=gl, width=2)
        for ox, oy, n in ((-78, 34, 3), (64, 46, 4), (74, -44, 3), (-74, -40, 4)):
            for q in range(n): r = 9 - abs(q - n / 2) * 2; d.arc([cx + ox + q * 10 - r, cy + oy - r, cx + ox + q * 10 + r, cy + oy + r], 170, 370, fill=gd, width=2); d.arc([cx + ox + q * 10 - r + 4, cy + oy - r + 4, cx + ox + q * 10 + r - 4, cy + oy + r - 4], 170, 370, fill=(116, 74, 52))
        for t in (52, 214):  # знамёна
            bx = px + t; d.polygon([(bx, 40), (bx + 24, 40), (bx + 24, 150), (bx + 12, 140), (bx, 150)], fill=(88, 20, 34)); [d.line([bx + q, 40, bx + q, 146], fill=(66, 14, 28)) for q in (4, 5, 13, 14, 20)]; d.line([bx + 24, 40, bx + 24, 149], fill=(146, 46, 52)); d.ellipse([bx + 6, 78, bx + 18, 90], outline=gold, width=2); d.rectangle([bx - 2, 38, bx + 26, 41], fill=gold); d.line([bx, 134, bx + 12, 126, bx + 24, 134], fill=gd, width=2)
        for y in range(262, 326, 16): d.line([px + 24, y, px + 255, y], fill=(58, 30, 42)); [d.line([x, y, x, y + 15], fill=(16, 10, 20)) for x in range(px + 34 + (y // 16 % 2) * 16, px + 255, 32)]
    for px in range(0, 768, 256):
        grainy(d, px, 0, px + 19, 383, red, True, True); d.rectangle([px + 20, 0, px + 23, 383], fill=(8, 5, 13))
        for y in (24, 334): d.rectangle([px - 0, y, px + 19, y + 12], fill=gold); d.line([px, y, px + 19, y], fill=gl); d.line([px, y + 12, px + 19, y + 12], fill=gd); [d.point([(px + x, y + 6)], fill=(90, 26, 38)) for x in range(3, 19, 4)]
        for y in range(40, 330, 7): x = 10 + math.sin(y / 23) * 7; d.ellipse([px + x - 2, y, px + x + 2, y + 5], fill=(158, 104, 56) if math.cos(y / 23) > 0 else (104, 58, 44))  # золотой дракон вокруг колонны
    for y, t in ((6, 14), (346, 12)): grainy(d, 0, y, 767, y + t, red, False); d.line([0, y, 767, y], fill=gl); d.line([0, y + t, 767, y + t], fill=gd); d.rectangle([0, y + t + 1, 767, y + t + 3], fill=(7, 4, 11))
    for x in range(8, 768, 16): d.rectangle([x, 11, x + 4, 15], fill=gold); d.rectangle([x, 351, x + 4, 354], fill=gd)
    d.rectangle([0, 366, 767, 383], fill=(11, 7, 15)); im.save(BG + 'palace.png')


def fields():
    """Затопленные поля на закате: небо лежит в воде."""
    heaven('fields_sky.png', 151, [(26, 18, 44), (44, 26, 62), (76, 38, 78), (120, 56, 84), (172, 82, 82), (218, 122, 82), (238, 168, 104)], (300, 176, 30, [(255, 170, 96), (255, 206, 130), (255, 236, 180), (255, 250, 220)]), (236, 128, 84), dict(y=130, h=95, cut=.46, pal=[(58, 30, 70), (98, 46, 84), (158, 72, 88), (222, 120, 88), (255, 194, 128)]), 40, craters=False)
    peaks('fields_hills.png', 152, 300, 120, 44, [(62, 34, 70), (84, 46, 82), (112, 62, 90), (150, 88, 98)], [(112, 62, 90), (150, 88, 98), (186, 112, 102)], (196, 106, 92), (110, 230, .7), [(190, 22, (74, 40, 72), (128, 72, 84)), (214, 28, (56, 31, 62), (112, 62, 78))], -1, 10, .6)
    seed(153); w, h = 960, 300; y, x = np.mgrid[0:h, 0:w]; top = 40; t = np.clip((y - top) / (h - top), 0, 1)
    rip = fbm(h, w, 14, 4, 6); rgb = tones(np.clip(1 - t * 1.05 + (rip - .5) * .34, 0, 1), more([(58, 34, 70), (92, 48, 82), (142, 72, 88), (206, 112, 88), (246, 176, 112)], 10), .8).astype(float)
    d = np.abs((x - 300 + w / 2) % w - w / 2); gl = np.exp(-(d / (24 + t * 90)) ** 2) * (rip > .5); rgb = tint(rgb, (255, 220, 150), gl * .8, 6)
    al = np.where(y >= top, 255., 0.); img = Image.fromarray(np.dstack([rgb, al]).astype(np.uint8)); dr = ImageDraw.Draw(img); rows = [top]; step = 9.0
    while rows[-1] < h: rows.append(int(rows[-1] + step)); step *= 1.42
    for r, y0 in enumerate(rows[:-1]):
        y1 = rows[r + 1]; k = (y0 - top) / (h - top); dark = tuple(int(a + (b_ - a) * k) for a, b_ in zip((112, 60, 80), (34, 22, 44))); rim = tuple(int(a + (b_ - a) * k) for a, b_ in zip((214, 128, 92), (150, 92, 78))); th = 1 + int(k * 7)
        for px in range(w):
            wave = int(math.sin(px / w * math.tau * (3 + r)) * (1 + k * 3)); dr.line([px, y0 + wave, px, y0 + wave + th], fill=dark); dr.point((px, y0 + wave), fill=rim)
            if random.random() < .5: dr.line([px, y0 + wave, px + random.randint(-1, 1), y0 + wave - random.randint(1, 2 + int(k * 6))], fill=random.choice([dark, rim]))
        n = 9 - min(r, 5)
        for q in range(n):  # межи поперёк
            a = (q + .3 * (r % 2) + random.random() * .3) * w / n
            for z in range(y0, y1): u = a + (z - y0) * .55; dr.line([u % w, z, (u % w) + th, z], fill=dark)
        for q in np.arange(0, w, 7 + k * 16):  # всходы рядами
            for z in np.linspace(y0 + th + 2, y1 - 1, max(1, int(2 + k * 2))):
                hh = 2 + k * 9; u = q + (z - y0) * .5 + random.uniform(-1, 1)
                for b_ in (-1, 0, 1): dr.line([u % w, z, (u % w) + b_ * hh * .35, z - hh], fill=random.choice([dark, rim]) if b_ else dark)
    a = np.array(img); a[..., :3] = tint(a[..., :3].astype(float), (188, 100, 92), np.clip(1 - t * 3.4, 0, 1) * .5, 12); save('fields_far.png', a[..., :3].astype(float), a[..., 3].astype(float))
    seed(154); s = Sheet(960, 300); body, rim = (30, 19, 36), (128, 76, 64); p = dict(wall=[(24, 15, 32), (36, 23, 44), (62, 40, 56)], roof=[(24, 16, 32), (42, 28, 46), (66, 44, 58), (164, 98, 76)], beam=[(18, 12, 26), (70, 44, 54)], lit=[(255, 178, 98)], paper=(46, 30, 50), ground=(26, 17, 33))
    house(s, 180, 236, 92, 1, p, 1.0, .7); house(s, 705, 238, 78, 1, p, .9, .4, ruined=True); dry_tree(s, 262, 240, 34, (26, 17, 33))
    for cx, k in ((430, 1.0), (560, .8), (890, 1.1)):  # пугала
        y0 = 244; s.rect(cx - 1, y0 - 60 * k, cx + 1, y0, body); s.rect(cx - 20 * k, y0 - 45 * k, cx + 20 * k, y0 - 43 * k, body); s.poly([(cx - 16 * k, y0 - 47 * k), (cx + 16 * k, y0 - 47 * k), (cx + 15 * k, y0 - 36 * k), (cx + 7 * k, y0 - 35 * k), (cx + 9 * k, y0 - 14 * k), (cx - 8 * k, y0 - 16 * k), (cx - 6 * k, y0 - 35 * k), (cx - 15 * k, y0 - 36 * k)], (40, 25, 44)); s.d.ellipse([cx + s.m - 5 * k, y0 - 59 * k, cx + s.m + 5 * k, y0 - 48 * k], fill=(52, 34, 50)); s.poly([(cx - 12 * k, y0 - 57 * k), (cx, y0 - 66 * k), (cx + 12 * k, y0 - 57 * k)], body); s.line([(cx - 12 * k, y0 - 57 * k), (cx, y0 - 66 * k), (cx + 12 * k, y0 - 57 * k)], rim)
    for _ in range(2600):
        px = random.randrange(960); yy = random.uniform(238, 262); hh = random.uniform(10, 26); b_ = random.uniform(-5, 5); c = random.choice([body, body, (44, 28, 46), (70, 44, 54)]); s.line([(px, yy + 8), (px + b_ * .4, yy - hh * .6), (px + b_, yy - hh)], c)
        if random.random() < .3: s.line([(px + b_, yy - hh), (px + b_ * 1.6, yy - hh + 3)], random.choice([rim, (188, 118, 78)]))
    for px in range(960): s.line([(px, 254 + math.sin(px / 960 * math.tau * 4) * 4), (px, 300)], (22, 14, 29))
    s.finish('fields_near.png', (70, 40, 62), (250, 300, .4), (226, 134, 88), .4, -1, (255, 160, 84), 1.0)


def boat(s, cx, y, l, k, body, rim, lean=0.0, sail=None):
    """Силуэт лодки с мачтой."""
    s.poly([(cx - l, y - 12 * k), (cx - l * .7, y - 4 * k), (cx + l * .7, y - 5 * k), (cx + l * 1.1, y - 17 * k), (cx + l * .8, y + 6 * k), (cx - l * .7, y + 6 * k)], body)
    s.line([(cx - l, y - 12 * k), (cx - l * .7, y - 4 * k), (cx + l * .7, y - 5 * k), (cx + l * 1.1, y - 17 * k)], rim)
    top = (cx + lean * 70 * k, y - 88 * k); s.line([(cx - 1, y - 4 * k), top], body); s.line([(cx, y - 4 * k), (top[0] + 1, top[1])], body); s.line([(cx + 1, y - 4 * k), (top[0] + 2, top[1])], body)
    a = (cx + lean * 58 * k, y - 74 * k); s.line([(a[0] - 26 * k, a[1] + 5 * k), (a[0] + 26 * k, a[1] - 4 * k)], body); s.line([top, (cx - l * .9, y - 9 * k)], body); s.line([top, (cx + l, y - 14 * k)], body)
    if sail: s.poly([(a[0] - 24 * k, a[1] + 6 * k), (a[0] + 24 * k, a[1] - 2 * k), (a[0] + 20 * k, a[1] + 34 * k), (a[0] + 9 * k, a[1] + 26 * k), (a[0] + 2 * k, a[1] + 48 * k), (a[0] - 8 * k, a[1] + 30 * k), (a[0] - 20 * k, a[1] + 42 * k)], sail)


def harbor():
    """Гавань: море до края, луна в тумане и флот, который никуда не отплыл."""
    heaven('harbor_sky.png', 171, [(8, 14, 30), (14, 26, 48), (24, 44, 70), (40, 70, 94), (66, 104, 118), (104, 144, 146)], (640, 120, 34, [(120, 164, 176), (170, 206, 206), (214, 236, 226), (244, 252, 240)]), (120, 176, 184), dict(y=150, h=110, cut=.5, pal=[(18, 32, 54), (30, 52, 78), (54, 84, 106), (92, 128, 138), (146, 180, 176)]), 90)
    seed(172); w, h = 960, 300; y, x = np.mgrid[0:h, 0:w]; top = 70; t = np.clip((y - top) / (h - top), 0, 1); rip = fbm(h, w, 16, 4, 8)
    rgb = tones(np.clip(1 - t * 1.1 + (rip - .5) * .5, 0, 1), more([(10, 20, 38), (18, 36, 58), (32, 60, 82), (58, 96, 110), (98, 142, 144)], 10), .8).astype(float)
    d = np.abs((x - 640 + w / 2) % w - w / 2); gl = np.exp(-(d / (30 + t * 110)) ** 2) * (rip > .52); rgb = tint(rgb, (206, 236, 226), gl * .75, 6); al = np.where(y >= top, 255., 0.); save('harbor_sea.png', rgb, al)
    seed(173); s = Sheet(960, 300); body, rim = (24, 44, 64), (72, 112, 124)
    for i, cx in enumerate((60, 150, 262, 350, 470, 560, 690, 800, 900)): boat(s, cx, 176 + (i * 37 % 19), 26 + i % 3 * 7, .8 + (i % 4) * .14, body, rim, (-.16, .1, .24, -.05)[i % 4], (34, 58, 78) if i % 2 else None)
    for i in range(30): px = random.randrange(960); s.line([(px, 206 + random.randint(-14, 10)), (px + random.randint(-3, 3), 150 + random.randint(-24, 20))], body)
    s.finish('harbor_fleet.png', (40, 70, 92), (150, 230, .75), (130, 180, 186), .4, 1, (170, 220, 214), .5)
    seed(174); s = Sheet(960, 300); body, rim = (13, 23, 37), (60, 96, 108)
    boat(s, 170, 236, 74, 1.6, body, rim, .22, (22, 38, 54)); boat(s, 520, 246, 60, 1.3, body, rim, -.3); boat(s, 815, 238, 84, 1.7, body, rim, .08, (22, 38, 54))
    for px in list(range(300, 410, 18)) + list(range(630, 730, 20)): s.rect(px, 206 + px % 7, px + 4, 270, body); s.line([(px, 206 + px % 7), (px + 4, 206 + px % 7)], rim)
    s.rect(290, 222, 420, 226, body); s.line([(290, 221), (420, 221)], rim); s.rect(620, 226, 736, 230, body); s.line([(620, 225), (736, 225)], rim)
    for px in range(960): s.line([(px, 256 + math.sin(px / 960 * math.tau * 5) * 3 + math.sin(px / 960 * math.tau * 13) * 2), (px, 300)], (10, 19, 33))
    s.finish('harbor_near.png', (30, 56, 76), (240, 300, .45), (110, 170, 180), .4, 1, (160, 230, 220), 1.0)


def surge(name, sd, top, height, waves, pal, foam):
    """Ряд штормовых волн: гребни с пеной, склоны в рывках ветра."""
    seed(sd); w, h = 960, 300; y, x = np.mgrid[0:h, 0:w]; a = x / w * math.tau
    crest = top + sum(np.sin(a * n + p) * k for n, p, k in waves) * height; crest = crest - np.abs(np.sin(a * waves[0][0] * .5 + .7)) * height * .9
    d = y - crest; rip = fbm(h, w, 14, 4, 6); v = np.clip(.82 - d / (height * 5.5) + (rip - .5) * .8 + np.gradient(crest, axis=1) * .22, 0, 1)
    rgb = tones(v, more(pal, 9), .8).astype(float); spray = (d < 3 + rip * 9) & (rip > .44); rgb[spray] = foam; rgb = tint(rgb, foam, np.clip((rip - .66) * 4, 0, .6) * np.clip(1 - d / 90, 0, 1), 5)
    save(name, rgb, np.where(d >= 0, 255., 0.))


def open_sea():
    """Море без берега: шторм, потом рассвет."""
    heaven('storm_sky.png', 201, [(7, 10, 20), (13, 19, 34), (22, 33, 50), (34, 50, 66), (52, 72, 84)], (300, 90, 20, [(60, 82, 98), (84, 108, 120), (110, 134, 140), (130, 150, 150)]), (60, 84, 100), dict(y=130, h=170, cut=.36, pal=[(12, 17, 30), (22, 31, 47), (36, 50, 67), (58, 77, 92), (92, 112, 122)]), 0)
    surge('storm_far.png', 202, 128, 7, [(5, .3, .6), (13, 2, .5), (21, 1, .3)], [(13, 25, 40), (22, 40, 56), (34, 58, 74), (56, 86, 98)], (98, 132, 140))
    surge('storm_near.png', 203, 196, 13, [(4, 1.3, .7), (9, .4, .5), (17, 2, .3)], [(8, 16, 28), (14, 28, 42), (24, 44, 58), (42, 70, 82)], (120, 160, 164))
    heaven('dawn_sky.png', 204, [(38, 44, 84), (84, 74, 118), (154, 104, 130), (222, 148, 128), (250, 196, 146)], (480, 206, 30, [(255, 206, 140), (255, 226, 168), (255, 240, 200), (255, 250, 226)]), (255, 196, 140), dict(y=150, h=90, cut=.52, pal=[(110, 82, 122), (170, 110, 134), (226, 146, 134), (250, 190, 150), (255, 226, 186)]), 26, craters=False)
    surge('dawn_sea.png', 205, 150, 3, [(5, .3, .6), (13, 2, .5)], [(58, 58, 98), (96, 84, 122), (150, 112, 134), (212, 154, 144)], (250, 206, 168))


def asagiri():
    """Асагири: утро, крыши до самых холмов, паруса. Живой город."""
    heaven('asagiri_sky.png', 211, [(70, 104, 150), (104, 142, 178), (146, 178, 198), (190, 206, 206), (226, 218, 200)], (700, 96, 22, [(244, 230, 196), (252, 240, 210), (255, 248, 226), (255, 252, 240)]), (250, 232, 200), dict(y=130, h=100, cut=.5, pal=[(136, 164, 190), (170, 192, 208), (204, 216, 220), (232, 234, 226), (250, 246, 234)]), 0, craters=False)
    seed(212); w, h = 960, 300; y, x = np.mgrid[0:h, 0:w]; a = x / w * math.tau; hill = 140 - 34 * np.sin(a * 2 + .5) - 14 * np.sin(a * 5 + 2) - fbm(h, w, 30, 3)[0][None, :] * 16; v = np.clip(.75 - (y - hill) / 150 + (fbm(h, w, 12, 4) - .5) * .7, 0, 1)
    save('asagiri_hills.png', tones(v, more([(86, 118, 134), (106, 140, 146), (132, 164, 156), (166, 190, 170)], 8), .8), np.where(y > hill, 255., 0.))
    seed(213); s = Sheet(960, 300); p = dict(wall=[(112, 122, 144), (136, 142, 158), (166, 166, 172)], roof=[(82, 98, 128), (104, 120, 148), (128, 142, 164), (178, 186, 194)], beam=[(96, 100, 124), (150, 146, 154)], lit=[(232, 208, 164)], paper=(178, 176, 176), ground=(98, 116, 128)); yard(s, 226, p, 300)
    for i in range(13): house(s, i * 74 + 36 + random.uniform(-8, 8), 228 - i % 3 * 9, random.uniform(60, 82), random.choice([1, 2, 2]), p, .78, .25, spire=i == 6)
    s.finish('asagiri_far.png', (140, 160, 178), (170, 280, .7), (230, 226, 212), .4, glow=.3)
    seed(214); s = Sheet(960, 300); p = dict(wall=[(62, 60, 84), (82, 78, 100), (112, 104, 120)], roof=[(48, 58, 88), (66, 78, 110), (88, 100, 130), (142, 152, 172)], beam=[(58, 50, 70), (108, 88, 96)], lit=[(240, 196, 132)], paper=(126, 120, 134), ground=(60, 64, 84)); yard(s, 238, p, 300)
    for i in range(5): cx = i * 192 + 60 + random.uniform(-10, 10); house(s, cx, 241, random.uniform(112, 138), random.choice([1, 2]), p, 1.15, .2); boat(s, cx + 98, 246, 26, 1.0, (58, 56, 78), (150, 140, 146), .04 * (i % 3 - 1), (150, 150, 162) if i % 2 else None)
    s.finish('asagiri_near.png', (110, 126, 148), (225, 300, .6), (226, 218, 204), .4, glow=.3)


def terraces(name, sd, top, height, pal, dark, waves, step, far=False):
    """Чайные холмы: гряда в полосках кустов, полосы идут вдоль склона."""
    seed(sd); w, h = 960, 300; y, x = np.mgrid[0:h, 0:w]; a = x / w * math.tau
    crest = top - sum(np.sin(a * n + p) * k for n, p, k in waves) * height; d = y - crest; grain = fbm(h, w, 8, 4, 3)
    row = (d * (1 + d * .002) + grain * 5) / step; ridge = np.abs((row % 1.0) - .45) * 2; light = np.gradient(crest, axis=1) * -.35
    v = np.clip(.78 - ridge * .42 + light + (grain - .5) * .5 - d / 460, 0, 1); rgb = tones(v, more(pal, 9), .8)
    rgb = tint(rgb.astype(float), dark, np.clip(d / 260, 0, 1) * .55, 6); save(name, rgb, np.where(d >= 0, 255., 0.))


def hills():
    """Чайные холмы: полдень, лестницы кустов, бумажные змеи. И те же холмы в огне."""
    heaven('hills_sky.png', 231, [(84, 138, 184), (122, 172, 204), (166, 204, 214), (208, 224, 210), (240, 232, 198)], (690, 84, 24, [(252, 238, 196), (255, 246, 214), (255, 252, 232), (255, 255, 246)]), (255, 240, 200), dict(y=120, h=110, cut=.5, pal=[(158, 190, 206), (194, 214, 220), (224, 232, 228), (246, 244, 232), (255, 254, 246)]), 0, craters=False)
    terraces('hills_far.png', 232, 150, 30, [(112, 154, 146), (134, 176, 152), (162, 196, 158), (194, 214, 170)], (140, 174, 170), [(2, .4, .9), (5, 2, .4), (9, 1, .15)], 11)
    terraces('hills_mid.png', 233, 176, 34, [(70, 118, 96), (94, 146, 100), (128, 174, 108), (172, 200, 124)], (86, 132, 120), [(3, 1.6, .8), (7, .2, .35)], 15)
    seed(234); s = Sheet(960, 300); p = dict(wall=[(124, 116, 108), (158, 144, 124), (196, 178, 146)], roof=[(72, 74, 84), (94, 96, 104), (122, 122, 124), (170, 168, 158)], beam=[(98, 72, 62), (150, 112, 86)], lit=[(244, 214, 150)], paper=(214, 204, 178), ground=(70, 104, 76)); yard(s, 268, p, 300)
    for i, x in enumerate((90, 330, 560, 800)): house(s, x, 270, 96 + i % 2 * 22, 1 + i % 2, p, 1.0, .2)
    s.finish('hills_near.png', (118, 150, 126), (250, 300, .6), (236, 232, 196), .4, glow=.3)
    heaven('burning_sky.png', 235, [(44, 24, 44), (96, 40, 50), (164, 66, 50), (226, 112, 60), (250, 170, 88)], (300, 130, 26, [(255, 150, 80), (255, 180, 100), (255, 206, 130), (255, 230, 170)]), (255, 140, 70), dict(y=110, h=170, cut=.4, pal=[(40, 24, 40), (70, 36, 48), (112, 52, 54), (166, 78, 60), (222, 124, 74)]), 8, craters=False)
    terraces('burning_far.png', 236, 160, 30, [(66, 30, 44), (104, 42, 46), (160, 64, 48), (232, 118, 58)], (60, 26, 40), [(2, .4, .9), (5, 2, .4), (9, 1, .15)], 11)
    terraces('burning_near.png', 237, 196, 30, [(26, 16, 28), (46, 24, 34), (82, 36, 38), (156, 66, 44)], (22, 14, 26), [(3, 1.6, .8), (7, .2, .35)], 15)


def paper_city():
    """Бумажный город: вечер цвета туши, башни из свитков, дома, сложенные из писем."""
    heaven('paper_sky.png', 341, [(34, 28, 58), (58, 48, 84), (98, 82, 110), (152, 128, 136), (206, 180, 166)], (250, 96, 30, [(214, 196, 190), (236, 222, 210), (250, 240, 228), (255, 250, 240)]), (236, 206, 190), dict(y=110, h=130, cut=.46, pal=[(40, 32, 62), (68, 56, 88), (106, 90, 116), (160, 138, 144), (214, 190, 178)]), 20, craters=False)
    for name, sd, n, base, k, tone, haze, fade in (('paper_far', 342, 15, 250, .8, .62, (120, 102, 124), (110, 300, .9)), ('paper_mid', 343, 9, 274, 1.25, .8, (84, 70, 100), (160, 300, .85))):
        seed(sd); s = Sheet(960, 300); c = lambda r, g, b: (int(r * tone), int(g * tone), int(b * tone)); body = [c(150, 134, 142), c(182, 166, 166), c(216, 200, 190)]; ink = c(70, 58, 96)
        for i in range(n):  # стоячие свитки: торец кругом, столбцы письма
            x = (i + random.uniform(.2, .8)) * 960 / n; w = random.uniform(15, 24) * k; h = random.uniform(70, 170) * k; top = base - h
            s.rect(x - w, top, x + w, 300, body[1]); s.rect(x - w, top, x - w + 4 * k, 300, body[0]); s.rect(x + w - 5 * k, top, x + w, 300, body[2])
            for q in range(3): r = (1 - q * .3) * w; s.d.ellipse([x - r + s.m, top - r * .34, x + r + s.m, top + r * .34], fill=body[2 - q], outline=ink)
            for t in range(int(-w + 7 * k), int(w - 6 * k), int(5 * k)):
                y = top + 12 * k
                while y < 300: l = random.uniform(2, 7) * k; s.line([(x + t, y), (x + t, y + l)], ink, max(1, int(k))); y += l + 3 * k
            if random.random() < .7: y = top + random.uniform(.2, .5) * h; s.light(x - 4 * k, y, x + 4 * k, y + 9 * k, (255, 206, 140), 200)
            if i % 2: s.line([(x + w, top + 20 * k), (x + w + 70 * k, top + 34 * k)], ink); [s.poly([(x + w + (10 + j * 13) * k, top + (22 + j * 3) * k), (x + w + (18 + j * 13) * k, top + (23 + j * 3) * k), (x + w + (14 + j * 13) * k, top + (35 + j * 3) * k)], body[2]) for j in range(4)]
        s.finish(name + '.png', haze, fade, c(255, 240, 224), .5, glow=.5)
    seed(344); s = Sheet(960, 300); p = dict(wall=[(112, 98, 112), (146, 130, 136), (184, 168, 160)], roof=[(92, 34, 52), (130, 50, 62), (170, 78, 78), (224, 150, 128)], beam=[(60, 40, 60), (104, 70, 82)], lit=[(255, 214, 150)], paper=(206, 192, 180), ground=(46, 38, 66)); yard(s, 270, p, 300)
    for i, x in enumerate((70, 250, 470, 640, 850)): house(s, x, 272, 92 + i % 3 * 20, 1 + i % 3, p, 1.0, .45)
    s.finish('paper_near.png', (54, 44, 76), (190, 300, .75), (255, 226, 206), .45, glow=.6)


def name_well():
    """Глубина Колодца: ярусы уходят вниз по кругу, на каждом сто свечей."""
    seed(350); h, w = 400, 960; im = np.zeros((h, w, 4), 'uint8'); y, x = np.mgrid[0:h, 0:w]; im[..., 3] = 255
    v = y / h + (fbm(h, w, 46, 3, 3) - .5) * .12; pal = more([(10, 10, 26), (16, 17, 40), (24, 26, 58), (38, 38, 82), (60, 54, 106)], 12); im[..., :3] = tones(np.clip(v, 0, 1), pal, 1)
    Image.fromarray(im).save('assets/backgrounds/well_deep.png', optimize=True)
    for name, sd, gap, k, col in (('well_far', 351, 62, .7, [(20, 21, 46), (32, 34, 68), (50, 52, 94), (196, 142, 92)]), ('well_near', 352, 96, 1.2, [(15, 15, 36), (28, 28, 58), (46, 46, 84), (236, 172, 104)])):
        seed(sd); s = Sheet(960, 400)
        for j in range(-1, int(400 / gap) + 1):
            base = j * gap + 20
            for q in range(0, 960, 4):  # ярус — дуга, к краям ниже
                arc = 16 * k * math.cos(q / 960 * 4 * math.pi); s.rect(q, base + arc, q + 4, base + arc + 7 * k, col[2]); s.rect(q, base + arc + 7 * k, q + 4, base + arc + 16 * k, col[1])
            for q in range(0, 960, int(40 * k)):
                arc = 16 * k * math.cos(q / 960 * 4 * math.pi); t = base + arc + 16 * k
                s.rect(q, t, q + 7 * k, t + gap - 16 * k, col[0]); s.rect(q + 1, t, q + 2, t + gap - 16 * k, col[1])
                for c in range(3):  # таблички в нишах
                    a = q + (11 + c * 9) * k; l = random.uniform(.35, .6) * gap; s.rect(a, t + 3, a + 5 * k, t + 3 + l, col[1])
                    for e in range(3): s.line([(a + 2 * k, t + 6 + e * l / 4), (a + 2 * k, t + 6 + e * l / 4 + 3)], col[2])
                if random.random() < .5: s.light(q + 2, base + arc - 5 * k, q + 2 + 2 * k, base + arc, (255, 196, 120), 210)
        s.finish(name + '.png', (20, 22, 52), (0, 400, .55 if k < 1 else .2), (150, 156, 220), .25, glow=.7)


def last_evening():
    """Пепельная деревня в последний вечер: тёплое небо, вишни, все окна горят."""
    heaven('evening_sky.png', 353, [(42, 34, 84), (88, 56, 116), (160, 84, 124), (232, 132, 112), (255, 198, 136)], (700, 118, 24, [(255, 226, 190), (255, 238, 210), (255, 246, 226), (255, 252, 240)]), (255, 196, 150), dict(y=120, h=130, cut=.5, pal=[(74, 46, 100), (126, 66, 116), (196, 98, 120), (244, 156, 126), (255, 208, 154)]), 60, craters=False)
    for name, sd, n, base, k, lit, haze, fade, p in (('evening_far', 354, 13, 262, .7, .7, (150, 84, 122), (120, 300, .7), dict(wall=[(92, 62, 92), (124, 82, 106), (160, 106, 118)], roof=[(66, 46, 92), (92, 62, 112), (124, 82, 128), (190, 126, 138)], beam=[(56, 36, 70), (88, 56, 88)], lit=[(255, 214, 140), (255, 186, 110)], paper=(224, 176, 150), ground=(70, 44, 84))),
                                         ('evening_near', 355, 6, 274, 1.05, .8, (92, 52, 92), (190, 300, .6), dict(wall=[(84, 58, 72), (120, 86, 90), (164, 122, 110)], roof=[(44, 36, 70), (64, 54, 94), (92, 80, 124), (168, 118, 130)], beam=[(46, 28, 44), (78, 50, 60)], lit=[(255, 218, 140), (255, 190, 112)], paper=(232, 196, 160), ground=(44, 28, 54)))):
        seed(sd); s = Sheet(960, 300); yard(s, base, p, 300)
        for i in range(n):
            x = (i + random.uniform(.25, .75)) * 960 / n; house(s, x, base + 2, random.uniform(64, 92) * k * 1.2, 1 + (i % 3 == 0), p, k, lit)
            if i % 2 == 0:  # вишня в цвету
                tx = x + 58 * k; s.line([(tx, base + 2), (tx + 3 * k, base - 34 * k)], p['beam'][0], max(2, int(4 * k)))
                for q in range(26): a = random.uniform(0, 6.28); r = random.uniform(0, 24) * k; cx, cy = tx + 3 * k + math.cos(a) * r * 1.4, base - 46 * k + math.sin(a) * r * .8; z = random.uniform(4, 8) * k; s.d.ellipse([cx - z + s.m, cy - z * .7, cx + z + s.m, cy + z * .7], fill=random.choice([(176, 92, 132), (212, 124, 150), (242, 168, 176), (255, 206, 200)]))
            s.line([(x, base - 52 * k), (x + 960 / n * .5, base - 42 * k), (x + 960 / n, base - 52 * k)], p['beam'][0])
            for q in range(5): gx = x + (q + .5) * 960 / n / 5; gy = base - (52 - 10 * math.sin((q + .5) / 5 * math.pi)) * k; s.light(gx - 2 * k, gy, gx + 2 * k, gy + 5 * k, (255, 150, 90), 220)
        s.finish(name + '.png', haze, fade, (255, 196, 160), .45, glow=.9)


ALL = [name_well, last_evening, paper_city, hills, open_sea, asagiri, harbor, fields, tiles, ash_sky, village, clouds, fog, rays, forest, city, under, snow, empire, last_heart, inside]
if __name__ == '__main__':
    wanted = sys.argv[1:]
    for f in ALL:
        if not wanted or f.__name__ in wanted: f(); print(f.__name__)
