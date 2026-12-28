"""Плитки, фоны, предметы и объекты мира. Запуск из корня: python3 tools/art/world.py"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw
from rig import Canvas, ramp, ang, mix, ribbon

T = 16
for d in ('tilesets', 'backgrounds', 'props', 'objects', 'effects'): os.makedirs('assets/' + d, exist_ok=True)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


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


def lerp_colors(a, b, n):
    return [tuple(int(x + (y - x) * i / (n - 1)) for x, y in zip(a, b)) for i in range(n)]


# --- Плитки -------------------------------------------------------------------
def voronoi(count, size, pal, crack, squash=1.35, light=1.0):
    pts = [(random.random() * size, random.random() * size, random.random()) for _ in range(count)]
    y, x = np.mgrid[0:size, 0:size] + .5
    d = []
    for px, py, _ in pts:
        dx, dy = np.abs(x - px), np.abs(y - py)
        dx, dy = np.minimum(dx, size - dx), np.minimum(dy, size - dy)
        d.append(np.hypot(dx, dy * squash))
    d = np.array(d); order = np.argsort(d, axis=0); near = np.take_along_axis(d, order[:2], 0)
    own = order[0]; edge = near[1] - near[0]
    im = np.array([p[2] for p in pts])[own]
    level = 1 + (im > .45).astype(int)
    up, left = np.roll(own, 1, 0) != own, np.roll(own, 1, 1) != own
    level = level + (np.roll(edge < 1.5, 1, 0) & (edge >= 1.5)) * 1
    level = np.where(np.roll(edge < 1.5, -1, 0) & (edge >= 1.5), level - 1, level)
    level = level - (noise(size, size, 5) > .86)
    out = np.array(pal)[np.clip(level, 0, len(pal) - 1)]
    out[edge < 1.5] = crack
    return out.astype(np.uint8)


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


def planks(size, pal, crack):
    out = np.zeros((size, size, 3), np.uint8)
    n = noise(size, size, 1.4, 9)
    for r in range(size // 8):
        t = random.choice([1, 1, 2]); joint = random.randrange(size)
        for y in range(8):
            for x in range(size):
                k = t + (y == 1) - (n[r * 8 + y, x] > .72) - (y == 7)
                c = pal[max(0, min(k, len(pal) - 1))]
                if y == 0 or x == joint: c = crack
                out[r * 8 + y, x] = c
        for dx in (3, size - 3): out[r * 8 + 4, (joint + dx) % size] = crack
    return out


THEMES = [
    dict(tex=lambda: blocks(64, [(24, 24, 38), (34, 34, 50), (44, 44, 62), (58, 58, 78)], (15, 14, 25)), top=[(44, 40, 54), (88, 84, 102), (128, 126, 146), (170, 170, 190)], side=[(24, 24, 38), (62, 62, 84)], plat=[(38, 28, 38), (78, 58, 60), (116, 88, 80), (160, 128, 108)]),
    dict(tex=lambda: planks(64, [(28, 19, 27), (40, 27, 34), (52, 35, 40), (66, 45, 47)], (18, 12, 20)), top=[(50, 32, 36), (98, 64, 56), (146, 98, 74), (194, 142, 102)], side=[(28, 19, 27), (78, 52, 50)], plat=[(46, 28, 34), (92, 60, 54), (140, 94, 72), (190, 140, 102)]),
    dict(tex=lambda: voronoi(17, 64, [(20, 20, 38), (28, 29, 52), (37, 39, 66), (52, 56, 88)], (12, 11, 24)), top=[(34, 38, 64), (62, 74, 112), (92, 112, 158), (134, 162, 208)], side=[(20, 20, 38), (56, 64, 100)], plat=[(30, 30, 52), (56, 60, 92), (84, 92, 132), (126, 142, 186)]),
    dict(tex=lambda: voronoi(20, 64, [(18, 23, 31), (25, 32, 39), (33, 42, 47), (46, 57, 58)], (11, 13, 21)), top=[(24, 46, 48), (44, 86, 76), (74, 126, 98), (126, 176, 130)], side=[(18, 23, 31), (48, 64, 64)], plat=[(30, 44, 42), (64, 92, 68), (108, 140, 86), (164, 190, 124)]),
    dict(tex=lambda: blocks(64, [(26, 18, 32), (37, 26, 43), (49, 35, 54), (66, 48, 68)], (15, 11, 22)), top=[(36, 24, 40), (78, 44, 60), (116, 66, 76), (168, 100, 98)], side=[(26, 18, 32), (74, 48, 64)], plat=[(44, 16, 30), (104, 32, 44), (158, 52, 54), (216, 98, 78)]),
    dict(tex=lambda: voronoi(15, 64, [(23, 19, 35), (33, 28, 49), (44, 38, 63), (61, 54, 86)], (13, 11, 23)), top=[(42, 36, 64), (78, 68, 114), (116, 102, 164), (172, 156, 224)], side=[(23, 19, 35), (62, 54, 94)], plat=[(38, 28, 36), (82, 60, 58), (128, 96, 78), (178, 140, 104)]),
    dict(tex=lambda: voronoi(16, 64, [(26, 34, 56), (36, 48, 74), (48, 64, 94), (68, 90, 124)], (15, 20, 36)), top=[(96, 122, 164), (164, 192, 222), (212, 230, 246), (246, 252, 255)], side=[(26, 34, 56), (82, 110, 150)], plat=[(56, 82, 128), (110, 152, 196), (170, 210, 236), (232, 248, 255)]),
    dict(tex=lambda: blocks(64, [(20, 15, 28), (29, 21, 37), (39, 28, 47), (56, 38, 58)], (11, 8, 17)), top=[(62, 34, 38), (122, 72, 50), (182, 122, 66), (236, 186, 104)], side=[(20, 15, 28), (72, 40, 56)], plat=[(40, 14, 28), (98, 28, 42), (150, 46, 52), (226, 164, 92)]),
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
            if theme == 1:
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


def rgba(im, a):
    return np.dstack([im, np.where(a, 255, 0)]).astype(np.uint8)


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
    if theme == 0 and not hang:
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


def tiles():
    seed(11)
    base = np.zeros((T * len(THEMES), T * 20, 4), np.uint8); det = np.zeros((T * 4 * len(THEMES), T * 20, 4), np.uint8)
    for r, th in enumerate(THEMES):
        tex = th['tex'](); o = r * 64
        det[o:o + 64, :64] = rgba(tex, np.ones((64, 64), bool))
        for m in range(16):
            for v in range(3):
                im, a = edge_tile(m, th, r, tex[16:32, 16:32])
                det[o + v * T:o + v * T + T, (4 + m) * T:(5 + m) * T] = rgba(im, a)
                if v == 0: base[r * T:r * T + T, m * T:m * T + T] = rgba(im, np.ones((T, T), bool))
        for k in range(3): base[r * T:r * T + T, (16 + k) * T:(17 + k) * T] = platform(k, th, r)
        for k, alpha in enumerate((70, 135, 195)):  # чем глубже в толще, тем темнее
            det[o + 48:o + 64, (4 + k) * T:(5 + k) * T] = (7, 6, 14, alpha)
        for k in range(10): det[o + 48:o + 64, (8 + k) * T:(9 + k) * T] = tuft(r, k)
    Image.fromarray(base).save('assets/tilesets/tiles.png'); Image.fromarray(det).save('assets/tilesets/tiles_detail.png')


# --- Фоны ---------------------------------------------------------------------
def shade_layer(mask, top, bottom, y0, y1, n=6):
    """Силуэт с затуханием в туман к низу."""
    h, w = mask.shape
    v = np.clip((np.arange(h)[:, None] - y0) / max(y1 - y0, 1), 0, 1) * np.ones((1, w))
    out = tones(v, lerp_colors(top, bottom, n)); return np.dstack([out, np.where(mask, 255, 0)]).astype(np.uint8)


def sky():
    seed(5); w, h = 960, 400
    v = (np.arange(h) / h)[:, None] ** 1.1 * np.ones((1, w))
    im = tones(v, [(11, 11, 27), (15, 15, 36), (22, 20, 47), (32, 27, 61), (46, 36, 74), (66, 47, 84), (92, 60, 88), (124, 76, 90)])
    y, x = np.mgrid[0:h, 0:w]; mx, my = 640, 92
    d = np.hypot(x - mx, y - my); b = np.tile(BAYER, (h // 4, w // 4))
    for rad, col in ((120, (26, 25, 58)), (86, (36, 35, 74)), (58, (54, 54, 98))):
        im[(d < rad) & ((rad - d) / 26 > b)] = col
    cl = noise(h, w, 9, 5) * np.clip(1 - np.abs(y - 150) / 150, 0, 1)  # облака
    band = cl > .52; im[band & ((cl - .52) * 6 > b)] = (44, 38, 80); im[(cl > .62) & ((cl - .62) * 6 > b)] = (62, 52, 98)
    for _ in range(170):
        sx, sy = random.randrange(w), random.randrange(230)
        if d[sy, sx] > 70 and not band[sy, sx]: im[sy, sx] = random.choice([(96, 98, 140), (140, 146, 190), (206, 212, 240)])
    moon = d < 36; n = noise(h, w, 8)
    im[moon] = (214, 214, 230); im[moon & (n > .62)] = (188, 188, 212); im[moon & (n > .8)] = (166, 166, 196)
    im[moon & (np.hypot(x - mx + 5, y - my - 6) > 36)] = (240, 240, 250); im[moon & (np.hypot(x - mx - 6, y - my + 6) > 36)] = (166, 164, 200)
    wisp = (cl > .55) & moon & (y > my + 4); im[wisp] = (120, 112, 158)
    Image.fromarray(im).save('assets/backgrounds/sky.png')


def mountains():
    seed(8); w, h = 960, 300; m = np.zeros((h, w), bool); x = np.arange(w)
    ridge = 120 + sum(a * np.sin(x / w * 2 * math.pi * k + p) for a, k, p in ((34, 2, .5), (22, 3, 2.1), (10, 7, .3), (6, 13, 1), (3, 29, 2)))
    ridge += np.abs(((x * 5 / w) % 1) - .5) * 40 - 20
    y = np.arange(h)[:, None]; m = y > ridge
    im = shade_layer(m, (40, 35, 74), (74, 56, 94), 90, 250)
    snow = m & (y < ridge + 14 + 9 * np.sin(x / 5.0) + 6 * np.sin(x / 2.3)) & (ridge < 128); im[snow, :3] = (70, 66, 112)
    Image.fromarray(im).save('assets/backgrounds/mountains.png')


def roof(d, cx, y, w, h, col, rim):
    """Изогнутая крыша с задранными углами; y — нижний край."""
    hw = w / 2
    pts = [(cx - hw - 6, y - 4), (cx - hw, y - 2), (cx - hw * .72, y - h * .3), (cx - hw * .42, y - h * .75), (cx - hw * .34, y - h), (cx + hw * .34, y - h), (cx + hw * .42, y - h * .75), (cx + hw * .72, y - h * .3), (cx + hw, y - 2), (cx + hw + 6, y - 4), (cx + hw + 1, y + 1), (cx - hw - 1, y + 1)]
    d.polygon(pts, fill=col); d.line(pts[4:10], fill=rim); d.line([pts[4], pts[5]], fill=rim); d.line(pts[0:5], fill=tuple(int(a * .55 + b * .45) for a, b in zip(col, rim)))


def tree(d, x, y, l, a, w, col, depth=0):
    if depth > 6 or l < 3: return
    ex, ey = x + math.cos(a) * l, y + math.sin(a) * l
    d.line([x, y, ex, ey], fill=col, width=max(1, int(w)))
    for s in (-1, 1):
        if depth == 0 or random.random() < .86: tree(d, ex, ey, l * random.uniform(.62, .84), a + s * random.uniform(.22, .62) + (-.05 if a > -1.57 else .05), w * .64, col, depth + 1)


def village(name, sd, body, rim, lit, base, scale, count, towers):
    seed(sd); w, h = 960, 300; im = Image.new('RGBA', (w, h)); d = ImageDraw.Draw(im); placed = []
    d.rectangle([0, base, w, h], fill=body)
    step = w / count
    for i in range(count):
        cx = i * step + step / 2 + random.uniform(-.1, .1) * step; bw = random.uniform(.62, .84) * step
        cx = min(max(cx, bw / 2 + 10), w - bw / 2 - 10)
        if i in towers:
            lv = 5; y = base; ww = bw * .8
            for k in range(lv):
                ht = 25 * scale; d.rectangle([cx - ww * .32, y - ht, cx + ww * .32, y], fill=body)
                if lit and k % 2 == 1: d.rectangle([cx - 2, y - ht * .5, cx + 2, y - ht * .5 + 5], fill=lit)
                roof(d, cx, y - ht, ww, 13 * scale, body, rim); y -= ht + 7 * scale; ww *= .84
            d.line([cx, y + 4, cx, y - 26 * scale], fill=rim); d.rectangle([cx - 2, y - 10 * scale, cx + 2, y - 9 * scale], fill=rim)
        else:
            y = base; hh = random.uniform(26, 44) * scale
            d.rectangle([cx - bw * .4, y - hh, cx + bw * .4, y], fill=body); roof(d, cx, y - hh, bw, 22 * scale, body, rim)
            if random.random() < .5: d.rectangle([cx - bw * .22, y - hh - 32 * scale, cx + bw * .22, y - hh - 14 * scale], fill=body); roof(d, cx, y - hh - 30 * scale, bw * .58, 15 * scale, body, rim)
            if lit:
                for k in range(-1, 2):
                    if random.random() < .5:
                        wx = cx + k * bw * .22; d.rectangle([wx - 4, y - hh * .62, wx + 3, y - hh * .62 + 8], fill=lit); d.line([wx, y - hh * .62, wx, y - hh * .62 + 8], fill=body); d.line([wx - 4, y - hh * .62 + 4, wx + 3, y - hh * .62 + 4], fill=body)
            if random.random() < .45:  # сгоревшая крыша
                bx = cx + random.uniform(-.2, .2) * bw; d.polygon([(bx - 9, y - hh - 24 * scale), (bx + 8, y - hh - 24 * scale), (bx + 2, y - hh - 8 * scale)], fill=(0, 0, 0, 0))
        if random.random() < .55: tree(d, min(max(cx + step * .5, 40), w - 40), base + 2, 26 * scale, -1.57 + random.uniform(-.15, .15), 5 * scale, body)
    for x in range(0, w, 6): d.line([x, base, x + random.randint(-1, 1), base - random.randint(1, 5)], fill=body)
    im.save('assets/backgrounds/' + name)


def fog():
    seed(3); w, h = 960, 160
    n = noise(h, w, 12, 5); y = np.arange(h)[:, None] / h
    v = np.clip(n * .9 + .1, 0, 1) * np.sin(np.clip(y, 0, 1) * math.pi) ** 1.3
    out = np.zeros((h, w, 4), np.uint8); out[..., :3] = (128, 112, 158); out[..., 3] = (np.floor(v * 7) / 7 * 92)
    Image.fromarray(out).save('assets/backgrounds/fog.png')


def cave():
    seed(21); s = 512
    n = noise(s, s, 22, 1.5) * .62 + noise(s, s, 7, 1.6) * .38
    gy = np.roll(n, 1, 0) - n  # свет сверху
    im = tones(np.clip((n - .12) * 1.05 + gy * 3.2, 0, 1), [(12, 12, 27), (16, 16, 35), (21, 22, 45), (27, 29, 57), (35, 39, 72), (46, 53, 92)], .8)
    Image.fromarray(im).save('assets/backgrounds/cave_far.png')
    # ближний слой: колонны, корни, цепи
    seed(27); img = Image.new('RGBA', (640, 512)); d = ImageDraw.Draw(img); col, rim, dk = (17, 17, 35), (36, 41, 72), (12, 11, 25)
    for cx, wd in ((70, 34), (300, 52), (520, 26)):
        e = [noise(512, 512, 20)[k] for k in (0, 200)]
        L = [cx - wd / 2 - v * 22 for v in e[0]]; R = [cx + wd / 2 + v * 22 for v in e[1]]
        for y in range(512):
            d.line([L[y], y, R[y], y], fill=col); d.line([R[y] - 2, y, R[y], y], fill=rim); d.line([L[y], y, L[y] + 3, y], fill=dk)
            if (y * 7 + cx) % 37 < 2: d.line([L[y] + 6, y, R[y] - 6 - (y % 9), y], fill=dk)
    for x in (165, 208, 402, 440, 590):
        for y in range(0, 512, 8): d.ellipse([x - 1, y, x + 2, y + 6], outline=(30, 32, 58)) if x in (208, 440) else d.line([x + math.sin(y / 81.49) * 5, y, x + math.sin((y + 8) / 81.49) * 5, y + 8], fill=(22, 21, 40), width=2)
    img.save('assets/backgrounds/cave_near.png')


def bamboo_layer(name, sd, count, wide, body, rim, foot, leaves):
    """Стволы во всю высоту: слой годится и для низких, и для высоких комнат."""
    seed(sd); w, h = 960, 520; im = Image.new('RGBA', (w, h)); d = ImageDraw.Draw(im)
    fade = lambda c, y: tuple(int(a + (b - a) * min(1, max(0, (y - 150) / 330)) * .75) for a, b in zip(c, foot))
    for i in range(count):
        x = (i + random.uniform(.1, .9)) * w / count; lean = random.uniform(-.05, .05); t = random.choice(wide); joint = random.randint(0, 40)
        for y in range(h):
            cx = int(x + lean * (h - y)) % w
            c = fade(body, y); d.line([cx, y, cx + t, y], fill=c)
            if t > 2: d.point([(cx + t - 1, y)], fill=fade(rim, y))
            if (y + joint) % (34 + t * 3) == 0: d.line([cx - 1, y, cx + t + 1, y], fill=fade(rim, y)); d.line([cx, y + 1, cx + t, y + 1], fill=(10, 14, 24))
        for _ in range(leaves):  # пучки листьев
            y = random.randint(0, 230); cx = int(x + lean * (h - y)) % w; s = random.choice([-1, 1]); ex, ey = cx + s * random.randint(8, 26), y - random.randint(2, 12)
            d.line([cx, y, ex, ey], fill=fade(body, y))
            for _ in range(5):
                lx, ly = ex + random.randint(-6, 6), ey + random.randint(-3, 5); l = random.randint(6, 12)
                d.polygon([(lx, ly), (lx + s * l * .5, ly + 1), (lx + s * l, ly + l * .7), (lx + s * l * .4, ly + 3)], fill=fade(random.choice([body, rim]), y))
    im.save('assets/backgrounds/' + name)


def forest_sky():
    seed(51); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]
    im = tones((y / h) ** .9, [(10, 14, 28), (13, 22, 38), (18, 32, 50), (27, 46, 62), (42, 62, 76), (62, 80, 92), (86, 100, 112)])
    b = np.tile(BAYER, (h // 4, w // 4)); d = np.hypot((x - 300), (y - 96))
    for rad, col in ((150, (20, 36, 54)), (104, (30, 50, 70)), (66, (50, 74, 94))): im[(d < rad) & ((rad - d) / 30 > b)] = col
    im[d < 27] = (206, 220, 224); im[(d < 27) & (np.hypot(x - 306, y - 101) > 25)] = (240, 248, 246)
    n = noise(h, w, 10, 5) * np.clip(1 - np.abs(y - 200) / 170, 0, 1); im[(n > .55) & ((n - .55) * 5 > b)] = (56, 74, 92)
    Image.fromarray(im).save('assets/backgrounds/forest_sky.png')


def forest():
    forest_sky()
    bamboo_layer('forest_far.png', 52, 46, (2, 3, 4), (26, 46, 62), (36, 60, 74), (70, 88, 102), 2)
    bamboo_layer('forest_mid.png', 53, 21, (5, 6, 8), (18, 36, 48), (34, 62, 68), (46, 66, 80), 3)
    bamboo_layer('forest_near.png', 54, 7, (10, 13), (11, 20, 32), (22, 40, 48), (20, 32, 46), 4)


def dojo():
    seed(33); w, h = 256, 128; im = Image.new('RGB', (w, h), (30, 21, 30)); d = ImageDraw.Draw(im); wood, wl, wd = (56, 37, 42), (86, 58, 56), (24, 16, 25)
    for px in (0, 128):
        x0 = px + 13
        for y in range(24, 104):
            for x in range(x0, x0 + 103):
                g = (y - 24) / 80 + BAYER[y % 4, x % 4] * .3 + abs(x - x0 - 51) / 160
                im.putpixel((x, y), [(104, 98, 124), (88, 82, 110), (72, 66, 94), (58, 52, 78)][min(3, int(g * 2.6))])
        for x in range(x0, x0 + 104, 17): d.line([x, 24, x, 103], fill=(40, 28, 38), width=2)
        for y in range(24, 104, 20): d.line([x0, y, x0 + 102, y], fill=(40, 28, 38))
        d.rectangle([x0, 88, x0 + 102, 103], fill=(46, 31, 38)); d.line([x0, 88, x0 + 102, 88], fill=wl)
        d.rectangle([px, 0, px + 9, 127], fill=wood); d.line([px + 1, 0, px + 1, 127], fill=wl); d.line([px + 9, 0, px + 9, 127], fill=wd); d.line([px + 10, 0, px + 10, 127], fill=wd)
    d.rectangle([0, 10, 255, 18], fill=wood); d.line([0, 10, 255, 10], fill=wl); d.line([0, 19, 255, 19], fill=wd); d.line([0, 20, 255, 20], fill=wd)
    d.rectangle([0, 106, 255, 111], fill=wood); d.line([0, 106, 255, 106], fill=wl); d.line([0, 112, 255, 112], fill=wd)
    # свиток с кругом Эхо и порванная бумага
    d.rectangle([176, 30, 200, 84], fill=(168, 156, 146)); d.rectangle([174, 28, 202, 30], fill=wl); d.rectangle([174, 84, 202, 86], fill=wl); d.arc([180, 44, 196, 60], 20, 330, fill=(40, 26, 40), width=2); d.line([188, 64, 188, 76], fill=(140, 36, 48), width=2)
    d.polygon([(66, 46), (74, 44), (72, 60), (65, 62)], fill=(22, 20, 42)); d.polygon([(100, 66), (108, 70), (103, 82), (99, 76)], fill=(22, 20, 42))
    im.save('assets/backgrounds/dojo.png')


def city_layer(name, sd, body, rim, lit, base, step, floors, scale, strings):
    """Дома в несколько этажей вплотную друг к другу, между ними гирлянды фонарей."""
    seed(sd); w, h = 960, 420; im = Image.new('RGBA', (w, h)); d = ImageDraw.Draw(im); tops = []
    d.rectangle([0, base, w, h], fill=body); n = w // step
    for i in range(n):
        cx = i * step + step / 2 + random.uniform(-.08, .08) * step; ww = step * random.uniform(.8, .98); y = base; count = random.randint(*floors)
        cx = min(max(cx, ww / 2 + 12), w - ww / 2 - 12)
        for k in range(count):
            fh = random.uniform(30, 38) * scale; d.rectangle([cx - ww * .42, y - fh, cx + ww * .42, y], fill=body)
            for q in range(-2, 3):
                wx, wy = cx + q * ww * .16, y - fh * .62; a, b = 5 * scale, 11 * scale
                if random.random() < .44:
                    d.rectangle([wx - a, wy, wx + a, wy + b], fill=random.choice(lit)); d.line([wx, wy, wx, wy + b], fill=body); d.line([wx - a, wy + b / 2, wx + a, wy + b / 2], fill=body)
            for q in range(-3, 4): d.line([cx + q * ww * .14, y - fh, cx + q * ww * .14, y], fill=body)
            d.line([cx - ww * .42, y - fh * .1, cx + ww * .42, y - fh * .1], fill=rim); roof(d, cx, y - fh, ww * 1.04, 12 * scale, body, rim); y -= fh + 5 * scale; ww *= random.uniform(.78, .94)
        tops.append((cx, y))
        if random.random() < .4: d.line([cx, y + 8, cx, y - 22 * scale], fill=rim)
    for i in range(0, n - 1):
        if random.random() > strings: continue
        (x0, y0), (x1, y1) = tops[i], tops[i + 1]; y0, y1 = y0 + 34 * scale, y1 + 34 * scale
        for t in range(41):
            u = t / 40; x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u + math.sin(u * math.pi) * 20 * scale; d.point([(x, y)], fill=rim)
            if t % 8 == 4: d.ellipse([x - 3 * scale, y + 1, x + 3 * scale, y + 9 * scale], fill=(168, 40, 40)); d.ellipse([x - 1, y + 3, x + 1, y + 6 * scale], fill=(255, 176, 96))
    im.save('assets/backgrounds/' + name)


def city():
    """Город без солнца: багровое небо, под которым не гаснут окна."""
    seed(71); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]
    im = tones((y / h) ** .8, [(13, 8, 22), (19, 11, 30), (29, 15, 40), (43, 20, 48), (62, 27, 54), (86, 36, 58), (116, 50, 60)])
    n = noise(h, w, 11, 6) * np.clip(1 - np.abs(y - 130) / 150, 0, 1); b = np.tile(BAYER, (h // 4, w // 4))
    im[(n > .5) & ((n - .5) * 5 > b)] = (36, 18, 42); im[(n > .62) & ((n - .62) * 6 > b)] = (56, 26, 50)
    d = np.hypot(x - 660, y - 104)  # затмение: чёрный круг в тусклом кольце
    for rad, col in ((104, (44, 20, 46)), (74, (66, 28, 52)), (52, (104, 40, 54))): im[(d < rad) & ((rad - d) / 24 > b)] = col
    im[d < 36] = (208, 92, 72); im[d < 33] = (9, 6, 16)
    Image.fromarray(im).save('assets/backgrounds/city_sky.png')
    city_layer('city_far.png', 72, (38, 21, 46), (62, 32, 58), [(136, 62, 58), (104, 46, 56)], 330, 80, (3, 6), .72, .3)
    city_layer('city_near.png', 73, (21, 13, 32), (48, 26, 48), [(214, 106, 60), (176, 72, 52), (120, 48, 50)], 330, 160, (2, 5), 1.25, .7)


def city_props():
    seed(75)
    def townhouse(d, im):
        w, h = 160, 128; W1, W2, F, L = (44, 30, 46), (36, 24, 40), (24, 16, 28), (82, 52, 62)
        d.rectangle([8, 14, w - 9, h], fill=W1)
        for x in range(8, w - 8, 5): d.line([x, 14, x, h], fill=W2)
        def window(x0, y0, x1, y1, lit):
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    g = abs(x - (x0 + x1) / 2) / (x1 - x0) + (y - y0) / (y1 - y0) * .5 + BAYER[y % 4, x % 4] * .3
                    im.putpixel((x, y), ([(236, 150, 84), (206, 108, 66), (160, 72, 58)] if lit else [(44, 34, 52), (36, 28, 44), (28, 22, 36)])[min(2, int(g * 2.4))])
            for x in range(x0, x1 + 1, 6): d.line([x, y0, x, y1], fill=F)
            for y in range(y0, y1 + 1, 8): d.line([x0, y, x1, y], fill=F)
            d.rectangle([x0 - 1, y0 - 1, x1 + 1, y1 + 1], outline=L)
        window(20, 28, 56, 50, True); window(66, 28, 94, 50, False); window(104, 28, 140, 50, True)
        window(18, 84, 60, 112, False); window(108, 84, 142, 112, True)
        for y0 in (0, 60):  # черепичные навесы
            d.polygon([(0, y0 + 16), (12, y0 + 4), (w - 13, y0 + 4), (w - 1, y0 + 16)], fill=(62, 34, 50)); d.line([12, y0 + 4, w - 13, y0 + 4], fill=(126, 74, 80)); d.line([0, y0 + 16, w - 1, y0 + 16], fill=(116, 64, 74)); d.line([1, y0 + 17, w - 2, y0 + 17], fill=F)
            for x in range(4, w - 4, 8): d.line([x + (4 if x < w / 2 else -4), y0 + 5, x, y0 + 15], fill=(42, 24, 38))
        d.rectangle([70, 82, 100, h], fill=(15, 10, 20)); d.rectangle([69, 81, 101, 83], fill=L)
        for x, c in ((70, (134, 30, 44)), (81, (150, 36, 48)), (91, (134, 30, 44))): d.polygon([(x, 84), (x + 9, 84), (x + 9, 100 + x % 3), (x, 101)], fill=c)
        d.ellipse([80, 88, 90, 97], outline=(222, 176, 120)); d.rectangle([8, h - 6, w - 9, h], fill=F)
        for x in (8, 62, 104, w - 12): d.rectangle([x, 18, x + 3, h], fill=F); d.line([x, 18, x, h], fill=L)
    prop('townhouse', 160, 128, townhouse)
    im = Image.open('assets/props/townhouse.png'); a = np.array(im); a[..., :3] = (a[..., :3] * np.array([.68, .62, .72])).astype('uint8'); Image.fromarray(a).save('assets/props/townhouse.png')
    def lamp(c):
        c.capsule((12, 6), (12, 70), 1.8, 2.4, WOOD); c.capsule((7, 71), (17, 71), 2, 2, DARKST); c.poly([(2, 8), (12, 1), (22, 8)], REDW); c.poly([(5, 9), (19, 9), (17, 25), (7, 25)], ramp((126, 32, 30), (238, 112, 58), (255, 206, 130)), base=2)
        for y in (13, 18, 22): c.line((6, y), (18, y), (112, 34, 34))
        c.poly([(5, 25), (19, 25), (18, 28), (6, 28)], WOOD)
    part('street_lamp', 24, 72, lamp, 'props', rim=(255, 180, 120))
    def umbrella(c):  # забытый бумажный зонт
        rim = [ang((26, 30), a, 24) for a in range(180, 361, 18)]; c.line((26, 30), (34, 31), (92, 62, 54), width=2)
        c.poly(rim + [(26, 28)], REDW, base=1, folds=[((26, 28), r, 0 if i % 2 else 3) for i, r in enumerate(rim[1:-1])]); c.dot((26, 6), (232, 180, 110), glow=False)
    part('umbrella', 52, 32, umbrella, 'props')
    def stage(d, im):  # кукольный театр
        d.rectangle([2, 10, 93, 71], fill=(42, 24, 38)); d.rectangle([10, 18, 85, 56], fill=(18, 12, 26)); d.ellipse([34, 22, 62, 50], fill=(206, 120, 72)); d.ellipse([38, 26, 58, 46], fill=(238, 166, 96))
        for x in range(4): d.polygon([(10 + x * 5, 18), (15 + x * 5, 18), (12 + x * 3, 56), (10 + x * 2, 56)], fill=((142, 30, 44), (104, 22, 38))[x % 2]); d.polygon([(85 - x * 5, 18), (80 - x * 5, 18), (83 - x * 3, 56), (85 - x * 2, 56)], fill=((142, 30, 44), (104, 22, 38))[x % 2])
        for x, f in ((41, 1), (55, -1)):  # две одинаковые куклы кланяются друг другу
            d.line([x, 18, x, 36], fill=(190, 40, 54)); d.ellipse([x - 2 + f, 36, x + 2 + f, 40], fill=(22, 14, 26)); d.polygon([(x - 3, 41), (x + 3, 41), (x + 4, 53), (x - 4, 53)], fill=(22, 14, 26)); d.line([x, 44, x + 6 * f, 47], fill=(22, 14, 26))
        d.polygon([(0, 10), (8, 1), (87, 1), (95, 10)], fill=(112, 36, 46)); d.line([8, 1, 87, 1], fill=(206, 104, 82)); d.line([0, 10, 95, 10], fill=(232, 180, 110)); d.rectangle([2, 57, 93, 60], fill=(150, 96, 66)); d.line([2, 57, 93, 57], fill=(206, 146, 96))
        for x in (6, 88): d.rectangle([x, 11, x + 2, 71], fill=(84, 48, 52))
    prop('puppet_stage', 96, 72, stage)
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
    def cracked(d, im):  # кладка 16×32 стыкуется по высоте; трещины светятся в игре
        seed(77); tex = blocks(64, [(40, 32, 52), (58, 46, 70), (78, 62, 88), (104, 84, 112)], (16, 12, 24)); im.paste(Image.fromarray(tex[:32, :16]).convert('RGBA'), (0, 0))
    prop('cracked_wall', 16, 32, cracked, 'objects')


# --- Предметы -----------------------------------------------------------------
def prop(name, w, h, fn, folder='props'):
    im = Image.new('RGBA', (w, h)); fn(ImageDraw.Draw(im), im); im.save(f'assets/{folder}/{name}.png')


def part(name, w, h, fn, folder='objects', rim=(140, 160, 220), power=.35):
    c = Canvas(w, h); fn(c); c.finish(rim, power).save(f'assets/{folder}/{name}.png')


STONE, DARKST = ramp((34, 34, 56), (88, 92, 128), (134, 144, 186)), ramp((22, 22, 40), (56, 58, 88), (90, 98, 138))
WOOD, REDW = ramp((44, 28, 36), (112, 76, 64), (162, 116, 88)), ramp((58, 14, 30), (142, 36, 46), (196, 72, 66))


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
    def house(d, im):
        w, h = 192, 80; W1, W2, P, L = (52, 40, 50), (44, 34, 44), (27, 20, 31), (82, 62, 64)
        for y in range(h):
            for x in range(10, w - 10): im.putpixel((x, y), W1 if (x // 6 + (y // 23)) % 3 else W2)
        for x in range(10, w - 10, 6): d.line([x, 0, x, h], fill=(35, 26, 37))
        for y in (22, 45): d.line([10, y, w - 11, y], fill=(35, 26, 37))
        for x in (10, 52, 96, 138, 177): d.rectangle([x, 0, x + 4, h], fill=P); d.line([x, 0, x, h], fill=L)
        d.rectangle([0, 0, w - 1, 4], fill=P); d.line([0, 0, w - 1, 0], fill=L); d.rectangle([10, h - 14, w - 11, h - 11], fill=P); d.line([10, h - 14, w - 11, h - 14], fill=L)
        d.rectangle([58, 14, 94, h - 15], fill=(98, 88, 104))  # сёдзи
        for y in range(14, h - 14):
            for x in range(58, 95):
                if (y - 14) / 52 > BAYER[y % 4, x % 4]: im.putpixel((x, y), (78, 68, 88))
        for x in range(58, 96, 9): d.line([x, 14, x, h - 15], fill=P)
        for y in range(14, h - 14, 12): d.line([58, y, 94, y], fill=P)
        d.polygon([(68, 40), (75, 38), (74, 49), (69, 50)], fill=(18, 14, 26)); d.polygon([(86, 28), (93, 27), (93, 37)], fill=(18, 14, 26))
        d.rectangle([102, 14, 137, h], fill=(13, 10, 21)); d.polygon([(102, 14), (112, 14), (122, h), (102, h)], fill=W2); d.line([112, 14, 122, h], fill=L); d.rectangle([124, 60, 134, 62], fill=(32, 24, 38))
        d.rectangle([146, 18, 172, 44], fill=(13, 10, 21)); d.rectangle([145, 17, 173, 18], fill=L)
        for y, t in ((24, -2), (34, 3)): d.line([143, y, 175, y + t], fill=L, width=3); d.line([143, y + 2, 175, y + t + 2], fill=P)
        d.rectangle([16, 20, 46, 50], fill=(84, 30, 40)); d.line([16, 20, 46, 20], fill=(134, 50, 54)); [d.line([x, 24, x, 50 - (x * 7 % 11)], fill=(58, 20, 32)) for x in range(18, 46, 5)]; d.ellipse([25, 28, 37, 40], outline=(170, 130, 96))
        d.polygon([(16, 51), (22, 46), (27, 51), (34, 45), (40, 51), (47, 47), (47, 52), (16, 52)], fill=(44, 34, 44))
    prop('house', 192, 80, house)
    # Дом темнее бойцов: иначе враги сливаются со стеной.
    im = Image.open('assets/props/house.png'); a = np.array(im); a[..., :3] = (a[..., :3] * np.array([.62, .62, .74])).astype('uint8'); Image.fromarray(a).save('assets/props/house.png')
    def dead_tree(d, im):
        random.seed(6)
        def br(x, y, l, a, w, k=0):
            if k > 6 or l < 4: return
            e = (x + math.cos(a) * l, y + math.sin(a) * l); d.line([x, y, *e], fill=(36, 30, 46), width=max(1, int(w)))
            if w >= 2: d.line([x + w * .3, y, e[0] + w * .3, e[1]], fill=(78, 70, 96))
            for s in (-1, 1):
                if k == 0 or random.random() < .9: br(*e, l * random.uniform(.62, .82), a + s * random.uniform(.25, .7), w * .62, k + 1)
        d.polygon([(48, 112), (56, 98), (68, 98), (78, 112)], fill=(36, 30, 46)); br(62, 106, 30, -1.66, 10)
    prop('dead_tree', 128, 112, dead_tree)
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
        clay = ramp((52, 32, 40), (128, 82, 72), (182, 128, 102))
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
    def bamboo(d, im):
        for x, ln, col in ((10, 0, (34, 48, 62)), (24, 10, (44, 64, 74)), (38, 4, (30, 42, 56)), (50, 16, (52, 76, 82))):
            b = random.uniform(-.04, .04)
            for y in range(111, ln, -1):
                xx = x + (111 - y) * b; d.line([xx, y, xx + 3, y], fill=col); im.putpixel((int(xx) + 3, y), tuple(min(255, v + 26) for v in col))
                if y % 16 == x % 16: d.line([xx - 1, y, xx + 4, y], fill=(18, 26, 38))
            for _ in range(9):
                y = random.randint(ln + 2, 70); xx = x + (111 - y) * b; s = random.choice([-1, 1]); d.line([xx + 2, y, xx + 2 + s * random.randint(5, 10), y + random.randint(2, 7)], fill=random.choice([(44, 70, 76), (66, 98, 96), (34, 52, 62)]), width=1)
    prop('bamboo', 64, 112, bamboo)


def forest_props():
    seed(61)
    def sakura(d, im):
        ends = []
        def br(x, y, l, a, w, k=0):
            if k > 5 or l < 4: ends.append((x, y)); return
            e = (x + math.cos(a) * l, y + math.sin(a) * l); d.line([x, y, *e], fill=(44, 32, 48), width=max(1, int(w)))
            if w >= 2: d.line([x + w * .3, y, e[0] + w * .3, e[1]], fill=(92, 74, 96))
            for s in (-1, 1): br(*e, l * random.uniform(.66, .84), a + s * random.uniform(.3, .75), w * .62, k + 1)
        d.polygon([(62, 128), (70, 112), (84, 112), (94, 128)], fill=(44, 32, 48)); br(76, 118, 32, -1.62, 11)
        for shade, dy, n in (((96, 46, 84), 3, 5), ((160, 84, 122), 0, 5), ((222, 146, 172), -2, 3), ((250, 206, 214), -4, 1)):
            for x, y in ends:
                for _ in range(n):
                    px, py = x + random.gauss(0, 7), y + random.gauss(0, 5) + dy; r = random.randint(1, 3); d.ellipse([px - r, py - r, px + r, py + r * .7], fill=shade)
    prop('sakura', 160, 128, sakura)
    def fox(c):
        c.poly([(4, 40), (28, 40), (30, 47), (2, 47)], DARKST); c.poly([(9, 40), (10, 26), (16, 18), (22, 22), (25, 40)], STONE, folds=[((17, 24), (14, 38), 0)])
        c.capsule((8, 38), (4, 24), 2.2, 3.0, STONE); c.ellipse((20, 15), 5.0, 4.6, STONE); c.poly([(22, 14), (30, 17), (22, 19)], STONE)
        for x in (16, 21): c.poly([(x - 2, 12), (x, 4), (x + 2.4, 11)], STONE)
        c.line((20, 14), (23, 15), (255, 90, 80), glow=True); c.poly([(13, 22), (24, 21), (24, 26), (13, 27)], REDW)
    part('fox_statue', 32, 48, fox, 'props')
    def bell(c):  # расколотый храмовый колокол на земле
        bronze = ramp((30, 44, 48), (74, 100, 92), (134, 164, 140))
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
        c.line((2, 9), (15, 8), (150, 34, 48), width=3, sep=True); c.line((16, 5), (16, 11), (214, 176, 100)); c.line((17, 8), (46, 4), (232, 248, 255)); c.line((17, 9), (45, 5), (120, 184, 236))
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
    def door(d, im):  # доски 8 px, стыкуются по длине
        for x in range(16):
            c = (24, 15, 24) if x % 8 == 0 else (112, 76, 64) if x % 8 == 1 else (78, 51, 50) if x % 8 < 6 else (62, 40, 43)
            d.line([x, 0, x, 15], fill=c)
        for x, y in ((3, 4), (12, 9), (5, 12), (11, 2)): d.line([x, y, x, y + 3], fill=(54, 34, 40))
    prop('door_planks', 16, 16, door, 'objects')
    part('door_seal', 14, 14, lambda c: (c.ellipse((7, 7), 5.4, 5.4, REDW), c.ellipse((7, 7), 2.4, 2.4, ramp((150, 110, 60), (236, 196, 120)))), rim=(230, 150, 130))


def weapon_objects():
    HI, LO, GOLD, WRAP = (232, 248, 255), (110, 172, 226), (196, 154, 84), (96, 32, 46)
    def blade(c, x0, x1, y, wide=1, grip=8):
        c.line((x0, y), (x0 + grip, y), WRAP, width=2, sep=True); c.line((x0 + grip, y - 2), (x0 + grip, y + 2), GOLD)
        for i in range(wide): c.line((x0 + grip + 1, y + 1 + i), (x1 - 1 - i, y - 1 + i), LO, glow=True)
        c.line((x0 + grip + 1, y), (x1, y - 2), HI, glow=True)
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
    def scroll(found):
        def fn(d, im):
            wood, dark = (112, 72, 62), (54, 34, 42)
            paper, edge = ((206, 200, 196), (150, 140, 150)) if found else ((58, 54, 74), (42, 38, 56))
            d.line([18, 0, 8, 5], fill=dark); d.line([18, 0, 28, 5], fill=dark)
            d.rectangle([4, 6, 31, 53], fill=(74, 38, 54) if found else (36, 28, 42)); d.rectangle([5, 9, 30, 48], fill=edge); d.rectangle([6, 9, 29, 47], fill=paper)
            for y in (5, 53): d.rectangle([1, y, 34, y + 2], fill=wood); d.line([1, y + 2, 34, y + 2], fill=dark); d.point([(1, y), (34, y)], fill=(214, 176, 100))
            if not found:
                for x, y in ((12, 20), (22, 30), (15, 38)): d.line([x, y, x + 4, y + 3], fill=edge)
        return fn
    prop('memory_scroll', 36, 58, scroll(True), 'objects'); prop('memory_scroll_empty', 36, 58, scroll(False), 'objects')


def crystal(d, x, y, h, w, lean, cols):
    """Призма, растущая вверх (h < 0 — вниз). cols: тень, тело, грань, кромка."""
    s = 1 if h > 0 else -1; t = (x + lean, y - h); n = y - h + s * w * 1.6
    d.polygon([(x - w, y), (x - w + lean * .8, n), t, (x + w + lean * .8, n), (x + w, y)], fill=cols[1])
    d.polygon([(x - w, y), (x - w + lean * .8, n), t, (x - w * .2 + lean * .8, n), (x - w * .2, y)], fill=cols[0])
    d.line([x - w * .2, y, x - w * .2 + lean * .8, n, t[0], t[1]], fill=cols[2]); d.line([x + w, y, x + w + lean * .8, n, t[0], t[1]], fill=cols[3])


VIOLET = [(58, 42, 128), (104, 82, 206), (164, 144, 250), (206, 196, 255)]


def mines():
    """Шахты: жилы света в темноте, крепь, цепи и канаты."""
    seed(81); s = 512
    n = noise(s, s, 20, 1.3) * .6 + noise(s, s, 7, 1.4) * .4; gy = np.roll(n, 1, 0) - n
    im = tones(np.clip((n - .14) * 1.02 + gy * 3.2, 0, 1), [(12, 9, 23), (17, 13, 31), (23, 18, 41), (31, 25, 54), (42, 34, 70), (56, 47, 94)], .8)
    v = np.abs(noise(s, s, 26, 1.2) - .5); b = np.tile(BAYER, (128, 128))  # жилы
    m = np.clip((noise(s, s, 14) - .56) * 5, 0, 1)  # свет пробивается местами
    im[(v < .03) & (v * 16 < b * m)] = (46, 36, 88); im[(v < .011) & (v * 40 < b * m)] = (78, 62, 146)
    Image.fromarray(im).save('assets/backgrounds/mines_far.png')
    seed(83); w, h = 720, 512; img = Image.new('RGBA', (w, h)); d = ImageDraw.Draw(img); col, rim, dk = (22, 16, 32), (50, 38, 62), (13, 10, 22)
    for x in (60, 236, 470, 652):  # крепь
        d.rectangle([x, 0, x + 15, h], fill=col); d.line([x + 15, 0, x + 15, h], fill=rim); d.line([x, 0, x, h], fill=dk)
        for y in range(random.randint(0, 40), h, 57): d.line([x + 2, y, x + 12, y + 3], fill=dk)
    for y in (112, 368):
        d.rectangle([60, y, 251, y + 13], fill=col); d.line([60, y, 251, y], fill=rim); d.line([60, y + 13, 251, y + 13], fill=dk)
        for x, t in ((75, 1), (236, -1)): d.polygon([(x, y + 13), (x + t * 34, y + 13), (x, y + 50)], fill=col); d.line([x + t * 34, y + 13, x, y + 50], fill=rim)
    d.rectangle([470, 240, 667, 253], fill=col); d.line([470, 240, 667, 240], fill=rim)
    for x in (330, 392, 566):
        for y in range(0, h, 8): d.ellipse([x - 1, y, x + 2, y + 6], outline=(40, 32, 58))
    dim = [(24, 18, 52), (38, 29, 80), (62, 50, 122), (84, 70, 152)]
    for x, y, k in ((160, 512, 150), (190, 512, 100), (128, 512, 84), (560, 512, 170), (600, 512, 110), (528, 512, 90), (420, 0, -130), (446, 0, -84), (300, 0, -70), (700, 0, -110)): crystal(d, x, y, k, abs(k) * .13, random.randint(-20, 20), dim)
    img.save('assets/backgrounds/mines_near.png')


def mines_props():
    seed(85); IRON = ramp((34, 34, 50), (92, 94, 122), (150, 154, 188)); CR = ramp((58, 42, 128), (124, 102, 226), (210, 200, 255))
    def cart(c):
        for x in (14, 38): c.ellipse((x, 32), 5, 5, IRON); c.ellipse((x, 32), 2, 2, DARKST, sep=False)
        for x, y, r in ((14, 9, 5), (24, 7, 6), (35, 9, 5)): c.poly([(x - r, y + 4), (x - r * .4, y - r), (x + r * .6, y - r * .8), (x + r, y + 4)], CR, base=2)
        c.poly([(3, 10), (49, 10), (44, 29), (8, 29)], WOOD, folds=[((5, 16), (47, 16), 0), ((7, 23), (45, 23), 0)])
        for a, b in (((3, 10), (49, 10)), ((8, 29), (44, 29))): c.capsule(a, b, 1.5, 1.5, IRON)
    part('mine_cart', 52, 38, cart, 'props')
    def timber(d, im):
        W, L, D = (58, 42, 48), (112, 82, 72), (34, 24, 34)
        for x in (6, 78): d.rectangle([x, 12, x + 11, 95], fill=W); d.line([x + 11, 12, x + 11, 95], fill=L); d.line([x, 12, x, 95], fill=D); [d.line([x + 3, y, x + 8, y + 2], fill=D) for y in range(24, 92, 13)]
        d.rectangle([0, 2, 95, 13], fill=W); d.line([0, 2, 95, 2], fill=L); d.line([0, 13, 95, 13], fill=D)
        for x, t in ((18, 1), (77, -1)): d.polygon([(x, 14), (x + t * 16, 14), (x, 32)], fill=W); d.line([x + t * 16, 14, x, 32], fill=L)
    prop('timber', 96, 96, timber)
    prop('crystal_cluster', 64, 56, lambda d, im: [crystal(d, x, 55, k, w, l, [(38, 29, 86), (68, 54, 140), (110, 94, 184), (146, 132, 214)]) for x, k, w, l in ((14, 24, 5, -8), (50, 28, 5, 9), (24, 40, 7, -5), (41, 38, 6, 6), (32, 52, 8, 1), (20, 14, 4, -7), (46, 15, 4, 6))])
    def anvil(c):
        c.poly([(12, 30), (28, 30), (32, 39), (8, 39)], WOOD); c.poly([(15, 20), (25, 20), (28, 30), (12, 30)], IRON, base=1); c.poly([(1, 10), (10, 8), (39, 8), (39, 15), (27, 21), (13, 21), (9, 15)], IRON, base=1); c.line((10, 9), (38, 9), (196, 200, 226))
        c.line((12, 6), (33, 6), (255, 150, 70), width=2, glow=True)
    part('anvil', 40, 40, anvil, 'props')
    def furnace(d, im):
        for r in range(14):
            for k in range(6):
                x0, y0 = 4 + k * 15 - (r % 2) * 7, 12 + r * 6; x1 = min(x0 + 13, 91 - (13 - r) // 3); x0 = max(x0, 4 + (13 - r) // 3)
                if x1 > x0: d.rectangle([x0, y0, x1, y0 + 4], fill=random.choice([(56, 44, 58), (68, 52, 64), (48, 38, 54)])); d.line([x0, y0, x1, y0], fill=(98, 76, 84))
        d.rectangle([0, 6, 95, 12], fill=(74, 56, 66)); d.line([0, 6, 95, 6], fill=(140, 106, 104)); d.pieslice([24, 36, 72, 96], 180, 360, fill=(20, 12, 20)); d.rectangle([24, 66, 72, 95], fill=(20, 12, 20))
        for y in range(44, 96):
            for x in range(28, 69):
                g = (y - 44) / 52 - abs(x - 48) / 34 + BAYER[y % 4, x % 4] * .4 + math.sin(x * .8) * .12
                if g > .12: im.putpixel((x, y), [(120, 30, 34), (206, 74, 40), (250, 144, 62), (255, 220, 140)][min(3, int(g * 3.6))])
        for x in range(26, 72, 8): d.line([x, 60, x, 95], fill=(30, 24, 36), width=2)
    prop('furnace', 96, 96, furnace)
    def lift(d, im):
        d.rectangle([0, 0, 63, 9], fill=(82, 60, 58)); d.line([0, 0, 63, 0], fill=(190, 150, 112)); d.line([0, 1, 63, 1], fill=(134, 100, 82)); d.rectangle([0, 8, 63, 10], fill=(44, 42, 60)); d.line([0, 8, 63, 8], fill=(104, 106, 136))
        for x in range(9, 64, 11): d.line([x, 1, x, 7], fill=(46, 32, 40))
        for x in (0, 58): d.rectangle([x, 0, x + 5, 10], fill=(70, 72, 98)); d.line([x, 0, x + 5, 0], fill=(168, 172, 204)); d.point([(x + 2, 5)], fill=(210, 214, 236))
    prop('lift', 64, 11, lift, 'objects')
    def emitter(d, im):
        d.rectangle([4, 0, 27, 4], fill=(56, 54, 76)); d.line([4, 4, 27, 4], fill=(116, 118, 150))
        for x, k, w, l in ((9, -10, 3, -3), (23, -11, 3, 3), (16, -18, 5, 0)): crystal(d, x, 4, k, w, l, [(130, 116, 210), (196, 186, 255), (240, 236, 255), (255, 255, 255)])
    prop('light_crystal', 32, 24, emitter, 'objects')
    prop('falling_crystal', 20, 40, lambda d, im: [crystal(d, x, 0, k, w, l, VIOLET) for x, k, w, l in ((5, -18, 3, -1), (15, -20, 3, 1), (10, -39, 6, 0))], 'objects')


def snow():
    """Гора: холодное небо, пики и монастырь на уступах."""
    seed(91); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]; b = np.tile(BAYER, (h // 4, w // 4))
    im = tones((y / h) ** .85, [(12, 16, 36), (17, 24, 50), (25, 36, 68), (38, 54, 90), (58, 80, 116), (88, 114, 146), (126, 152, 178)])
    d = np.hypot(x - 250, y - 90)
    for rad, col in ((130, (24, 34, 66)), (92, (36, 50, 86)), (60, (58, 78, 118))): im[(d < rad) & ((rad - d) / 28 > b)] = col
    n = noise(h, w, 14, 5) * np.clip(1 - np.abs(y - 210) / 170, 0, 1); im[(n > .5) & ((n - .5) * 4 > b)] = (76, 98, 132); im[(n > .64) & ((n - .64) * 5 > b)] = (104, 130, 162)
    im[d < 30] = (222, 236, 246); im[(d < 30) & (np.hypot(x - 257, y - 95) > 29)] = (250, 254, 255)
    for _ in range(120):
        sx, sy = random.randrange(w), random.randrange(180)
        if d[sy, sx] > 70: im[sy, sx] = random.choice([(110, 130, 170), (200, 220, 244)])
    Image.fromarray(im).save('assets/backgrounds/snow_sky.png')
    for name, sd, base, amp, top, bot, cap, lit in (('snow_far.png', 92, 130, 74, (50, 68, 108), (96, 122, 156), (176, 200, 226), 0), ('snow_near.png', 95, 170, 96, (24, 32, 58), (44, 60, 92), (120, 148, 184), 1)):
        seed(sd); H = 420; xs = np.arange(w); ridge = np.full(w, float(base))
        for k, a in ((3, .5), (5, .34), (9, .16), (17, .07), (41, .03)): p = random.random(); u = (xs / w * k + p) % 1; ridge += (np.abs(u - .5) * 4 - 1) * amp * a
        yy = np.arange(H)[:, None]; mask = yy > ridge; out = shade_layer(mask, top, bot, base, 400)
        slope = np.roll(ridge, -3) - ridge; cut = ridge + 18 + 15 * noise(1, w, 6)[0] + 10 * np.abs((xs / 13.0) % 2 - 1); lit_side = slope > 0
        s1 = mask & (yy < cut); out[s1, :3] = cap; out[s1 & ~np.broadcast_to(lit_side, s1.shape), :3] = tuple(int(c * .72) for c in cap)
        for _ in range(26):  # расщелины
            cx = random.randrange(w); cy = int(ridge[cx]) + random.randint(20, 90); l = random.randint(14, 50); s2 = random.choice([-1, 1])
            for q in range(l):
                xx = (cx + int(q * .5) * s2) % w
                if cy + q < H and mask[cy + q, xx]: out[cy + q, xx, :3] = tuple(int(c * .74) for c in top)
        img = Image.fromarray(out)
        if lit:
            dr = ImageDraw.Draw(img)
            for cx, sc in ((180, 1.1), (520, .8), (800, 1.25)):
                gy = int(max(ridge[cx - 30:cx + 30])) + 8; ww = 78 * sc; yt = gy
                for q in range(3):
                    ht = 22 * sc; dr.rectangle([cx - ww * .36, yt - ht, cx + ww * .36, yt + (40 if q == 0 else 0)], fill=(20, 24, 46))
                    for wx in (-.2, 0, .2):
                        if (q + int(wx * 10)) % 2 == 0: dr.rectangle([cx + wx * ww - 2, yt - ht * .6, cx + wx * ww + 2, yt - ht * .6 + 6], fill=(226, 158, 92))
                    roof(dr, cx, yt - ht, ww, 12 * sc, (26, 32, 58), (190, 212, 234)); yt -= ht + 6 * sc; ww *= .74
                dr.line([cx, yt + 4, cx, yt - 16 * sc], fill=(190, 212, 234))
        img.save('assets/backgrounds/' + name)


def snow_props():
    seed(97); ICE = ramp((60, 90, 142), (146, 194, 232), (232, 250, 255)); ST = ramp((40, 50, 78), (104, 122, 156), (176, 196, 222)); SN = ramp((150, 176, 210), (224, 238, 250), (255, 255, 255))
    def pine(d, im):
        d.rectangle([37, 96, 42, 127], fill=(46, 40, 58)); d.line([42, 96, 42, 127], fill=(84, 78, 104))
        for i in range(6):
            y = 18 + i * 15; w = 12 + i * 5
            d.polygon([(40, y - 16), (40 - w, y + 9), (40 - w * .5, y + 6), (40, y + 11), (40 + w * .5, y + 6), (40 + w, y + 9)], fill=(24, 44, 62)); d.line([40 - w, y + 9, 40, y - 16, 40 + w, y + 9], fill=(38, 66, 84))
            d.polygon([(40, y - 16), (40 - w * .8, y + 4), (40 - w * .34, y + 1), (40, y + 3), (40 + w * .3, y - 1), (40 + w * .62, y + 1)], fill=(196, 216, 236)); d.line([40, y - 16, 40 - w * .8, y + 4], fill=(248, 252, 255))
    prop('snow_pine', 80, 128, pine)
    def jizo(c):
        c.poly([(5, 44), (27, 44), (25, 22), (7, 22)], ST, base=1, folds=[((16, 24), (16, 43), 0)]); c.ellipse((16, 14), 7.4, 8, ST); c.poly([(7, 23), (25, 23), (23, 33), (9, 33)], RED_)
        for x in (13, 19): c.line((x - 1.5, 14), (x + 1.5, 14), (36, 40, 62))
        c.ellipse((16, 6), 7.6, 3.6, SN); c.capsule((4, 45), (28, 45), 2.6, 2.6, SN)
    RED_ = ramp((74, 14, 34), (166, 40, 54), (220, 84, 80)); part('snow_jizo', 32, 48, jizo, 'props', rim=(200, 226, 255))
    def frozen(d, im):  # монах, вмёрзший в глыбу
        d.polygon([(6, 71), (2, 40), (10, 14), (24, 2), (38, 8), (46, 30), (44, 71)], fill=(84, 128, 184)); d.polygon([(10, 71), (8, 42), (14, 18), (24, 8), (30, 71)], fill=(104, 154, 206))
        d.ellipse([18, 16, 29, 28], fill=(48, 62, 100)); d.polygon([(12, 70), (15, 32), (24, 27), (33, 32), (36, 70)], fill=(52, 62, 98)); d.polygon([(18, 40), (30, 40), (24, 48)], fill=(74, 90, 130))
        d.line([(2, 40), (10, 14), (24, 2), (38, 8), (46, 30)], fill=(236, 250, 255)); d.line([(10, 14), (14, 44), (8, 70)], fill=(170, 214, 244)); d.line([(38, 8), (34, 34), (42, 60)], fill=(150, 198, 236)); d.line([(24, 2), (26, 14)], fill=(214, 240, 255)); d.rectangle([4, 69, 45, 71], fill=(226, 240, 250))
    prop('frozen_monk', 48, 72, frozen)
    def flags(d, im):  # молитвенные флажки
        d.line([3, 6, 3, 63], fill=(92, 76, 84), width=2); d.line([92, 6, 92, 63], fill=(92, 76, 84), width=2)
        for i in range(90): y = 8 + math.sin(i / 89 * math.pi) * 16; d.point([(3 + i, y)], fill=(170, 176, 200))
        for i, c in enumerate(((62, 92, 160), (210, 220, 236), (172, 52, 60), (70, 124, 104), (206, 164, 84), (62, 92, 160), (210, 220, 236))): x = 8 + i * 12; y = 9 + math.sin((x - 3) / 89 * math.pi) * 16; d.polygon([(x, y), (x + 8, y + 1), (x + 10, y + 12), (x + 5, y + 10), (x + 2, y + 13)], fill=c); d.line([x, y, x + 2, y + 12], fill=tuple(int(v * .7) for v in c))
    prop('prayer_flags', 96, 64, flags)
    def ledge(d, im):
        d.rectangle([0, 0, 47, 6], fill=(124, 176, 222)); d.line([0, 0, 47, 0], fill=(248, 254, 255)); d.line([0, 1, 47, 1], fill=(200, 232, 250))
        for x in range(2, 47, 5): h = 3 + (x * 7) % 6; d.polygon([(x - 2, 6), (x, 6 + h), (x + 2, 6)], fill=(108, 160, 212)); d.point([(x, 5 + h)], fill=(232, 248, 255))
        for x in (11, 29, 38): d.line([x, 1, x + 3, 6], fill=(82, 126, 184))
    prop('ice_ledge', 48, 16, ledge, 'objects')


def empire():
    """Империя: красная луна и чёрный дворец, который уходит выше кадра."""
    seed(101); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]; b = np.tile(BAYER, (h // 4, w // 4))
    im = tones((y / h) ** .9, [(9, 6, 16), (14, 8, 24), (24, 11, 34), (40, 15, 42), (64, 22, 48), (94, 32, 50), (128, 46, 52)])
    d = np.hypot(x - 520, y - 128)
    for rad, col in ((210, (30, 11, 34)), (164, (50, 16, 40)), (126, (78, 22, 44)), (98, (112, 32, 48))): im[(d < rad) & ((rad - d) / 34 > b)] = col
    n = noise(h, w, 9); moon = d < 72; im[moon] = (206, 58, 58); im[moon & (n > .55)] = (176, 42, 52); im[moon & (n > .76)] = (140, 30, 46); im[moon & (np.hypot(x - 510, y - 119) > 70)] = (120, 26, 44); im[moon & (np.hypot(x - 531, y - 138) > 72)] = (240, 112, 88)
    c = noise(h, w, 10, 7) * np.clip(1 - np.abs(y - 170) / 130, 0, 1); im[(c > .54) & ((c - .54) * 6 > b)] = (26, 10, 30)
    Image.fromarray(im).save('assets/backgrounds/empire_sky.png')
    for name, sd, body, rim, lit, base, count, sc in (('empire_far.png', 102, (34, 14, 38), (78, 30, 52), None, 330, 6, 1.0), ('empire_near.png', 104, (15, 9, 24), (70, 28, 44), (232, 132, 72), 380, 4, 1.7)):
        seed(sd); H = 420; img = Image.new('RGBA', (w, H)); dr = ImageDraw.Draw(img); dr.rectangle([0, base, w, H], fill=body); st = w / count
        for i in range(count):
            cx = i * st + st / 2; lv = random.randint(3, 5) if i % 2 == 0 else 2; ww = st * (.72 if i % 2 == 0 else .92); yy = base; ww = min(ww, st - 16)
            for q in range(lv):
                ht = random.uniform(30, 36) * sc; dr.rectangle([cx - ww * .4, yy - ht, cx + ww * .4, yy], fill=body)
                for t in range(-3, 4): px = cx + t * ww * .12; dr.line([px, yy - ht, px, yy], fill=rim if t in (-3, 3) else body)
                if lit:
                    for t in range(-2, 3):
                        if random.random() < .4: px = cx + t * ww * .14; dr.rectangle([px - 5, yy - ht * .66, px + 5, yy - ht * .3], fill=lit if random.random() < .6 else (170, 70, 56)); dr.line([px, yy - ht * .66, px, yy - ht * .3], fill=body)
                roof(dr, cx, yy - ht, ww, 14 * sc, body, rim); yy -= ht + 6 * sc; ww *= .78
            dr.line([cx, yy + 6, cx, yy - 26 * sc], fill=rim, width=max(1, int(sc))); [dr.line([cx - 4 * sc, yy - (6 + z * 5) * sc, cx + 4 * sc, yy - (6 + z * 5) * sc], fill=rim) for z in range(3)]
        img.save('assets/backgrounds/' + name)
    seed(107); W2, H2 = 384, 256; img = Image.new('RGB', (W2, H2), (17, 11, 24)); dr = ImageDraw.Draw(img)  # стена внутри дворца
    for px in (0, 128, 256):
        for yy in range(20, 236):
            for xx in range(px + 18, px + 124):
                g = (yy - 20) / 216 * 1.2 + BAYER[yy % 4, xx % 4] * .35 + abs(xx - px - 71) / 200; img.putpixel((xx, yy), [(52, 30, 46), (42, 24, 40), (33, 19, 34), (25, 15, 29)][min(3, int(g * 2.2))])
        for yy in range(20, 236, 36): dr.line([px + 18, yy, px + 123, yy], fill=(20, 12, 26)); dr.line([px + 18, yy + 1, px + 123, yy + 1], fill=(66, 38, 52))
        for xx in range(px + 18, px + 124, 26): dr.line([xx, 20, xx, 235], fill=(20, 12, 26))
        dr.rectangle([px, 0, px + 14, 255], fill=(78, 22, 36)); dr.line([px + 2, 0, px + 2, 255], fill=(128, 42, 50)); dr.line([px + 13, 0, px + 13, 255], fill=(38, 12, 24)); dr.line([px + 15, 0, px + 15, 255], fill=(10, 6, 16))
        for yy in (30, 220): dr.rectangle([px, yy, px + 14, yy + 7], fill=(170, 118, 62)); dr.line([px, yy, px + 14, yy], fill=(232, 182, 100))
    for px in (64, 320):  # печать императора: солнце, закрытое тенью
        for k in range(12): a = k * math.pi / 6; dr.line([px + math.cos(a) * 17, 120 + math.sin(a) * 17, px + math.cos(a) * 24, 120 + math.sin(a) * 24], fill=(150, 100, 58), width=2)
        dr.ellipse([px - 14, 106, px + 14, 134], outline=(176, 122, 66), width=2); dr.ellipse([px - 9, 109, px + 13, 131], fill=(12, 7, 18))
    dr.rectangle([0, 8, 383, 18], fill=(64, 20, 34)); dr.line([0, 8, 383, 8], fill=(190, 134, 74)); dr.rectangle([0, 238, 383, 246], fill=(56, 18, 32)); dr.line([0, 238, 383, 238], fill=(150, 100, 60))
    img.save('assets/backgrounds/palace.png')


def empire_props():
    seed(109); GOLD = ramp((104, 68, 36), (216, 166, 84), (255, 228, 146)); LAC = ramp((44, 10, 24), (128, 28, 44), (190, 62, 62)); DK = ramp((18, 12, 28), (54, 40, 68), (104, 84, 124))
    def throne(c):
        c.poly([(16, 95), (80, 95), (74, 78), (22, 78)], LAC); c.poly([(8, 95), (88, 95), (88, 90), (8, 90)], GOLD); c.poly([(24, 78), (72, 78), (70, 20), (48, 6), (26, 20)], DK, base=1); c.poly([(30, 74), (66, 74), (64, 26), (48, 15), (32, 26)], LAC, base=1)
        for a in range(-80, 81, 20): p = ang((48, 26), a - 90, 14); c.line(p, ang(p, a - 90, 10), GOLD[2], width=2, sep=True)
        c.ellipse((48, 34), 9, 9, GOLD); c.ellipse((50, 33), 7, 7, [(12, 8, 18)] * 4)
        for x in (20, 76): c.capsule((x, 78), (x, 56), 3, 3, GOLD); c.ellipse((x, 54), 4.4, 4, GOLD)
        c.capsule((22, 68), (74, 68), 3, 3, DK)
    part('throne', 96, 96, throne, 'props', rim=(255, 150, 140))
    def screen(d, im):
        for i in range(4):
            x = i * 24; d.rectangle([x, 4, x + 22, 63], fill=(150, 104, 58) if i % 2 else (174, 124, 70)); d.rectangle([x, 4, x + 22, 63], outline=(50, 18, 32))
        d.ellipse([54, 10, 80, 36], fill=(176, 36, 48)); d.line([4, 62, 30, 26, 52, 40, 92, 60], fill=(44, 26, 44), width=3)
        for x, y in ((28, 28), (40, 36), (18, 44)): d.ellipse([x - 7, y - 4, x + 7, y + 3], fill=(52, 34, 54)); d.line([x - 5, y - 4, x + 4, y - 4], fill=(96, 70, 84))
        for x in (23, 47, 71): d.line([x, 4, x, 63], fill=(30, 12, 26), width=2)
    prop('gold_screen', 96, 64, screen)
    def brazier(c):
        for a in (7, 25): c.line((16, 30), (a, 47), DK[2], width=2, sep=True)
        c.poly([(3, 20), (29, 20), (24, 33), (8, 33)], GOLD, base=1); c.capsule((3, 20), (29, 20), 2, 2, GOLD)
        for x, h, col in ((9, 10, (206, 44, 52)), (16, 17, (240, 84, 58)), (23, 11, (206, 44, 52)), (16, 9, (255, 196, 120))): c.poly([(x - 4, 20), (x, 20 - h), (x + 4, 20)], [col] * 4, sep=False)
    part('brazier', 32, 48, brazier, 'props', rim=(255, 160, 110))
    def pillar(d, im):
        d.rectangle([8, 8, 23, 127], fill=(104, 28, 42)); d.line([11, 8, 11, 127], fill=(164, 56, 60), width=2); d.line([22, 8, 22, 127], fill=(48, 14, 28), width=2); d.polygon([(8, 8), (23, 8), (23, 20), (18, 15), (13, 22), (8, 14)], fill=(0, 0, 0, 0))
        for y in (30, 116): d.rectangle([6, y, 25, y + 7], fill=(188, 136, 72)); d.line([6, y, 25, y], fill=(250, 210, 128)); d.line([6, y + 7, 25, y + 7], fill=(96, 62, 40))
    prop('broken_pillar', 32, 128, pillar)
    def seal(c):  # алтарь выбора: клинок в круге
        c.poly([(6, 63), (42, 63), (36, 50), (12, 50)], DK); c.capsule((10, 50), (38, 50), 2, 2, GOLD); c.line((24, 50), (24, 8), (240, 246, 255), width=2, glow=True); c.line((26, 48), (26, 12), (120, 170, 226), glow=True); c.capsule((18, 44), (30, 44), 1.4, 1.4, GOLD)
    part('choice_blade', 48, 64, seal, 'objects', rim=(160, 200, 255))


def last_heart():
    """Сердце клинков без луны и цвета: серая пустота и поле мечей."""
    seed(131); w, h = 960, 400; y, x = np.mgrid[0:h, 0:w]; b = np.tile(BAYER, (h // 4, w // 4))
    im = tones(np.clip(y / 250, 0, 1) ** 1.2, [(10, 10, 13), (17, 17, 21), (28, 28, 34), (44, 44, 51), (66, 66, 74), (94, 94, 102), (126, 126, 134)])
    d = np.hypot(x - 520, y - 128); ring = np.abs(d - 73); im[(ring < 2.4) & (noise(h, w, 9) > .38)] = (104, 104, 112); im[d < 70] = (10, 10, 13)  # место, где была луна
    c = noise(h, w, 10, 7) * np.clip(1 - np.abs(y - 150) / 100, 0, 1); im[(c > .54) & ((c - .54) * 6 > b)] = (24, 24, 29)
    Image.fromarray(im).save('assets/backgrounds/last_heart_sky.png')
    for name, sd, col, rim, base, count, size in (('last_heart_far.png', 132, (82, 82, 90), (138, 138, 148), 226, 90, 26), ('last_heart_near.png', 133, (56, 56, 63), (112, 112, 122), 262, 34, 50)):
        seed(sd); H = 420; img = Image.new('RGBA', (w, H)); dr = ImageDraw.Draw(img)
        ground = [base + math.sin(q / w * math.tau * 3) * 8 + math.sin(q / w * math.tau * 7) * 4 for q in range(w)]
        for i in range(count):
            q = int((i + random.uniform(.1, .9)) * w / count) % w; gy = ground[q] + 4; ln = size * random.uniform(.7, 1.25); lean = random.uniform(-.3, .3); t = size / 26
            for off in (-w, 0, w):
                p = lambda k, s=0: (q + off + lean * ln * k + s, gy - ln * k)
                dr.line([p(0), p(.72)], fill=col, width=max(1, int(1.6 * t))); dr.line([p(.05, t), p(.7, t)], fill=rim)
                dr.line([p(.72, -3 * t), p(.72, 3 * t)], fill=rim, width=max(1, int(t))); dr.line([p(.72), p(1)], fill=col, width=max(2, int(2 * t)))
        for q in range(w): dr.line([q, ground[q], q, H], fill=col); dr.point((q, ground[q]), fill=rim)
        img.save('assets/backgrounds/' + name)

    seed(109); GOLD = ramp((104, 68, 36), (216, 166, 84), (255, 228, 146)); LAC = ramp((44, 10, 24), (128, 28, 44), (190, 62, 62)); DK = ramp((18, 12, 28), (54, 40, 68), (104, 84, 124))
    base = lambda c: (c.poly([(6, 63), (42, 63), (36, 50), (12, 50)], DK), c.capsule((10, 50), (38, 50), 2, 2, GOLD))
    def sheath(c): base(c); c.capsule((24, 48), (25, 14), 2.2, 1.8, ramp((14, 13, 20), (48, 46, 60), (92, 90, 108))); c.line((22, 16), (28, 16), (150, 110, 60)); c.line((22, 30), (28, 31), (120, 24, 36), width=2)
    def nameless(c): base(c); c.line((24, 50), (24, 6), (255, 255, 255), width=2, glow=True); c.line((26, 48), (26, 10), (190, 40, 50), glow=True); c.capsule((18, 44), (30, 44), 1.4, 1.4, ramp((40, 38, 44), (110, 106, 116), (180, 176, 186)))
    def still(c):  # катана на подставке, свет погас
        for q in (12, 36): c.capsule((q, 31), (q, 19), 1.6, 1.4, WOOD); c.capsule((q - 2, 18), (q + 2, 18), 1, 1, WOOD)
        c.capsule((6, 30), (42, 30), 1.4, 1.4, WOOD); c.capsule((14, 16), (44, 13), 1.3, 1.0, ramp((26, 24, 40), (62, 60, 86), (112, 112, 144))); c.capsule((4, 17), (12, 16), 1.5, 1.5, ramp((50, 18, 28), (124, 38, 50), (170, 72, 72))); c.line((13, 13), (13, 19), (150, 116, 70), width=2)
    part('empty_sheath', 48, 64, sheath, rim=(150, 150, 170)); part('nameless_blade', 48, 64, nameless, rim=(230, 230, 240)); part('still_blade', 48, 32, still)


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


if __name__ == '__main__':
    tiles(); sky(); mountains()
    village('village_far.png', 14, (48, 38, 74), (78, 62, 106), None, 236, .8, 9, (3,))
    village('village_near.png', 19, (24, 20, 41), (54, 46, 78), (206, 112, 62), 236, 1.15, 6, (1, 4))
    fog(); cave(); dojo(); props(); objects(); effects()
    forest(); forest_props(); memory_objects()
    city(); city_props(); city_objects()
    mines(); mines_props()
    snow(); snow_props(); empire(); empire_props(); last_heart(); weapon_objects(); relic_objects()
