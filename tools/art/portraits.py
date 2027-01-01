"""Портреты для разговоров. Те же бойцы, что и в игре, только близко: python3 tools/art/portraits.py"""
import math, os
import numpy as np
import characters as ch
from rig import Canvas, draw, ramp
from thing import Thing

SIZE = 88
#  имя: (внешность, поза, насколько крупно, сдвиг головы от середины)
FACES = {
    'guest_man': (ch.GUEST_M, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 5.0, (-3, 6)),
    'guest_woman': (ch.GUEST_F, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 5.0, (-3, 6)),
    'drummer': (ch.DRUMMER, dict(lean=3, head=6, arm=(88, 40), off=(96, 60), weapon=False), 5.0, (-3, 6)),
    'warden': (ch.WARDEN, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.4, (-3, 8)),
    'archer': (ch.ARCHER, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.8, (-3, 6)),
    'novice': (ch.NOVICE, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.8, (-3, 6)),
    'blind_master': (ch.MASTER, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.6, (-3, 6)),
    'red_widow': (ch.WIDOW, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.4, (-3, 6)),
    'guardian': (ch.BOSS, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False, has_shield=False), 3.6, (-3, 8)),
    'iron_monk': (ch.MONK, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 3.6, (-3, 8)),
    'mirror_ronin': (ch.REI, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.8, (-3, 6)),
    'emperor': (ch.EMPEROR, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 3.8, (-3, 8)),
    'festival_host': (ch.HOST, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 4.6, (-3, 6)),
}


