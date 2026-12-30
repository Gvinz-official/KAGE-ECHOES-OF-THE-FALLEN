"""Умибодзу: волна-капюшон, лицо утонувшего, глаза, лапа и рука из воды."""
import math, random
import numpy as np
from thing import make, stone, ramp

DEEP = [(5, 11, 24), (9, 22, 40), (14, 36, 58), (22, 56, 78), (38, 84, 104), (70, 126, 142), (128, 182, 188)]
WATER = [(14, 32, 52), (28, 62, 84), (54, 104, 122), (112, 168, 178)]
FOAM = ramp((62, 104, 124), (168, 210, 212), (246, 255, 250))
SKIN = ramp((58, 100, 122), (156, 206, 212), (240, 254, 250))
FACE = (140, 112)   # где на картинке лицо: UmibozuVisual.FACE_AT


def swirl(x, y, k=0.0):
    """Плавная рябь -1..1 без случайности."""
    return (np.sin(x * .061 + y * .023 + k) + np.sin(x * .031 - y * .047 + k * 2.1) + np.sin(y * .083 + x * .017 + k * .7)) / 3


def claw(c, x, y, length, a, bend, w, mat=FOAM):
    """Коготь пены: загибается и сходит на нет."""
    n = 7
    for i in range(n):
        q = (x + math.cos(math.radians(a)) * length / n, y + math.sin(math.radians(a)) * length / n)
        c.capsule((x, y), q, w * (1 - i / n) + .5, w * (1 - (i + 1) / n) + .4, mat, sep=i == 0); x, y = q; a += bend


def foam(c, blobs):
    """Пена одним куском: клубы сливаются, а не лежат бусинами."""
    depth = np.full(c.x.shape, -99.0); tone = np.zeros(c.x.shape)
    for x, y, r in blobs:
        near = 1 - np.sqrt((c.x - x) ** 2 + ((c.y - y) * 1.15) ** 2) / r + swirl(c.x * 9, c.y * 9, x) * .34; m = near > depth
        depth[m] = near[m]; tone[m] = (((y - c.y) * .7 + (x - c.x) * .4) / r)[m]
    c._put(depth > -.02, c.rgb * .55, sep=True)
    c.shade(depth > 0, np.clip(.4 + tone * .4 + depth * .2 + swirl(c.x * 9, c.y * 13, 2) * .34, 0, 1), [(24, 62, 84), (50, 100, 120), (96, 152, 166), (160, 208, 212), (236, 250, 247)])


def drowned(c, x, y, k, tilt, light):
    """Лицо, которое проступает сквозь воду."""
    ex, ey = (c.x - x - (c.y - y) * tilt) / (13 * k), (c.y - y) / (17 * k); r = ex * ex + ey * ey
    v = np.clip(light + .3 * (-ex * .5 - ey * .6) - r * .16, 0, 1); c.shade(r < 1, v, DEEP)
    for s in (-1, 1): c.shade(((ex - s * .42) / .27) ** 2 + ((ey + .12) / .17) ** 2 < 1, np.full_like(v, .1), DEEP)
    c.shade((ex / .2) ** 2 + ((ey - .5) / .26) ** 2 < 1, np.full_like(v, .08), DEEP)
    c.shade((abs(ex) < .07) & (ey > -.1) & (ey < .22), np.full_like(v, light + .16), DEEP)


