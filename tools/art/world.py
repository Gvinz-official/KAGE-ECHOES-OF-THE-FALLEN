"""Предметы и объекты мира (плитки и фоны — scenery.py). Запуск из корня: python3 tools/art/world.py"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw
from buildings import draw
from rig import ang, mix, ramp
from thing import BAYER, Mat, make, save_fine, wood, iron, stone as stone_
from umibozu import umibozu
from scroll_dragon import scroll_dragon

T = 16
for d in ('tilesets', 'backgrounds', 'props', 'objects', 'effects', 'props_fine'): os.makedirs('assets/' + d, exist_ok=True)


def seed(n):
    random.seed(n); np.random.seed(n)


def noise(h, w, scale, stretch=1.0):
    """Бесшовный шум 0..1: картинка стыкуется сама с собой со всех сторон."""
    f = np.fft.fft2(np.random.normal(size=(h, w)))
    fy, fx = np.fft.fftfreq(h)[:, None] * scale, np.fft.fftfreq(w)[None] * scale * stretch
    v = np.real(np.fft.ifft2(f * np.exp(-(fx ** 2 + fy ** 2) * 14)))
    lo, hi = np.percentile(v, 2), np.percentile(v, 98)
    return np.clip((v - lo) / (hi - lo), 0, 1)


def tones(v, colors, dither=1.0):
    """Значения 0..1 -> палитра с решётчатым дизерингом."""
    h, w = v.shape
    b = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    k = np.clip(v, 0, .9999) * (len(colors) - 1)
    i = (np.floor(k) + ((k - np.floor(k)) > (b * dither + (1 - dither) * .5))).astype(int)
    return np.array(colors, np.uint8)[np.clip(i, 0, len(colors) - 1)]


# --- Плитки -------------------------------------------------------------------


def blocks(size, pal, crack):
    """Кладка из неровных камней."""
    out = np.zeros((size, size, 3), np.uint8); out[:] = crack
    rows = [0, 11, 21, 33, 43, 53]
    for r, y in enumerate(rows):
        h = (rows[r + 1] if r + 1 < len(rows) else size) - y
        x = random.randrange(size); end = x + size
        while x < end:
            w = min(random.randint(11, 22), end - x)
            if end - x - w < 7: w = end - x
            t = random.choice([1, 1, 2, 2])
            for yy in range(h - 1):
                for xx in range(w - 1):
                    corner = (xx in (0, w - 2)) and (yy in (0, h - 2))
                    if corner: continue
                    k = t + (yy == 0) - (yy == h - 2) - (xx == w - 2 and yy > 1) * 1
                    if random.random() < .05: k -= 1
                    out[(y + yy) % size, (x + xx) % size] = pal[max(0, min(k, len(pal) - 1))]
            x += w
    return out


THEMES = [
    dict(top=[(44, 40, 54), (88, 84, 102), (128, 126, 146), (170, 170, 190)], side=[(24, 24, 38), (62, 62, 84)], plat=[(38, 28, 38), (78, 58, 60), (116, 88, 80), (160, 128, 108)]),
    dict(top=[(50, 32, 36), (98, 64, 56), (146, 98, 74), (194, 142, 102)], side=[(28, 19, 27), (78, 52, 50)], plat=[(46, 28, 34), (92, 60, 54), (140, 94, 72), (190, 140, 102)]),
    dict(top=[(34, 38, 64), (62, 74, 112), (92, 112, 158), (134, 162, 208)], side=[(20, 20, 38), (56, 64, 100)], plat=[(30, 30, 52), (56, 60, 92), (84, 92, 132), (126, 142, 186)]),
    dict(top=[(24, 46, 48), (44, 86, 76), (74, 126, 98), (126, 176, 130)], side=[(18, 23, 31), (48, 64, 64)], plat=[(30, 44, 42), (64, 92, 68), (108, 140, 86), (164, 190, 124)]),
    dict(top=[(36, 24, 40), (78, 44, 60), (116, 66, 76), (168, 100, 98)], side=[(26, 18, 32), (74, 48, 64)], plat=[(44, 16, 30), (104, 32, 44), (158, 52, 54), (216, 98, 78)]),
    dict(top=[(42, 36, 64), (78, 68, 114), (116, 102, 164), (172, 156, 224)], side=[(23, 19, 35), (62, 54, 94)], plat=[(38, 28, 36), (82, 60, 58), (128, 96, 78), (178, 140, 104)]),
    dict(top=[(96, 122, 164), (164, 192, 222), (212, 230, 246), (246, 252, 255)], side=[(26, 34, 56), (82, 110, 150)], plat=[(56, 82, 128), (110, 152, 196), (170, 210, 236), (232, 248, 255)]),
    dict(top=[(62, 34, 38), (122, 72, 50), (182, 122, 66), (236, 186, 104)], side=[(20, 15, 28), (72, 40, 56)], plat=[(40, 14, 28), (98, 28, 42), (150, 46, 52), (226, 164, 92)]),
    dict(top=[(58, 42, 44), (118, 88, 58), (172, 134, 74), (226, 188, 108)], side=[(30, 21, 32), (84, 58, 58)], plat=[(46, 30, 36), (96, 66, 58), (146, 106, 78), (204, 160, 112)]),
    dict(top=[(24, 40, 48), (48, 82, 78), (86, 126, 104), (152, 184, 144)], side=[(16, 24, 38), (50, 72, 88)], plat=[(30, 32, 42), (66, 70, 80), (106, 110, 112), (162, 170, 162)]),
    dict(top=[(34, 26, 34), (84, 62, 58), (128, 98, 80), (190, 156, 120)], side=[(20, 17, 28), (66, 52, 58)], plat=[(36, 28, 36), (84, 62, 58), (128, 98, 80), (190, 156, 120)]),
    dict(top=[(52, 44, 56), (112, 96, 96), (162, 144, 126), (224, 206, 170)], side=[(34, 32, 48), (98, 92, 104)], plat=[(56, 40, 42), (122, 84, 68), (174, 128, 92), (228, 184, 130)]),
    dict(top=[(34, 62, 48), (70, 112, 62), (118, 162, 76), (190, 214, 112)], side=[(38, 32, 40), (104, 80, 66)], plat=[(58, 42, 38), (124, 88, 62), (176, 130, 84), (232, 190, 124)]),
    dict(top=[(104, 90, 100), (186, 170, 156), (226, 212, 190), (255, 248, 232)], side=[(52, 44, 64), (140, 124, 130)], plat=[(64, 30, 44), (134, 52, 60), (190, 92, 80), (244, 184, 150)]),
    dict(top=[(38, 40, 70), (86, 88, 132), (140, 142, 186), (228, 186, 122)], side=[(22, 22, 42), (74, 74, 108)], plat=[(44, 30, 40), (96, 66, 66), (146, 106, 92), (226, 178, 120)]),
]


def edge_tile(mask, th, theme, base):
    """Кромка плитки поверх сплошной текстуры."""
    im = base.copy(); a = np.zeros((T, T), bool)
    def put(x, y, c):
        if 0 <= x < T and 0 <= y < T: im[y, x] = c; a[y, x] = True
    if mask & 4:
        for x in range(T):
            put(x, 15, (8, 7, 15)); put(x, 14, th['side'][0])
            if random.random() < .5: put(x, 13, th['side'][0])
    for bit, xs in ((8, (0, 1, 2)), (2, (15, 14, 13))):
        if mask & bit:
            run = 0
            for y in range(T):
                if run <= 0: run, wide = random.randint(2, 5), random.random() < .5
                run -= 1
                put(xs[0], y, th['side'][1] if bit == 2 or wide else th['side'][0]); put(xs[1], y, tuple(v * 3 // 4 for v in th['side'][1]) if wide else th['side'][0])
                if wide and random.random() < .4: put(xs[2], y, th['side'][0])
    if mask & 1:
        t = th['top']; depth = 4
        for x in range(T):
            if theme in (1, 10):
                put(x, 0, t[3]); put(x, 1, t[2]); put(x, 2, t[2] if x % 8 else t[0]); put(x, 3, t[1]); put(x, 4, t[0])
                continue
            if theme == 4:  # черепица: круглые торцы под ровным коньком
                k = x % 8; put(x, 0, t[3]); put(x, 1, t[2]); put(x, 2, t[0])
                for y in range(3, 8):
                    if math.hypot(k - 3.5, y - 4.5) < 3.4: put(x, y, t[3] if (k, y) == (2, 4) else t[2] if y < 5 else t[1])
                    elif y < 6: put(x, y, t[0])
                continue
            if random.random() < .45: depth = max(3, min(6, depth + random.choice([-1, 1])))
            put(x, 0, t[3] if random.random() < .8 else t[2]); put(x, 1, t[2])
            for y in range(2, depth): put(x, y, t[1])
            put(x, depth, t[0])
            if random.random() < .12: put(x, depth + 1, t[0])
    return im, a


def platform(k, th, theme):
    c = np.zeros((T, T, 4), np.uint8); p = th['plat']
    for x in range(T):
        for y, col in ((0, p[3]), (1, p[2]), (2, p[2]), (3, p[1]), (4, p[0])):
            if theme == 2 and y > 1 and random.random() < .25: col = p[max(0, p.index(col) - 1)]
            c[y, x] = col + (255,)
    for x in ((5, 12) if theme != 2 else (random.randrange(3, 13),)):
        for y in range(1, 5): c[y, x] = p[0] + (255,)
    post = {0: 2, 2: 12}.get(k)
    if post is not None:
        for y in range(5, 13):
            for x in range(2 if y < 10 else 1): c[y, post + x] = (p[1] if x == 0 else p[0]) + (255,)
        if theme != 2: c[1:5, post:post + 2] = p[1] + (255,)
    for x in range(T):
        if c[5, x, 3] == 0 and random.random() < .3: c[5, x] = p[0] + (255,)
    return c


def tuft(theme, kind):
    """Мелочь на земле (низ у нижнего края) и под потолком (kind 7-9, верх у верхнего)."""
    im = Image.new('RGBA', (T, T)); d = ImageDraw.Draw(im); r = random
    hang = kind >= 7
    if theme == 14 and not hang:  # огарки свечей и обломки табличек
        r = random.Random(1400 + kind)
        if kind % 3 == 0: x = r.randint(4, 11); d.rectangle([x, 12, x + 1, 15], fill=(226, 212, 196)); d.point([x, 11], fill=(255, 206, 120)); d.point([x, 10], fill=(255, 240, 190))
        elif kind % 3 == 1: x = r.randint(2, 7); d.polygon([(x, 15), (x + 1, 11), (x + 6, 13), (x + 7, 15)], fill=(112, 112, 152)); d.point([x + 3, 13], fill=(240, 186, 110))
        else:
            for _ in range(3): x = r.randint(1, 13); d.line([x, 15, x + 2, 15], fill=r.choice([(74, 76, 116), (122, 124, 166)]))
        return np.array(im)
    if theme == 13 and not hang:  # сложенные листки, строчка туши, обрывок письма
        r = random.Random(1300 + kind)
        if kind % 3 == 0:
            x = r.randint(3, 8); d.polygon([(x, 15), (x + 2, 8 + kind % 4), (x + 6, 15)], fill=(246, 238, 222)); d.line([x + 2, 8 + kind % 4, x + 3, 15], fill=(176, 160, 156))
        elif kind % 3 == 1:
            d.polygon([(2, 15), (5, 12), (13, 13), (12, 15)], fill=(232, 220, 200)); d.line([5, 14, 10, 14], fill=(44, 36, 74))
        else:
            for _ in range(4): x = r.randint(2, 13); d.line([x, 15, x + r.choice([-1, 1]), 15 - r.randint(2, 5)], fill=r.choice([(214, 200, 186), (246, 238, 222), (150, 134, 140)]))
        return np.array(im)
    if theme == 12 and not hang:  # чайный куст, цветок, трава, бумажный листок
        if kind < 3:
            d.ellipse([1, 9 - kind, 14, 18], fill=(48, 92, 60)); d.arc([1, 9 - kind, 14, 18], 190, 350, fill=(146, 190, 96))
            [d.point((r.randint(3, 12), r.randint(10 - kind, 14)), fill=r.choice([(104, 150, 76), (170, 206, 110), (74, 124, 70)])) for _ in range(9)]
            if kind == 2: d.point([(5, 9), (9, 8), (11, 11)], fill=(255, 250, 236))
        elif kind < 5:
            for _ in range(5 + kind):
                x = r.randint(2, 13); h = r.randint(2, 6); d.line([x, 15, x + r.choice([-1, 1]), 15 - h], fill=r.choice([(74, 122, 70), (128, 170, 86), (196, 214, 124)]))
            if kind == 4: d.point([(4, 9), (9, 8), (12, 10)], fill=(246, 150, 150)); d.point([(5, 9), (10, 8)], fill=(255, 214, 200))
        else: d.polygon([(4, 14), (9, 11), (13, 13), (8, 15)], fill=(246, 238, 220)); d.line([6, 14, 10, 12], fill=(190, 80, 76))
    elif theme == 10 and not hang:  # канат, скоба, лужа, щепки
        if kind < 3: d.arc([3 - kind, 9, 12 + kind, 16], 180, 360, fill=(176, 146, 100)); d.arc([4 - kind, 11, 11 + kind, 17], 180, 360, fill=(120, 94, 72))
        elif kind < 5: d.line([2, 15, 13, 15], fill=(110, 160, 176)); d.line([4, 14, 9 + kind, 14], fill=(176, 216, 222))
        else: [d.line([2 + i * 4, 15, 5 + i * 4, 12 - i % 2 * 2], fill=(150, 118, 90)) for i in range(3)]
    elif theme == 11 and not hang:  # трава меж камней, цветок, корзинка
        if kind < 4:
            for _ in range(4 + kind):
                x = r.randint(2, 13); h = r.randint(2, 4 + kind); d.line([x, 15, x + r.choice([-1, 1]), 15 - h], fill=r.choice([(74, 112, 84), (112, 154, 100), (160, 190, 122)]))
            if kind == 3: d.point([(5, 10), (10, 9), (8, 11)], fill=(250, 206, 214))
        elif kind == 4: d.polygon([(3, 10), (13, 10), (11, 15), (5, 15)], fill=(168, 124, 82)); d.line([3, 10, 13, 10], fill=(226, 186, 128)); d.line([5, 9, 11, 8], fill=(150, 196, 214))
        else: d.ellipse([4, 12, 9, 17], fill=(120, 116, 126)); d.line([5, 12, 8, 12], fill=(184, 178, 178))
    elif theme == 9 and not hang:  # водоросли, ракушки, обрывок сети
        if kind < 4:
            for _ in range(3 + kind):
                x = r.randint(2, 13); pts = [(x, 15)]
                for q in range(2 + kind): x += r.choice([-1, 0, 1]); pts.append((x, 12 - q * 3))
                d.line(pts, fill=r.choice([(34, 70, 66), (58, 104, 84), (96, 146, 104)]))
        elif kind == 4: d.polygon([(3, 15), (5, 11), (8, 10), (11, 12), (12, 15)], fill=(150, 142, 146)); [d.line([7, 11, x, 15], fill=(100, 92, 108)) for x in (4, 7, 10)]; d.line([5, 11, 8, 10], fill=(228, 220, 210))
        elif kind == 5: d.polygon([(8, 9), (9, 12), (13, 12), (10, 13), (11, 15), (8, 14), (5, 15), (6, 13), (3, 12), (7, 12)], fill=(200, 96, 84))
        else: [d.line([1 + i * 3, 15, 4 + i * 3, 9], fill=(128, 116, 98)) for i in range(4)]; [d.line([1, 14 - i * 2, 14, 13 - i * 2], fill=(98, 88, 80)) for i in range(3)]
    elif theme == 8 and not hang:  # жнивьё, колосья, пустой мешок
        if kind < 5:
            for _ in range(5 + kind):
                x = r.randint(1, 14); h = r.randint(4, 6 + kind); b = r.choice([-2, -1, 1, 2]); d.line([x, 15, x + b // 2, 15 - h // 2, x + b, 15 - h], fill=r.choice([(120, 90, 56), (168, 130, 74), (84, 62, 48)]))
                if kind > 2: d.line([x + b, 15 - h, x + b * 2, 17 - h], fill=(230, 194, 116))
        elif kind == 5: d.polygon([(3, 15), (4, 10), (7, 8), (11, 9), (13, 15)], fill=(140, 112, 86)); d.line([4, 10, 7, 8, 11, 9], fill=(196, 166, 128)); d.line([7, 8, 6, 6, 9, 6, 9, 8], fill=(112, 86, 68))
        else: d.line([4, 15, 9, 7], fill=(112, 78, 58)); d.arc([6, 2, 14, 10], 180, 20, fill=(206, 202, 214))
    elif theme == 0 and not hang:
        if kind < 4:
            for _ in range(5 + kind * 2):
                x = r.randint(1, 14); h = r.randint(3, 5 + kind * 2); b = r.choice([-2, -1, 1, 2])
                d.line([x, 15, x + b // 2, 15 - h // 2, x + b, 15 - h], fill=r.choice([(66, 62, 80), (92, 86, 102), (50, 46, 64)]))
        elif kind == 4:
            d.ellipse([3, 11, 9, 18], fill=(58, 58, 78)); d.line([4, 12, 7, 11], fill=(110, 110, 134)); d.ellipse([9, 13, 13, 18], fill=(46, 46, 64))
        elif kind == 5:  # забытый клинок
            d.line([5, 15, 9, 3], fill=(150, 156, 180)); d.line([6, 15, 10, 3], fill=(92, 96, 122)); d.line([7, 4, 11, 5], fill=(120, 92, 62)); d.line([9, 3, 10, 0], fill=(84, 34, 44))
        else:  # череп
            d.ellipse([4, 9, 11, 15], fill=(158, 152, 156)); d.rectangle([6, 13, 11, 15], fill=(132, 126, 134)); d.point([(9, 12), (6, 12)], fill=(24, 20, 32)); d.line([4, 10, 6, 9], fill=(196, 192, 196))
    elif theme == 2 and not hang:
        if kind < 3:
            for _ in range(2 + kind):
                x, h, w = r.randint(2, 12), r.randint(4, 8 + kind * 2), r.randint(1, 2)
                d.polygon([(x - w, 15), (x, 15 - h), (x + w, 15)], fill=(40, 44, 72)); d.line([x, 15 - h, x + w, 14], fill=(84, 100, 146))
        elif kind in (3, 4):  # светящиеся грибы
            for x, h in ((4, 5), (8, 8), (12, 4))[:kind - 1]:
                d.line([x, 15, x, 15 - h], fill=(86, 98, 140)); d.rectangle([x - 2, 15 - h, x + 2, 16 - h], fill=(92, 196, 232)); d.line([x - 1, 14 - h, x + 1, 14 - h], fill=(190, 244, 255))
        elif kind == 5:
            for x, h, b in ((5, 9, -2), (9, 13, 1), (12, 7, 3)):
                d.polygon([(x - 2, 15), (x + b - 1, 15 - h), (x + b + 1, 16 - h), (x + 2, 15)], fill=(92, 78, 190)); d.line([x, 15, x + b, 16 - h], fill=(186, 172, 255))
        else:
            d.ellipse([3, 12, 8, 18], fill=(40, 44, 72)); d.line([4, 12, 6, 12], fill=(84, 100, 146)); d.ellipse([8, 13, 13, 18], fill=(32, 34, 58))
    elif theme == 3 and not hang:
        if kind < 4:  # папоротник и трава
            for _ in range(4 + kind * 2):
                x = r.randint(1, 14); h = r.randint(4, 7 + kind * 2); b = r.choice([-4, -3, 3, 4]); c = r.choice([(40, 82, 74), (62, 112, 88), (34, 62, 64)])
                d.line([x, 15, x + b // 3, 15 - h * 2 // 3, x + b, 15 - h], fill=c)
        elif kind == 4:  # светящиеся фиолетовые грибы
            for x, h in ((5, 6), (10, 9)):
                d.line([x, 15, x, 15 - h], fill=(120, 106, 150)); d.rectangle([x - 2, 15 - h, x + 2, 16 - h], fill=(150, 96, 232)); d.line([x - 1, 14 - h, x + 1, 14 - h], fill=(222, 190, 255))
        elif kind == 5:  # ликорис, цветок мёртвых
            for x, h in ((4, 9), (10, 12)):
                d.line([x, 15, x, 15 - h], fill=(46, 88, 72)); d.line([x - 3, 13 - h, x + 3, 13 - h], fill=(206, 40, 58)); d.line([x - 2, 15 - h, x + 2, 15 - h], fill=(150, 24, 48)); d.point([(x - 3, 12 - h), (x + 3, 12 - h), (x, 12 - h)], fill=(255, 110, 100))
        else:  # маленький дзидзо
            d.rounded_rectangle([4, 7, 11, 15], 3, fill=(82, 92, 104)); d.ellipse([5, 2, 10, 8], fill=(112, 122, 134)); d.line([4, 9, 11, 9], fill=(168, 40, 52)); d.line([5, 10, 10, 10], fill=(168, 40, 52)); d.point([(7, 5), (9, 5)], fill=(30, 30, 44))
    elif theme == 4 and not hang:
        if kind < 3:  # черепки
            for _ in range(2 + kind):
                x = r.randint(1, 12); w = r.randint(2, 4); d.polygon([(x, 15), (x + 1, 15 - w), (x + w, 14 - w // 2), (x + w + 1, 15)], fill=r.choice([(74, 44, 58), (98, 58, 68), (54, 36, 52)]))
        elif kind == 3:  # свечи
            for x, h in ((4, 5), (8, 8), (12, 4)):
                d.rectangle([x - 1, 15 - h, x + 1, 15], fill=(170, 150, 148)); d.line([x, 12 - h, x, 14 - h], fill=(255, 196, 110)); d.point([(x, 11 - h)], fill=(255, 120, 60))
        elif kind == 4:  # алые нити
            for _ in range(5):
                x = r.randint(1, 13); d.arc([x - 4, 10, x + 5, 19], 180, 340, fill=r.choice([(190, 34, 54), (130, 22, 44)]))
        elif kind == 5:  # разбитый фонарь
            d.ellipse([3, 9, 11, 16], fill=(120, 28, 36)); d.line([3, 11, 11, 11], fill=(70, 18, 30)); d.line([3, 14, 11, 14], fill=(70, 18, 30)); d.polygon([(8, 9), (12, 8), (10, 13)], fill=(18, 12, 24))
        else:  # маска
            d.ellipse([4, 7, 11, 15], fill=(206, 194, 200)); d.line([5, 10, 6, 10], fill=(30, 20, 34)); d.line([9, 10, 10, 10], fill=(30, 20, 34)); d.line([7, 13, 8, 13], fill=(180, 30, 46))
    elif theme == 5 and not hang:
        if kind < 3:  # друзы
            for _ in range(2 + kind):
                x, h, b = r.randint(3, 12), r.randint(4, 7 + kind * 2), r.choice([-3, -1, 1, 3])
                d.polygon([(x - 2, 15), (x + b - 1, 15 - h), (x + b + 1, 16 - h), (x + 2, 15)], fill=r.choice([(84, 66, 176), (66, 54, 142)])); d.line([x, 15, x + b, 16 - h], fill=(178, 164, 250))
        elif kind == 3:  # куски руды
            for x, y, w in ((2, 11, 6), (8, 12, 5), (5, 8, 5)): d.polygon([(x, 15 if y > 9 else 12), (x + 1, y), (x + w - 1, y), (x + w, 15 if y > 9 else 12)], fill=(58, 50, 74)); d.line([x + 1, y, x + w - 1, y], fill=(110, 98, 142)); d.point([(x + 3, y + 1)], fill=(232, 160, 84))
        elif kind == 4:  # забытая лампа
            d.arc([5, 4, 11, 10], 180, 360, fill=(120, 100, 88)); d.rectangle([5, 8, 11, 15], fill=(66, 52, 56)); d.rectangle([6, 9, 10, 13], fill=(240, 164, 84)); d.rectangle([7, 10, 9, 12], fill=(255, 226, 160))
        elif kind == 5:  # сломанная кирка
            d.line([3, 15, 11, 5], fill=(116, 84, 64)); d.line([4, 15, 12, 5], fill=(74, 52, 46)); d.line([7, 3, 14, 9], fill=(160, 166, 194)); d.line([7, 4, 13, 9], fill=(98, 102, 130))
        else:  # каска
            d.pieslice([3, 8, 13, 20], 180, 360, fill=(108, 86, 74)); d.line([2, 14, 14, 14], fill=(158, 130, 104)); d.rectangle([9, 10, 11, 12], fill=(188, 178, 250))
    elif theme == 6 and not hang:
        if kind < 3:  # сугробы и трава из-под снега
            for _ in range(2 + kind):
                x = r.randint(2, 13); h = r.randint(3, 6 + kind); b = r.choice([-2, -1, 1, 2]); d.line([x, 15, x + b, 15 - h], fill=(108, 124, 150)); d.point([(x + b, 15 - h)], fill=(236, 246, 255))
            d.ellipse([1, 13, 9 + kind * 2, 19], fill=(206, 224, 242)); d.line([3, 13, 7 + kind, 13], fill=(246, 252, 255))
        elif kind == 3:  # каменная пирамидка
            for x, y, w in ((3, 12, 9), (4, 9, 7), (6, 6, 4)): d.rounded_rectangle([x, y, x + w, y + 3], 1, fill=(84, 98, 128)); d.line([x + 1, y, x + w - 1, y], fill=(226, 238, 250))
        elif kind == 4:  # сосульки снизу
            for x, h in ((4, 7), (8, 11), (12, 6)): d.polygon([(x - 2, 15), (x, 15 - h), (x + 2, 15)], fill=(118, 166, 214)); d.line([x, 15 - h, x + 1, 14], fill=(228, 246, 255))
        elif kind == 5:  # посох паломника
            d.line([4, 15, 10, 1], fill=(120, 92, 78)); d.ellipse([8, 0, 13, 5], outline=(190, 168, 110)); d.ellipse([1, 13, 9, 18], fill=(214, 230, 246))
        else:  # шапка и снег
            d.pieslice([3, 7, 13, 19], 180, 360, fill=(130, 104, 78)); d.arc([3, 7, 13, 19], 200, 330, fill=(240, 248, 255), width=2); d.line([1, 14, 15, 14], fill=(196, 214, 236))
    elif theme == 7 and not hang:
        if kind < 3:  # дым и осколки лака
            for _ in range(2 + kind): x = r.randint(1, 11); w = r.randint(2, 4); d.polygon([(x, 15), (x + 1, 15 - w), (x + w, 14)], fill=r.choice([(88, 28, 42), (52, 36, 60), (134, 88, 58)]))
        elif kind == 3:  # ликорис
            for x, h in ((4, 8), (10, 11)): d.line([x, 15, x, 15 - h], fill=(50, 34, 54)); d.line([x - 3, 13 - h, x + 3, 13 - h], fill=(214, 40, 60)); d.line([x - 2, 15 - h, x + 2, 15 - h], fill=(150, 24, 48)); d.point([(x - 3, 12 - h), (x + 3, 12 - h), (x, 12 - h)], fill=(255, 120, 110))
        elif kind == 4:  # свеча в подставке
            d.line([5, 15, 11, 15], fill=(196, 146, 80)); d.line([8, 10, 8, 14], fill=(140, 96, 60)); d.rectangle([7, 6, 9, 10], fill=(196, 176, 176)); d.line([8, 3, 8, 5], fill=(255, 190, 110)); d.point([(8, 2)], fill=(255, 110, 70))
        elif kind == 5:  # расколотая корона
            d.arc([3, 9, 13, 19], 180, 340, fill=(214, 162, 84), width=2); [d.line([x, 10, x + b, 5], fill=(240, 196, 110)) for x, b in ((4, -1), (8, 0))]
        else:  # маска придворного
            d.ellipse([4, 6, 11, 15], fill=(214, 200, 206)); d.line([5, 10, 6, 10], fill=(30, 20, 34)); d.line([9, 10, 10, 10], fill=(30, 20, 34)); d.line([7, 13, 8, 13], fill=(180, 30, 46)); d.line([8, 6, 6, 12], fill=(60, 30, 50))
    elif hang and theme != 1:
        for _ in range(kind - 5):
            x, h = r.randint(2, 13), r.randint(4, 13 if kind > 7 else 8)
            if theme == 5: d.polygon([(x - 2, 0), (x, h), (x + 2, 0)], fill=(76, 60, 158)); d.line([x, 0, x, h - 1], fill=(176, 162, 250))
            elif theme == 6: d.polygon([(x - 2, 0), (x, h), (x + 2, 0)], fill=(96, 144, 200)); d.line([x, 0, x, h - 1], fill=(226, 246, 255))
            elif theme == 7: d.line([x, 0, x, h], fill=(170, 120, 66)); d.rectangle([x - 1, h - 2, x + 1, h], fill=(200, 40, 56))
            elif theme == 4: d.line([x, 0, x, h], fill=(130, 24, 44)); d.point([(x, h)], fill=(220, 60, 70))
            elif theme == 0: d.line([x, 0, x + r.choice([-1, 0, 1]), h // 2, x + r.choice([-2, 0, 2]), h], fill=(48, 40, 54))
            elif theme == 3:
                d.line([x, 0, x, h], fill=(40, 72, 62)); [d.point([(x - 1, k), (x + 1, k + 1)], fill=(74, 122, 90)) for k in range(2, h, 3)]
            else: d.polygon([(x - 2, 0), (x, h), (x + 2, 0)], fill=(30, 32, 56)); d.line([x + 1, 0, x, h - 1], fill=(62, 74, 112))
    return np.array(im)


def tree(d, x, y, l, a, w, col, depth=0):
    if depth > 6 or l < 3: return
    ex, ey = x + math.cos(a) * l, y + math.sin(a) * l
    d.line([x, y, ex, ey], fill=col, width=max(1, int(w)))
    for s in (-1, 1):
        if depth == 0 or random.random() < .86: tree(d, ex, ey, l * random.uniform(.62, .84), a + s * random.uniform(.22, .62) + (-.05 if a > -1.57 else .05), w * .64, col, depth + 1)


def city_props():
    seed(75)
    draw('city')
    def lamp(c):
        c.capsule((12, 6), (12, 70), 1.8, 2.4, WOOD); c.capsule((7, 71), (17, 71), 2, 2, DARKST); c.poly([(2, 8), (12, 1), (22, 8)], REDW); c.poly([(5, 9), (19, 9), (17, 25), (7, 25)], ramp((126, 32, 30), (238, 112, 58), (255, 206, 130)), base=2)
        for y in (13, 18, 22): c.line((6, y), (18, y), (112, 34, 34))
        c.poly([(5, 25), (19, 25), (18, 28), (6, 28)], WOOD)
    part('street_lamp', 24, 72, lamp, 'props', rim=(255, 180, 120))
    def umbrella(c):  # забытый бумажный зонт
        rim = [ang((26, 30), a, 24) for a in range(180, 361, 18)]; c.line((26, 30), (34, 31), (92, 62, 54), width=2)
        c.poly(rim + [(26, 28)], REDW, base=1, folds=[((26, 28), r, 0 if i % 2 else 3) for i, r in enumerate(rim[1:-1])]); c.dot((26, 6), (232, 180, 110), glow=False)
    part('umbrella', 52, 32, umbrella, 'props')
    def loom(c):
        for x in (6, 54): c.capsule((x, 4), (x, 60), 2.2, 2.6, WOOD)
        for y in (8, 34, 54): c.capsule((3, y), (57, y), 1.6, 1.6, WOOD)
        for x in range(11, 51, 3): c.line((x, 9), (x, 33), (196, 36, 56) if x % 2 else (142, 24, 46))
        c.poly([(10, 34), (51, 34), (51, 53), (10, 53)], REDW, folds=[((12, 40), (50, 40), 2), ((12, 47), (50, 47), 2)])
    part('loom', 60, 64, loom, 'props')


def city_objects():
    def spool(c):
        c.poly([(3, 34), (21, 34), (23, 38), (1, 38)], WOOD); c.capsule((12, 6), (12, 34), 1.8, 1.8, WOOD); c.poly([(6, 11), (18, 11), (20, 21), (18, 31), (6, 31), (4, 21)], REDW, base=2, folds=[((5, y), (19, y - 2), 0) for y in (15, 19, 23, 27)]); c.capsule((5, 9), (19, 9), 1.6, 1.6, WOOD); c.capsule((5, 33), (19, 33), 1.6, 1.6, WOOD)
    part('spool', 24, 40, spool, rim=(255, 150, 140)); part('spool_cut', 24, 40, lambda c: (c.poly([(3, 34), (21, 34), (23, 38), (1, 38)], WOOD), c.capsule((12, 22), (12, 34), 1.8, 1.8, WOOD), c.capsule((12, 22), (17, 17), 1.6, 1.2, WOOD), c.capsule((5, 33), (19, 33), 1.6, 1.6, WOOD), c.line((3, 37), (22, 34), (196, 36, 56)), c.line((6, 30), (15, 36), (142, 24, 46))))


# --- Предметы -----------------------------------------------------------------
def part(name, w, h, fn, folder='objects', rim=(140, 160, 220), power=.35):
    make(name, w, h, fn, folder, rim, power)


STONE, DARKST = stone_((34, 34, 56), (88, 92, 128), (134, 144, 186)), stone_((22, 22, 40), (56, 58, 88), (90, 98, 138))
WOOD, REDW = wood((44, 28, 36), (112, 76, 64), (162, 116, 88)), Mat(ramp((58, 14, 30), (142, 36, 46), (196, 72, 66)), 'cloth')


def props():
    seed(41)
    def torii(c):
        for x in (20, 74):
            c.capsule((x, 18), (x, 92), 3.6, 4.4, REDW); c.capsule((x - 3, 93), (x + 4, 93), 3, 3, DARKST)
        c.poly([(9, 28), (87, 28), (87, 34), (9, 34)], REDW); c.poly([(1, 3), (12, 8), (84, 8), (95, 3), (91, 15), (5, 15)], REDW)
        c.poly([(1, 2), (12, 6), (84, 6), (95, 2), (95, 5), (84, 10), (12, 10), (1, 5)], DARKST); c.poly([(43, 14), (53, 14), (53, 29), (43, 29)], WOOD); c.line((48, 18), (48, 25), (214, 184, 120))
        for x in range(30, 68, 4): c.dot((x, 37 + abs(x - 48) * -.12 + 4), (186, 164, 120), glow=False)  # верёвка симэнава
        for x in (36, 48, 60): c.poly([(x - 1, 41), (x + 3, 41), (x + 1, 46), (x + 4, 50), (x, 50), (x - 2, 46)], ramp((130, 130, 160), (210, 212, 230)))
        for x, y in ((22, 40), (74, 60), (18, 70), (78, 44), (21, 82)): c.line((x, y), (x + 1, y + 6), REDW[0])
    part('torii', 96, 96, torii, 'props')
    def lantern(c):
        c.line((16, 0), (16, 8), (54, 38, 48)); c.capsule((12, 9), (20, 9), 1.6, 1.6, WOOD)
        c.ellipse((16, 16), 6.4, 7.2, ramp((116, 26, 32), (226, 92, 58), (255, 176, 104)))
        for y in (12, 16, 20): c.line((10, y), (22, y), (134, 36, 36))
        c.ellipse((16, 16), 2.6, 4.0, ramp((255, 168, 92), (255, 226, 160)), sep=False); c.capsule((12, 23), (20, 23), 1.4, 1.4, WOOD); c.line((16, 25), (16, 30), (166, 40, 48))
    part('lantern', 32, 32, lantern, 'props', rim=(255, 190, 130))
    draw('props')
    def grave(c):
        c.poly([(5, 28), (6, 8), (10, 4), (17, 5), (19, 28)], STONE, folds=[((8, 12), (15, 12), 0), ((9, 16), (14, 16), 0), ((8, 20), (15, 20), 0)]); c.poly([(1, 27), (23, 27), (24, 32), (0, 32)], DARKST)
    part('grave', 24, 32, grave, 'props')
    def stone_lantern(c):
        c.poly([(4, 45), (20, 45), (22, 48), (2, 48)], DARKST); c.capsule((12, 28), (12, 44), 2.6, 3.2, STONE); c.poly([(5, 25), (19, 25), (17, 29), (7, 29)], STONE); c.poly([(7, 15), (17, 15), (17, 25), (7, 25)], STONE)
        c.poly([(10, 17), (15, 17), (15, 23), (10, 23)], ramp((16, 14, 28), (30, 26, 44))); c.poly([(1, 15), (6, 8), (18, 8), (23, 15)], STONE); c.ellipse((12, 6), 2.4, 2.8, STONE)
    part('stone_lantern', 24, 48, stone_lantern, 'props')
    def cart(c):
        c.capsule((4, 20), (50, 15), 1.6, 1.6, WOOD); c.poly([(10, 8), (42, 5), (44, 17), (12, 20)], WOOD, folds=[((11, 12), (43, 9), 0), ((12, 16), (43, 13), 0)]); c.capsule((50, 15), (62, 26), 1.4, 1.2, WOOD)
        c.ellipse((22, 22), 9, 9, WOOD); c.ellipse((22, 22), 6.6, 6.6, ramp((16, 13, 24), (26, 20, 32)))
        for a in range(0, 180, 45): c.line(ang((22, 22), a, 7), ang((22, 22), a + 180, 7), WOOD[2])
        c.ellipse((22, 22), 1.8, 1.8, WOOD)
    part('cart', 64, 32, cart, 'props')
    def pots(c):
        clay = stone_((52, 32, 40), (128, 82, 72), (182, 128, 102))
        c.ellipse((10, 14), 7, 8, clay); c.capsule((7, 6), (13, 6), 1.5, 1.5, clay); c.ellipse((25, 17), 5, 5.6, clay); c.capsule((23, 11), (27, 11), 1.2, 1.2, clay); c.line((9, 9), (12, 15), (40, 24, 32)); c.poly([(31, 22), (34, 16), (38, 22)], clay)
    part('pots', 40, 23, pots, 'props')
    def shelf(c):
        c.poly([(1, 1), (47, 1), (47, 64), (1, 64)], ramp((24, 17, 27), (44, 31, 40)), base=0)
        for y in (2, 18, 34, 50, 62): c.poly([(0, y), (48, y), (48, y + 3), (0, y + 3)], WOOD)
        for y in (18, 34, 50, 62):
            x = 4
            while x < 43:
                k = random.random(); q = random.choice([(96, 40, 50), (58, 64, 102), (128, 112, 92), (54, 82, 84), (84, 62, 92)])
                if k < .22: x += random.randint(3, 8); continue
                if k < .5: c.ellipse((x + 2, y - 2.4), 2.4, 2.4, ramp((90, 80, 76), (188, 174, 150))); x += 5; continue
                ht = random.randint(7, 11); c.poly([(x, y - ht), (x + 3, y - ht), (x + 3, y), (x, y)], ramp(tuple(v // 2 for v in q), q)); x += 3
        for x in (0, 45): c.poly([(x, 0), (x + 3, 0), (x + 3, 65), (x, 65)], WOOD)
    part('shelf', 48, 65, shelf, 'props')
    def banner(c):
        c.capsule((3, 1), (3, 71), 1.2, 1.4, WOOD); c.capsule((3, 4), (23, 4), 1, 1, WOOD)
        c.poly([(5, 5), (22, 5), (21, 46), (18, 41), (15, 50), (12, 44), (9, 52), (5, 45)], REDW, folds=[((10, 8), (9, 46), 0), ((17, 8), (18, 40), 2)]); c.ellipse((13, 18), 4.6, 4.6, ramp((150, 130, 110), (222, 206, 176))); c.ellipse((13, 18), 2.4, 2.4, REDW)
    part('banner', 26, 72, banner, 'props')
    def rack(c):
        for x in (6, 42): c.capsule((x, 4), (x, 33), 1.7, 2, WOOD)
        c.capsule((2, 34), (46, 34), 1.6, 1.6, WOOD)
        for y, col in ((9, (178, 40, 52)), (18, (52, 58, 96)), (27, (112, 78, 60))): c.capsule((4, y + 2), (44, y + 2), 1.1, 1.1, WOOD); c.line((1, y), (47, y - 1), col, width=2, sep=True); c.line((1, y), (12, y), (198, 170, 118), width=1)
    part('sword_rack', 48, 36, rack, 'props')


def forest_props():
    seed(61)
    draw('forest')
    def fox(c):
        c.poly([(4, 40), (28, 40), (30, 47), (2, 47)], DARKST); c.poly([(9, 40), (10, 26), (16, 18), (22, 22), (25, 40)], STONE, folds=[((17, 24), (14, 38), 0)])
        c.capsule((8, 38), (4, 24), 2.2, 3.0, STONE); c.ellipse((20, 15), 5.0, 4.6, STONE); c.poly([(22, 14), (30, 17), (22, 19)], STONE)
        for x in (16, 21): c.poly([(x - 2, 12), (x, 4), (x + 2.4, 11)], STONE)
        c.line((20, 14), (23, 15), (255, 90, 80), glow=True); c.poly([(13, 22), (24, 21), (24, 26), (13, 27)], REDW)
    part('fox_statue', 32, 48, fox, 'props')
    def bell(c):  # расколотый храмовый колокол на земле
        bronze = iron((30, 44, 48), (74, 100, 92), (134, 164, 140))
        c.poly([(6, 46), (9, 18), (17, 8), (35, 8), (43, 18), (47, 46)], bronze, base=1, folds=[((10, 22), (43, 22), 0), ((8, 34), (45, 34), 0), ((20, 8), (17, 46), 2), ((35, 9), (38, 46), 0)])
        c.capsule((22, 6), (30, 6), 2.6, 2.6, bronze); c.line((30, 46), (27, 36), (12, 14, 24), width=2); c.line((27, 36), (32, 28), (12, 14, 24))
    part('broken_bell', 52, 48, bell, 'props')


def objects():
    BLUE = ramp((40, 110, 180), (150, 226, 255), (232, 252, 255))
    def shrine(lit):
        def fn(c):
            c.poly([(3, 44), (29, 44), (31, 48), (1, 48)], DARKST); c.poly([(6, 40), (26, 40), (27, 44), (5, 44)], STONE); c.capsule((16, 31), (16, 40), 3.2, 3.8, STONE)
            c.poly([(6, 28), (26, 28), (23, 32), (9, 32)], STONE); c.poly([(8, 16), (24, 16), (24, 28), (8, 28)], STONE); c.poly([(12, 18), (21, 18), (21, 26), (12, 26)], BLUE if lit else ramp((12, 11, 24), (24, 22, 40)), base=2 if lit else 1)
            c.poly([(0, 16), (3, 13), (9, 7), (23, 7), (29, 13), (32, 16)], STONE, folds=[((11, 8), (6, 15), 0), ((21, 8), (26, 15), 0)]); c.ellipse((16, 5), 2.6, 3.4, STONE); c.poly([(6, 32), (26, 32), (26, 34), (6, 34)], REDW)
        return fn
    part('checkpoint_off', 32, 48, shrine(False)); part('checkpoint_on', 32, 48, shrine(True))
    def pedestal(c):
        c.poly([(1, 17), (39, 17), (40, 22), (0, 22)], DARKST); c.poly([(6, 8), (34, 8), (37, 17), (3, 17)], STONE, folds=[((12, 9), (10, 16), 0), ((28, 9), (30, 16), 0)]); c.poly([(4, 5), (36, 5), (35, 9), (5, 9)], STONE); c.ellipse((20, 13), 2.6, 2.6, ramp((60, 46, 140), (150, 134, 255)))
    part('ability_pedestal', 40, 22, pedestal)
    def altar(c):
        c.poly([(1, 27), (47, 27), (48, 32), (0, 32)], WOOD); c.poly([(5, 18), (43, 18), (44, 27), (4, 27)], WOOD, folds=[((6, 22), (43, 22), 0)]); c.poly([(16, 18), (32, 18), (32, 26), (28, 24), (24, 28), (20, 24), (16, 26)], REDW)
        for x in (12, 35): c.capsule((x, 18), (x, 9), 1.4, 1.2, WOOD); c.line((x - 2, 8), (x + 2, 8), WOOD[3])
        c.line((2, 9), (15, 8), (150, 34, 48), width=3, sep=True); c.line((16, 5), (16, 11), (214, 176, 100)); c.line((17, 9), (45, 5), (120, 184, 236), width=1 + c.fine); c.line((17, 8), (46, 4), (232, 248, 255), width=1 + c.fine)
    part('upgrade_altar', 48, 32, altar)
    def stone(c):
        c.poly([(1, 27), (2, 9), (6, 2), (13, 1), (17, 7), (19, 27)], STONE, folds=[((3, 14), (6, 20), 0), ((15, 16), (17, 25), 0)])
        for y, a, b in ((8, 7, 12), (12, 6, 13), (16, 8, 12), (20, 7, 11)): c.line((a, y), (b, y), (132, 206, 255), glow=True)
    part('memory_stone', 20, 28, stone)
    for on in (False, True):
        def lever(c, on=on):
            c.poly([(3, 24), (21, 24), (23, 30), (1, 30)], STONE); tip = (19.5, 7) if on else (4.5, 7); c.capsule((12, 24), tip, 1.5, 1.2, ramp((52, 52, 78), (140, 146, 180))); c.ellipse(tip, 3.6, 3.6, BLUE if on else REDW)
        part('lever_on' if on else 'lever_off', 24, 30, lever)
    def gate(c):
        for x in (3, 8, 13):
            c.capsule((x, 0), (x, 58), 1.3, 1.3, ramp((36, 38, 60), (108, 116, 156), (160, 172, 214))); c.poly([(x - 2, 57), (x + 2, 57), (x, 64)], ramp((40, 42, 66), (128, 136, 176)))
        for y in (6, 20, 34, 48): c.capsule((1, y), (15, y), 1.4, 1.4, ramp((30, 30, 50), (84, 90, 126)))
    part('gate', 16, 64, gate)
    def plate(c, h, col): c.poly([(1, 8 - h), (33, 8 - h), (34, 9), (0, 9)], DARKST); c.line((3, 8 - h), (31, 8 - h), col, glow=True)
    part('plate_up', 34, 9, lambda c: plate(c, 4, (92, 110, 168))); part('plate_down', 34, 9, lambda c: plate(c, 2, (150, 226, 255)))
    def shard(col):
        def fn(c):
            for x, y, h in ((5, 11, 5), (18, 11, 5), (11.5, 8.5, 8)): c.poly([(x, y - h), (x + h * .5, y), (x, y + h * .8), (x - h * .5, y)], col, base=2, folds=[((x, y - h + 1), (x, y + h * .6), 3)])
        return fn
    part('shards_gold', 23, 17, shard(ramp((130, 78, 40), (250, 196, 96), (255, 244, 200))), rim=(255, 240, 200)); part('shards_blue', 23, 17, shard(BLUE), rim=(230, 250, 255))
    part('orb', 21, 21, lambda c: (c.ellipse((10.5, 10.5), 6, 6, ramp((70, 60, 190), (170, 164, 255), (244, 244, 255))), [c.line(ang((10.5, 10.5), a, 7), ang((10.5, 10.5), a, 10), (180, 210, 255)) for a in (45, 135, 225, 315)]))
    draw('objects')
    part('door_seal', 14, 14, lambda c: (c.ellipse((7, 7), 5.4, 5.4, REDW), c.ellipse((7, 7), 2.4, 2.4, ramp((150, 110, 60), (236, 196, 120)))), rim=(230, 150, 130))


def weapon_objects():
    HI, LO, GOLD, WRAP = (232, 248, 255), (110, 172, 226), (196, 154, 84), (96, 32, 46)
    def blade(c, x0, x1, y, wide=1, grip=8):
        c.line((x0, y), (x0 + grip, y), WRAP, width=2, sep=True); c.line((x0 + grip, y - 2), (x0 + grip, y + 2), GOLD)
        for i in range(wide): c.line((x0 + grip + 1, y + 1 + i), (x1 - 1 - i, y - 1 + i), LO, width=1 + c.fine, glow=True)
        c.line((x0 + grip + 1, y), (x1, y - 2), HI, width=1 + c.fine, glow=True)
    part('weapon_katana', 42, 9, lambda c: blade(c, 2, 39, 5))
    part('weapon_twin_blades', 40, 13, lambda c: (blade(c, 2, 26, 4, grip=6), blade(c, 13, 37, 10, grip=6)))
    part('weapon_nodachi', 56, 11, lambda c: blade(c, 2, 53, 6, 2, 13))
    def kusari(c):
        c.line((3, 10), (19, 6), (112, 76, 60), width=2, sep=True)
        for p, q in (((19, 6), (24, 7)), ((24, 7), (27, 10)), ((27, 10), (27, 14))): c.line(p, q, HI, width=2, glow=True)
        for i in range(9): c.dot((5 + i * 2.6, 13 + (i % 3 == 1) + (2 if 2 < i < 7 else 0)), (170, 180, 210) if i % 2 else (100, 108, 140), glow=False)
        c.ellipse((33, 12), 3, 3, ramp((54, 58, 84), (150, 160, 196))); c.line((27, 13), (31, 12), (130, 140, 170))
    part('weapon_kusarigama', 38, 18, kusari)
    def rack(c):
        c.poly([(2, 39), (50, 39), (52, 44), (0, 44)], WOOD)
        for x in (8, 44): c.capsule((x, 40), (x, 3), 2.0, 1.7, WOOD)
        for y in (9, 18, 27, 36):
            for x in (8, 44): c.line((x - 3, y + 2), (x + 3, y + 2), WOOD[3]); c.dot((x + 3, y + 1), WOOD[3], glow=False)
    part('weapon_rack', 52, 44, rack)


def relic_objects():
    GOLD, BONE, RED_, IRON = ramp((92, 62, 38), (204, 160, 86), (250, 220, 140)), ramp((120, 114, 130), (214, 208, 206), (250, 246, 240)), ramp((88, 18, 34), (190, 44, 56), (240, 110, 96)), ramp((40, 42, 62), (112, 118, 150), (180, 190, 220))
    def tsuba(c): c.ellipse((8, 8), 6.5, 6.5, GOLD); c.ellipse((8, 8), 2.2, 2.6, ramp((14, 12, 22), (28, 24, 38))); c.line((9, 5), (13, 2), (30, 20, 26)); c.line((9, 5), (11, 6), (30, 20, 26))
    def ash(c): c.poly([(3, 6), (13, 6), (12, 14), (4, 14)], IRON); c.ellipse((8, 6), 5, 1.8, ramp((70, 66, 78), (150, 144, 152))); [c.dot(p, (255, 150, 80)) for p in ((7, 5), (10, 3), (6, 2), (9, 6))]
    def bell(c): c.ellipse((8, 6), 4, 4, GOLD); c.poly([(4, 6), (12, 6), (14, 12), (2, 12)], GOLD); c.line((8, 0), (8, 3), (190, 44, 56), width=2); c.line((3, 13), (13, 13), (92, 62, 38))
    def thread(c):
        for y in (3, 12): c.capsule((4, y), (12, y), 1.6, 1.6, WOOD)
        c.poly([(5, 4), (11, 4), (11, 12), (5, 12)], RED_, folds=[((5, 6), (11, 7), 3), ((5, 9), (11, 10), 0)]); c.line((11, 9), (15, 14), (220, 60, 70))
    def cup(c): c.poly([(2, 5), (14, 5), (12, 11), (4, 11)], RED_); c.ellipse((8, 5), 6, 1.8, ramp((20, 12, 22), (44, 22, 34))); c.line((3, 4), (13, 4), (204, 160, 86)); c.poly([(6, 11), (10, 11), (11, 14), (5, 14)], RED_)
    def feather(c): c.poly([(13, 1), (14, 6), (7, 13), (4, 13), (5, 8)], ramp((20, 22, 42), (56, 64, 108), (120, 140, 200)), folds=[((13, 2), (4, 13), 3)]); c.line((5, 12), (2, 15), (190, 190, 210))
    def beads(c):
        for i in range(9): c.ellipse(ang((8, 7), i * 40, 5.2), 1.7, 1.7, RED_ if i % 3 else GOLD)
        c.line((8, 12), (8, 15), (204, 160, 86), width=2)
    def mask(c): c.poly([(3, 2), (11, 1), (13, 5), (10, 8), (11, 12), (6, 15), (3, 9)], BONE); c.line((5, 6), (9, 5), (20, 12, 22), width=2); c.line((10, 1), (8, 4), (120, 114, 130)); c.line((6, 10), (6, 13), (190, 44, 56))
    for name, fn in (('cracked_tsuba', tsuba), ('home_ash', ash), ('mute_bell', bell), ('red_thread', thread), ('empty_cup', cup), ('raven_feather', feather), ('pilgrim_beads', beads), ('mask_shard', mask)): part('relic_' + name, 17, 17, fn)
    def shelf(c):
        for x in (4, 84): c.capsule((x, 43), (x, 3), 2.0, 1.7, WOOD)
        for y in (20, 41): c.poly([(0, y), (88, y), (88, y + 4), (0, y + 4)], WOOD)
    part('relic_shelf', 88, 46, shelf)


def memory_objects():
    ICE = ramp((56, 66, 170), (140, 170, 255), (236, 246, 255))
    part('memory_shard', 20, 26, lambda c: c.poly([(9, 0), (17, 9), (13, 25), (4, 20), (2, 8)], ICE, base=2, folds=[((9, 1), (8, 22), 3), ((2, 8), (16, 10), 1)]), rim=(236, 246, 255))
    draw('memory')


def crystal(d, x, y, h, w, lean, cols):
    """Призма, растущая вверх (h < 0 — вниз). cols: тень, тело, грань, кромка."""
    s = 1 if h > 0 else -1; t = (x + lean, y - h); n = y - h + s * w * 1.6
    d.polygon([(x - w, y), (x - w + lean * .8, n), t, (x + w + lean * .8, n), (x + w, y)], fill=cols[1])
    d.polygon([(x - w, y), (x - w + lean * .8, n), t, (x - w * .2 + lean * .8, n), (x - w * .2, y)], fill=cols[0])
    d.line([x - w * .2, y, x - w * .2 + lean * .8, n, t[0], t[1]], fill=cols[2]); d.line([x + w, y, x + w + lean * .8, n, t[0], t[1]], fill=cols[3])


VIOLET = [(58, 42, 128), (104, 82, 206), (164, 144, 250), (206, 196, 255)]


def mines_props():
    seed(85); IRON = iron((34, 34, 50), (92, 94, 122), (150, 154, 188)); CR = ramp((58, 42, 128), (124, 102, 226), (210, 200, 255))
    def cart(c):
        for x in (14, 38): c.ellipse((x, 32), 5, 5, IRON); c.ellipse((x, 32), 2, 2, DARKST, sep=False)
        for x, y, r in ((14, 9, 5), (24, 7, 6), (35, 9, 5)): c.poly([(x - r, y + 4), (x - r * .4, y - r), (x + r * .6, y - r * .8), (x + r, y + 4)], CR, base=2)
        c.poly([(3, 10), (49, 10), (44, 29), (8, 29)], WOOD, folds=[((5, 16), (47, 16), 0), ((7, 23), (45, 23), 0)])
        for a, b in (((3, 10), (49, 10)), ((8, 29), (44, 29))): c.capsule(a, b, 1.5, 1.5, IRON)
    part('mine_cart', 52, 38, cart, 'props')
    draw('mines')
    def anvil(c):
        c.poly([(12, 30), (28, 30), (32, 39), (8, 39)], WOOD); c.poly([(15, 20), (25, 20), (28, 30), (12, 30)], IRON, base=1); c.poly([(1, 10), (10, 8), (39, 8), (39, 15), (27, 21), (13, 21), (9, 15)], IRON, base=1); c.line((10, 9), (38, 9), (196, 200, 226))
        c.line((12, 6), (33, 6), (255, 150, 70), width=2, glow=True)
    part('anvil', 40, 40, anvil, 'props')


def snow_props():
    seed(97); ICE = ramp((60, 90, 142), (146, 194, 232), (232, 250, 255)); ST = stone_((40, 50, 78), (104, 122, 156), (176, 196, 222)); SN = ramp((150, 176, 210), (224, 238, 250), (255, 255, 255))
    draw('snow')
    def jizo(c):
        c.poly([(5, 44), (27, 44), (25, 22), (7, 22)], ST, base=1, folds=[((16, 24), (16, 43), 0)]); c.ellipse((16, 14), 7.4, 8, ST); c.poly([(7, 23), (25, 23), (23, 33), (9, 33)], RED_)
        for x in (13, 19): c.line((x - 1.5, 14), (x + 1.5, 14), (36, 40, 62))
        c.ellipse((16, 6), 7.6, 3.6, SN); c.capsule((4, 45), (28, 45), 2.6, 2.6, SN)
    RED_ = ramp((74, 14, 34), (166, 40, 54), (220, 84, 80)); part('snow_jizo', 32, 48, jizo, 'props', rim=(200, 226, 255))


def empire_props():
    seed(109); GOLD = iron((104, 68, 36), (216, 166, 84), (255, 228, 146)); LAC = ramp((44, 10, 24), (128, 28, 44), (190, 62, 62)); DK = ramp((18, 12, 28), (54, 40, 68), (104, 84, 124))
    def throne(c):
        c.poly([(16, 95), (80, 95), (74, 78), (22, 78)], LAC); c.poly([(8, 95), (88, 95), (88, 90), (8, 90)], GOLD); c.poly([(24, 78), (72, 78), (70, 20), (48, 6), (26, 20)], DK, base=1); c.poly([(30, 74), (66, 74), (64, 26), (48, 15), (32, 26)], LAC, base=1)
        for a in range(-80, 81, 20): p = ang((48, 26), a - 90, 14); c.line(p, ang(p, a - 90, 10), GOLD[2], width=2, sep=True)
        c.ellipse((48, 34), 9, 9, GOLD); c.ellipse((50, 33), 7, 7, [(12, 8, 18)] * 4)
        for x in (20, 76): c.capsule((x, 78), (x, 56), 3, 3, GOLD); c.ellipse((x, 54), 4.4, 4, GOLD)
        c.capsule((22, 68), (74, 68), 3, 3, DK)
    part('throne', 96, 96, throne, 'props', rim=(255, 150, 140))
    draw('empire')
    def brazier(c):
        for a in (7, 25): c.line((16, 30), (a, 47), DK[2], width=2, sep=True)
        c.poly([(3, 20), (29, 20), (24, 33), (8, 33)], GOLD, base=1); c.capsule((3, 20), (29, 20), 2, 2, GOLD)
        top = np.maximum.reduce([h - np.abs(c.x - x) * h / w for x, h, w in ((9, 11, 4.5), (16, 18, 6), (23, 12, 4.5))]) + np.sin(c.x * 1.9) * 1.2 * c.fine  # языки огня
        v = (top - (19 - c.y)) / 13; c.shade((v > 0) & (c.y < 19), v + .12, [(176, 34, 46), (226, 66, 54), (246, 128, 66), (255, 196, 112), (255, 232, 178)], glow=c.fine)
    part('brazier', 32, 48, brazier, 'props', rim=(255, 160, 110))
    def seal(c):  # алтарь выбора: клинок в круге
        c.poly([(6, 63), (42, 63), (36, 50), (12, 50)], DK); c.capsule((10, 50), (38, 50), 2, 2, GOLD); c.line((24, 50), (24, 8), (240, 246, 255), width=2, glow=True); c.line((26, 48), (26, 12), (120, 170, 226), width=1 + c.fine, glow=True); c.capsule((18, 44), (30, 44), 1.4, 1.4, GOLD)
    part('choice_blade', 48, 64, seal, 'objects', rim=(160, 200, 255))


def heart_blades():
    """Клинки Сердца: пустые ножны, клинок без имени и погасшая катана."""
    seed(109); GOLD = iron((104, 68, 36), (216, 166, 84), (255, 228, 146)); LAC = ramp((44, 10, 24), (128, 28, 44), (190, 62, 62)); DK = ramp((18, 12, 28), (54, 40, 68), (104, 84, 124))
    base = lambda c: (c.poly([(6, 63), (42, 63), (36, 50), (12, 50)], DK), c.capsule((10, 50), (38, 50), 2, 2, GOLD))
    def sheath(c): base(c); c.capsule((24, 48), (25, 14), 2.2, 1.8, ramp((14, 13, 20), (48, 46, 60), (92, 90, 108))); c.line((22, 16), (28, 16), (150, 110, 60)); c.line((22, 30), (28, 31), (120, 24, 36), width=2)
    def nameless(c): base(c); c.line((24, 50), (24, 6), (255, 255, 255), width=2, glow=True); c.line((26, 48), (26, 10), (190, 40, 50), width=1 + c.fine, glow=True); c.capsule((18, 44), (30, 44), 1.4, 1.4, ramp((40, 38, 44), (110, 106, 116), (180, 176, 186)))
    def still(c):  # катана на подставке, свет погас
        for q in (12, 36): c.capsule((q, 31), (q, 19), 1.6, 1.4, WOOD); c.capsule((q - 2, 18), (q + 2, 18), 1, 1, WOOD)
        c.capsule((6, 30), (42, 30), 1.4, 1.4, WOOD); c.capsule((14, 16), (44, 13), 1.3, 1.0, ramp((26, 24, 40), (62, 60, 86), (112, 112, 144))); c.capsule((4, 17), (12, 16), 1.5, 1.5, ramp((50, 18, 28), (124, 38, 50), (170, 72, 72))); c.line((13, 13), (13, 19), (150, 116, 70), width=2)
    part('empty_sheath', 48, 64, sheath, rim=(150, 150, 170)); part('nameless_blade', 48, 64, nameless, rim=(230, 230, 240)); part('still_blade', 48, 32, still)


def quarter_props():
    """Квартал красных фонарей, старая кузня и Жила."""
    seed(131); WOOD = wood((52, 28, 34), (122, 70, 58), (180, 116, 82)); LAC = wood((78, 12, 26), (176, 38, 46), (232, 92, 74)); DARK = wood((26, 18, 28), (64, 44, 52), (104, 76, 74))
    IRON = iron((38, 40, 56), (92, 98, 122), (164, 174, 200)); PAPER = ramp((150, 40, 32), (238, 104, 62), (255, 206, 132)); GOLD = iron((110, 72, 36), (222, 172, 88), (255, 232, 150)); FIRE = (255, 224, 150)
    CR = ramp((58, 40, 130), (134, 112, 236), (214, 206, 255))
    def glow_lamp(c, x, y, rx=5, ry=6):
        c.line((x, y - ry - 3), (x, y - ry), (60, 34, 40)); c.ellipse((x, y), rx, ry, PAPER, shade=.25); c.rect(x - 2, y - ry - 1, x + 2, y - ry + .6, GOLD[1]); c.rect(x - 2, y + ry - .6, x + 2, y + ry + 1, GOLD[1])
        c.line((x, y - ry * .45), (x, y + ry * .45), FIRE, width=2, glow=True)
    def gate(c):  # ворота квартала
        for x in (22, 138):
            c.round_(x - 6, 34, x + 6, 112, LAC); c.box(x - 9, 104, x + 9, 112, stone_((40, 38, 52), (92, 88, 108), (144, 140, 162)))
            c.box(x - 7, 60, x + 7, 63, GOLD)
        c.poly([(2, 30), (10, 18), (150, 18), (158, 30)], DARK, base=1, folds=[((x, 18), (x + (x - 80) * .06, 30), 0) for x in range(14, 150, 8)]); c.poly([(20, 18), (30, 6), (130, 6), (140, 18)], DARK, base=2, folds=[((x, 6), (x + (x - 80) * .06, 18), 0) for x in range(34, 130, 8)])
        c.capsule((0, 30), (160, 30), 1.8, 1.8, GOLD); c.capsule((28, 6), (132, 6), 1.8, 1.8, GOLD); c.box(8, 34, 152, 41, LAC); c.box(28, 46, 132, 50, LAC)
        c.box(62, 32, 98, 52, DARK); c.box(65, 34, 95, 50, wood((120, 78, 40), (226, 178, 98), (255, 226, 150)))
        for x in (72, 80, 88): c.line((x, 37), (x, 47), (70, 20, 30), width=2); c.line((x - 3, 40), (x + 3, 40), (70, 20, 30)); 
        for x in (42, 118): glow_lamp(c, x, 62, 7, 9)
    part('quarter_gate', 160, 112, gate, 'props')
    def garland(c):
        pts = [(i * 8, 3 + 9 * math.sin(math.pi * i / 16)) for i in range(17)]
        for a, b in zip(pts, pts[1:]): c.line(a, b, (70, 40, 46))
        for i in (2, 5, 8, 11, 14): glow_lamp(c, pts[i][0], pts[i][1] + 11, 4.4, 5.4)
    part('lantern_garland', 128, 34, garland, 'props')
    def tea(c):
        c.box(2, 12, 46, 16, LAC); c.box(5, 16, 9, 24, LAC); c.box(39, 16, 43, 24, LAC); pot = stone_((40, 44, 60), (96, 108, 132), (160, 176, 200))
        c.ellipse((17, 8), 5.4, 4.6, pot); c.capsule((22, 8), (26, 5), 1.2, .8, pot); c.line((13, 4), (21, 4), (60, 66, 84), width=2); c.ellipse((33, 10), 2.6, 2.2, stone_((120, 110, 110), (222, 212, 204), (255, 250, 240))); c.ellipse((40, 10), 2.2, 2.0, stone_((120, 110, 110), (222, 212, 204), (255, 250, 240)))
    part('tea_table', 48, 24, tea, 'props')
    def rack(c):  # мастерская зонтов
        c.box(4, 50, 60, 55, WOOD); c.box(8, 8, 12, 50, WOOD); c.box(52, 8, 56, 50, WOOD); c.box(4, 10, 60, 13, WOOD)
        for x, tone in ((17, ((80, 12, 30), (184, 44, 54), (240, 120, 96))), (28, ((40, 48, 86), (92, 112, 168), (160, 184, 224))), (39, ((100, 72, 36), (212, 168, 90), (250, 224, 150)))):
            c.line((x + 4, 48), (x + 4, 12), (120, 84, 56), width=2, sep=True); c.poly([(x + 4, 13), (x + 8.4, 42), (x - .4, 42)], ramp(*tone), base=2, folds=[((x + 4, 14), (x + 2, 42), 0), ((x + 4, 14), (x + 6, 42), 3)])
    part('umbrella_rack', 64, 56, rack, 'props')
    def open_umbrella(c):  # раскрытый зонт сохнет на земле
        MAT = ramp((80, 12, 30), (184, 44, 54), (240, 120, 96)); rim = [(32 + 29 * math.cos(math.radians(a)), 31 + 27 * math.sin(math.radians(a))) for a in range(180, 361, 20)]
        c.poly(rim, MAT, base=2, folds=[((32, 5), r, 0 if i % 2 else 3) for i, r in enumerate(rim[1:-1])])
        for a, b in zip(rim, rim[1:]): c.line(a, b, (250, 214, 150))
        c.line((32, 1), (32, 6), (240, 230, 220), width=2)
    part('open_umbrella', 64, 34, open_umbrella, 'props')
    def forge(c):  # горн с мехами
        BR = stone_((44, 32, 40), (100, 72, 72), (156, 116, 102)); c.poly([(4, 64), (52, 64), (48, 30), (8, 30)], BR, base=1); c.poly([(10, 30), (46, 30), (38, 6), (20, 6)], BR, base=1); c.box(18, 0, 40, 7, BR)
        for y in (38, 47, 56): c.line((7, y), (49, y), (56, 40, 46))
        c.poly([(16, 56), (40, 56), (38, 42), (28, 38), (18, 42)], ramp((30, 10, 16), (110, 28, 22)), base=0)
        for x, h in ((20, 7), (25, 12), (30, 9), (35, 11)): c.poly([(x - 3, 56), (x, 56 - h), (x + 3, 56)], ramp((200, 60, 24), (255, 150, 60), (255, 236, 160)), base=2); c.line((x, 55), (x, 57 - h * .6), (255, 226, 140), width=2, glow=True)
        c.poly([(54, 58), (78, 62), (78, 40), (54, 48)], WOOD, folds=[((60, 47), (60, 59), 0), ((67, 44), (67, 60), 0), ((73, 42), (73, 61), 0)]); c.line((78, 44), (78, 30), (120, 84, 56), width=2)
    part('forge', 80, 64, forge, 'props')
    def bag(c):  # потерянный мешок, из него видно гребень
        SACK = Mat(ramp((66, 48, 46), (148, 114, 88), (204, 170, 126)), 'cloth'); c.poly([(3, 23), (21, 23), (22, 15), (16, 9), (8, 9), (2, 15)], SACK, base=1, folds=[((12, 9), (9, 22), 0), ((13, 9), (16, 22), 3)]); c.capsule((8, 9), (16, 9), 1.2, 1.2, LAC); c.poly([(8, 8), (16, 8), (18, 4), (6, 4)], SACK, base=2)
        c.poly([(14, 7), (22, 3), (21, 0), (13, 4)], GOLD, base=2)
    part('lost_bag', 24, 24, bag)
    def ride(c):  # вагонетка-платформа: стоят на досках, верх на y = 4
        for x in (20, 60): c.ellipse((x, 28), 6, 6, IRON); c.ellipse((x, 28), 2.2, 2.2, DARK, sep=False)
        c.poly([(5, 8), (75, 8), (70, 24), (10, 24)], WOOD, folds=[((7, 13), (73, 13), 0), ((8, 18), (72, 18), 0)]); c.box(1, 3, 79, 8, WOOD); c.capsule((9, 24), (71, 24), 1.6, 1.6, IRON)
        for x in (12, 40, 68): c.box(x - 1.6, 4, x + 1.6, 24, IRON)
        for x in (4, 76): glow_lamp(c, x, 17, 3, 4)
    part('ride_cart', 80, 34, ride)
    def barrier(c):  # завал поперёк рельсов
        c.capsule((3, 39), (21, 6), 2.4, 2.2, WOOD); c.capsule((21, 39), (3, 8), 2.4, 2.2, WOOD); c.capsule((1, 21), (23, 19), 2.2, 2.2, WOOD)
        for q in ((12, 21), (6, 12), (18, 13)): c.dot(q, IRON[3], glow=False)
        for x, h in ((9, 6), (15, 4)): c.poly([(x - 3, 39), (x, 39 - h * 2), (x + 3, 39)], CR, base=2)
    part('rail_barrier', 24, 40, barrier)
    SHELL = iron((34, 24, 58), (86, 66, 130), (160, 140, 214)); BONE = ramp((90, 76, 100), (200, 186, 206), (250, 242, 250)); CHAIN = (150, 156, 184)
    def head(c):  # голова Жилы смотрит вправо
        for a, b, e in (((44, 34), (58, 40), (62, 31)), ((44, 38), (55, 47), (62, 42))): c.capsule(a, b, 3.0, 2.2, BONE); c.capsule(b, e, 2.2, .7, BONE, sep=False)
        c.poly([(2, 12), (16, 4), (34, 5), (50, 16), (54, 28), (46, 38), (26, 42), (6, 36), (0, 24)], SHELL, base=1, round_=7, folds=[((16, 5), (12, 39), 0), ((30, 5), (28, 41), 0)])
        c.poly([(34, 26), (54, 28), (46, 38), (30, 38)], BONE, base=1)
        for x, y, h, d in ((14, 7, 12, -4), (22, 5, 14, -5), (31, 6, 10, -3)): c.poly([(x - 4, y + 3), (x + d, y - h * .8), (x + 4, y + 3)], CR, base=2)
        for x, y in ((40, 18), (45, 21), (36, 23)): c.ellipse((x, y), 2.4, 2.2, ramp((90, 20, 20), (220, 70, 40))); c.line((x - 1, y), (x + 1, y), (255, 214, 120), width=2, glow=True)
        c.capsule((48, 14), (60, 4), 1.0, .5, SHELL); c.capsule((44, 11), (50, 1), 1.0, .5, SHELL)
        for i in range(7): c.ellipse((4 + i * 5.4, 27 + math.sin(i) * 1.4), 2.0, 1.4, IRON, shade=.2 * (i % 2)); 
    part('vein_head', 64, 48, head, power=.42)
    def segment(c):  # кольцо туловища: панцирь, кристалл и цепь
        c.poly([(3, 10), (12, 5), (26, 5), (33, 12), (33, 28), (25, 34), (11, 34), (3, 27)], SHELL, base=1, round_=6, folds=[((27, 6), (27, 33), 0)])
        c.poly([(7, 9), (13, -1), (18, 8)], CR, base=2); c.poly([(16, 8), (23, 1), (25, 9)], CR, base=1); c.line((9, 14), (22, 13), SHELL[3])
        for i in range(6): c.ellipse((4 + i * 5.6, 22 + (i % 2) * 1.2), 2.2, 1.5, IRON, shade=.25 * (i % 2))
    part('vein_segment', 36, 36, segment, power=.42)
    def tail(c):
        c.poly([(44, 4), (44, 20), (30, 22), (2, 13), (30, 2)], SHELL, base=1, round_=5, folds=[((34, 3), (34, 21), 0), ((22, 6), (22, 19), 0)]); c.capsule((10, 11), (1, 3), 1.6, .5, BONE); c.capsule((10, 14), (1, 22), 1.6, .5, BONE); c.poly([(28, 4), (33, -2), (38, 4)], CR, base=2)
    part('vein_tail', 44, 24, tail, power=.42)
    def leg(c): c.capsule((3, 3), (12, 8), 1.8, 1.4, SHELL); c.capsule((12, 8), (9, 21), 1.4, .5, BONE)
    part('vein_leg', 16, 24, leg)
    def gasa(c):
        PAP = ramp((96, 16, 34), (196, 46, 58), (246, 122, 98)); c.line((2, 6), (10, 6), (126, 86, 56), width=2, sep=True); c.capsule((11, 6), (27, 6), 2.6, 1.4, PAP); c.line((12, 6), (26, 6), PAP[0]); c.line((28, 6), (39, 6), (232, 246, 255), width=1 + c.fine, glow=True)
    part('weapon_umbrella', 42, 12, gasa)


def field_props():
    """Рисовые поля Красной воды."""
    seed(141); WOOD = wood((54, 32, 36), (128, 84, 62), (188, 136, 92)); OLD = wood((40, 30, 38), (94, 76, 78), (146, 122, 112)); STRAW = Mat(ramp((78, 56, 44), (176, 138, 82), (236, 204, 138)), 'cloth'); SACK = Mat(ramp((66, 48, 46), (152, 120, 92), (212, 180, 138)), 'cloth'); STONE = stone_((44, 42, 56), (98, 94, 108), (152, 146, 156)); IRON = iron((38, 40, 56), (92, 98, 122), (164, 174, 200))
    def stalks(c, w, h, n):
        for i in range(n):
            x = 2 + random.random() * (w - 4); l = h * random.uniform(.62, .96); b = random.uniform(-4, 4); tone = random.choice([(104, 78, 54), (150, 114, 66), (184, 144, 82)])
            c.line((x, h - 1), (x + b * .4, h - l * .6), tone); c.line((x + b * .4, h - l * .6), (x + b, h - l), tone)
            for q in range(3): c.line((x + b + q * (1 if b > 0 else -1), h - l + q * 1.4), (x + b + (q + 1) * (1 if b > 0 else -1), h - l + q * 1.4 + 2), (232, 194, 112))
    part('rice', 64, 30, lambda c: stalks(c, 64, 30, 34), 'props')
    def sheaf(c):
        c.poly([(8, 39), (30, 39), (24, 20), (14, 20)], STRAW, base=1, folds=[((19, 21), (12, 39), 0), ((19, 21), (26, 39), 3), ((19, 21), (19, 39), 1)]); c.poly([(14, 19), (24, 19), (33, 4), (19, 0), (5, 5)], STRAW, base=2, folds=[((19, 18), (10, 4), 0), ((19, 18), (28, 4), 3), ((19, 18), (19, 2), 1)]); c.box(12, 18, 26, 21, WOOD)
    part('rice_sheaf', 38, 40, sheaf, 'props')
    def sacks(c):
        for x, y in ((14, 34), (36, 34), (25, 17)): c.poly([(x - 11, y), (x + 11, y), (x + 10, y - 9), (x + 5, y - 15), (x - 5, y - 15), (x - 10, y - 9)], SACK, base=1, folds=[((x, y - 14), (x - 4, y - 1), 0), ((x, y - 14), (x + 5, y - 2), 3)]); c.capsule((x - 4, y - 15), (x + 4, y - 15), 1.3, 1.3, WOOD)
    part('rice_sacks', 50, 35, sacks, 'props')
    def scare(c):  # пугало-украшение: просто крест в старом кимоно
        c.line((24, 63), (24, 8), (110, 78, 58), width=3, sep=True); c.capsule((3, 23), (45, 23), 1.6, 1.6, WOOD); CL = Mat(ramp((52, 36, 54), (118, 82, 100), (170, 128, 134)), 'cloth')
        c.poly([(8, 19), (40, 19), (41, 30), (34, 32), (36, 52), (28, 49), (22, 54), (12, 50), (14, 32), (7, 30)], CL, base=1, folds=[((24, 20), (20, 50), 0), ((24, 20), (30, 48), 3)]); c.ellipse((24, 12), 6, 6.4, SACK); c.poly([(11, 11), (22, 1), (26, 1), (37, 11), (24, 9)], STRAW, base=2)
    part('field_scarecrow', 48, 64, scare, 'props')
    def hut(c):  # крытая соломой хижина
        for x in (20, 46, 98, 124): c.box(x - 3, 48, x + 3, 95, WOOD)
        c.box(17, 52, 127, 90, OLD); 
        for x in range(26, 122, 9): c.line((x, 53), (x, 89), (54, 42, 50))
        c.box(56, 56, 86, 92, wood((22, 16, 26), (46, 34, 44))); c.poly([(56, 56), (86, 56), (84, 74), (76, 71), (71, 76), (64, 71), (58, 74)], Mat(ramp((36, 48, 74), (84, 108, 146), (136, 164, 196)), 'cloth'), base=1)
        c.box(98, 60, 116, 76, wood((120, 60, 40), (232, 150, 82), (255, 212, 130))); c.line((107, 60), (107, 76), (92, 50, 44)); c.line((98, 68), (116, 68), (92, 50, 44))
        c.poly([(2, 56), (26, 18), (48, 4), (96, 4), (118, 18), (142, 56), (124, 52), (72, 54), (20, 52)], STRAW, base=1, folds=[((44 + i * 8, 6), (10 + i * 18, 54), (0, 3, 1)[i % 3]) for i in range(8)]); c.box(44, 1, 100, 6, WOOD)
        for x in (52, 72, 92): c.capsule((x - 5, 0), (x + 5, 9), 1.4, 1.4, WOOD)
        c.box(10, 90, 134, 96, STONE)
    part('field_hut', 144, 96, hut, 'props')
    def wheel(c):  # водяное колесо 128x128
        m = 64
        for r in (57, 40): 
            pts = [(m + r * math.cos(math.radians(a)), m + r * math.sin(math.radians(a))) for a in range(0, 361, 15)]
            for a, b in zip(pts, pts[1:]): c.capsule(a, b, 2.4, 2.4, WOOD)
        for a in range(0, 360, 45): c.capsule((m, m), (m + 57 * math.cos(math.radians(a)), m + 57 * math.sin(math.radians(a))), 2.2, 2.0, WOOD)
        for a in range(0, 360, 30): q = math.radians(a); c.capsule((m + 50 * math.cos(q) - 5 * math.sin(q), m + 50 * math.sin(q) + 5 * math.cos(q)), (m + 62 * math.cos(q) + 5 * math.sin(q), m + 62 * math.sin(q) - 5 * math.cos(q)), 1.8, 1.8, OLD)
        c.ellipse((m, m), 7, 7, IRON); c.ellipse((m, m), 3, 3, WOOD, sep=False)
    part('mill_wheel', 128, 128, wheel, 'props')
    def millstone(c): c.box(2, 14, 46, 23, STONE); c.box(8, 5, 40, 14, STONE); c.capsule((24, 5), (24, 0), 1.6, 1.6, WOOD); c.line((36, 5), (44, 0), (140, 96, 70), width=2); c.capsule((3, 14), (45, 14), 1, 1, STONE)
    part('millstone', 48, 24, millstone, 'props')
    def burnt(c):  # обгорелый дом: столбы и половина крыши
        K = wood((14, 11, 20), (40, 32, 42), (78, 66, 74))
        for x, y in ((12, 34), (48, 12), (84, 18), (116, 52)): c.capsule((x, 95), (x + (x - 60) * .04, y), 3.4, 2.6, K)
        c.capsule((10, 38), (86, 16), 2.6, 2.4, K); c.capsule((48, 14), (118, 58), 2.4, 2.2, K); c.capsule((14, 66), (80, 62), 2.0, 1.8, K)
        c.poly([(34, 24), (52, 6), (90, 12), (104, 34), (88, 30), (80, 36), (66, 26), (54, 34), (46, 28)], Mat(ramp((18, 14, 22), (50, 40, 46), (96, 78, 72)), 'cloth'), base=1, folds=[((58, 8), (50, 30), 0), ((74, 10), (76, 32), 3)])
        for x, h in ((24, 8), (62, 12), (96, 9)): c.poly([(x - 10, 96), (x - 4, 96 - h), (x + 5, 97 - h), (x + 11, 96)], K, base=1)
        for x, y in ((26, 92), (64, 87), (98, 90)): c.dot((x, y), (255, 130, 60))
    part('burnt_house', 128, 96, burnt, 'props')
    def sacks_one(c): c.poly([(3, 27), (25, 27), (23, 16), (18, 9), (9, 9), (4, 16)], SACK, base=1, folds=[((13, 9), (9, 26), 0), ((14, 9), (19, 26), 3)]); c.capsule((9, 9), (18, 9), 1.4, 1.4, WOOD); c.poly([(9, 8), (18, 8), (21, 3), (6, 3)], SACK, base=2)
    part('rice_sack', 28, 28, sacks_one)
    def ledger(c):  # книга учёта старосты
        P_ = Mat(ramp((130, 112, 100), (222, 204, 176), (250, 240, 216)), 'cloth'); c.box(2, 14, 26, 19, WOOD); c.box(4, 19, 7, 23, WOOD); c.box(21, 19, 24, 23, WOOD); c.poly([(3, 12), (14, 10), (25, 12), (25, 4), (14, 2), (3, 4)], P_, base=2, folds=[((14, 2), (14, 11), 0)])
        for y in (5, 7, 9): c.line((5, y), (12, y - 1), (70, 50, 60)); c.line((16, y - 1), (23, y), (70, 50, 60))
    part('ledger', 28, 24, ledger)
    def nagi(c): c.line((1, 9), (28, 6), (104, 38, 48), width=2, sep=True); c.line((24, 5), (25, 8), (224, 184, 104), width=2); c.line((28, 6), (36, 4), (232, 248, 255), width=2, glow=True); c.line((36, 4), (41, 0), (232, 248, 255), width=1 + c.fine, glow=True)
    part('weapon_naginata', 42, 12, nagi)
    def grain(c): c.ellipse((8, 8), 6.6, 6.6, Mat(ramp((120, 84, 44), (214, 170, 92), (255, 236, 170)), 'cloth')); c.ellipse((8, 8), 3, 3, ramp((70, 46, 40), (130, 92, 62)));  c.capsule((6, 11), (11, 4), 1.4, .8, ramp((150, 130, 110), (246, 236, 214), (255, 255, 250)))
    part('relic_grain', 16, 16, grain)


def harbor_props():
    """Гавань утонувших лодок."""
    seed(161); WOOD = wood((34, 32, 40), (92, 80, 78), (150, 130, 112)); OLD = wood((24, 28, 38), (66, 70, 78), (116, 120, 116)); ROPE = Mat(ramp((70, 56, 48), (150, 124, 90), (210, 184, 138)), 'cloth'); STONE = stone_((34, 42, 56), (84, 98, 112), (142, 156, 160)); IRON = iron((28, 38, 48), (78, 100, 110), (148, 178, 180)); NET = Mat(ramp((46, 44, 50), (108, 102, 94), (164, 154, 134)), 'cloth'); BRONZE = iron((52, 54, 44), (134, 140, 92), (224, 226, 164)); KELP = ramp((18, 40, 38), (48, 92, 74), (100, 152, 112))
    def kelp(c, x, y, n=3):
        for i in range(n): c.line((x + i * 3, y), (x + i * 3 + random.randint(-2, 2), y + random.randint(4, 9)), random.choice([(40, 80, 68), (70, 118, 88)]), width=1 + i % 2)
    def raft(c):
        c.box(2, 10, 78, 14, WOOD); c.poly([(4, 14), (76, 14), (68, 21), (12, 21)], OLD, base=1, folds=[((40, 14), (40, 21), 0)])
        for x in (14, 40, 66): c.box(x - 2, 9, x + 2, 15, ROPE)
        c.line((2, 10), (78, 10), (176, 160, 134)); kelp(c, 20, 20, 2); kelp(c, 56, 20, 3)
    part('raft', 80, 28, raft, 'props')
    def wreck(c):  # лодка, завалившаяся набок: рёбра наружу
        c.poly([(2, 40), (22, 30), (90, 34), (158, 18), (150, 46), (128, 70), (40, 71), (12, 62)], OLD, base=1, folds=[((30 + i * 24, 30), (40 + i * 20, 70), (0, 3)[i % 2]) for i in range(5)])
        for y0, y1 in ((38, 28), (48, 39), (58, 51)): c.line((8, y0 + 4), (150, y1 - 4), (38, 40, 50), width=1)
        for x, h in ((46, 22), (64, 28), (82, 24), (100, 26), (116, 18)): c.capsule((x, 40), (x - 6, 40 - h), 2.2, 1.4, WOOD)
        c.poly([(60, 46), (78, 42), (84, 56), (66, 60)], wood((10, 12, 22), (24, 28, 40)), base=0); c.capsule((150, 22), (159, 4), 3.0, 1.8, WOOD); c.line((2, 40), (22, 30), (150, 140, 120)); kelp(c, 30, 60, 4); kelp(c, 100, 62, 4)
    part('wreck_boat', 160, 72, wreck, 'props')
    def mast(c):  # мачта с рваным парусом
        SAIL = Mat(ramp((48, 54, 70), (128, 140, 148), (196, 206, 200)), 'cloth'); c.capsule((40, 175), (44, 4), 3.6, 2.2, WOOD); c.capsule((6, 28), (80, 18), 2.0, 1.6, WOOD)
        c.poly([(9, 30), (78, 21), (74, 62), (66, 56), (63, 84), (54, 72), (48, 100), (38, 82), (32, 94), (26, 70), (16, 78), (18, 54)], SAIL, base=1, folds=[((14 + i * 13, 28), (18 + i * 10, 88), (0, 2, 1)[i % 3]) for i in range(5)])
        c.line((44, 6), (4, 120), (120, 104, 84)); c.line((44, 6), (82, 130), (120, 104, 84)); c.box(35, 160, 47, 164, ROPE)
    part('mast', 84, 176, mast, 'props')
    def net(c):  # сеть сохнет на шестах
        for x in (5, 91): c.capsule((x, 63), (x, 3), 2.4, 1.9, WOOD)
        c.capsule((1, 8), (95, 8), 1.7, 1.7, WOOD); low = [(8 + i * 8, 40 + 13 * math.sin(i / 10 * math.pi) + (i % 2) * 2) for i in range(11)]
        for i, (x, y) in enumerate(low): c.line((8 + i * 8, 9), (min(x + 6, 90), y), (120, 112, 98)); c.line((8 + i * 8, 9), (max(x - 6, 7), y), (92, 86, 82))
        for k in range(1, 5): c.line((8, 9 + k * 7), (48, 11 + k * 9), (104, 98, 90)); c.line((48, 11 + k * 9), (90, 9 + k * 7), (104, 98, 90))
        for i in (1, 4, 7, 9): c.ellipse((low[i][0], low[i][1]), 2.6, 2.4, ramp((80, 40, 38), (176, 90, 66), (232, 152, 110)))
    part('net_rack', 96, 64, net, 'props')
    def anch(c):
        c.capsule((22, 6), (22, 42), 2.8, 3.2, IRON); c.capsule((10, 12), (34, 12), 2.0, 2.0, WOOD)
        for d in (-1, 1): c.capsule((22, 43), (22 + 15 * d, 34), 3.0, 2.2, IRON); c.capsule((22 + 15 * d, 34), (22 + 16 * d, 24), 2.2, .8, IRON)
        c.ellipse((22, 5), 4, 4, IRON); c.ellipse((22, 5), 1.6, 1.6, ramp((14, 18, 28), (30, 36, 48)), sep=False); kelp(c, 30, 36, 3)
    part('anchor', 44, 47, anch, 'props')
    def barrels(c):
        for x, y in ((12, 34), (35, 34), (23, 17)):
            c.poly([(x - 8, y), (x + 8, y), (x + 10, y - 8), (x + 8, y - 16), (x - 8, y - 16), (x - 10, y - 8)], WOOD, base=1, folds=[((x, y - 16), (x, y), 0), ((x + 5, y - 16), (x + 6, y), 3)]); c.box(x - 10, y - 13, x + 10, y - 11, IRON); c.box(x - 10, y - 5, x + 10, y - 3, IRON)
    part('barrels', 48, 35, barrels, 'props')
    def buoy(c):  # буй с колоколом
        c.poly([(4, 55), (28, 55), (24, 40), (8, 40)], OLD, base=1); c.box(3, 46, 29, 49, IRON)
        for x in (8, 24): c.capsule((x, 40), (16 + (x - 16) * .3, 8), 1.6, 1.3, WOOD)
        c.poly([(13, 16), (19, 16), (23, 30), (9, 30)], BRONZE, base=2, folds=[((14, 16), (11, 30), 0)]); c.ellipse((16, 32), 2, 2, BRONZE); c.poly([(7, 9), (16, 1), (25, 9)], WOOD, base=2)
    part('buoy_bell', 32, 56, buoy, 'props')
    def lamp(c):  # маячный огонь: чаша под крышей
        for x in (8, 48): c.box(x - 2, 20, x + 2, 74, WOOD)
        c.poly([(0, 22), (28, 2), (56, 22), (46, 20), (10, 20)], OLD, base=1, folds=[((28, 3), (12, 20), 0), ((28, 3), (44, 20), 3)]); c.box(4, 74, 52, 79, STONE); c.box(20, 60, 36, 74, STONE); c.poly([(14, 52), (42, 52), (36, 61), (20, 61)], IRON, base=1)
    part('beacon', 56, 80, lamp, 'props')
    def post(c): c.box(3, 6, 13, 47, WOOD); c.box(2, 3, 14, 8, OLD); [c.box(1, y, 15, y + 3, ROPE) for y in (14, 18, 22)]; kelp(c, 4, 38, 3)
    part('mooring_post', 16, 48, post, 'props')
    def shrine(c):  # полка с письмами: ветер шевелит листки
        c.box(2, 40, 46, 44, WOOD); c.box(6, 44, 10, 55, WOOD); c.box(38, 44, 42, 55, WOOD); PAPER = Mat(ramp((120, 116, 124), (216, 206, 190), (250, 244, 228)), 'cloth')
        for i in range(5): c.box(5, 36 - i * 4, 28 - i % 2 * 2, 39 - i * 4, PAPER); c.line((8, 37 - i * 4), (22, 37 - i * 4), (110, 94, 104))
        c.poly([(33, 40), (43, 40), (41, 30), (35, 30)], stone_((40, 60, 66), (100, 134, 134), (176, 206, 194)), base=1); c.line((38, 30), (36, 16), (96, 76, 64), width=1); c.line((38, 30), (42, 18), (96, 76, 64), width=1)
    part('letter_shelf', 48, 56, shrine, 'props')
    def claw(c):
        c.box(2, 8, 11, 13, wood((50, 26, 34), (124, 54, 58)));
        for y in (3, 7, 11): c.line((10, 8 + (y - 7) * .4), (22, y), (206, 226, 240), width=2, glow=True); c.line((22, y), (29, y + 3), (240, 250, 255), width=1 + c.fine, glow=True)
    part('weapon_claws', 32, 16, claw)
    def letter(c): PAPER = Mat(ramp((122, 112, 116), (222, 210, 188), (254, 248, 232)), 'cloth'); c.poly([(2, 4), (14, 2), (15, 12), (3, 14)], PAPER, base=2, folds=[((2, 4), (9, 9), 0), ((14, 2), (9, 9), 0)]); c.ellipse((9, 9), 2, 2, ramp((80, 16, 28), (196, 48, 58), (246, 118, 108)))
    part('relic_letter', 16, 16, letter)
    def sandal(c): c.poly([(2, 9), (18, 7), (20, 10), (4, 13)], Mat(ramp((84, 60, 46), (180, 140, 88), (236, 204, 142)), 'cloth'), base=2); c.line((8, 9), (13, 4), (214, 60, 70), width=2); c.line((13, 4), (15, 9), (214, 60, 70), width=2)
    part('small_sandal', 22, 14, sandal)


def part_one_props():
    """Конец первой части: оружие, находки заданий, тюрьма, опустевшее додзё."""
    seed(181); WOOD = wood((50, 28, 34), (118, 72, 58), (178, 124, 86)); OLD = wood((38, 30, 42), (90, 76, 84), (142, 122, 120)); PAPER = Mat(ramp((122, 112, 116), (222, 210, 188), (254, 248, 232)), 'cloth'); IRON = iron((32, 36, 54), (86, 94, 120), (162, 176, 204)); RED = Mat(ramp((78, 16, 34), (178, 40, 56), (238, 104, 96)), 'cloth'); ROPE = Mat(ramp((70, 56, 48), (150, 124, 90), (210, 184, 138)), 'cloth'); INK_ = ramp((8, 8, 20), (28, 26, 52), (84, 80, 140))
    def fan(c, x, y, r_, a0, a1):
        pts = [(x + r_ * math.cos(math.radians(a)), y + r_ * math.sin(math.radians(a))) for a in range(a0, a1 + 1, 12)]
        c.poly([(x, y)] + pts, RED, base=2, folds=[((x, y), q, (0, 3)[i % 2]) for i, q in enumerate(pts[1:-1])])
        for q in pts[::2]: c.line((x, y), q, (244, 212, 140), width=1)
        for a, b in zip(pts, pts[1:]): c.line(a, b, (226, 236, 250), width=1 + c.fine, glow=True)
    def fans(c): fan(c, 9, 14, 12, -150, -42); fan(c, 23, 14, 11, -140, -30)
    part('weapon_fans', 32, 16, fans)
    def bow(c):
        for a, b, w in (((2, 11), (8, 5), 1.4), ((8, 5), (18, 3), 1.7), ((18, 3), (26, 6), 1.5), ((26, 6), (30, 11), 1.1)): c.capsule(a, b, w, w, WOOD)
        c.line((2, 11), (30, 11), (226, 230, 240), width=1); c.box(14, 2, 18, 5, RED); c.line((5, 13), (27, 13), (208, 190, 150), width=1); c.line((27, 13), (30, 13), (220, 244, 255), width=2, glow=True)
    part('weapon_bow', 32, 16, bow)
    def reel(c): c.box(2, 3, 5, 13, WOOD); c.box(11, 3, 14, 13, WOOD); c.box(5, 5, 11, 11, RED); [c.line((5, y), (11, y), (250, 170, 150)) for y in (6, 8, 10)]; c.line((11, 6), (15, 1), (250, 200, 170))
    part('relic_reel', 16, 16, reel)
    def seat(c): R_ = ramp((104, 26, 36), (204, 62, 58), (250, 146, 112)); c.poly([(1, 11), (3, 6), (13, 5), (15, 10), (13, 14), (3, 14)], R_, base=2, folds=[((8, 5), (8, 14), 0)]); c.dot((8, 9), (255, 220, 150), glow=False); c.line((1, 11), (0, 14), (246, 206, 130)); c.line((15, 10), (15, 14), (246, 206, 130))
    part('relic_seat', 16, 16, seat)
    def sheet(c): c.poly([(2, 3), (16, 1), (18, 13), (4, 15)], PAPER, base=2); [c.line((5 + i * .3, 5 + i * 2.6), (14 + i * .3, 4 + i * 2.6), (92, 60, 76)) for i in range(4)]; c.ellipse((15, 12), 1.6, 1.6, RED)
    part('song_sheet', 20, 17, sheet)
    def arrow(c): c.line((3, 27), (25, 5), (206, 184, 148), width=2); c.poly([(25, 1), (30, 0), (29, 6), (24, 7)], IRON, base=3); c.line((26, 4), (30, 0), (214, 232, 255), width=1, glow=True); [c.line((3 + i * 2, 27 - i * 2), (0 + i * 2, 23 - i * 2), (190, 60, 70), width=2) for i in range(3)]
    part('moon_arrow', 32, 30, arrow)
    def kite(c):
        c.poly([(15, 0), (28, 13), (15, 30), (2, 13)], PAPER, base=2, folds=[((15, 0), (15, 30), 0), ((2, 13), (28, 13), 0)]); c.ellipse((15, 13), 5, 5, RED)
        for i in range(4): c.line((15 + (i % 2) * 3, 30 + i * 3), (18 - (i % 2) * 3, 33 + i * 3), (214, 70, 80), width=2)
    part('kite', 30, 43, kite)
    SK = ramp((150, 126, 122), (232, 218, 204), (255, 250, 240)); HAIR = ramp((16, 12, 24), (48, 40, 60), (98, 86, 112))
    def head(c): c.ellipse((9, 8), 8, 8, HAIR); c.poly([(5, 5), (14, 5), (14, 12), (10, 15), (6, 12)], SK, base=2, round_=2); c.line((6, 9), (8, 9), (40, 24, 36)); c.line((11, 9), (13, 9), (40, 24, 36)); c.line((9, 13), (11, 13), (190, 44, 58)); c.ellipse((4, 2), 2.4, 2.2, RED)
    part('doll_head', 18, 17, head)
    def hand(c): c.poly([(1, 5), (10, 2), (12, 11), (3, 13)], RED, base=2); c.capsule((11, 7), (16, 6), 1.8, 1.6, SK); [c.line((16, 5 + i * 2), (19, 4 + i * 2), (232, 218, 204)) for i in range(3)]
    part('doll_hand', 20, 14, hand)
    def hammer(c): c.capsule((6, 25), (20, 8), 1.8, 1.8, WOOD); c.poly([(11, 2), (18, -1), (29, 9), (24, 15)], IRON, base=2); c.line((12, 2), (27, 13), (190, 204, 230))
    part('lone_hammer', 32, 28, hammer, 'props')
    def desk(c):  # стол писаря: свиток, тушечница, кисть
        c.box(1, 18, 63, 22, WOOD); c.box(5, 22, 10, 33, WOOD); c.box(54, 22, 59, 33, WOOD); c.box(10, 22, 54, 24, OLD)
        c.poly([(12, 18), (36, 18), (38, 15), (14, 15)], PAPER, base=2); c.ellipse((11, 16), 2.6, 2.6, PAPER); c.ellipse((39, 16), 2.6, 2.6, PAPER); [c.line((16 + i * 5, 16), (18 + i * 5, 16), (60, 50, 76)) for i in range(4)]
        c.box(45, 14, 56, 18, INK_); c.line((47, 15), (54, 15), (120, 116, 190)); c.capsule((49, 13), (58, 3), 1.2, .9, WOOD); c.line((48, 14), (50, 12), (14, 12, 26), width=2)
    part('writing_desk', 64, 34, desk, 'props')
    def cups(c):  # три чашки, из одной ещё идёт пар
        C = stone_((60, 70, 92), (140, 156, 176), (216, 228, 236)); c.box(2, 26, 46, 29, WOOD); c.box(6, 29, 9, 36, WOOD); c.box(39, 29, 42, 36, WOOD)
        for x in (11, 24, 37): c.poly([(x - 5, 19), (x + 5, 19), (x + 3, 26), (x - 3, 26)], C, base=1); c.line((x - 4, 19), (x + 4, 19), (96, 132, 92))
        for i in range(5): c.line((24 + math.sin(i * 1.4) * 2, 16 - i * 3), (24 + math.sin(i * 1.4 + 1.4) * 2, 13 - i * 3), (176, 190, 214))
    part('tea_cups', 48, 37, cups, 'props')
    def chains(c):
        for x, l in ((5, 44), (17, 30), (29, 52)):
            for y in range(0, l, 5): c.ellipse((x + (y // 5) % 2, y + 2), 1.8, 2.8, IRON); c.ellipse((x + (y // 5) % 2, y + 2), .7, 1.4, ramp((12, 12, 24), (24, 24, 40)), sep=False)
            c.ellipse((x, l + 5), 4, 4, IRON); c.ellipse((x, l + 6), 2.2, 2.2, ramp((12, 12, 24), (24, 24, 40)), sep=False)
    part('chains', 34, 64, chains, 'props')
    def cell(c):  # решётка камеры в глубине
        c.box(0, 0, 72, 6, OLD); c.box(0, 52, 72, 56, OLD); c.poly([(3, 6), (69, 6), (69, 52), (3, 52)], ramp((8, 9, 18), (16, 18, 32)), base=0)
        c.poly([(12, 52), (18, 40), (30, 38), (40, 46), (44, 52)], ramp((24, 24, 40), (46, 46, 70)), base=1)
        for i in range(8): c.capsule((5 + i * 9, 6), (5 + i * 9, 52), 1.5, 1.5, IRON)
        c.box(0, 26, 72, 29, IRON)
    part('prison_cell', 72, 57, cell, 'props')


def ribbon(c, p, length, n, a, wave, phase, w0, w1, mat):
    """Прядь или лента: цепочка сужающихся отрезков, без памяти о прошлом кадре."""
    for i in range(n):
        q = ang(p, a + math.sin(phase + i * .9) * wave, length / n); c.capsule(p, q, w0 + (w1 - w0) * i / n, w0 + (w1 - w0) * (i + 1) / n, mat); p = q


def sea_props():
    """Море без берега и Асагири, порт живых."""
    seed(191); WOOD = wood((40, 28, 36), (108, 76, 64), (168, 122, 92)); OLD = wood((28, 26, 38), (74, 66, 74), (126, 112, 112)); FRESH = wood((66, 42, 40), (160, 108, 76), (222, 170, 120)); PAPER = Mat(ramp((126, 120, 130), (226, 220, 210), (255, 252, 244)), 'cloth'); IRON = iron((30, 34, 50), (88, 96, 120), (164, 178, 204)); ROPE = Mat(ramp((70, 56, 48), (150, 124, 90), (210, 184, 138)), 'cloth'); STONE = stone_((50, 48, 62), (124, 118, 128), (190, 182, 178)); BLUEC = Mat(ramp((26, 48, 84), (62, 112, 164), (134, 186, 220)), 'cloth'); SEA = ramp((10, 22, 38), (24, 50, 70), (72, 122, 136)); FOAM = ramp((60, 110, 124), (150, 206, 206), (232, 252, 248))
    def mast(c):  # корабельная мачта с реей и спущенным парусом
        c.capsule((60, 239), (60, 4), 5.0, 3.2, WOOD); c.capsule((8, 46), (112, 46), 3, 3, WOOD); c.capsule((20, 116), (100, 116), 2.6, 2.6, WOOD); SAIL = Mat(ramp((58, 62, 80), (150, 154, 164), (222, 218, 208)), 'cloth')
        for i in range(8): c.ellipse((17 + i * 12, 51), 7, 4.6, SAIL); c.line((17 + i * 12, 46), (17 + i * 12, 56), (110, 92, 74))
        for x in (6, 114): c.line((60, 8), (x, 236), (112, 98, 86))
        for y in range(150, 236, 14): c.line((60 - (y - 8) * .235, y), (60, y), (92, 82, 78))
        c.box(53, 214, 67, 220, ROPE); c.box(53, 226, 67, 230, IRON)
    part('ship_mast', 120, 240, mast, 'props')
    def cargo(c):
        for x0, y0 in ((2, 18), (30, 18), (15, 0)): c.box(x0, y0 + 1, x0 + 25, y0 + 25, WOOD); c.box(x0, y0 + 3, x0 + 25, y0 + 5, IRON); c.line((x0 + 3, y0 + 8), (x0 + 22, y0 + 22), (72, 50, 48))
    part('cargo', 58, 44, cargo, 'props')
    def rail(c):
        c.box(0, 3, 64, 6, WOOD)
        for x in range(3, 64, 12): c.capsule((x, 6), (x, 21), 1.6, 1.8, WOOD)
        c.box(0, 13, 64, 15, OLD)
    part('ship_rail', 64, 22, rail, 'props')
    def wheel(c):
        for i in range(8): a = i * 45; c.capsule(ang((20, 20), a, 4), ang((20, 20), a, 18), 1.4, 1.2, WOOD)
        for i in range(24): a = i * 15; c.capsule(ang((20, 20), a, 12), ang((20, 20), a + 15, 12), 1.8, 1.8, WOOD)
        c.ellipse((20, 20), 4, 4, IRON); c.capsule((20, 26), (20, 47), 3, 4.6, OLD)
    part('ship_wheel', 40, 48, wheel, 'props')
    def stall(c):  # лавка с рыбой под полосатым навесом
        for x in (5, 75): c.box(x - 2, 14, x + 2, 59, FRESH)
        for i in range(8): c.poly([(2 + i * 9.6, 6), (11.6 + i * 9.6, 6), (12 + i * 9.8, 21), (1 + i * 9.8, 21)], BLUEC if i % 2 else PAPER, base=2)
        c.box(3, 38, 77, 43, FRESH); c.box(6, 43, 74, 59, WOOD)
        for i in range(6): x = 11 + i * 11; F = ramp((70, 86, 112), (156, 180, 204), (232, 242, 250)); c.ellipse((x, 35), 4.6, 2.2, F); c.poly([(x - 4, 35), (x - 8, 32), (x - 8, 38)], F, base=2)
    part('fish_stall', 80, 60, stall, 'props')
    def sweet(c):
        for x in (5, 59): c.box(x - 2, 12, x + 2, 55, FRESH)
        c.poly([(1, 15), (32, 3), (63, 15), (60, 19), (4, 19)], wood((86, 40, 38), (182, 84, 66), (240, 150, 104)), base=2); c.box(3, 34, 61, 38, FRESH); c.box(6, 38, 58, 55, WOOD)
        for i in range(6):
            for k, col in enumerate(((234, 150, 160), (246, 236, 222), (150, 190, 130))): c.ellipse((10 + i * 9, 31 - k * 4), 2.2, 2.2, ramp(tuple(v * .5 for v in col), col, (255, 252, 246)))
    part('sweet_stall', 64, 56, sweet, 'props')
    def noren(c):  # занавеска чайной
        c.capsule((1, 4), (71, 4), 1.8, 1.8, FRESH)
        for i in range(4): x = 3 + i * 17; c.poly([(x, 5), (x + 16, 5), (x + 15.4, 29 - i % 2 * 2), (x + .6, 28)], Mat(ramp((30, 62, 58), (80, 136, 112), (160, 206, 164)), 'cloth'), base=2, folds=[((x + 5, 6), (x + 5, 28), 0)])
        c.ellipse((36, 16), 5.4, 5.4, PAPER); c.line((33, 16), (39, 16), (60, 100, 90)); c.line((36, 13), (36, 19), (60, 100, 90))
    part('noren', 72, 32, noren, 'props')
    def stove(c):  # очаг с чайником
        c.box(3, 24, 53, 43, STONE); c.box(18, 29, 38, 43, stone_((26, 20, 26), (58, 38, 42), (96, 60, 56)))
        for i in range(5): c.poly([(20 + i * 4, 43), (22 + i * 4, 33 - i % 2 * 4), (24 + i * 4, 43)], ramp((160, 60, 30), (246, 146, 60), (255, 232, 150)), base=2)
        c.ellipse((28, 17), 10, 8, IRON); c.line((37, 16), (44, 11), (120, 130, 156), width=2); c.capsule((22, 9), (34, 9), 1.4, 1.4, IRON); c.line((20, 10), (28, 2), (90, 98, 122)); c.line((36, 10), (28, 2), (90, 98, 122))
    part('tea_stove', 56, 44, stove, 'props')
    def table(c):
        c.box(1, 6, 47, 10, FRESH); c.box(5, 10, 9, 19, FRESH); c.box(39, 10, 43, 19, FRESH)
        for x in (13, 24, 35): c.box(x - 2, 2, x + 3, 6, ramp((70, 100, 130), (170, 200, 220), (240, 248, 255)))
    part('low_table', 48, 20, table, 'props')
    def boat(c):  # живая лодка: чистый парус
        c.poly([(3, 78), (20, 84), (90, 83), (117, 74), (106, 98), (90, 103), (24, 103), (10, 96)], FRESH, base=1, folds=[((6, 84), (112, 82), 3), ((12, 94), (106, 92), 0)]); c.capsule((60, 82), (60, 4), 2.6, 1.8, WOOD); c.capsule((28, 14), (92, 14), 1.8, 1.8, WOOD)
        c.poly([(29, 15), (91, 15), (94, 66), (26, 68)], PAPER, base=2, folds=[((38 + i * 12, 16), (36 + i * 12.6, 66), (0, 3)[i % 2]) for i in range(5)]); c.line((60, 6), (112, 76), (120, 104, 88)); c.line((60, 6), (8, 80), (120, 104, 88))
    part('fishing_boat', 120, 104, boat, 'props')
    def cranes(c):  # бумажные журавлики на нити
        c.line((3, 1), (3, 46), (170, 160, 160))
        for i, col in enumerate(((236, 120, 120), (250, 246, 236), (120, 170, 220))): y = 10 + i * 14; P_ = ramp(tuple(int(v * .55) for v in col), col, (255, 255, 252)); c.poly([(3, y), (11, y - 6), (9, y + 2)], P_, base=2); c.poly([(5, y), (15, y - 1), (12, y + 3), (7, y + 4)], P_, base=1); c.line((14, y), (19, y - 4), (255, 250, 240))
    part('paper_cranes', 20, 48, cranes, 'props')
    def kite(c): c.poly([(2, 18), (18, 2), (34, 18), (18, 34)], PAPER, base=2, folds=[((18, 2), (18, 34), 0), ((2, 18), (34, 18), 0)]); c.ellipse((18, 18), 6, 6, ramp((110, 26, 36), (214, 66, 62), (250, 140, 112))); ribbon(c, (18, 34), 14, 6, 84, 20, 1, 2.0, .6, ramp((110, 26, 36), (214, 66, 62), (250, 140, 112)))
    part('sun_kite', 36, 50, kite, 'props')
    def well(c):  # «колодец» из детской игры: обруч и нарисованный мелом круг
        for i in range(3): c.box(4 + i, 8 + i * 5, 40 - i, 12 + i * 5, FRESH)
        c.box(2, 4, 42, 8, WOOD); c.line((22, 4), (22, 0), (200, 180, 140))
    part('toy_well', 44, 24, well, 'props')
    def grave(c): c.box(8, 6, 24, 40, STONE); c.box(3, 40, 29, 46, STONE); c.line((16, 11), (16, 34), (74, 68, 84), width=2); c.box(11, 34, 14, 40, IRON); c.line((12, 34), (11, 24), (206, 110, 120)); c.line((13, 34), (16, 26), (110, 150, 100))
    part('clean_grave', 32, 47, grave, 'props')
    def club(c):
        c.line((1, 13), (10, 10), (112, 44, 50), width=3); c.capsule((10, 10), (30, 4), 2.0, 3.4, IRON)
        for i in range(4): x = 13 + i * 5; y = 9 - i * 1.5; c.line((x, y - 4), (x, y + 4), (232, 240, 252)); c.dot((x + 2, y - .4), (232, 240, 252), glow=False)
    part('weapon_kanabo', 34, 16, club)
    def rice(c): c.poly([(3, 15), (2, 8), (6, 4), (12, 4), (16, 8), (15, 15)], Mat(ramp((110, 88, 66), (196, 168, 124), (240, 220, 176)), 'cloth'), base=2); c.line((5, 5), (13, 5), (190, 70, 60), width=2); c.dot((9, 10), (255, 250, 236), glow=False)
    part('rice_bag', 18, 17, rice)
    def salt(c): c.poly([(3, 6), (13, 6), (15, 11), (12, 16), (4, 16), (1, 11)], ramp((40, 66, 88), (108, 150, 172), (190, 224, 232)), base=2); c.box(4, 2, 12, 6, PAPER); c.line((3, 6), (13, 6), (180, 146, 100))
    part('salt_jar', 16, 17, salt)
    def tin(c): c.box(2, 4, 14, 16, wood((60, 22, 32), (140, 50, 58), (210, 108, 92))); c.box(1, 2, 15, 6, IRON); c.line((5, 11), (11, 11), (246, 206, 130)); c.line((8, 8), (8, 14), (246, 206, 130))
    part('tea_tin', 16, 17, tin)
    def tablet(c): c.poly([(3, 2), (13, 1), (14, 17), (2, 18)], OLD, base=2); [c.line((6, 4 + i * 3), (10, 4 + i * 3), (206, 240, 236), glow=True) for i in range(4)]
    part('name_tablet', 16, 19, tablet)


def hill_props():
    """Чайные холмы: терраса, очередь к списку, стул О-Сэй."""
    seed(233); WOOD = wood((66, 42, 40), (160, 108, 76), (222, 170, 120)); OLD = wood((44, 32, 40), (112, 84, 74), (170, 134, 108)); PAPER = Mat(ramp((150, 138, 128), (236, 226, 204), (255, 252, 240)), 'cloth'); RED = Mat(ramp((104, 26, 36), (204, 62, 58), (250, 146, 112)), 'cloth'); LEAF = ramp((28, 62, 50), (74, 124, 66), (166, 204, 104)); STONE = stone_((58, 52, 62), (138, 128, 130), (208, 198, 186)); ROPE = Mat(ramp((86, 66, 48), (176, 146, 98), (232, 206, 150)), 'cloth'); INK = (52, 36, 56)
    def bush(c):
        for x, y, w_, h_ in ((12, 15, 12, 10), (50, 15, 13, 10), (31, 12, 17, 12)): c.ellipse((x, y), w_, h_, LEAF)
        for i in range(34): x = random.uniform(5, 57); y = random.uniform(4, 20); c.line((x, y), (x + 3, y - 2), random.choice([(120, 168, 84), (178, 212, 112), (62, 108, 64)]))
        for x, y in ((18, 8), (38, 5), (52, 11)): c.dot((x, y), (255, 250, 232), glow=False)
    part('tea_bush', 64, 26, bush, 'props')
    def basket(c):
        c.poly([(3, 9), (27, 9), (23, 25), (7, 25)], ROPE, base=2); [c.line((4 + i, 12 + i * 4), (26 - i, 12 + i * 4), (120, 92, 62)) for i in range(4)]
        for i in range(9): c.ellipse((6 + i * 2.3, 7 - i % 2 * 2), 2.4, 2.0, LEAF)
    part('tea_basket', 30, 26, basket, 'props')
    def banner(c):  # молитвенный флаг-змей на шесте
        c.capsule((5, 95), (5, 3), 1.6, 1.4, WOOD); c.dot((5, 3), (246, 206, 120), glow=False)
        for i in range(4): y = 8 + i * 19; c.poly([(6, y), (35, y + 3), (30, y + 9), (36, y + 15), (6, y + 14)], (PAPER, RED)[i % 2], base=2, folds=[((8, y + 7), (32, y + 9), 0)]); c.line((13, y + 4), (13, y + 11), INK); c.line((18, y + 5), (18, y + 10), INK)
    part('wind_banner', 40, 97, banner, 'props')
    def mill(c):  # ветряк с бумажными лопастями
        c.poly([(30, 34), (42, 34), (50, 119), (22, 119)], WOOD, base=1, folds=[((36, 34), (36, 119), 0), ((32, 34), (27, 119), 3)]); [c.line((24 + (i % 2), 50 + i * 14), (48, 50 + i * 14), (92, 58, 48)) for i in range(5)]
        for i in range(6):
            a = i * 60 + 14; e = ang((36, 34), a, 33); c.capsule((36, 34), e, 1.4, 1.0, OLD); c.poly([ang((36, 34), a, 9), e, ang(e, a + 96, 13), ang(ang((36, 34), a, 9), a + 90, 5)], PAPER if i % 2 else RED, base=2)
        c.ellipse((36, 34), 4, 4, WOOD)
    part('paper_mill', 72, 120, mill, 'props')
    def chair(c):  # стул мужа: резная спинка, подушка, хаори на спинке, чашка
        c.capsule((7, 41), (7, 4), 1.8, 1.6, WOOD); c.capsule((9, 23), (28, 23), 2.2, 2.2, WOOD); c.capsule((27, 24), (28, 41), 1.8, 1.8, WOOD); c.capsule((10, 24), (10, 41), 1.6, 1.8, OLD); c.line((9, 33), (27, 33), (120, 80, 62), width=2)
        c.poly([(3, 7), (9, 5), (13, 10), (13, 27), (4, 29)], Mat(ramp((34, 52, 86), (82, 116, 164), (160, 194, 224)), 'cloth'), base=2, folds=[((8, 6), (8, 28), 0)]); c.capsule((11, 20), (27, 20), 2.2, 2.4, RED); c.dot((26, 16), (240, 246, 250), glow=False); c.line((24, 17), (28, 17), (190, 206, 222), width=2)
    part('empty_chair', 32, 43, chair, 'props')
    def scroll(c):  # великий список имён
        for x in (5, 91): c.box(x - 2, 6, x + 2, 59, WOOD)
        c.box(1, 3, 95, 7, WOOD); c.poly([(9, 8), (87, 8), (87, 47), (9, 47)], PAPER, base=2, folds=[((9 + i * 13, 8), (9 + i * 13, 47), 0) for i in range(1, 6)])
        for i in range(17): x = 13 + i * 4.4; [c.dot((x, y), INK, glow=False) for y in range(11, 44, 2) if (i * 7 + y * 3) % 5]
        c.capsule((8, 49), (88, 49), 2.6, 2.6, WOOD)
    part('name_scroll', 96, 60, scroll, 'props')
    def desk(c):
        c.box(1, 11, 47, 15, WOOD); c.box(5, 15, 9, 27, WOOD); c.box(39, 15, 43, 27, WOOD); c.box(8, 8, 32, 11, PAPER); c.box(35, 6, 42, 11, stone_((20, 18, 28), (48, 44, 60), (96, 90, 112))); c.line((37, 8), (44, 1), (170, 110, 70), width=2); [c.line((11 + i * 3, 9), (12 + i * 3, 9), INK) for i in range(6)]
    part('list_desk', 48, 28, desk, 'props')
    def flowers_(c):
        for i in range(13): x = 5 + i * 3.3; y = 17 - 5 * math.sin(i / 12 * math.pi) - i % 3 * 2; c.line((22 + (x - 22) * .4, 26), (x, y), (84, 136, 76)); P_ = [((220, 90, 110), (255, 176, 176)), ((240, 200, 96), (255, 240, 170)), ((230, 230, 244), (255, 255, 255))][i % 3]; c.ellipse((x, y), 2.6, 2.4, ramp(tuple(v // 2 for v in P_[0]), *P_)); c.dot((x, y), (255, 246, 190), glow=False)
        c.poly([(13, 21), (31, 21), (27, 30), (17, 30)], PAPER, base=2); c.line((14, 25), (30, 25), (206, 70, 66), width=2)
    part('flower_heap', 44, 31, flowers_, 'props')
    def window(c):  # окно с видом на холмы
        c.box(0, 0, 80, 70, WOOD); c.box(5, 5, 75, 63, ramp((126, 176, 200), (186, 216, 218), (240, 240, 214))); c.poly([(5, 48), (22, 36), (42, 45), (60, 32), (75, 42), (75, 63), (5, 63)], ramp((66, 112, 76), (128, 170, 96), (194, 214, 130)), base=2)
        for i in range(3): c.line((6, 52 + i * 4), (74, 49 + i * 4), (84, 132, 76))
        c.box(38, 5, 42, 63, WOOD); c.box(5, 30, 75, 33, WOOD); c.box(0, 63, 80, 69, OLD)
    part('hill_window', 80, 70, window, 'props')
    def well(c):  # старый колодец с воротом
        for x in (7, 49): c.box(x - 2, 9, x + 2, 40, OLD)
        c.poly([(0, 13), (28, 1), (56, 13), (52, 17), (4, 17)], wood((60, 34, 40), (128, 76, 64), (190, 128, 94)), base=2); c.capsule((9, 25), (47, 25), 2, 2, WOOD); c.line((28, 26), (28, 40), (206, 178, 126), width=2)
        for j in range(3):
            for i in range(5): c.box(3 + i * 10 + j % 2 * 3, 40 + j * 6, 12 + i * 10 + j % 2 * 3, 45 + j * 6, STONE)
        c.box(1, 37, 55, 41, STONE); c.box(24, 34, 32, 40, WOOD)
    part('old_well', 56, 58, well, 'props')
    def tent(c):  # навес беженцев
        c.capsule((5, 55), (12, 14), 1.8, 1.6, OLD); c.capsule((91, 55), (84, 16), 1.8, 1.6, OLD); c.poly([(0, 27), (14, 12), (48, 17), (82, 13), (96, 28), (70, 24), (48, 27), (26, 23)], Mat(ramp((92, 66, 56), (196, 156, 116), (244, 214, 168)), 'cloth'), base=2, folds=[((14, 13), (10, 25), 3), ((48, 17), (48, 27), 0), ((82, 14), (86, 26), 3)])
        c.box(28, 42, 52, 55, WOOD); c.capsule((58, 50), (78, 50), 5, 5, PAPER); c.line((63, 45), (63, 55), (200, 70, 66)); c.line((73, 45), (73, 55), (200, 70, 66))
    part('camp_tent', 96, 56, tent, 'props')
    def stump(c):  # сгоревший куст с углями
        for x, a in ((14, -104), (22, -84), (31, -66), (38, -50)): e = ang((x, 25), a, 17); c.capsule((x, 25), e, 2.0, .7, ramp((16, 12, 20), (44, 34, 42), (86, 66, 70))); c.dot(e, (255, 160, 70))
        c.ellipse((26, 25), 20, 4, ramp((18, 14, 22), (46, 36, 42), (92, 64, 56))); [c.dot((random.uniform(9, 43), random.uniform(22, 26)), (255, 130, 60)) for _ in range(9)]
    part('burnt_bush', 52, 29, stump, 'props')
    def wing(c):  # одно бумажное крыло, корень слева внизу
        for i, (a, l) in enumerate(((-72, 40), (-52, 45), (-32, 44), (-12, 38), (8, 28))):
            e = ang((4, 42), a, l); b = ang((4, 42), a + 20, l * .82); c.poly([(4, 42), e, b], ramp((140, 146, 176), (226, 230, 240), (255, 255, 252)), base=2 if i % 2 else 1, folds=[((4, 42), mix(e, b, .5), 0)]); c.line(e, b, (150, 206, 246), glow=True)
    part('paper_wing', 54, 58, wing, rim=(170, 214, 255), power=.4)
    def riser(i):
        def f(c):
            q = 24 + i * 48
            k = (.06, .22, .62, 1.0, .9)[i]; h = 66 * k; w_ = 20 - 8 * k; top = 75 - h; PP = ramp((150, 138, 128), (236, 226, 204), (255, 252, 240))
            c.poly([(q - w_, 75), (q - w_ * .5, 75 - h * .5), (q, top), (q + w_ * .5, 75 - h * .5), (q + w_, 75)], PP, base=2, folds=[((q, top), (q, 75), 0), ((q - w_ * .5, 75 - h * .5), (q + w_ * .5, 75 - h * .5), 1)])
            if i > 1:
                for s_ in (-1, 1): c.poly([(q, top + h * .3), (q + s_ * 17, top + h * (.1 if i > 2 else .34)), (q + s_ * 7, top + h * .5)], PP, base=1)
                c.poly([(q - 7, top + 6), (q, top - 1), (q + 7, top + 6), (q + 4, top + 14), (q - 4, top + 14)], PP, base=2); c.dot((q - 2, top + 6), INK, glow=False); c.dot((q + 3, top + 6), INK, glow=False); c.line((q, top + 9), (q + 1, top + 12), (206, 60, 60), width=2)
        return f
    def rise(c):  # гость встаёт из листа: пять кадров подряд
        for i in range(5): riser(i)(c)
    part('guest_rise', 240, 76, rise)


def paper_props():
    """Бумажный город: сосны-оригами, башни свитков, сцена без песни, постель с маской."""
    seed(340); INK = (44, 36, 70); WOOD = wood((54, 30, 40), (128, 70, 66), (196, 128, 104)); PAPER = Mat(ramp((150, 136, 140), (232, 220, 204), (255, 250, 238)), 'cloth'); GREY = Mat(ramp((96, 84, 104), (176, 160, 166), (224, 212, 206)), 'cloth'); RED = Mat(ramp((104, 22, 38), (198, 52, 60), (246, 134, 110)), 'cloth'); BLACK = ramp((10, 8, 22), (34, 28, 56), (84, 76, 120))
    def text(c, x0, y0, x1, y1, step=4):  # столбцы письма
        for x in range(int(x0), int(x1), step): [c.dot((x, y), INK, glow=False) for y in range(int(y0), int(y1), 2) if (x * 7 + y * 3) % 5]
    def pine(c):
        c.capsule((26, 79), (26, 52), 2.6, 2.0, WOOD)
        for i, (y, w_) in enumerate(((58, 24), (42, 19), (26, 14), (12, 9))): c.poly([(26 - w_, y + 8), (26, y - 12), (26 + w_, y + 8), (26, y + 3)], PAPER if i % 2 else GREY, base=2, folds=[((26, y - 12), (26, y + 3), 0), ((26 - w_ * .5, y - 2), (26, y + 3), 1)])
    part('paper_pine', 52, 80, pine, 'props')
    def tower(c):  # башня из сложенных свитков
        for j in range(7):
            y = 91 - j * 13; n = 4 - j // 2; x0 = 30 - n * 6.4
            for i in range(n): x = x0 + 6.4 + i * 12.8; c.ellipse((x, y), 6.2, 6.2, PAPER if (i + j) % 3 else GREY); c.ellipse((x, y), 3.4, 3.4, GREY); c.ellipse((x, y), 1.5, 1.5, RED if (i * 3 + j) % 4 == 0 else BLACK)
    part('scroll_tower', 60, 98, tower, 'props')
    def cranes(c):  # нить журавлей
        c.line((14, 0), (14, 66), (214, 200, 190))
        for i in range(5): y = 8 + i * 13; m = (PAPER, RED, GREY)[i % 3]; c.poly([(14, y), (3, y - 6), (9, y + 4)], m, base=2); c.poly([(14, y), (25, y - 6), (19, y + 4)], m, base=1); c.poly([(10, y + 1), (18, y + 1), (14, y + 7)], m, base=2)
    part('crane_string', 28, 68, cranes, 'props')
    def arch(c):  # ворота из писем
        for x in (8, 88): c.box(x - 4, 16, x + 4, 91, PAPER); text(c, x - 2, 22, x + 4, 88, 3)
        c.poly([(0, 12), (48, 3), (96, 12), (92, 20), (48, 12), (4, 20)], RED, base=2, folds=[((48, 3), (48, 12), 0)]); c.box(12, 24, 84, 28, WOOD)
        for i in range(5): c.poly([(20 + i * 13, 28), (28 + i * 13, 28), (27 + i * 13, 42 + i % 2 * 5), (21 + i * 13, 44 - i % 2 * 4)], PAPER if i % 2 else GREY, base=2); text(c, 22 + i * 13, 30, 27 + i * 13, 40, 3)
    part('letter_arch', 96, 92, arch, 'props')
    def jar(c):
        c.ellipse((14, 17), 12, 11, BLACK); c.box(8, 4, 20, 9, BLACK); c.ellipse((14, 5), 6, 2, ramp((4, 4, 14), (16, 12, 34), (60, 54, 100))); c.line((17, 5), (25, 0), (170, 110, 80), width=2); c.poly([(8, 13), (20, 13), (20, 22), (8, 22)], PAPER, base=2); c.line((14, 14), (14, 21), INK, width=2)
    part('ink_jar', 28, 29, jar, 'props')
    def shelf(c):  # стеллаж с именами
        c.box(0, 0, 80, 84, WOOD); c.box(4, 4, 76, 82, BLACK)
        for j in range(4):
            y = 21 + j * 20; c.box(2, y, 78, y + 3, WOOD); x = 7
            while x < 72:
                w_ = random.randint(5, 9)
                if random.random() < .85: c.ellipse((x + w_ / 2, y - w_ / 2), w_ / 2, w_ / 2, random.choice([PAPER, PAPER, GREY])); c.dot((x + w_ / 2, y - w_ / 2), random.choice([(198, 52, 60), (40, 34, 70)]), glow=False)
                x += w_ + 1
    part('scroll_shelf', 80, 84, shelf, 'props')
    def fan(c):  # задник сцены: раскрытый веер
        for i in range(11):
            a = -172 + i * 16.4; e0 = ang((64, 76), a - 8, 70); e1 = ang((64, 76), a + 8, 70); c.poly([ang((64, 76), a - 8, 22), e0, e1, ang((64, 76), a + 8, 22)], PAPER if i % 2 else GREY, base=2); c.line((64, 76), ang((64, 76), a - 8, 71), (128, 70, 66))
        c.ellipse((64, 34), 17, 17, RED); c.capsule((64, 76), (64, 54), 3, 2, WOOD)
    part('stage_fan', 128, 80, fan, 'props')
    def futon(c):
        c.poly([(1, 20), (3, 13), (70, 12), (74, 20)], GREY, base=1); c.poly([(18, 15), (24, 8), (66, 8), (73, 19), (20, 19)], RED, base=2, folds=[((34, 8), (32, 19), 0), ((50, 8), (52, 19), 1)]); c.capsule((7, 11), (17, 10), 4, 4, PAPER)
    part('futon', 76, 22, futon, 'props')
    def left_mask(c):  # маска на подушке
        c.capsule((6, 15), (24, 14), 4.5, 4.5, PAPER); c.ellipse((15, 8), 6.4, 7.0, ramp((150, 130, 140), (238, 230, 232), (255, 255, 255))); c.line((10, 7), (13, 8), (40, 26, 44), width=2); c.line((17, 8), (20, 7), (40, 26, 44), width=2); c.line((14, 12), (16, 12), (190, 40, 54), width=2); c.line((9, 4), (3, 12), (190, 40, 54))
    part('left_mask', 30, 20, left_mask, 'props')
    def table(c):  # стол в ночлеге: четыре чашки и чайник
        c.box(0, 12, 68, 16, WOOD); c.box(5, 16, 9, 24, WOOD); c.box(59, 16, 63, 24, WOOD); c.ellipse((34, 8), 6, 5, BLACK); c.line((39, 7), (43, 4), (84, 76, 120), width=2)
        for x in (10, 21, 47, 58): c.box(x - 3, 8, x + 3, 12, PAPER)
    part('inn_table', 68, 25, table, 'props')
    def blue(c):
        c.ellipse((8, 11), 6.5, 5.5, ramp((16, 34, 90), (50, 110, 206), (170, 220, 255))); c.box(5, 3, 11, 7, WOOD); c.dot((6, 9), (236, 250, 255))
    part('blue_ink', 16, 18, blue, 'props', rim=(170, 214, 255), power=.5)
    def ball(c):  # смятый ком улицы
        pts = [ang((32, 32), a, 27 + random.uniform(-4, 4)) for a in range(0, 360, 30)]; c.poly(pts, PAPER, base=2, folds=[(pts[i], ang((32, 32), i * 30 + 70, random.uniform(3, 15)), i % 2) for i in range(12)]); text(c, 18, 22, 32, 40, 5)
    part('paper_ball', 64, 64, ball, 'props')


def well_props():
    """Колодец имён и последний вечер живой деревни."""
    seed(350); INK = (44, 36, 70); WOOD = wood((46, 30, 40), (112, 74, 70), (184, 134, 108)); ROCK = stone_((34, 34, 58), (86, 88, 126), (148, 152, 188)); PAPER = Mat(ramp((150, 136, 140), (232, 220, 204), (255, 250, 238)), 'cloth'); GOLD = iron((104, 68, 36), (216, 166, 84), (255, 228, 146)); RED = Mat(ramp((104, 22, 38), (198, 52, 60), (246, 134, 110)), 'cloth'); ROOF = Mat(ramp((40, 40, 66), (84, 88, 128), (140, 148, 190)), 'stone')
    def name(c, x, y0, y1, hot):
        y = y0
        while y < y1: n = random.randint(2, 4); c.line((x, y), (x, min(y + n, y1)), (255, 190, 110) if hot else INK, glow=hot); y += n + 2
    def board(c):  # доска с табличками: у каждой своё имя
        c.box(0, 0, 76, 5, WOOD); c.box(3, 5, 7, 62, WOOD); c.box(69, 5, 73, 62, WOOD); c.box(7, 32, 69, 35, WOOD)
        for j in range(2):
            for i in range(6):
                x = 10 + i * 10; y = 8 + j * 29
                if random.random() < .9: c.box(x, y, x + 7, y + 20 + random.randint(0, 2), PAPER if (i + j) % 4 else RED); name(c, x + 3, y + 4, y + 17, (i * 3 + j) % 5 == 0)
    part('name_board', 76, 62, board, 'props')
    def candles(c):
        c.box(0, 14, 44, 19, ROCK)
        for i, h in enumerate((7, 10, 5, 9, 6)): x = 5 + i * 8.5; c.capsule((x, 14), (x, 14 - h), 2, 1.8, PAPER); c.line((x, 13 - h), (x, 10 - h), (255, 214, 130), glow=True); c.dot((x, 9 - h if h < 10 else 0), (255, 246, 206))
    part('votive_candles', 44, 19, candles, 'props')
    def hoist(c):  # ворот с верёвкой над провалом
        for x in (6, 78): c.box(x - 4, 10, x + 4, 96, WOOD)
        c.box(0, 4, 84, 12, WOOD); c.capsule((16, 24), (68, 24), 6, 6, WOOD)
        for i in range(9): c.line((20 + i * 5.4, 18), (22 + i * 5.4, 30), (214, 184, 140), width=2)
        c.line((42, 30), (42, 70), (190, 160, 120), width=2); c.box(33, 70, 51, 86, WOOD); c.box(32, 74, 52, 77, GOLD)
    part('well_hoist', 84, 96, hoist, 'props')
    def ring(c):  # обломок яруса с высеченными именами
        c.poly([(0, 34), (8, 12), (34, 4), (58, 14), (70, 34)], ROCK, base=1, folds=[((34, 4), (30, 34), 0), ((8, 12), (58, 14), 1)])
        for i in range(8): name(c, 14 + i * 6, 16, 30, i % 3 == 0)
    part('name_ring', 70, 34, ring, 'props')
    def home(c):  # дом, в котором ещё живут: свет в окнах, занавеска, связка лука
        c.box(14, 40, 146, 104, Mat(ramp((70, 56, 62), (170, 146, 130), (228, 206, 180)), 'cloth'))
        for x in (14, 56, 100, 142): c.box(x, 38, x + 5, 104, WOOD)
        c.box(12, 66, 150, 70, WOOD); c.box(8, 98, 154, 104, WOOD)
        for x0, x1 in ((22, 54), (108, 140)):
            c.flat([(x0, 72), (x1, 72), (x1, 95), (x0, 95)], (255, 206, 128)); c.flat([(x0 + 3, 74), (x1 - 3, 74), (x1 - 3, 86), (x0 + 3, 86)], (255, 232, 170))
            for k in range(1, 4): c.line((x0 + k * 8, 72), (x0 + k * 8, 95), (120, 74, 60))
            c.line((x0, 83), (x1, 83), (120, 74, 60))
        c.box(63, 70, 98, 98, ramp((60, 34, 40), (128, 74, 62), (190, 124, 92))); c.box(61, 64, 100, 78, RED); [c.line((70 + i * 10, 66), (70 + i * 10, 78), (110, 22, 38)) for i in range(3)]
        c.poly([(0, 42), (26, 12), (134, 12), (160, 42), (152, 46), (8, 46)], ROOF, base=1, folds=[((26, 12), (134, 12), 2)]); c.box(22, 7, 138, 14, ROOF)
        for i in range(18): c.line((24 + i * 6.6, 15), (8 + i * 8.6, 42), (54, 54, 86))
        for i in range(4): c.ellipse((104 + i * 3 % 5, 72 + i * 4), 2.2, 2, ramp((120, 70, 40), (226, 158, 86), (255, 220, 150)))
    part('warm_house', 160, 104, home, 'props')
    def chime(c):  # праздничная гирлянда: ленты и бумажные шары
        for x in (1, 81): c.poly([(x, 0), (x + 4, 0), (x + 4, 86), (x, 86)], WOOD)  # шесты до земли
        c.poly([(0, 2), (40, 12), (80, 2), (80, 4), (40, 14), (0, 4)], WOOD)
        for i in range(7): x = 6 + i * 11.4; y = 3 + 9 * math.sin(i / 6 * math.pi); m = (RED, PAPER, GOLD)[i % 3]; c.ellipse((x, y + 6), 4, 4.6, m); c.line((x, y + 11), (x, y + 18 + i % 2 * 4), (236, 190, 150))
    part('feast_string', 86, 86, chime, 'props')


def dawn_props():
    """Третья часть: лужи туши, трава между камнями и стол на пять чашек."""
    seed(361); W4, H4 = 32, 24
    INKM = ramp((6, 6, 20), (24, 22, 62), (96, 92, 190)); LEAF = [ramp((18, 54, 46), (62, 124, 70), (164, 212, 110)), ramp((16, 50, 54), (48, 116, 86), (150, 214, 140)), ramp((40, 74, 78), (96, 146, 120), (196, 232, 180))]
    PETAL = [(255, 226, 150), (250, 176, 200), (232, 244, 255)]
    def puddles(c):
        for k, (w, dx) in enumerate(((12, 0), (9, -3), (14, 1), (7, 3))):
            x = k * W4 + 16 + dx; c.ellipse((x, 19), w, 2.4, INKM); c.ellipse((x + w * .5, 20.5), w * .45, 1.8, INKM)
            c.line((x - w * .5, 18), (x + w * .1, 18), (150, 146, 236), width=1); c.capsule((x - w * .3, 21), (x - w * .3, 23.4), 1.1, .6, INKM)
    part('ink_puddles', W4 * 4, H4, puddles, 'props')
    def growth(c):
        for row in range(3):
            for k in range(4):
                x0 = k * W4 + 4; y = row * H4 + H4; n = (9, 11, 7)[row] - k % 2 * 2
                for i in range(n):
                    x = x0 + i * 24 / n + random.random() * 2; h = random.uniform(4, (11, 13, 7)[row]); lean = random.uniform(-3, 3)
                    c.capsule((x, y), (x + lean, y - h), 1.3, .5, LEAF[row])
                for i in range((1, 3, 3)[row] if k != 1 else 0):
                    x = x0 + 4 + i * 8 + random.random() * 3; h = random.uniform(8, (13, 17, 10)[row]); c.line((x, y), (x + 1, y - h), (88, 150, 92), width=1)
                    for a in range(5): c.dot((x + 1 + 1.9 * math.cos(a * 1.257), y - h + 1.9 * math.sin(a * 1.257)), PETAL[row])
                    c.dot((x + 1, y - h), (255, 200, 90) if row != 1 else (255, 244, 214))
    part('dawn_growth', W4 * 4, H4 * 3, growth, 'props')
    def table(c):  # низкий стол: пять чашек и чайник, у одной никто не сидит
        WD = wood((54, 28, 34), (126, 66, 56), (196, 126, 92)); CUP = Mat(ramp((70, 92, 110), (176, 206, 214), (244, 252, 252)), 'cloth'); IRON = iron((26, 26, 40), (70, 72, 96), (140, 146, 178))
        c.box(0, 20, 112, 26, WD); [c.box(x, 26, x + 6, 36, WD) for x in (8, 98)]
        for i, x in enumerate((10, 27, 66, 83, 100)):
            c.poly([(x - 4, 13), (x + 4, 13), (x + 3, 20), (x - 3, 20)], CUP, base=1, round_=2); c.line((x - 3, 14), (x + 3, 14), (150, 96, 50), width=1)
            if i != 4: [c.line((x + q, 10 - q), (x - 1 + q, 6 - q), (210, 220, 240), width=1) for q in (0,)]
        c.ellipse((47, 13), 9, 7, IRON); c.capsule((55, 12), (61, 8), 2, 1.4, IRON); c.line((40, 7), (47, 1), (120, 124, 160), width=2); c.line((47, 1), (54, 7), (120, 124, 160), width=2); c.ellipse((47, 6), 3, 1.6, IRON)
    part('five_cups', 112, 36, table, 'props')


def effects():
    s = 64; y, x = np.mgrid[0:s, 0:s] - 31.5; d = np.hypot(x, y) / 32
    v = np.clip(1 - d, 0, 1) ** 1.6; b = np.tile(BAYER, (16, 16)); q = np.floor(v * 9 + b * .9) / 9
    out = np.zeros((s, s, 4), np.uint8); out[..., :3] = 255; out[..., 3] = np.clip(q, 0, 1) * 255
    Image.fromarray(out).save('assets/effects/glow.png')
    w, h = 320, 180; y, x = np.mgrid[0:h, 0:w]; e = np.maximum(np.abs(x - w / 2 + .5) / (w / 2), np.abs(y - h / 2 + .5) / (h / 2) * .92)
    v = np.clip((np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2)) - .72) / .7, 0, 1) ** 1.5
    out = np.zeros((h, w, 4), np.uint8); out[..., :3] = (6, 4, 14); out[..., 3] = v * 175; Image.fromarray(out).save('assets/effects/vignette.png')
    n = 5; im = Image.new('RGBA', (16 * n, 16))  # клуб пыли
    for i in range(n):
        r = [3, 5, 6.5, 7, 7][i]
        for yy in range(16):
            for xx in range(16):
                dd = math.hypot(xx - 7.5, yy - 7.5); hole = math.hypot(xx - 7.5 - i, yy - 7.5 - i * .8) < [0, 1, 3.4, 5.4, 6.6][i]
                if dd < r and not hole: im.putpixel((i * 16 + xx, yy), (176, 170, 190, 255) if yy < 7 else (118, 112, 140, 255))
    im.save('assets/effects/dust.png')
    im = Image.new('RGBA', (32 * 4, 32))  # вспышка попадания
    for i in range(4):
        d = ImageDraw.Draw(im); cx, cy = i * 32 + 16, 16; r = [9, 15, 13, 10][i]; k = [4, 3, 1.6, .8][i]
        for a in range(0, 360, 45):
            l = r if a % 90 == 0 else r * .6
            if i == 3: d.line([*ang((cx, cy), a + 12, l), *ang((cx, cy), a + 12, l + 3)], fill=(255, 220, 200)); continue
            d.polygon([ang((cx, cy), a + 12, l), ang((cx, cy), a + 102, k), ang((cx, cy), a - 78, k)], fill=(255, 250, 240) if i < 2 else (255, 206, 180))
        if i in (1, 2): d.ellipse([cx - i * 2, cy - i * 2, cx + i * 2, cy + i * 2], fill=(0, 0, 0, 0) if i == 2 else (255, 255, 255))
    im.save('assets/effects/hit_flash.png')


if __name__ == '__main__':  # плитки и фоны рисует scenery.py
    props(); objects(); effects(); forest_props(); memory_objects(); city_props(); city_objects(); mines_props(); snow_props(); empire_props()
    heart_blades(); weapon_objects(); relic_objects(); quarter_props(); field_props(); harbor_props(); sea_props(); hill_props(); paper_props(); well_props(); dawn_props(); umibozu(); scroll_dragon(); part_one_props(); save_fine()