def portrait(style, pose, scale, shift):
    look = {**style, 'scale': scale}
    leg, torso = look['leg'] * scale, look['torso'] * scale
    foot = (SIZE // 2 + shift[0] - round((torso + 5 * scale) * .07), round(SIZE * .42 + shift[1] + leg * 1.86 + torso + 5.5 * scale))
    return draw(look, {**pose, 'back': (-4, 0), 'front': (4, 0)}, (SIZE, SIZE), foot)


SKIN_M = ((58, 30, 38), (96, 54, 50), (142, 88, 70), (184, 126, 96), (214, 160, 124), (236, 190, 152), (250, 216, 182))
SKIN_F = ((78, 42, 50), (124, 72, 68), (172, 112, 98), (210, 154, 132), (234, 186, 162), (248, 210, 188), (255, 230, 212))
SKIN_O = ((112, 74, 88), (164, 116, 122), (206, 160, 156), (232, 194, 184), (246, 216, 204), (253, 232, 222), (255, 244, 238))


def human(c, skin=SKIN_M, woman=False, child=False, old=False, stern=False, tired=0, lips=None, iris=(74, 46, 40), brow=(44, 30, 36), look=0):
    """Живое лицо: форма лба, глазниц, носа, скул и губ задана высотой, свет считается по ней."""
    cx, cy, hw, hh = 44.5, 41.0, 17.5 if woman or child else 18.8, 20.5; u, v = (c.x - cx) / hw, (c.y - cy) / hh
    ys = [-1.05, -.7, -.2, .2, .5, .76, .93, 1.0]; ws = [.72, .95, 1.0, .97, .84, .6, .36, .0] if woman else ([.8, .97, 1.0, 1.0, .9, .66, .38, .0] if child else [.76, .95, 1.0, .97, .9, .72, .48, .0])
    w = np.maximum(np.interp(v, ys, ws), 1e-3); m = (np.abs(u) < w) & (v > -1.05) & (v < 1.0); g = lambda x, y, a, b: np.exp(-((u - x) / a) ** 2 - ((v - y) / b) ** 2)
    soft = woman or child; k = .4 if child else (.52 if woman else 1.0); eye, ex = -.03, .47
    z = 13 * np.sqrt(np.clip(1 - (u / w) ** 2, 0, 1)) + 2.5 * np.sqrt(np.clip(1 - v ** 2 * .8, 0, 1))
    z = z + k * 4.6 * np.exp(-(u / (.1 if soft else .13)) ** 2) * np.interp(v, [-.22, -.05, .27, .34, .4], [0, .35, 1, .8, 0]) + k * 2.2 * g(0, .29, .11 if soft else .15, .08) + (.3 if soft else 1.5) * (g(-.18, .32, .08, .07) + g(.18, .32, .08, .07))
    for side in (-1, 1):
        z = z - (2.0 if child else 2.6) * g(side * ex, eye - .02, .27, .13) + (.4 if woman or child else 1.3) * g(side * ex, -.28, .3, .08) + (1.5 if child else 1.2) * g(side * .58, .22, .24, .16) - (0 if child else .7 if woman else 1.1) * g(side * .62, .55, .2, .2)
        if old: z = z - 1.1 * np.exp(-((u - side * (.3 + (v - .3) * .35)) / .045) ** 2) * ((v > .3) & (v < .62)) - .7 * g(side * ex, .16, .2, .035)
    if old:
        for y in (-.62, -.48): z = z - .6 * np.exp(-((v - y - u * u * .08) / .03) ** 2) * (np.abs(u) < .55)
    z = z + 1.1 * g(0, .55, .26, .05) + 1.5 * g(0, .66, .2, .05) - .8 * g(0, .76, .2, .04) + 1.4 * g(0, .87, .2, .1)
    gy, gx = np.gradient(z * c.z if hasattr(c, 'z') else z); n = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1); lit = (-gx * .42 + gy * -.5 + .76) * n
    t = .1 + .86 * np.clip(lit, 0, 1) - (.05 if soft else .2) * g(-.2, .3, .1, .13) * (u < -.08) - (.1 if soft else .16) * g(0, .42, .1 if soft else .15, .035) + (.07 * g(.03, .27, .06, .05) + .04 * g(.03, .05, .045, .16) if soft else 0) - .18 * np.clip(v - .8, 0, 1) - .14 * np.clip(-v - .62, 0, 1) - .1 * np.clip(-u - .55, 0, 1)
    c.shade(m, t, skin, dither=.3)
    for side in (-1, 1): c.shade(m & (g(side * .58, .3, .16, .09) > .5), t - .06, [tuple(int(a * .82 + b * .18) for a, b in zip(q, (232, 92, 84))) for q in skin], dither=.3)
    L = lips or (tuple(int(a * .72 + b * .28) for a, b in zip(skin[3], (176, 58, 58)))); D = tuple(int(q * .52) for q in L); wd = .2 if child else (.25 if woman else .3)
    c._put(m & (np.abs(u) < wd) & (v > .52 + .03 * np.exp(-(u / .05) ** 2)) & (v < .605), L, False, False); c._put(m & (np.abs(u) < wd * .8) & (v >= .605) & (v < .7 - u * u * .9), tuple(min(int(q * 1.14 + 10), 255) for q in L), False, False)
    c._put(m & (np.abs(u) < wd + .05) & (np.abs(v - .605 - (u * u * (.5 if stern or old or tired else -.3))) < .026), D, False, False)
    for side in (-1, 1):
        if soft: c.rect(cx + side * 1.5 - .5, cy + .37 * hh - .5, cx + side * 1.5 + .5, cy + .37 * hh + .5, skin[1])
        else: c.rect(cx + side * .1 * hw - 1, cy + .36 * hh - .4, cx + side * .1 * hw + 1, cy + .36 * hh + .8, skin[0])
    big = 1.35 if child else (1.12 if woman else 1.0)
    for side in (-1, 1):
        x, y = cx + side * ex * hw, cy + eye * hh; du, dv = (c.x - x) / (4.9 * (1.06 if woman else 1)), c.y - y; top = 2.3 * big * (.62 if tired else 1); q = np.clip(1 - du ** 2, 0, 1)
        ball = (np.abs(du) < 1) & (dv > -top * q) & (dv < 1.7 * big * q); c._put(ball, (206, 194, 190), False, False); c._put(ball & (dv < -top * q + 1.1), (140, 122, 128), False, False)
        r2 = (c.x - x - look) ** 2 + (dv + .2) ** 2; c._put(ball & (r2 < (2.25 * big) ** 2), iris, False, False); c._put(ball & (r2 < 1.25 ** 2 * big), (18, 12, 18), False, False)
        c.rect(x + look + .5, y - 1.4 * (0 if tired else 1) - .4, x + look + 1.5, y - 1.4 * (0 if tired else 1) + .6, (255, 252, 246))
        lash = np.abs(dv + top * q + .3) < (.85 if woman else .65); c._put((np.abs(du) < 1.08) & lash, (34, 18, 26), False, False)
        if woman: c.rect(x + side * 5.4 - 1, y - 1.6, x + side * 5.4 + 1, y - .4, (34, 18, 26))
        c._put((np.abs(du) < .92) & (np.abs(dv + top * q + 2.5) < .5), skin[1 if tired or old else 2], False, False); c._put((np.abs(du) < .7) & (np.abs(dv - 1.7 * big * q - .5) < .45), skin[2], False, False)
        if tired: c._put((np.abs(du) < .75) & (np.abs(dv - 3.4 - q * .9) < .5), skin[1], False, False)
        bx = (c.x - x) * side; by = y - 6.6 * (1.08 if woman else 1) + (np.clip(bx, 0, 9) ** 2 * .05 - bx * .12) + (-(bx + 1) * .32 if stern else (bx * .1 if tired else 0)); th = np.interp(bx, [-5.5, -3, 2, 6.5], [.7, 1.0, .9, .25]) * (.75 if woman or child else 1.35)
        c._put((bx > -5.5) & (bx < 6.5) & (np.abs(c.y - by) < th), brow, False, False)