def wave(c):
    cx = 140 + 7 * np.sin(c.y / 58.0) * np.clip((c.y - 90) / 90, 0, 1); cap = np.clip(1 - ((c.y - 100) / 88.0) ** 2, 0, 1)
    half = np.where(c.y < 100, 88 * cap ** .56, 88 + 38 * (np.clip(c.y - 100, 0, None) / 270) ** 1.25) + 3.5 * np.sin(c.y * .11 + 1) * np.clip(c.y / 120, 0, 1)
    u = (c.x - cx) / np.maximum(half, 1); body = (abs(u) < 1) & (c.y > 11)
    # струи стекают от темени и расходятся к бортам
    flow = u * 15 + swirl(c.x, c.y) * 2.4; stream = np.sin(flow * 2.0) * .5 + np.sin(flow * 4.6 + c.y * .02) * .28
    round_ = np.sqrt(np.clip(1 - u * u, 0, 1)); light = .2 + .2 * round_ - .13 * u + stream * .1 + swirl(c.x, c.y, 3) * .06
    light += np.clip((70 - c.y) / 70, 0, 1) * .16 - np.clip((c.y - 200) / 180, 0, 1) * .12
    light += np.clip(abs(u) - .86, 0, 1) * 1.5
    c.shade(body, np.clip(light, .04, 1), DEEP)
    thin = body & (np.sin(flow * 4.6 + c.y * .02) > .965) & (swirl(c.x * 2, c.y * 2, 1) > -.12)
    c.shade(thin, np.full_like(light, .72), DEEP)
    for x, y, k, t, l in ((84, 196, 1.0, .18, .5), (196, 204, 1.05, -.16, .5), (138, 222, .9, .04, .44), (70, 262, 1.1, .1, .36), (212, 274, 1.05, -.1, .36), (142, 286, 1.15, 0, .32)): drowned(c, x, y, k, t, l)
    # провал под капюшоном
    ex, ey = (c.x - FACE[0]) / 50, (c.y - FACE[1]) / np.where(c.y < FACE[1], 58, 64); r = np.sqrt(ex * ex + ey * ey)
    c.shade(r < 1.09, np.clip(.62 - ey * .3 + stream * .12, 0, 1), DEEP)
    c.shade(r < 1, np.clip((r - .62) * .62, 0, 1), DEEP)
    # длинные пряди воды из-под капюшона
    for i in range(9):
        s = -1 if i % 2 else 1; k = i // 2
        claw(c, 140 + s * (45 - k * 5), 116 + k * 9, 54 + k * 7, 90 - s * 4, s * (1.5 - k * .8), 3.2 - k * .3, WATER)
    # гребень: клубы пены и когти, как на старых гравюрах
    for ring, (rx, ry, top, n, size) in enumerate(((84, 82, 100, 34, 6), (53, 60, 110, 27, 5))):
        for i in range(n):
            a = math.pi * (1.06 + (.88 * i / (n - 1))) if ring else math.pi * (.99 + (1.02 * i / (n - 1)))
            x, y = 140 + math.cos(a) * rx, top + math.sin(a) * ry; side = math.cos(a)
            if ring: claw(c, x, y + 2, 14 + (i * 7 % 5) * 4 + abs(side) * 10, 90 - side * 26, side * 7, 2.7)
            elif i % 2 == 0: claw(c, x, y, 16 + (i * 5 % 7) * 3, math.degrees(a) + (70 if side > 0 else -70), 13 if side > 0 else -13, 3.2)
        crest = []
        for i in range(n * 2):
            a = math.pi * (1.04 + .92 * i / (n * 2 - 1)) if ring else math.pi * (1 + i / (n * 2 - 1)); j = random.uniform(-2.5, 2.5)
            crest.append((140 + math.cos(a) * (rx + j), top + math.sin(a) * (ry + j), size * random.choice((.55, .8, 1, 1.25, 1.6)) * (1 if ring else .55 + .6 * abs(math.sin(a)))))
        foam(c, crest)
    # рваная пена по бортам и брызги
    y, s, edge = 122, 1, []
    while y < 372:
        hw = 88 + 38 * (max(y - 100, 0) / 270) ** 1.25; x = 140 + 7 * math.sin(y / 58) * min((y - 90) / 90, 1) + s * (hw - 3); k = random.uniform(.5, 1.5)
        claw(c, x - s * 3, y + 1, 26 * k, 90 + s * 16, -s * 3, 2.2 * k); edge += [(x + random.uniform(-4, 4), y + d, 4.5 * k) for d in (-5, 0, 4)]; y += random.uniform(9, 30); s = -s if random.random() < .7 else s
    foam(c, edge)
    for i in range(60):
        a = random.uniform(3.1, 6.3); d = random.uniform(92, 108); x, y = 140 + math.cos(a) * d, 100 + math.sin(a) * d * .96
        if y > 2: c.dot((x, y), random.choice([(190, 226, 226), (110, 164, 176)]), glow=False)


def hand(c):
    """Перепончатая лапа: пальцы упираются в доски нижним краем картинки."""
    tips = ((8, 61, 40, 26), (32, 62, 50, 22), (62, 62, 65, 21), (94, 62, 82, 22), (123, 61, 92, 26))
    c.poly([(40, 30), (92, 30), (112, 50), (100, 57), (78, 52), (62, 57), (46, 52), (28, 57), (18, 50)], ramp((7, 18, 34), (18, 46, 66), (46, 94, 110)), base=1, folds=[((52, 34), (46, 52), 2), ((66, 34), (62, 55), 2), ((82, 34), (80, 52), 2)])
    for x, y, kx, ky in tips:
        mx, my = (x + kx) / 2 + (x - 66) * .08, ky + 9
        c.capsule((66 + (kx - 66) * .5, 26), (mx, my), 8, 6.4, WATER); c.capsule((mx, my), (x, y - 7), 6.2, 4.2, WATER)
    c.ellipse((66, 24), 27, 11, WATER)
    for x, y, kx, ky in tips:
        s = 1 if x > 66 else -1; claw(c, x - s, y - 9, 11, 90 - s * 34, s * 9, 3.4)
        mx = (x + kx) / 2 + (x - 66) * .08; claw(c, mx + 2, ky + 7, 11, 96, 3, 1.7); foam(c, [(mx + d, ky + 5 - abs(d) * .3, 4.6 - abs(d) * .4) for d in (-5, 0, 5)])
    v = np.clip(.5 + swirl(c.x * 3, c.y * 3), 0, 1); c.shade(c.a & (np.sin(c.x * .55 + swirl(c.x, c.y) * 5) > .93) & (v > .4) & (c.y < 50), np.full_like(v, .82), DEEP)
    for i in range(7): claw(c, 46 + i * 7, 17 + abs(i - 3) * 1.5, 14 + i * 5 % 4 * 3, 90 + (i - 3) * 5, (i - 3) * 1.5, 2.2)
    foam(c, [(44 + i * 4.9, 15 + abs(i - 4.5) * 1.5, 4 + (i * 3 % 4)) for i in range(10)])


