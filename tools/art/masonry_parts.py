"""Стены помещений и крыша ворот. Запуск из корня: python3 tools/art/masonry_parts.py

Стена — два пролёта 160×128 рядом: глухой и с окном. Сквозь окно видно обычный
фон комнаты. Раскладывает их InteriorWall, крышу и сваи ставит Masonry.
"""
import numpy as np
from PIL import Image
from scenery import fbm, more, seed, slope, steps

W, H = 160, 128


def paint(v, pal):
    """Яркость 0..1 -> цвета палитры с решёткой на границах."""
    p = np.array(more(pal, 9), float)
    return p[(steps(np.clip(v, 0, 1), 8) * 8).astype(int)]


def put_frame(v, x0, y0, x1, y1, t, level):
    """Брус рамой: светлый верх, тёмный низ и тень от него на стене."""
    v[y0 - t:y1 + t + 3, x0 - t:x1 + t + 2] *= .55
    v[y0 - t:y1 + t, x0 - t:x1 + t] = level
    v[y0 - t, x0 - t:x1 + t] = level + .25
    v[y1 + t - 1, x0 - t:x1 + t] = level - .25


def beam(v, y, t, level):
    v[y:y + t + 3] *= .55
    v[y:y + t] = level + (fbm(t, W, 20, 2, 6) - .5) * .14
    v[y] = level + .22
    v[y + t - 1] = level - .22


def post(v, x, t, level):
    v[:, x:x + t + 2] *= .6
    v[:, x:x + t] = level + (fbm(H, t, 20, 2, .2) - .5) * .14
    v[:, x] = level + .2
    v[:, x + t - 1] = level - .22


def wooden(horizontal):
    """Доски: стоймя в доме, вдоль борта на корабле."""
    v = np.zeros((H, W)); size = 16
    n = (H if horizontal else W) // size
    for i in range(n):
        g = fbm(H, W, 30, 3, 6 if horizontal else .16)
        b = .34 + np.random.rand() * .12 + (g - .5) * .2
        cut = (slice(i * size, (i + 1) * size), slice(None)) if horizontal else (slice(None), slice(i * size, (i + 1) * size))
        v[cut] = b[cut]
        edge = (i * size, slice(None)) if horizontal else (slice(None), i * size)
        light = (i * size + 1, slice(None)) if horizontal else (slice(None), i * size + 1)
        v[edge] = .04; v[light] += .1
    return v


def names_wall():
    """Кладка Колодца с нишами: в каждой столбцы имён."""
    v = .4 + (fbm(H, W, 22, 4) - .5) * .24
    for j, y in enumerate(range(0, H, 16)):
        v[y:y + 2] = .12; v[y + 2] += .14
        for x in range((j % 2) * 14, W, 28): v[y:y + 16, x:x + 2] = .14
    for x in range(8, W, 9):
        y = np.random.randint(4, 20)
        while y < 124: n = np.random.randint(2, 6); v[y:y + n, x:x + 2] += .26; y += n + np.random.randint(2, 9)
    return np.clip(v, 0, 1)


def shoji():
    """Бумажные ширмы в рейках, по бумаге — столбцы письма."""
    v = .58 + (fbm(H, W, 26, 4) - .5) * .2
    for x in range(14, W, 7):
        y = 12
        while y < 118: n = np.random.randint(2, 7); v[y:y + n, x:x + 2] -= .24; y += n + np.random.randint(2, 5)
    for x in range(0, W, 40): v[:, x:x + 3] = .2; v[:, x] = .34
    for y in (44, 88): v[y:y + 3] = .2; v[y] = .34
    return v


def stone():
    v = np.zeros((H, W))
    for r in range(8):
        y = r * 16
        for c in range(6):
            x = int((c + (r % 2) * .5) * 32) % W; cols = [(x + k) % W for k in range(32)]
            v[y:y + 16, cols] = .32 + np.random.rand() * .14
            v[y:y + 16, cols[0]] = .05; v[y:y + 16, cols[1]] += .08
        v[y] = .05; v[y + 1] += .1
    return v + (fbm(H, W, 12, 4) - .5) * .22


def wall(name, v, pal, frame, window, bars):
    both = []
    for has_window in (False, True):
        a = v.copy(); alpha = np.full((H, W), 255.)
        frame(a)
        if has_window:
            x0, y0, x1, y1 = window
            put_frame(a, x0, y0, x1, y1, 5, .62)
            alpha[y0:y1, x0:x1] = 0
            for x in range(x0 + bars, x1 - 2, bars): alpha[y0:y1, x:x + 2] = 255; a[y0:y1, x] = .5; a[y0:y1, x + 1] = .2
            m = (y0 + y1) // 2; alpha[m:m + 2, x0:x1] = 255; a[m, x0:x1] = .5; a[m + 1, x0:x1] = .2
        both.append(np.dstack([paint(a, pal), alpha]))
    Image.fromarray(np.hstack(both).astype(np.uint8)).save('assets/backgrounds/' + name)


def house_frame(v):
    post(v, 0, 9, .56); beam(v, 0, 8, .56)


def ship_frame(v):
    for x in (0, 80): post(v, x, 11, .54)


def tower_frame(v):
    beam(v, 0, 6, .5)


def roof():
    """Крыша ворот 64×26: левый край 24, середина 16 (повторяется), правый 24."""
    w, h = 64, 26; a = np.zeros((h, w, 4))
    pal = np.array(more(((20, 20, 30), (44, 46, 62), (76, 80, 100), (122, 128, 150)), 9), float)
    for y in range(h):
        t = y / 19
        edge = 22 * (1 - t) ** .6 if y < 20 else 3
        for x in range(w):
            d = min(x, w - 1 - x)
            if y < 20 and d >= edge:
                row = y % 5; tile = (x + (y // 5 % 2) * 4) % 8
                k = .5 - t * .1 + (.28 if row == 0 else 0) - (.34 if row == 4 else 0) - (.3 if tile == 0 else 0) + (.14 if tile == 2 else 0)
                if d < edge + 2: k = .9
                a[y, x, :3] = pal[int(np.clip(k, 0, 1) * 8)]; a[y, x, 3] = 255
            elif 20 <= y < 23 and d >= 1:
                a[y, x, :3] = pal[7 if y == 20 else 1]; a[y, x, 3] = 255
            elif y >= 23 and d >= 9:
                a[y, x, :3] = (58, 38, 40) if x % 8 < 5 else (20, 14, 22); a[y, x, 3] = 255
    a[16:20, :3] = a[17:21, :3]  # загнутые вверх углы
    Image.fromarray(a.astype(np.uint8)).save('assets/tilesets/gate_roof.png')


if __name__ == '__main__':
    seed(33)
    wall('wall_house.png', wooden(False), ((15, 10, 18), (37, 25, 32), (58, 39, 42), (86, 58, 54)), house_frame, (52, 36, 116, 84), 16)
    wall('wall_ship.png', wooden(True), ((10, 12, 20), (27, 27, 36), (45, 42, 50), (72, 64, 66)), ship_frame, (34, 40, 62, 62), 14)
    wall('wall_tower.png', stone(), ((10, 14, 22), (28, 34, 46), (46, 54, 68), (74, 84, 98)), tower_frame, (70, 34, 92, 88), 11)
    roof()
    wall('wall_paper.png', shoji(), ((40, 32, 54), (92, 78, 94), (150, 132, 134), (206, 190, 176)), house_frame, (52, 30, 116, 84), 16)
    wall('wall_well.png', names_wall(), ((14, 14, 34), (38, 38, 70), (72, 72, 112), (118, 118, 158)), house_frame, (52, 24, 116, 92), 16)