def neck(c, skin, woman=False, collar=True):
    a, b = (36, 53) if woman else (34, 55); u = (c.x - 44.5) / (b - a) * 2; edge = 1 + np.clip(c.y - 62, 0, 30) * .05
    t = .2 + .5 * np.sqrt(np.clip(1 - (u / edge) ** 2, 0, 1)) + u * .1 - .34 * np.clip(1 - (c.y - 58) / 9, 0, 1); c.shade((np.abs(u) < edge) & (c.y > 50) & ((np.abs(c.x - 44) < 14 - (c.y - 61) * .56) if collar else c.y < 89), t, skin, dither=.3)


def strands(c, base, parts):
    """Пряди поверх волос: (откуда, куда, прогиб, тон)."""
    for (x0, y0), (x1, y1), bend, k in parts:
        last = None
        for i in range(9):
            q = i / 8; at = (x0 + (x1 - x0) * q + bend * math.sin(q * math.pi), y0 + (y1 - y0) * q)
            if last: c.line(last, at, base[k])
            last = at


SKIN = ramp((158, 108, 104), (238, 200, 180), (255, 234, 218)); INK = (46, 26, 40)


def orin(c):
    m = ch.ORIN['mat']; hair = m['hair']
    c.ellipse((42, 34), 24, 26, hair); c.ellipse((41, 10), 14, 9, hair)
    c.poly([(6, 88), (10, 72), (30, 62), (56, 62), (76, 72), (82, 88)], m['torso'], base=2, round_=8); neck(c, SKIN_O, True)
    for a, b in (((30, 61), (45, 86)), ((57, 61), (43, 86))): c.capsule(a, b, 3.4, 3.4, m['trim'])
    c.capsule((26, 63), (41, 88), 1.8, 1.8, ch.CAMELLIA); c.capsule((61, 63), (47, 88), 1.8, 1.8, ch.CAMELLIA)
    human(c, SKIN_O, woman=True, tired=1, lips=(196, 44, 58), brow=(92, 60, 72), iris=(92, 56, 70))
    c.poly([(24, 34), (28, 18), (46, 14), (62, 20), (66, 36), (61, 30), (52, 23), (40, 24), (31, 30), (28, 44)], hair, base=1, round_=5); c.capsule((24, 34), (26, 50), 3.4, 2.0, hair); c.capsule((66, 34), (65, 48), 2.4, 1.4, hair)
    c.line((20, 6), (60, 18), (240, 200, 116), width=2); c.line((62, 19), (64, 28), (240, 200, 116)); c.spot(64, 29, 1.6, 1.6, (250, 110, 100))
    for d in range(5): x, y = ch.ang((28, 18), d * 72 - 90, 5); c.ellipse((x, y), 4.4, 4.2, ch.CAMELLIA)
    c.ellipse((28, 18), 2.4, 2.4, ramp((180, 120, 50), (255, 226, 130)))


def smith(c):
    m = ch.SMITH['mat']; hair = m['hair']; skin = ramp((92, 56, 48), (186, 126, 98), (232, 182, 146))
    c.ellipse((40, 34), 27, 27, hair); c.capsule((18, 40), (12, 62), 6, 3, hair); c.capsule((64, 40), (68, 60), 5, 3, hair)
    c.poly([(2, 88), (6, 70), (28, 60), (58, 60), (80, 70), (86, 88)], m['torso'], base=2, round_=8); c.poly([(26, 88), (30, 70), (56, 70), (60, 88)], m['apron'], base=1); c.line((30, 72), (18, 62), m['apron'][1], width=3); c.line((56, 72), (68, 62), m['apron'][1], width=3)
    human(c, SKIN_M, tired=1, brow=tuple(hair[1]))
    c.poly([(20, 20), (66, 18), (67, 27), (20, 29)], ramp((110, 106, 120), (206, 202, 212), (246, 244, 250)), base=2); c.poly([(20, 20), (30, 8), (54, 7), (66, 18)], hair, base=2)
    scar(c, [(60, 43), (61, 48)])  # старый ожог
    c.poly([(28, 48), (40, 51), (47, 50), (54, 51), (63, 47), (61, 64), (52, 76), (46, 82), (38, 74), (30, 64)], hair, base=1, round_=6, folds=[((40, 56), (43, 78), 0), ((50, 55), (49, 76), 0), ((34, 54), (36, 68), 0)]); c.poly([(40, 54.4), (45.5, 53.6), (51, 54.4), (48, 57.4), (43, 57.4)], ramp((74, 30, 34), (146, 78, 70), (190, 116, 100)), base=1)