def arm(c):
    """Струя руки. По длине стыкуется сама с собой: игра её повторяет и гонит вперёд."""
    k = c.x * 2 * np.pi / 96; v = c.y / 32; bend = v + .06 * np.sin(k) + .035 * np.sin(k * 2 + 1)
    light = .62 - abs(v - .36) * .9 + .11 * np.sin(bend * 34) + .05 * np.sin(k * 3 + v * 9)
    c.shade(np.ones_like(v, bool), np.clip(light, .03, 1), DEEP)
    c.shade((abs(bend - .2) < .035) & (np.sin(k * 2) > -.5) | (abs(bend - .52) < .025) & (np.sin(k * 3 + 2) > .1), np.full_like(v, .9), DEEP)
    c.shade((v < .07) | (v > .94), np.full_like(v, .5), DEEP)


def splash(c):
    """Пена там, где рука выходит из волны."""
    for i in range(7): claw(c, 14 + i * 7, 26, 14 + i * 5 % 4 * 3, 90 + (i - 3) * 6, (3 - i) * 1.5, 2.6)
    foam(c, [(12 + i * 4.6, 20 - 8 * math.sin(i / 8 * math.pi) + i * 5 % 3 * 3, 7 + i * 3 % 5) for i in range(9)])


def face(c):
    """Лицо утонувшего: спокойное, глаза закрыты."""
    c.poly([(10, 18), (18, 7), (32, 6), (43, 15), (45, 31), (40, 46), (31, 57), (23, 57), (14, 47), (9, 32)], SKIN, base=2, round_=9)
    ex = (c.x - 27); side = c.a & (c.x > 33 + swirl(c.x, c.y) * 2); c.rgb[side] *= (.68, .8, .86)
    for s in (-1, 1):
        x = 27 + s * 9; c.ellipse((x, 28), 6, 4.2, ramp((60, 102, 124), (110, 162, 176), (170, 214, 218)), sep=False)
        for i in range(-5, 6): c.dot((x + i, 29.5 + 1.6 * (1 - (i / 5) ** 2)), (26, 54, 76), glow=False)
        c.line((x - s * 5, 21), (x + s * 4, 20), (84, 132, 150)); c.line((x, 32), (x - s, 45), (214, 246, 244))
    c.line((27, 26), (25, 37), (112, 166, 180)); c.line((25, 38), (30, 38), (84, 136, 154)); c.ellipse((27, 46), 5, 2, ramp((50, 88, 112), (82, 130, 150), (130, 178, 188)), sep=False); c.line((22, 46), (32, 46), (30, 62, 84))
    for i in range(11):
        x = 10 + i * 3.4; e = abs(i - 5); claw(c, x, 13 - 7 * math.sin(i / 10 * math.pi), 9 + e * e * 1.4, 90 + (5 - i) * 3, (i - 5) * 1.2, 2.7, WATER)


def eyes(c):
    for s in (-1, 1):
        x = 32 + s * 19
        c.flat([(x - s * 11, 7), (x - s * 2, 4), (x + s * 9, 0.5), (x + s * 7, 9), (x - s * 1, 12.5), (x - s * 8, 11)], (120, 214, 214), glow=True)
        c.flat([(x - s * 8, 7.6), (x - s * 1, 5.4), (x + s * 7, 2.6), (x + s * 5, 8), (x - s * 1, 10.6)], (226, 255, 246), glow=True)


def umibozu():
    state = random.getstate(); random.seed(77); rim = dict(folder='objects', rim=(150, 220, 220))
    make('umibozu_head', 280, 384, wave, power=.5, **rim); make('umibozu_hand', 132, 64, hand, power=.5, **rim); make('umibozu_arm', 96, 32, arm, power=0, **rim)
    make('umibozu_face', 54, 62, face, power=.4, **rim); make('umibozu_eyes', 64, 14, eyes, power=0, **rim); make('umibozu_splash', 60, 48, splash, power=.5, **rim); random.setstate(state)


if __name__ == '__main__': # только посмотреть, лист подробных пишет world.py
    umibozu()