def lamplighter(c):  # лица под шляпой не видно, только глаза-угольки
    m = ch.LAMP['mat']; c.poly([(6, 88), (10, 68), (30, 58), (56, 58), (76, 68), (82, 88)], m['torso'], base=1, round_=8); c.capsule((28, 60), (44, 86), 3, 3, m['trim']); c.capsule((60, 60), (46, 86), 3, 3, m['trim'])
    c.poly([(28, 32), (60, 32), (58, 54), (48, 62), (38, 60), (30, 52)], ramp((22, 14, 24), (52, 34, 44)), base=1, round_=6)
    for x in (39, 52): c.spot(x, 43, 3, 2, (255, 150, 70), glow=True); c.spot(x, 43, 1.4, 1, (255, 236, 170), glow=True)
    c.poly([(2, 38), (36, 6), (52, 6), (86, 38), (66, 34), (44, 32), (22, 34)], m['hat'], base=2, folds=[((44, 6), (x, 35), 0) for x in (14, 28, 44, 60, 74)])


def peasant(look, hat=False, beard=False, band=False, stern=False, tired=0, old=False, woman=False, child=False, skin=None):
    """Крестьянин анфас: шляпа, борода, повязка, суровые брови, усталость."""
    def fn(c):
        m = look['mat']; hair = m['hair']; beard_ = m['beard']; tone = skin or (SKIN_F if woman or child else SKIN_M); pale = tuple(hair[-1])
        c.ellipse((43, 36), 23, 25, hair); c.poly([(4, 88), (9, 72), (30, 61), (56, 61), (78, 72), (84, 88)], m['torso'], base=2, round_=8); neck(c, tone, woman or child)
        for a, b in (((30, 61), (45, 86)), ((57, 61), (43, 86))): c.capsule(a, b, 3.0, 3.0, m['torso'], shade=.3)
        for x in (25.6, 63.4): c.ellipse((x, 42), 2.6, 4.6, ramp(tone[1], tone[3], tone[5]))
        human(c, tone, woman=woman, child=child, old=old or (beard and tired), stern=stern, tired=tired, brow=tuple(int(q * .8) for q in (beard_ if beard else hair)[1]))
        if not hat: c.poly([(23, 34), (26, 16), (44, 9), (61, 16), (66, 34), (60, 26), (44, 23), (29, 27)], hair, base=1, round_=5); strands(c, hair, [((44, 11), (28, 30), -3, 2), ((46, 11), (62, 30), 3, 2), ((40, 12), (34, 25), -2, 0), ((50, 12), (55, 24), 2, 0), ((36, 13), (25, 33), -2, 3)])
        if look is ch.HEADMAN: c.ellipse((44, 7), 8, 6, hair); c.line((36, 11), (52, 11), (150, 60, 62), width=2)
        if band: c.poly([(23, 24), (65, 22), (66, 29), (23, 31)], ramp((120, 114, 118), (216, 210, 206), (250, 248, 244)), base=2)
        if beard:
            c.poly([(27, 45), (31, 50), (37, 51.5), (44.5, 49.5), (52, 51.5), (58, 50), (62, 45), (60, 62), (52, 76), (44, 84), (37, 75), (29, 62)], beard_, base=1, round_=6)
            strands(c, beard_, [((x, 54 + abs(x - 44) * .1), (44 + (x - 44) * .4, 80 - abs(x - 44) * .5), (x - 44) * .12, 2 if x % 2 else 0) for x in (32, 35, 38, 41, 46, 49, 52, 55, 58)]); c.poly([(39, 53.4), (44.5, 52.6), (50, 53.4), (47, 56.4), (42, 56.4)], ramp((74, 30, 34), (146, 78, 70), (190, 116, 100)), base=1)
        if hat: c.poly([(1, 34), (34, 5), (54, 5), (87, 34), (66, 29), (44, 27), (22, 29)], ch.STRAW, base=2, folds=[((44, 6), (x, 31), 0) for x in (14, 28, 44, 60, 74)])
    return fn


def mask(c):  # белая маска палача: алые щели глаз, трещина, под ней — живой взгляд
    m = ch.YUKARI['mat']; hair = m['hair']; M = ramp((128, 118, 128), (232, 228, 226), (255, 254, 252))
    c.capsule((64, 22), (82, 40), 7, 4, hair); c.capsule((82, 40), (80, 66), 4, 2, hair); c.ellipse((43, 34), 25, 27, hair); c.ellipse((58, 10), 9, 7, hair); c.line((51, 14), (64, 16), (206, 48, 60), width=3)
    c.poly([(4, 88), (9, 72), (30, 62), (56, 62), (78, 72), (84, 88)], m['torso'], base=2, round_=8); c.capsule((26, 66), (62, 66), 5, 5, YUKARI_SCARF); c.poly([(35, 54), (52, 54), (52, 64), (36, 64)], SKIN, base=1)
    c.poly([(24, 22), (62, 22), (65, 38), (59, 54), (44, 65), (30, 55), (22, 38)], M, base=2, round_=9)
    for x, side in ((34, 1), (53, -1)):
        c.poly([(x - 7 * side, 34), (x + 6 * side, 39), (x + 5 * side, 42), (x - 6 * side, 39)], ramp((20, 8, 16), (52, 16, 26)), base=1); c.line((x - 4 * side, 37), (x + 3 * side, 40), (236, 54, 52), width=2, glow=True); c.line((x - 8 * side, 29), (x + 4 * side, 33), (120, 104, 116), width=2)
    c.poly([(43, 40), (46, 40), (48, 49), (41, 49)], M, base=2); c.line((38, 55), (50, 55), (150, 44, 54), width=2); c.line((33, 43), (32, 53), (196, 40, 50), width=2)
    for a, b in (((60, 22), (55, 29)), ((55, 29), (58, 34)), ((55, 29), (49, 31))): c.line(a, b, (70, 56, 72), width=1)
    c.poly([(23, 24), (28, 13), (46, 9), (60, 14), (64, 26), (52, 20), (36, 20)], hair, base=1, round_=5)


YUKARI_SCARF = ramp((40, 24, 40), (110, 66, 92), (170, 116, 136))
def rei(c):  # Рэй: синеватые волосы, белая полумаска, холодный глаз, алый шарф
    hair = ramp((14, 16, 34), (44, 54, 92), (96, 116, 176)); cloth = ramp((20, 22, 44), (54, 62, 104), (112, 126, 180)); scarf = ramp((92, 16, 32), (190, 42, 52), (240, 104, 92)); M = ramp((120, 126, 150), (214, 222, 236), (252, 254, 255)); skin = ramp((92, 62, 62), (184, 140, 122), (228, 190, 166))
    c.capsule((62, 18), (80, 14), 6, 3, hair); c.capsule((64, 22), (84, 28), 5, 2, hair); c.ellipse((43, 33), 25, 26, hair)
    c.poly([(4, 88), (8, 74), (28, 64), (58, 64), (80, 74), (85, 88)], cloth, base=2, round_=8); c.poly([(64, 68), (82, 74), (84, 84), (66, 80)], ramp((60, 56, 92), (120, 118, 166), (176, 178, 216)), base=2, round_=4)
    human(c, SKIN_F, stern=True, iris=(70, 90, 130), brow=tuple(hair[1]))
    c.poly([(24, 45), (38, 47), (44, 44.5), (51, 47), (65, 44), (62, 55), (45, 66), (28, 57)], M, base=2, round_=5); c.line((43, 46), (44, 63), M[0], width=1)
    c.spot(52.8, 40.4, 2.4, 1.8, (120, 214, 255), glow=True); c.spot(52.8, 40.4, 1, 1, (236, 250, 255), glow=True)
    for a in ([(20, 36), (22, 14), (42, 6), (62, 13), (67, 34), (60, 22), (54, 30), (47, 20), (38, 31), (32, 21), (27, 34)],): c.poly(a, hair, base=1, round_=4)
    c.capsule((22, 68), (64, 67), 6.5, 6.5, scarf); c.capsule((62, 68), (84, 60), 5, 3, scarf); c.line((26, 66), (60, 65), scarf[-1], width=1)


def ferryman(c):  # глаза под шляпой светятся зеленью, лицо водой не тронуто
    peasant(ch.FERRYMAN, hat=True, beard=True, tired=1)(c)
    for x in (36, 54): c.line((x - 3, 41), (x + 3, 41), (150, 246, 226), width=2, glow=True)
    G = ramp((40, 110, 116), (150, 236, 224), (236, 255, 246)); c.line((79, 88), (74, 18), (116, 86, 64), width=4, sep=True); c.ellipse((73, 26), 6, 8, G); c.line((70, 26), (76, 26), (244, 255, 250), width=4, glow=True)


def tami(c):  # мать: седая, в платке, письмо в руках
    peasant(ch.TAMI, band=True, tired=1, old=True, woman=True)(c)
    P = ramp((122, 112, 116), (222, 210, 188), (254, 248, 232)); c.poly([(26, 74), (56, 70), (59, 87), (29, 88)], P, base=2, folds=[((26, 74), (43, 82), 0), ((56, 70), (43, 82), 0)]); c.ellipse((43, 82), 3, 3, ramp((80, 16, 28), (196, 48, 58), (246, 118, 108)))


def scribe(c):  # писарь: добрый старик, кисть за ухом, пальцы в туши
    peasant(ch.SCRIBE, beard=True, tired=1)(c); W = ramp((60, 34, 40), (150, 96, 66), (214, 160, 108))
    c.capsule((65, 37), (81, 9), 1.5, 1.3, W); c.capsule((66.5, 34), (68, 31.5), 1.9, 1.9, ramp((90, 70, 40), (196, 160, 90), (240, 212, 140))); c.ellipse((65, 42), 3.0, 5.0, ramp(SKIN_M[1], SKIN_M[3], SKIN_M[5]))  # кисть за ухом
    c.capsule((81, 9), (83, 5), 2.2, .6, ramp((10, 10, 22), (30, 28, 56), (70, 66, 110)))
    S = ch.SCRIBE['mat']['skin']; c.capsule((20, 87), (27, 74), 5, 4, S)
    for i in range(3): c.capsule((26 + i * 4, 76 - i), (28 + i * 5, 68 - i), 2.0, 1.6, S); c.ellipse((28 + i * 5, 68 - i), 2.2, 2.6, ramp((8, 8, 20), (28, 26, 52)))


def bard(c):  # музыкантша без песни: веки опущены, у плеча гриф бивы
    peasant(ch.BARD, tired=1, woman=True)(c); W = ramp((66, 32, 36), (160, 92, 60), (226, 160, 104)); c.capsule((70, 88), (80, 30), 3.4, 2.4, W); c.capsule((80, 30), (72, 20), 2.6, 1.8, W)
    for i in range(3): c.capsule((74 + i, 34 + i * 6), (83 + i, 32 + i * 6), 1.2, 1.2, W)
    D = ch.CAMELLIA; c.ellipse((25, 20), 5, 5, D); c.ellipse((25, 20), 1.6, 1.6, ramp((180, 130, 60), (250, 220, 130)))


def lady(look, kerchief=False, tired=0, child=False, skin=None):  # женщина с убранными волосами и шпилькой
    def fn(c):
        peasant({**look, 'mat': dict(look['mat'], beard=look['mat']['hair'])}, tired=tired, woman=not child, child=child, skin=skin)(c); hair = look['mat']['hair']
        c.ellipse((44, 6), 11, 8, hair); c.line((28, 11), (60, 1), (240, 206, 120), width=2); c.ellipse((27, 11), 3, 3, ramp((110, 30, 40), (226, 96, 96), (255, 190, 170)))
        c.poly([(24, 30), (28, 14), (44, 8), (60, 14), (65, 32), (57, 24), (46, 20), (36, 25), (29, 40)], hair, base=1, round_=5, folds=[((44, 9), (34, 24), 3), ((46, 9), (58, 22), 3)]); strands(c, hair, [((43, 10), (27, 33), -4, 2), ((41, 11), (31, 24), -2, 0), ((48, 10), (62, 27), 3, 2), ((52, 11), (59, 21), 2, 0)])
        if kerchief: c.poly([(23, 22), (30, 9), (45, 4), (60, 9), (66, 22), (44, 14)], ramp((120, 124, 140), (214, 218, 226), (250, 250, 252)), base=2, round_=4)
    return fn


def saya(c):  # Саё видна как сквозь пар: лицо, которое почти забыто
    lady(ch.SAYO)(c)
    for i in range(3): c.line((14 + i * 5, 80 - i * 4), (18 + i * 5, 60 - i * 5), (220, 232, 250), glow=True)


def bare(c):  # Юкари без маски: шрам на щеке, маска на плече
    lady(ch.YUKARI, tired=0)(c); c.line((60, 45), (56, 54), (190, 96, 90), width=1); MASK_ = ramp((136, 128, 134), (230, 226, 224), (254, 252, 250))
    c.poly([(8, 60), (22, 56), (28, 66), (24, 82), (12, 84), (5, 72)], MASK_, base=2, round_=4); c.line((10, 68), (15, 67), (226, 44, 48), width=2); c.line((19, 66), (24, 65), (226, 44, 48), width=2)


def scar(c, path):  # зажившая полоска: тень с одной стороны, светлый край с другой
    for a, b in zip(path, path[1:]): c.line((a[0] + 1, a[1]), (b[0] + 1, b[1]), SKIN_M[6]); c.line(a, b, (150, 78, 66))


def hunter(c):  # Хаяо: широкая шляпа, шрам через глаз, краска ветра на щеках
    peasant(ch.HAYAO_FACE, stern=True)(c); H = ch.HAYAO['mat']['hat']; scar(c, [(57.5, 29), (56.6, 34)]); scar(c, [(58.8, 45), (57.4, 50), (58, 54)])
    c.poly([(0, 30), (30, 6), (57, 6), (87, 30), (64, 25), (44, 23), (23, 25)], H, base=2, folds=[((44, 7), (x, 27), 0) for x in (12, 28, 44, 60, 76)]); c.line((26, 20), (62, 20), (206, 72, 56), width=3)
    c.poly([(26, 62), (60, 62), (66, 72), (44, 80), (22, 72)], ramp((86, 28, 34), (196, 66, 56), (240, 128, 96)), base=2, round_=6)


def paper_boy(c):  # ребёнок в бумажной маске палача
    peasant(ch.BOY, child=True)(c); c.poly([(25, 25), (64, 24), (66, 42), (57, 58), (46, 62), (34, 58), (25, 44)], ramp((150, 146, 150), (236, 232, 224), (255, 254, 250)), base=2, round_=3)
    for x in (36, 54): c.ellipse((x, 39), 4, 3, ramp((20, 16, 28), (40, 30, 44), (70, 56, 74)))
    c.line((38, 52), (52, 50), (206, 60, 62), width=2); c.line((44, 25), (45, 60), (190, 184, 180))


SKIN_SEA = ((8, 26, 44), (20, 54, 74), (42, 92, 108), (78, 136, 146), (124, 178, 182), (172, 214, 210), (222, 244, 236))


def wave(c):  # море, у которого проступило лицо: веки закрыты, вместо волос стекает вода
    x, y = c.x, c.y; half = np.interp(y, [2, 14, 34, 62, 88], [10, 27, 35, 39, 44]) + 1.5 * np.sin(y * .45); m = np.abs(x - 44.5) < half
    c.shade(m, .34 - .24 * np.abs(x - 44.5) / 44 + .13 * np.sin(x * .55 + np.sin(y * .11) * 2.4) + (30 - y) * .003, [(6, 16, 32), (12, 34, 54), (24, 60, 82), (52, 104, 122), (110, 168, 176)], dither=.5)
    neck(c, SKIN_SEA[:5], True, collar=False); human(c, SKIN_SEA, woman=True, tired=1, lips=(58, 104, 122), iris=(20, 54, 74), brow=(28, 66, 86))
    for side in (-1, 1):  # закрытые веки: глаз под ними выпуклый
        ex, ey = 44.5 + side * 8.2, 40.4; q = np.clip(1 - ((x - ex) / 5.6) ** 2, 0, 1); d = y - ey
        c.shade((np.abs(x - ex) < 5.6) & (d > -4.0 * q) & (d < 2.4 * q), .72 - d * .07 - np.abs(x - ex) * .03, SKIN_SEA, dither=.3); c._put((np.abs(x - ex) < 5.4) & (np.abs(d - 2.2 * q) < .6), (14, 40, 58), False, False)
        for k in range(3): c.line((ex - 3 + k * 3, ey + 2.6), (ex - 3.6 + k * 3.4, ey + 4.2), (20, 54, 74))
        for k, (dx, y0, y1) in enumerate(((-2, 45, 53), (2.6, 46, 60))): c.line((ex + dx, y0), (ex + dx - side * .6, y1), (214, 244, 238)); c.dot((round(ex + dx - side * .6), y1 + 1), (244, 255, 250), glow=False)
    sides = ((-1, 24), (1, 65))
    top = (y < 27 - 7 * np.sin(np.clip((x - 25) / 39, 0, 1) * math.pi) + 1.4 * np.sin(x * .9)) & m; hair = (((x < 27.5 + 1.6 * np.sin(y * .3)) | (x > 61.5 + 1.6 * np.sin(y * .3 + 2))) & (y < 76)) & m
    c.shade(top | hair, .42 + .3 * np.sin(x * 1.05 + np.sin(y * .13) * 2.2 + (x - 44) * np.clip(24 - y, 0, 30) * .012) + (24 - y) * .008, [(10, 30, 50), (18, 56, 78), (38, 96, 114), (88, 156, 166), (176, 224, 220)], dither=.4)
    for i in range(26):  # пена гребня: мелкие брызги, а не пальцы
        a = i / 25 * math.pi; rr = 2.6 - 1.2 * abs(math.cos(a * 5)); c.ellipse((44.5 - math.cos(a) * (28 + i % 3), 24 - math.sin(a) * (17 + i % 2 * 2)), rr, rr * .8, ramp((92, 150, 162), (186, 226, 222), (246, 255, 252)))
    for fx, fy in ((9, 20), (80, 18), (15, 11), (73, 9), (6, 34), (84, 33)): c.spot(fx, fy, 1.1, 1.1, (206, 240, 234))


def nun(c):  # О-Сэй: белый платок, ровная спина, глаза, которые не хотят видеть
    peasant(ch.OSEI_FACE, stern=True, tired=1, old=True, woman=True)(c); HOOD = ch.OSEI['mat']['hood']
    c.poly([(16, 62), (18, 24), (30, 7), (46, 3), (61, 9), (70, 26), (72, 60), (64, 66), (64, 34), (56, 20), (44, 16), (32, 21), (26, 36), (26, 66)], HOOD, base=2, round_=6, folds=[((40, 5), (22, 34), 0), ((50, 5), (66, 32), 1), ((20, 30), (22, 60), 0)])
    c.poly([(20, 64), (44, 74), (68, 64), (76, 88), (12, 88)], HOOD, base=1, round_=6, folds=[((44, 74), (44, 88), 0)])
    for i in range(7): c.ellipse((24 + i * 6.6, 76 + math.sin(i / 6 * math.pi) * 7), 2.6, 2.6, ramp((110, 60, 30), (222, 150, 74), (255, 216, 150)))


DRAWN = {'young_scribe': (peasant(ch.YOUNG_SCRIBE), (190, 210, 255)), 'nameless': (peasant(ch.NAMELESS, band=True, tired=1), (210, 214, 255)), 'o_sei': (nun, (255, 226, 180)), 'pilgrim_man': (peasant(ch.PILGRIM_M, band=True), (255, 226, 190)), 'pilgrim_woman': (lady(ch.PILGRIM_W), (255, 214, 180)), 'pilgrim_old': (peasant(ch.PILGRIM_O, beard=True, hat=True), (255, 226, 190)),
    'miharu': (lady(ch.MIHARU, kerchief=True), (255, 214, 170)), 'sayo': (saya, (200, 220, 255)), 'yukari': (bare, (255, 206, 180)), 'hayao': (hunter, (255, 214, 160)), 'boy': (paper_boy, (255, 226, 190)), 'kiku': (peasant(ch.KIKU, child=True), (255, 214, 180)), 'sea': (wave, (180, 240, 240)),
    'avenger': (peasant(ch.AVENGER, beard=True, stern=True, tired=1), (255, 214, 180)), 'tami_son': (peasant(ch.TAMI_SON, beard=True, band=True), (255, 226, 190)), 'fisher': (peasant(ch.FISHER, hat=True), (255, 226, 190)), 'trader': (peasant(ch.TRADER, band=True), (255, 226, 190)), 'scribe': (scribe, (190, 190, 255)), 'bard': (bard, (255, 180, 190)), 'teru': (peasant(ch.TERU), (190, 220, 255)), 'puppeteer': (peasant(ch.MILLER, stern=True, tired=1), (255, 170, 150)), 'ferryman': (ferryman, (150, 230, 236)), 'tami': (tami, (180, 200, 236)), 'rei': (rei, (150, 200, 255)), 'headman': (peasant(ch.HEADMAN, beard=True, stern=True), (255, 190, 140)), 'old_man': (peasant(ch.OLD_MAN, hat=True, beard=True, tired=1), (255, 200, 150)), 'miller': (peasant(ch.MILLER, band=True, tired=1), (255, 200, 150)), 'villager': (peasant(ch.VILLAGER, band=True), (255, 200, 150)), 'mask': (mask, (255, 170, 150)),
    'o_rin': (orin, (255, 190, 180)), 'smith': (smith, (255, 186, 130)), 'lamplighter': (lamplighter, (255, 170, 120))}


if __name__ == '__main__':
    os.makedirs('assets/portraits', exist_ok=True); Canvas.zoom = 1
    for name, look in FACES.items(): portrait(*look).save(f'assets/portraits/{name}.png', optimize=True)
    for name, (fn, rim) in DRAWN.items():
        c = Thing(SIZE, SIZE); fn(c); c.finish(rim, .35).save(f'assets/portraits/{name}.png', optimize=True)
