"""Рэй, враги, босс и манекен. Запуск из корня проекта: python3 tools/art/characters.py"""
import json, math, os, sys
from rig import *

W, H, FOOT = 96, 64, (48, 63)
OUT = 'assets/characters/'
META = {}


# --- Детали внешности ---------------------------------------------------------
def scarf(mat, length=17, lift=0):
    def fn(k):
        P, s = k['P'], k['s']; w = P['wind']
        a = 160 - w * 9 + lift
        for d, l in ((6, .8), (0, 1.0)):
            ribbon(k['c'], ang(k['neck'], 180, 1.5 * s), length * l * s, 6, a - d * 1.6, 17, P['phase'] * 1 - d * .15, 1.9 * s, .8 * s, mat if d == 0 else [mat[0], mat[0], mat[1], mat[2]], droop=26 - w * 9)
    return fn


def scarf_wrap(mat):
    def fn(k):
        s = k['s']; n = k['neck']
        k['c'].capsule((n[0] - 2.6 * s, n[1] + .2 * s), (n[0] + 2.8 * s, n[1] + .4 * s), 1.9 * s, 1.7 * s, mat)
    return fn


def cape(mat, length=17, width=1.0, hem=None, torn=1.6):
    def fn(k):
        s, P = k['s'], k['P']
        cloak(k['c'], ang(k['shoulder_b'], k['side'], -1.5 * s), ang(k['chest'], k['side'], k['w'] * .2), length * s, 100 + P['wind'] * 11 + P['lean'] * .3,
              9 + abs(P['wind']) * 1.5, P['phase'], 26 * width, mat, k['gy'] - 1, hem=hem, torn=torn * s)
    return fn


def rei_head(k):
    c, s, h, u = k['c'], k['s'], k['head'], k['up']; f = k['side']; m = k['m']
    # волосы, пучок, белая полумаска и холодный глаз
    ribbon(c, ang(ang(h, u, 3.4 * s), f, -2.6 * s), 8 * s, 4, 165 - k['P']['wind'] * 8, 18, k['P']['phase'] + 1, 1.5 * s, .6 * s, m['hair'], droop=40)
    c.ellipse(ang(ang(h, u, 1.3 * s), f, -.8 * s), 4.0 * s, 3.3 * s, m['hair'])
    c.ellipse(ang(ang(h, u, 4.4 * s), f, -2.6 * s), 1.6 * s, 1.4 * s, m['hair'])
    c.poly([ang(ang(h, f, -.2 * s), u, .2 * s), ang(ang(h, f, 3.9 * s), u, .4 * s), ang(ang(h, f, 3.6 * s), u, -3.0 * s), ang(ang(h, f, .8 * s), u, -3.4 * s)], m['mask'], base=2)
    c.line(ang(ang(h, f, .8 * s), u, 1.0 * s), ang(ang(h, f, 4.0 * s), u, 1.0 * s), (30, 24, 40))
    c.dot(ang(ang(h, f, 2.6 * s), u, 1.0 * s), (150, 235, 255)); c.dot(ang(ang(h, f, 3.6 * s), u, 1.0 * s), (90, 170, 235))


def straw_hat(k):
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; m = k['m']
    c.dot(ang(ang(h, f, 2.6 * s), u, .2 * s), (255, 150, 90))
    c.poly([ang(ang(h, f, -9.0 * s), u, .6 * s), ang(ang(h, f, -1 * s), u, 6.4 * s), ang(ang(h, f, 1 * s), u, 6.4 * s), ang(ang(h, f, 9.0 * s), u, .6 * s), ang(ang(h, f, 0), u, 1.8 * s)], m['hat'], base=2,
           folds=[(ang(ang(h, u, 6 * s), f, 0), ang(ang(h, f, -5 * s), u, 1.2 * s), 1), (ang(h, u, 6 * s), ang(ang(h, f, 4.5 * s), u, 1.4 * s), 1), (ang(h, u, 6 * s), ang(h, u, 2 * s), 1)])


def fox_mask(k):
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; m = k['m']
    c.ellipse(ang(h, u, .8 * s), 4.4 * s, 4.4 * s, m['hood'])
    for d in (-1.6, 2.2): c.poly([ang(ang(h, f, (d - 1.6) * s), u, 3.4 * s), ang(ang(h, f, (d - .4) * s), u, 8.2 * s), ang(ang(h, f, (d + 1.6) * s), u, 3.2 * s)], m['mask'], base=1)
    c.poly([ang(ang(h, f, -.4 * s), u, 3.0 * s), ang(ang(h, f, 4.2 * s), u, 2.4 * s), ang(ang(h, f, 5.4 * s), u, -1.4 * s), ang(ang(h, f, 2.4 * s), u, -3.6 * s), ang(ang(h, f, .2 * s), u, -2 * s)], m['mask'], base=2)
    c.line(ang(ang(h, f, 1.2 * s), u, 1.6 * s), ang(ang(h, f, 3.6 * s), u, .4 * s), (14, 40, 46)); c.dot(ang(ang(h, f, 2.6 * s), u, .9 * s), (130, 255, 235)); c.dot(ang(ang(h, f, 3.4 * s), u, .4 * s), (130, 255, 235))
    c.line(ang(ang(h, f, 2.4 * s), u, -1.6 * s), ang(ang(h, f, 4.6 * s), u, -1.4 * s), (190, 60, 70))


def skull_helm(horn=1.0, crest=(170, 134, 84)):
    def fn(k):
        c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; m = k['m']
        for d, l in ((-2.2, 7), (2.6, 7.5)):
            a = ang(ang(h, f, d * s), u, 3.4 * s); b = ang(a, u + d * 17, l * .55 * s * horn); e = ang(b, u - d * 4, l * .5 * s * horn)
            c.capsule(a, b, 1.1 * s, .9 * s, ramp(tuple(v // 3 for v in crest), crest)); c.capsule(b, e, .9 * s, .35 * s, ramp(tuple(v // 3 for v in crest), crest), sep=False)
        c.ellipse(ang(h, u, 1.5 * s), 4.8 * s, 3.9 * s, m['helm'])
        c.poly([ang(ang(h, f, -6.4 * s), u, -2.2 * s), ang(ang(h, f, -4.8 * s), u, 1.8 * s), ang(ang(h, f, 5.4 * s), u, 1.8 * s), ang(ang(h, f, 5.6 * s), u, .6 * s), ang(ang(h, f, -2.0 * s), u, .2 * s), ang(ang(h, f, -3.0 * s), u, -3.6 * s)], m['helm'], base=1)
        c.poly([ang(ang(h, f, .6 * s), u, .2 * s), ang(ang(h, f, 4.2 * s), u, .2 * s), ang(ang(h, f, 4.2 * s), u, -3.0 * s), ang(ang(h, f, 1.6 * s), u, -4.2 * s)], m['mask'], base=1)
        e = k['P'].get('eye', (255, 84, 58))
        c.line(ang(ang(h, f, 1.8 * s), u, -.5 * s), ang(ang(h, f, 3.8 * s), u, -.7 * s), e, width=max(1, round(s * .6)), glow=True)
        if s > 1.4:
            for d in range(3): c.line(ang(ang(h, f, (2.0 + d) * s), u, -2.4 * s), ang(ang(h, f, (2.0 + d) * s), u, -3.0 * s), (214, 200, 182))
    return fn


def armour(rows=3, lace=(126, 38, 46)):
    def fn(k):
        c, s, P = k['c'], k['s'], k['P']; m = k['m']; f, u, w = k['side'], k['up'], k['w']
        for i in range(rows):  # пластины на груди
            t = (i + .5) / (rows + .3); p = mix(k['chest'], k['hip'], t)
            c.capsule(ang(p, f, -w * .44), ang(p, f, w * .46), 1.5 * s, 1.5 * s, m['plate'], shade=.05)
            c.line(ang(ang(p, f, -w * .4), u, -1.3 * s), ang(ang(p, f, w * .4), u, -1.3 * s), lace)
            if s > 1.4:
                for d in (-.3, -.1, .1, .3): q = ang(p, f, w * d); c.line(q, ang(q, u, -1.4 * s), lace)
                q = ang(p, f, w * (.22 - i * .13)); c.line(ang(q, u, .9 * s), ang(ang(q, f, 2.2 * s), u, .2 * s), m['plate'][0])
        for d in (-.62, 0, .62):  # пластины на бёдрах
            a = ang(k['hip'], f, w * d); b = ang(a, 90 + d * 26, 6.5 * s)
            c.poly([ang(a, f, -2.3 * s), ang(a, f, 2.3 * s), (b[0] + 2.7 * s, b[1]), (b[0] - 2.7 * s, b[1])], m['plate'], folds=[((b[0] - 2.4 * s, b[1] - 2 * s), (b[0] + 2.4 * s, b[1] - 2 * s), 0)])
            c.line((b[0] - 2 * s, b[1] - 3 * s), (b[0] + 2 * s, b[1] - 3 * s), lace)
    return fn


def pauldron(size=1.0, which='shoulder_f'):
    def fn(k):
        c, s = k['c'], k['s'] * size; p = k[which]; m = k['m']; a = 90 + (k['P']['arm'][0] - 90) * .35 if which == 'shoulder_f' else 95
        for i in range(3):
            q = ang(p, a, (i * 2.0 - .8) * s)
            c.capsule(ang(q, a - 90, (2.2 + i * .45) * s), ang(q, a + 90, (2.2 + i * .45) * s), 1.45 * s, 1.45 * s, m['plate'], shade=.1 - i * .08)
    return fn


def patches(k):  # рваная ткань и бинты
    c, s = k['c'], k['s']; m = k['m']
    p = mix(k['chest'], k['hip'], .5)
    c.line(ang(p, k['side'], -k['w'] * .3), ang(ang(p, k['side'], k['w'] * .3), k['up'], 2 * s), m['sash'][1])


def bandage(k):
    c, s = k['c'], k['s']
    e = mix(k['hand_f'], k['shoulder_f'], .22)
    c.ellipse(e, 1.5 * s, 1.4 * s, k['m']['mask'])


def tower_shield(k):
    if not k['P'].get('has_shield', True): return
    c, s, m = k['c'], k['s'], k['m']; x, y, tilt = k['P']['shield']
    q = (k['gx'] + x * s, k['gy'] + y * s); u = -90 + tilt; f = tilt
    def pt(a, b): return ang(ang(q, f, a * s), u, b * s)
    c.poly([pt(-4.6, -12), pt(-4.6, 14), pt(0, 17), pt(4.6, 14), pt(4.6, -12), pt(0, -14.6)], m['plate'], base=0)
    c.poly([pt(-3.3, -10.6), pt(-3.3, 12.8), pt(0, 15.0), pt(3.3, 12.8), pt(3.3, -10.6), pt(0, -12.6)], m['shield'], base=1, folds=[(pt(0, 14), pt(0, -12), 2)])
    for b in (8.5, -7.5): c.line(pt(-4, b), pt(4, b), m['gold'][2], width=max(1, round(s * .7)))
    for (a, b), (d, e) in (((-2.6, 7), (-.8, 4.4)), ((1.0, -5), (2.8, -2.6)), ((1.4, 10), (2.6, 8.4)), ((-2.4, -8.6), (-1.0, -9.6))):  # зарубки
        c.line(pt(a, b), pt(d, e), m['shield'][0]); c.line(pt(a + .5, b + .3), pt(d + .5, e + .3), m['shield'][3])
    c.ellipse(pt(0, .6), 3.0 * s, 3.4 * s, m['gold']); c.ellipse(pt(0, .6), 1.8 * s, 2.1 * s, ramp((70, 12, 24), (196, 44, 48)))
    for a, b in ((-3.4, 11.4), (3.4, 11.4), (-3.4, -10), (3.4, -10)): c.dot(pt(a, b), m['gold'][3], glow=False)


def sode(size=1.0, lace=(196, 50, 56)):  # наплечник из лакированных пластин со шнуром
    def fn(k):
        c, s = k['c'], k['s'] * size; p = k['shoulder_f']; a = 90 + (k['P']['arm'][0] - 90) * .45
        for i in range(2):
            q = ang(p, a, (i * 2.3 - 1.0) * s); w = (2.2 + i * .5) * s
            c.capsule(ang(q, a - 90, w), ang(q, a + 90, w), 1.5 * s, 1.5 * s, k['m']['plate'], shade=.2 - i * .12)
            if i: c.dot(ang(q, a + 180, 1.0 * s), lace, glow=False)
    return fn


def arrows(k):  # стрелы, которые так и остались в спине
    c, s, u = k['c'], k['s'], k['up']
    for t, d, l, tone in ((.12, 196, 9, (178, 150, 116)), (.42, 172, 7.5, (140, 114, 92))):
        p = ang(mix(k['chest'], k['hip'], t), k['side'], -k['w'] * .3); a = d + k['P']['lean'] * .8; e = ang(p, a, l * s)
        c.line(p, e, tone, sep=True)
        for o in (-1, 1): c.line(e, ang(e, a + 180 + o * 32, 2.2 * s), (150, 138, 136))


def straw_coat(k):  # соломенная накидка мино
    c, s = k['c'], k['s']; w = k['w']; P = k['P']
    straw = ramp((70, 52, 42), (158, 124, 78), (214, 182, 122))
    for row, (t, l) in enumerate(((.5, 6.5), (.02, 6.0))):
        p = mix(k['chest'], k['hip'], t)
        for i in range(6):
            q = ang(p, k['side'], (-.62 + i * .2) * w); a = 104 - i * 5 + P['wind'] * 6 + math.sin(P['phase'] + i) * 3
            c.capsule(q, ang(q, a, (l - i % 2) * s), 1.0 * s, .6 * s, straw, sep=False, shade=.1 - (i % 2) * .35 - row * -.05)


def runes(color):  # светящиеся знаки на одежде
    def fn(k):
        c, s = k['c'], k['s']; h, f = k['hip'], k['side']
        for x, y in ((.8, 4.2),):
            q = (h[0] + x * s, h[1] + y * s); c.line(q, (q[0], q[1] + 1.6 * s), color, glow=True)
        q = mix(k['chest'], h, .35); c.dot(ang(q, f, k['w'] * .28), color)
    return fn


def tassels(k):  # золотые шнуры с кистями на груди
    c, s, m = k['c'], k['s'], k['m']; f = k['side']
    a, b = ang(k['chest'], f, -k['w'] * .1), ang(k['chest'], f, k['w'] * .42); low = ang(mix(a, b, .5), 90, 4.2 * s)
    c.line(a, low, m['gold'][1], width=2); c.line(low, b, m['gold'][2], width=2)
    ribbon(c, low, 5 * s, 3, 92 + k['P']['wind'] * 10, 16, k['P']['phase'], 1.1 * s, .8 * s, RED)


# --- Внешность ----------------------------------------------------------------
RED = ramp((74, 14, 34), (176, 38, 52), (226, 84, 78))
REI = dict(scale=1.0, leg=8.2, torso=9.0, width=8.6, arm=5.4, arm_w=2.0, thigh=2.5, shin=2.1, skirt=6.6, knot=8, fall=.34,
    mat=dict(trim=ramp((96, 100, 138), (206, 212, 236), (246, 248, 255)), wrap=ramp((74, 72, 100), (164, 162, 190), (214, 214, 232)), plate=ramp((30, 24, 46), (84, 74, 116), (158, 148, 194)), torso=ramp((36, 41, 78), (86, 98, 158), (146, 164, 224)), skirt=ramp((26, 28, 56), (62, 70, 120), (104, 118, 176)), leg=ramp((26, 28, 52), (58, 64, 106)), shin=ramp((26, 28, 50), (70, 76, 116)), boot=ramp((14, 12, 24), (44, 38, 56)),
             sleeve=ramp((38, 43, 78), (94, 106, 166), (156, 174, 230)), skin=ramp((92, 70, 84), (204, 178, 172)), sash=RED, sheath=(44, 26, 46), hair=ramp((14, 13, 26), (38, 38, 66), (76, 84, 130)), mask=ramp((120, 122, 156), (214, 218, 236), (246, 248, 255))),
    behind=[cape(ramp((16, 14, 32), (36, 34, 66), (62, 62, 104)), 16, .95, torn=1.4), scarf(RED, 18)], body=[], face=[rei_head, scarf_wrap(RED)], front=[sode(.82)],
    weapon=katana(18, (226, 246, 255), (104, 176, 236)), rim=(150, 186, 255), rim_power=.42)

FALLEN = dict(scale=1.04, leg=8.0, torso=9.0, width=9.8, arm=5.4, arm_w=2.2, thigh=2.7, shin=2.2, skirt=4.0, fall=.46,
    mat=dict(wrap=ramp((46, 38, 40), (128, 112, 100)), torso=ramp((44, 32, 38), (92, 70, 66)), skirt=ramp((38, 26, 34), (78, 54, 54)), leg=ramp((34, 26, 32), (72, 54, 54)), shin=ramp((44, 34, 38), (100, 80, 74)), boot=ramp((22, 16, 20), (58, 44, 42)),
             sleeve=ramp((40, 30, 36), (84, 64, 62)), skin=ramp((40, 36, 40), (112, 104, 98)), sash=ramp((60, 16, 26), (128, 36, 42)), sheath=(40, 26, 30), plate=ramp((50, 38, 40), (124, 98, 82), (176, 146, 116)), helm=ramp((44, 34, 38), (110, 86, 76), (170, 140, 114)), mask=ramp((86, 74, 70), (176, 162, 142))),
    behind=[cape(ramp((40, 16, 24), (98, 36, 42), (150, 62, 58)), 15, .9, torn=2.6), arrows], body=[armour(3)], face=[skull_helm(.75)], front=[pauldron(.95)],
    weapon=katana(19, (214, 206, 204), (120, 106, 110), guard=(110, 84, 56), glow=False), rim=(196, 160, 150), rim_power=.35)

DUEL = dict(scale=1.02, leg=8.6, torso=9.2, width=8.2, arm=5.8, arm_w=2.0, thigh=2.5, shin=2.0, skirt=8.0, knot=8, drape=3.6, fall=.44,
    mat=dict(trim=ramp((96, 76, 66), (212, 184, 146)), wrap=ramp((70, 56, 54), (166, 142, 118)), torso=ramp((78, 34, 48), (160, 78, 80), (210, 126, 112)), skirt=ramp((46, 26, 42), (102, 58, 72), (142, 90, 98)), leg=ramp((40, 24, 38), (84, 50, 62)), shin=ramp((60, 44, 50), (136, 108, 98)), boot=ramp((30, 20, 24), (90, 66, 50)),
             sleeve=ramp((70, 30, 46), (148, 72, 78), (200, 118, 108)), skin=ramp((70, 54, 60), (166, 140, 124)), sash=ramp((104, 78, 44), (206, 170, 98)), sheath=(52, 28, 34), hat=ramp((82, 62, 48), (178, 146, 94), (226, 200, 144)), mask=ramp((90, 80, 76), (190, 176, 152))),
    behind=[scarf(ramp((60, 46, 40), (140, 116, 82)), 9, 10)], body=[straw_coat], face=[straw_hat], front=[bandage],
    weapon=katana(20, (244, 236, 226), (166, 146, 140), glow=False), rim=(226, 176, 160), rim_power=.35)

HUNT = dict(scale=1.04, leg=8.4, torso=9.0, width=8.0, arm=6.0, arm_w=1.9, thigh=2.3, shin=1.9, skirt=6.0, knot=9, fall=.42,
    mat=dict(trim=ramp((20, 84, 92), (86, 226, 210)), wrap=ramp((34, 60, 68), (104, 150, 150)), torso=ramp((20, 44, 56), (48, 100, 108), (92, 164, 164)), skirt=ramp((16, 32, 44), (36, 74, 86), (64, 118, 124)), leg=ramp((14, 28, 40), (32, 64, 76)), shin=ramp((18, 36, 46), (52, 96, 102)), boot=ramp((10, 20, 28), (34, 58, 64)),
             sleeve=ramp((18, 40, 52), (46, 96, 104), (88, 156, 158)), skin=ramp((24, 40, 48), (92, 126, 124)), sash=ramp((24, 90, 94), (74, 206, 194)), hood=ramp((14, 34, 46), (40, 86, 96)), mask=ramp((116, 134, 134), (222, 232, 222), (255, 255, 246))),
    behind=[cape(ramp((12, 30, 42), (28, 68, 82), (56, 116, 124)), 18, 1.0, torn=2.4), scarf(ramp((20, 84, 92), (70, 196, 188)), 14, 6)], body=[runes((120, 255, 232))], face=[fox_mask], front=[],
    weapon=katana(22, (206, 255, 244), (70, 204, 190), guard=(60, 110, 110)), rim=(130, 230, 215), rim_power=.38)

GW, GH, GF = 176, 112, (88, 111)
BOSS = dict(scale=1.9, leg=7.6, torso=9.6, width=13.0, arm=5.8, arm_w=2.5, thigh=3.1, shin=2.6, skirt=3.0, head=3.5,
    mat=dict(torso=ramp((36, 26, 38), (80, 58, 64)), skirt=ramp((34, 20, 32), (74, 40, 50)), leg=ramp((30, 22, 34), (70, 52, 60)), shin=ramp((44, 34, 42), (112, 88, 82), (160, 132, 112)), boot=ramp((24, 18, 26), (76, 58, 58)),
             sleeve=ramp((38, 28, 40), (88, 66, 70)), skin=ramp((40, 32, 40), (110, 92, 88)), sash=ramp((110, 80, 44), (206, 166, 92), (246, 216, 140)), plate=ramp((46, 32, 42), (122, 86, 80), (184, 144, 118)), helm=ramp((42, 30, 40), (108, 78, 76), (176, 138, 114)),
             mask=ramp((76, 14, 26), (168, 38, 44), (220, 86, 70)), kneepad=ramp((52, 38, 44), (138, 104, 92)), gold=ramp((92, 62, 38), (204, 160, 86), (250, 220, 140)), shield=ramp((44, 26, 36), (104, 56, 60), (150, 92, 82))),
    behind=[cape(ramp((52, 12, 28), (124, 28, 42), (184, 56, 58)), 23, 1.2, torn=2.6), pauldron(1.15, 'shoulder_b')], body=[armour(4, (176, 44, 50)), tassels], face=[skull_helm(1.25, (212, 172, 96))], front=[pauldron(1.3), tower_shield],
    weapon=katana(26, (236, 234, 244), (150, 144, 164), guard=(206, 166, 92), width=4, glow=False), rim=(210, 170, 170), rim_power=.32)


def basket(k):  # плетёная корзина комусо закрывает всю голову
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-3.6, 6), pt(3.8, 6), pt(5.2, -4.4), pt(-4.8, -4.4)], m['hat'], base=2, folds=[(pt(-4, 3), pt(4.4, 3), 1), (pt(-4.6, 0), pt(4.8, 0), 1), (pt(-4.8, -3), pt(5, -3), 1), (pt(0, 6), pt(0, -4), 1)])
    c.line(pt(1.6, 1.4), pt(4.2, 1.4), (22, 18, 30)); c.dot(pt(3.0, 1.4), (190, 130, 255))


def spear(front, back):
    def fn(k):
        c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']
        tip = ang(h, a, front * s)
        c.line(ang(h, a + 180, back * s), tip, (96, 124, 74), width=2, sep=True)
        for i in range(-back + 4, front, 9): c.line(ang(ang(h, a, i * s), a + 90, 1), ang(ang(h, a, i * s), a - 90, 1), (158, 184, 112))
        c.poly([ang(tip, a + 90, 2.2 * s), ang(tip, a, 9 * s), ang(tip, a - 90, 2.2 * s)], ramp((120, 126, 150), (214, 222, 238)), base=2)
        c.line(ang(tip, a + 90, 2 * s), ang(ang(tip, a + 180, 5 * s), a + 90, 3.4 * s), (150, 44, 60), width=2)
    return fn


def blind_face(k, sighted=False):  # седые волосы, борода и повязка на глазах
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.6, 2.6), 13 * s, 5, 150 - k['P']['wind'] * 8, 16, k['P']['phase'] + 1, 1.7 * s, .6 * s, m['hair'], droop=50)
    c.ellipse(pt(-.6, 1.6), 4.0 * s, 3.2 * s, m['hair']); c.ellipse(pt(-2.2, 5.0), 1.5 * s, 1.4 * s, m['hair'])
    if not sighted: c.line(pt(-3.6, 1.0), pt(4.0, .7), (150, 34, 50), width=max(2, round(1.9 * s)))
    if not sighted: ribbon(c, pt(-3.4, .9), 10 * s, 4, 165 - k['P']['wind'] * 9, 22, k['P']['phase'], 1.0 * s, .5 * s, RED, droop=25)
    ribbon(c, pt(2.6, -3.0), 8 * s, 4, 98 - k['P']['wind'] * 6, 10, k['P']['phase'] + 2, 1.7 * s, .4 * s, m['hair'])


SPEAR = dict(scale=1.04, leg=8.4, torso=9.4, width=8.6, arm=5.8, arm_w=2.1, thigh=2.5, shin=2.0, skirt=9.5, knot=8, drape=3.6, fall=.46,
    mat=dict(trim=ramp((66, 74, 70), (164, 172, 138)), wrap=ramp((56, 58, 56), (142, 146, 120)), torso=ramp((26, 40, 44), (64, 92, 88), (106, 142, 126)), skirt=ramp((20, 30, 36), (48, 70, 70), (78, 108, 98)), leg=ramp((18, 26, 32), (40, 58, 60)), shin=ramp((44, 48, 46), (104, 110, 92)), boot=ramp((26, 24, 26), (80, 70, 54)),
             sleeve=ramp((24, 38, 42), (60, 86, 84), (100, 134, 120)), skin=ramp((56, 52, 58), (138, 126, 118)), sash=ramp((62, 30, 74), (132, 76, 156)), hat=ramp((74, 60, 48), (164, 138, 92), (214, 190, 138))),
    behind=[scarf(ramp((50, 28, 66), (112, 66, 138)), 10, 8)], body=[patches], face=[basket], front=[], weapon=spear(25, 20), rim=(150, 200, 180), rim_power=.32)

MASTER = dict(scale=1.22, leg=8.4, torso=9.6, width=8.8, arm=6.0, arm_w=2.2, thigh=2.5, shin=2.0, skirt=10.0, knot=10, drape=6.4, fall=.46,
    mat=dict(trim=ramp((60, 52, 92), (120, 108, 168)), torso=ramp((86, 84, 108), (178, 176, 194), (224, 222, 232)), skirt=ramp((34, 30, 54), (74, 68, 104), (112, 104, 146)), leg=ramp((28, 26, 46), (60, 56, 88)), shin=ramp((70, 66, 80), (150, 144, 152)), mask=ramp((110, 100, 120), (210, 200, 206)), boot=ramp((30, 24, 30), (92, 76, 66)),
             sleeve=ramp((80, 78, 104), (170, 168, 190), (220, 218, 230)), skin=ramp((92, 74, 78), (190, 162, 148)), sash=RED, sheath=(52, 30, 40), hair=ramp((112, 112, 134), (206, 206, 220), (246, 246, 252))),
    behind=[cape(ramp((40, 34, 66), (84, 74, 122), (126, 114, 168)), 15, .9)], body=[], face=[blind_face], front=[bandage],
    weapon=katana(25, (246, 244, 255), (168, 160, 206), guard=(190, 160, 110)), rim=(190, 180, 255), rim_power=.36)


# --- Позы ---------------------------------------------------------------------
LOOPS = {'save', 'hurt_open', 'bare', 'idle_short', 'walk_short', 'kneel', 'raise', 'drop', 'wag', 'swim', 'reach', 'idle_anger', 'idle_sorrow', 'idle_empty', 'walk_anger', 'walk_sorrow', 'walk_empty', 'glide', 'idle', 'run', 'walk', 'fall', 'roar', 'stagger', 'cling', 'rest', 'guard', 'dodge'}


def rows_for(style, table, size=(W, H), foot=FOOT):
    out = []
    for name, poses in table:
        for i, p in enumerate(poses): p.setdefault('phase', i * .9)
        CLOTH.begin()
        if name in LOOPS: [draw(style, p, size, foot) for p in poses * 2]  # разогнать ткань, чтобы круг сошёлся
        out.append((name, [draw(style, p, size, foot) for p in poses]))
        CLOTH.reset()
    return out


def P(**k): return {**BASE, **k}


def breathe(p, n=8, bob=.9, sword=2):
    return [{**p, 'bob': p['bob'] + (math.sin(i / n * 2 * math.pi) * .5 + .5) * bob, 'blade': p['blade'] + math.sin(i / n * 2 * math.pi) * sword, 'phase': i / n * 2 * math.pi} for i in range(n)]


def fall_down(start, weapon_drop=True):
    kneel = P(bob=7, lean=22, back=(-8, 0), front=(3, 0), arm=(100, 80), off=(100, 60), blade=70, head=14)
    drop = P(bob=9.6, lean=62, back=(-13, 0), front=(-6, 0), arm=(120, 100), off=(60, 40), blade=20, head=6, hip=-2)
    lie = P(bob=10.6, eye=(90, 40, 40), lean=88, back=(-18, 0), front=(-14, 0), arm=(30, 8), off=(60, 20), blade=4, head=0, hip=-4)
    return keys([start, kneel, drop, lie], 8)


WIDE = dict(back=(-9, 0), front=(9, 0)); STEP = dict(back=(-7, 0), front=(6, 0))


def rei_poses():
    idle = P(back=(-5, 0), front=(5, 0), lean=5, arm=(70, 28), off=(120, 60), blade=52, bob=.6, wind=.4)
    run = cycle(12, 9.5, 6.5, P(lean=20, bob=1.4, arm=(118, 150), off=(80, 20), blade=172, wind=3.4, skirt=3, head=-10), sway=1.5, bob=2.0, arms=42)
    t = [('idle', breathe(idle)), ('run', run),
      ('jump', keys([P(bob=2, lean=10, back=(-7, 2), front=(3, 0), arm=(110, 130), blade=150, wind=1), P(bob=-1, lean=8, back=(-6, 2), front=(5, 9), arm=(100, 140), off=(-20, -60), blade=165, wind=-1.6, skirt=-1)], 3)),
      ('fall', [P(bob=-1, lean=4 + i, back=(-6, 7 + i % 2), front=(5, 3), arm=(60, 20), off=(-120 + i * 6, -80), blade=-10, wind=5.5, phase=i * 2.1, skirt=5) for i in range(3)]),
      ('land', keys([P(bob=6.5, lean=26, arm=(80, 40), off=(120, 90), blade=30, wind=3, **WIDE), idle], 4)),
      ('dodge', [P(bob=7.5, lean=54, back=(-15, 1 + i % 2), front=(5, 1), arm=(150, 170), off=(170, 180), blade=176, wind=4.5, phase=i * 1.6, skirt=5, head=-30) for i in range(4)])]
    up = P(lean=-6, arm=(-120, -80), blade=-140, two=True, bob=1, wind=1, **STEP)
    t += [('slash', strike(idle, up, P(lean=22, arm=(18, 14), blade=28, two=True, bob=2.5, wind=3, head=-8, **WIDE), P(lean=20, arm=(48, 60), blade=72, two=True, bob=2.5, wind=2, **WIDE))),
      ('slash_up', strike(P(lean=18, arm=(80, 70), blade=95, two=True, bob=2, **WIDE), P(lean=16, arm=(110, 100), blade=140, two=True, bob=3, wind=1, **WIDE), P(lean=6, arm=(-22, -34), blade=-38, two=True, bob=0, wind=3, **WIDE), P(lean=0, arm=(-70, -80), blade=-96, two=True, bob=0, wind=1.5, **STEP))),
      ('slash_wide', strike(P(lean=2, arm=(-60, -90), blade=-110, two=True, **WIDE), P(lean=-12, arm=(-150, 170), blade=-172, two=True, bob=2.5, wind=1.5, back=(-10, 0), front=(8, 0)), P(lean=28, arm=(6, 2), blade=6, two=True, bob=4.5, wind=4.5, head=-14, back=(-13, 0), front=(11, 0)), P(lean=26, arm=(60, 90), blade=104, two=True, bob=4, wind=3, back=(-12, 0), front=(10, 0)))),
      ('heavy', strike(P(lean=0, arm=(-70, -80), blade=-80, two=True, bob=1, **STEP), P(lean=-16, arm=(-108, -100), blade=-170, two=True, bob=1, wind=1, head=8, back=(-9, 0), front=(7, 0)), P(lean=36, arm=(26, 20), blade=30, two=True, bob=6, wind=5, head=-20, back=(-14, 0), front=(12, 0)), P(lean=36, arm=(56, 50), blade=50, two=True, bob=6.5, wind=3, head=-14, back=(-13, 0), front=(12, 0)))),
      ('launch', strike(P(lean=22, arm=(80, 80), blade=80, two=True, bob=5, **WIDE), P(lean=26, arm=(105, 110), blade=140, two=True, bob=7, wind=1, **WIDE), P(lean=-4, arm=(-50, -62), blade=-60, two=True, bob=-1, wind=5, **STEP), P(lean=-8, arm=(-85, -95), blade=-108, two=True, bob=-1, wind=3, **STEP))),
      ('air_slash', strike(P(lean=6, arm=(-60, -80), blade=-100, two=True, back=(-5, 6), front=(5, 9)), P(lean=-4, arm=(-120, -100), blade=-150, two=True, back=(-5, 6), front=(6, 10), wind=-1), P(lean=20, arm=(20, 16), blade=22, two=True, back=(-8, 8), front=(4, 10), wind=3), P(lean=18, arm=(60, 70), blade=80, two=True, back=(-7, 7), front=(4, 8), wind=3))),
      ('air_slam', strike(P(lean=0, arm=(-90, -90), blade=-90, two=True, back=(-5, 8), front=(5, 11)), P(lean=-10, arm=(-110, -100), blade=-150, two=True, back=(-5, 9), front=(6, 12), wind=-2), P(lean=30, arm=(64, 70), blade=76, two=True, back=(-9, 9), front=(3, 5), wind=6.5), P(lean=36, arm=(56, 50), blade=46, two=True, bob=7, wind=3, back=(-12, 0), front=(11, 0)))),
      ('thrust', strike(P(lean=20, arm=(150, 20), blade=0, bob=5, **WIDE), P(lean=6, arm=(170, 10), off=(20, 0), blade=0, bob=5, wind=1, **WIDE), P(lean=38, arm=(2, 0), off=(160, 190), blade=0, bob=6, wind=6, head=-24, back=(-17, 0), front=(12, 0)), P(lean=26, arm=(20, 8), blade=6, bob=4.5, wind=3, back=(-13, 0), front=(10, 0)))),
      ('guard', breathe(P(lean=-2, arm=(28, -50), blade=-112, two=True, bob=2.5, wind=.8, back=(-8, 0), front=(6, 0)), 4, .5, 1)),
      ('hurt', keys([P(lean=-24, head=16, arm=(120, 90), off=(20, -20), blade=120, bob=1.5, wind=-4, back=(-8, 0), front=(3, 4)), P(lean=-14, head=10, arm=(110, 80), off=(40, 0), blade=100, bob=3, wind=-1, back=(-9, 0), front=(3, 0))], 3)),
      ('death', fall_down(P(lean=-20, head=14, arm=(120, 90), blade=120, bob=2, **STEP))),
      ('cling', [P(lean=-4, head=8, hip=1, bob=-1, back=(3, 1 + i % 2 * .6), front=(5.5, 8), arm=(-52, -30), off=(120, 150), blade=-86, wind=-2.6, phase=i * 1.7, skirt=1) for i in range(3)])]
    return t


def swim_row():  # держится на воде: ноги работают, руки гребут
    return [('swim', [P(lean=30 + math.sin(a) * 3, head=-14, bob=2 + math.sin(a) * 1.2, back=(-9, 5 + math.sin(a) * 4), front=(-3, 5 - math.sin(a) * 4), arm=(40 + math.sin(a) * 46, 24 + math.sin(a) * 50), off=(70 - math.sin(a) * 46, 50 - math.sin(a) * 50), blade=168 + math.sin(a) * 6, wind=2.6, skirt=3, phase=a) for a in [i / 8 * 2 * math.pi for i in range(8)]])]


def rei(): return rows_for(REI, rei_poses() + swim_row())


def walk_of(p, n=12, stride=6.5, lift=3.5, arms=14): return cycle(n, stride, lift, p, 1, 1.1, arms)


def warrior():
    idle = P(lean=9, arm=(80, 52), off=(100, 50), blade=40, bob=2, **STEP)
    return rows_for(FALLEN, [('idle', breathe(idle)), ('walk', walk_of(P(lean=14, arm=(84, 60), off=(100, 50), blade=30, bob=2, wind=1))),
      ('attack', strike(idle, P(lean=-16, arm=(-112, -96), blade=-150, two=True, bob=3, head=8, back=(-10, 0), front=(8, 0)), P(lean=34, arm=(20, 18), blade=34, two=True, bob=5, wind=4, head=-14, back=(-13, 0), front=(11, 0)), P(lean=34, arm=(56, 60), blade=62, two=True, bob=6, wind=2, back=(-12, 0), front=(11, 0)))),
      ('stagger', keys([P(lean=-26, head=18, arm=(130, 100), off=(10, -30), blade=110, bob=3, wind=-3, back=(-9, 0), front=(4, 2)), P(lean=-18, head=22, arm=(110, 90), off=(60, 40), blade=100, bob=5, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))])


def duelist():
    idle = P(lean=6, arm=(100, 20), off=(110, 40), blade=-14, bob=1, back=(-7, 0), front=(6, 0))
    return rows_for(DUEL, [('idle', breathe(idle)), ('walk', walk_of(P(lean=13, arm=(104, 30), off=(100, 40), blade=0, bob=1.4, wind=1.6), 12, 7.5, 4.5, 20)),
      ('slash', strike(idle, P(lean=-8, arm=(172, 176), off=(30, 10), blade=176, bob=4, wind=.6, **WIDE), P(lean=32, arm=(4, 0), off=(160, 180), blade=2, bob=5, wind=5, head=-18, back=(-15, 0), front=(11, 0)), P(lean=26, arm=(30, 30), off=(150, 170), blade=36, bob=4, wind=2, back=(-12, 0), front=(10, 0)))),
      ('slash_up', strike(P(lean=26, arm=(60, 60), blade=70, bob=4, **WIDE), P(lean=20, arm=(105, 110), blade=140, bob=5, wind=1, **WIDE), P(lean=8, arm=(-24, -38), off=(120, 150), blade=-40, bob=0, wind=4, **WIDE), P(lean=0, arm=(-70, -84), blade=-100, bob=0, wind=2, **STEP))),
      ('stagger', keys([P(lean=-26, head=18, arm=(130, 100), off=(10, -30), blade=110, bob=3, wind=-3, back=(-9, 0), front=(4, 2)), P(lean=-16, head=18, arm=(110, 90), off=(60, 40), blade=100, bob=5, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))])


def hunter():
    idle = P(lean=16, arm=(110, 150), off=(70, 20), blade=168, bob=3.5, wind=1.4, head=-8, back=(-8, 0), front=(7, 0))
    return rows_for(HUNT, [('idle', breathe(idle, 8, 1.2)), ('walk', walk_of(P(lean=24, arm=(120, 160), off=(70, 20), blade=172, bob=3, wind=3, head=-14), 12, 8.5, 5, 16)),
      ('slash', strike(idle, P(lean=2, arm=(168, 180), off=(10, -10), blade=-178, bob=6, wind=1, back=(-12, 0), front=(6, 0)), P(lean=44, arm=(2, -2), off=(170, 190), blade=-2, bob=6.5, wind=7, head=-28, back=(-19, 0), front=(12, 0)), P(lean=30, arm=(30, 24), off=(140, 160), blade=30, bob=6, wind=3, back=(-14, 0), front=(10, 0)))),
      ('slash_up', strike(idle, P(lean=20, arm=(110, 110), blade=140, bob=5, **WIDE), P(lean=4, arm=(-24, -38), blade=-42, bob=1, wind=4, **WIDE), P(lean=0, arm=(-70, -84), blade=-100, bob=1, wind=2, **STEP))),
      ('stagger', keys([P(lean=-24, head=18, arm=(130, 100), off=(10, -30), blade=110, bob=3, wind=-3, back=(-9, 0), front=(4, 2)), P(lean=-16, head=18, arm=(110, 90), off=(60, 40), blade=100, bob=5, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))])


STAGGER = lambda: keys([P(lean=-26, head=18, arm=(130, 100), off=(10, -30), blade=110, bob=3, wind=-3, back=(-9, 0), front=(4, 2)), P(lean=-16, head=18, arm=(110, 90), off=(60, 40), blade=100, bob=5, back=(-10, 0), front=(5, 0))], 3)


def spearman():
    size, foot = (176, 64), (88, 63)
    idle = P(lean=8, arm=(70, 10), off=(80, 20), blade=-24, bob=1.4, back=(-8, 0), front=(6, 0))
    return rows_for(SPEAR, [('idle', breathe(idle)), ('walk', walk_of(P(lean=12, arm=(74, 14), off=(80, 20), blade=-18, bob=1.6, wind=1.4), 12, 6.5, 3.5, 8)),
      ('thrust', strike(idle, P(lean=-6, arm=(150, 30), off=(60, 0), blade=-2, bob=4, wind=.6, back=(-10, 0), front=(8, 0)), P(lean=36, arm=(4, -2), off=(150, 170), blade=0, bob=5.4, wind=5, head=-20, back=(-17, 0), front=(12, 0)), P(lean=26, arm=(24, 8), off=(130, 150), blade=4, bob=4.4, wind=2, back=(-13, 0), front=(10, 0)))),
      ('sweep', strike(idle, P(lean=-10, arm=(-140, -170), off=(40, 0), blade=-160, bob=4, wind=1, **WIDE), P(lean=24, arm=(30, 24), off=(150, 170), blade=22, bob=6, wind=5, head=-10, back=(-13, 0), front=(11, 0)), P(lean=20, arm=(90, 120), off=(140, 160), blade=130, bob=5, wind=3, **WIDE))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))], size, foot)


def teacher():  # учитель, пока он ещё видел
    keep = {**MASTER, 'face': [lambda k: blind_face(k, True)], 'front': []}
    return [row for row in master(keep) if row[0] in ('idle', 'walk', 'rest', 'slash')]


def master(style=MASTER):
    size, foot = (144, 80), (72, 79)
    rest = P(lean=22, head=16, arm=(80, 84), off=(70, 80), blade=90, bob=7.5, back=(-8, 0), front=(6, 0))
    idle = P(lean=3, head=6, arm=(96, 40), off=(110, 60), blade=100, bob=.8, wind=.6, back=(-5, 0), front=(5, 0))
    coil = P(lean=30, arm=(120, 160), off=(130, 170), blade=-178, bob=6, wind=1, head=-12, back=(-14, 0), front=(9, 0))
    dash = P(lean=46, arm=(2, -4), off=(170, 190), blade=-2, bob=6.6, wind=7, head=-30, back=(-20, 0), front=(13, 0))
    return rows_for(style, [('idle', breathe(idle)), ('walk', walk_of(P(lean=9, head=2, arm=(92, 44), off=(100, 50), blade=110, bob=1.2, wind=1.6), 12, 6.5, 3, 10)), ('rest', breathe(rest, 8, .5, 0)),
      ('slash', strike(idle, P(lean=-8, arm=(-130, -160), blade=-176, two=True, bob=3, wind=1, **WIDE), P(lean=28, arm=(8, 4), blade=8, two=True, bob=4, wind=4.5, head=-14, back=(-13, 0), front=(11, 0)), P(lean=24, arm=(56, 70), blade=80, two=True, bob=4, wind=2, **WIDE))),
      ('slash_up', strike(P(lean=24, arm=(60, 74), blade=84, two=True, bob=4, **WIDE), P(lean=20, arm=(104, 112), blade=146, two=True, bob=5, wind=1, **WIDE), P(lean=4, arm=(-26, -38), blade=-42, two=True, bob=0, wind=4, **WIDE), P(lean=0, arm=(-70, -84), blade=-100, two=True, bob=0, wind=2, **STEP))),
      ('iai', strike(idle, coil, dash, P(lean=30, arm=(30, 20), off=(150, 170), blade=24, bob=5, wind=3, back=(-14, 0), front=(10, 0)))),
      ('tap', strike(idle, P(lean=-6, arm=(-60, -70), off=(-50, -60), blade=92, bob=-.6, wind=.6, head=8, **STEP), P(lean=14, head=14, arm=(70, 80), off=(70, 80), blade=90, bob=4.4, wind=4, **WIDE), P(lean=12, head=16, arm=(74, 82), off=(70, 80), blade=90, bob=4.2, wind=1, **WIDE))),
      ('voices', strike(idle, P(lean=-10, head=14, arm=(60, -40), off=(70, -50), blade=-80, bob=1.6, wind=1.5, **WIDE), P(lean=10, head=-6, arm=(-20, -60), off=(10, -40), blade=-80, bob=2.4, wind=6, **WIDE), P(lean=6, arm=(20, -30), off=(40, -10), blade=-70, bob=2, wind=3, **WIDE))),
      ('stagger', STAGGER()), ('roar', [P(lean=-12 - i % 2 * 3, head=18, arm=(150, 175), off=(20, -30), blade=170, bob=2, wind=3 + i % 2, phase=i * 1.6, **WIDE) for i in range(4)]),
      ('death', fall_down(P(lean=-14, head=14, arm=(110, 90), blade=100, bob=3, **STEP)))], size, foot)


def spirit():
    """Голос: маска но, волосы и рваное одеяние без ног."""
    robe, hair, mask = ramp((52, 40, 92), (118, 100, 176), (178, 164, 226)), ramp((22, 18, 44), (52, 44, 92), (92, 82, 148)), ramp((150, 144, 170), (228, 222, 230), (255, 252, 250))
    def one(t, mouth=0.0, tilt=0.0, spread=0.0, eye=(30, 22, 44), rise=0.0, k=1.0):
        c = Canvas(64, 64); x, y = 32, 26 - rise
        for i, dx in enumerate((-6, -2, 2, 6)):  # полы одеяния тают книзу
            ribbon(c, (x + dx - tilt * .1, y + 8), (24 + (i % 2) * 5) * k, 5, 92 - dx * (1.2 + spread) + tilt, 13, t + i * 1.3, 4.2, .5, robe)
        for sgn in (-1, 1):  # рукава
            ribbon(c, (x + sgn * 4, y + 9), 15 * k, 4, 90 - sgn * (28 + spread * 9), 12, t + sgn, 3.2, 1.0, robe)
        c.ellipse((x, y + 8), 6.6, 5.4, robe)
        for sgn in (-1, 1): ribbon(c, (x + sgn * 4 - 1, y - 6), 25 * k, 6, 93 - sgn * (9 + spread * 4) + tilt, 12, t * 1.0 + sgn * 2, 2.6, .5, hair)
        c.ellipse((x - 1, y - 4), 7.0, 7.2, hair); c.ellipse((x + 1.4, y - 2), 5.2, 6.6, mask)
        c.line((x - 1.5, y - 5), (x + .6, y - 5.4), (70, 56, 84)); c.line((x + 3.2, y - 5.4), (x + 5, y - 5), (70, 56, 84))
        c.line((x - 1.4, y - 2.4), (x + .4, y - 2.4), eye, glow=True); c.line((x + 3.2, y - 2.4), (x + 4.8, y - 2.4), eye, glow=True)
        c.ellipse((x + 2.0, y + 2.0), 1.3 + mouth * .8, .7 + mouth * 2.2, ramp((90, 20, 60), (90, 20, 60)) if mouth < .5 else ramp((180, 90, 255), (240, 210, 255)), sep=False)
        return c.finish((200, 180, 255), .4)
    tau = 2 * math.pi
    def fade(im, a):
        v = np.array(im); v[..., 3] = (v[..., 3] * a).astype('uint8'); return Image.fromarray(v)
    calm = [one(i / 10 * tau, tilt=6 * math.sin(i / 10 * tau)) for i in range(10)]
    cry = [one(i * .7, m, spread=sp, tilt=tl, eye=(170, 90, 255) if m > .3 else (30, 22, 44)) for i, (m, sp, tl) in enumerate(((.1, .5, 6), (.3, 1.4, 10), (.5, 2.2, 12), (1, 3, -8), (1, 3, -10), (.8, 2.4, -6), (.5, 1.5, 0), (.3, .8, 2), (.1, .3, 3)))]
    hurt = [one(i * 1.3, .7, tilt=24 - i * 4, spread=1.5, eye=(255, 90, 90)) for i in range(3)]
    dead = [fade(one(i * .8, .9, tilt=10, spread=1 + i * .7, rise=i * 1.6, k=1 - i * .1, eye=(255, 90, 90)), 1 - i / 8) for i in range(8)]
    return [('idle', [fade(f, .9) for f in calm]), ('walk', [fade(f, .9) for f in calm]), ('voice', cry), ('stagger', hurt), ('death', dead)]

# --- Город без солнца ---------------------------------------------------------
def lamp_pole(front, back):
    """Шест с красным фонарём: горящий фонарь всегда висит отвесно."""
    def fn(k):
        c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']
        tip = ang(h, a, front * s); c.line(ang(h, a + 180, back * s), tip, (112, 74, 62), width=2, sep=True)
        if not k['P'].get('lamp', True): return
        sway = math.sin(k['P']['phase']) * 1.2 - k['P']['wind'] * .6; q = (tip[0] + sway, tip[1] + 6.5 * s)
        c.line(tip, (q[0], q[1] - 3 * s), (60, 40, 48))
        c.ellipse(q, 3.6 * s, 4.2 * s, ramp((126, 26, 30), (236, 92, 50), (255, 190, 110)))
        for d in (-2, 1): c.line((q[0] - 3 * s, q[1] + d * s), (q[0] + 3 * s, q[1] + d * s), (140, 36, 34))
        c.dot((q[0], q[1]), (255, 236, 170)); c.dot((q[0], q[1] + 1), (255, 236, 170))
    return fn


def shade_hood(k):  # закрытое лицо, только багровый глаз
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(0, .8), 4.3 * s, 4.4 * s, m['hood']); c.poly([pt(-4.6, 0), pt(-1, 5.4), pt(-7, 5.6)], m['hood'])
    c.line(pt(.4, .8), pt(4.2, .8), (18, 10, 20), width=max(2, round(1.6 * s))); c.dot(pt(2.4, .8), (255, 70, 80)); c.dot(pt(3.6, .8), (255, 70, 80))


def widow_head(k):  # белое лицо, высокая причёска со спицами, фата
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    for d, l in ((-3.2, 22), (-1.6, 26)): ribbon(c, pt(d, 1.5), l * s, 6, 112 - k['P']['wind'] * 8, 12, k['P']['phase'] + d, 2.2 * s, .6 * s, m['hair'], droop=26)
    c.ellipse(pt(.6, -.2), 3.7 * s, 4.1 * s, m['mask'])
    c.ellipse(pt(-1.0, 2.4), 4.4 * s, 3.0 * s, m['hair']); c.ellipse(pt(-2.6, 5.4), 2.8 * s, 2.3 * s, m['hair']); c.ellipse(pt(1.4, 5.0), 2.0 * s, 1.7 * s, m['hair'])
    for a in (28, 52, 128): c.line(pt(-1.4, 4.6), ang(pt(-1.4, 4.6), u + a - 90, 8 * s), (232, 190, 104))
    c.line(pt(1.2, .5), pt(2.0, .3), k['P'].get('eye', (190, 24, 44)), glow=True); c.line(pt(3.2, .3), pt(3.9, .4), k['P'].get('eye', (190, 24, 44)), glow=True)
    c.dot(pt(3.0, -2.2), (196, 26, 44)); c.dot(pt(2.4, -2.2), (196, 26, 44))


def fan(size):
    """Боевой веер: раскрыт, если в позе нет closed."""
    def fn(k):
        c, s, a = k['c'], k['s'], k['P']['blade']
        for h, b in ((k['hand_b'], k['P'].get('fan_b', a + 40)), (k['hand_f'], a)):
            if k['P'].get('closed'): c.line(h, ang(h, b, size * s), (232, 190, 104), width=2, sep=True); continue
            rim = [ang(h, b + d, size * s) for d in range(-60, 61, 15)]
            c.poly([h] + rim, RED, base=1, folds=[(h, r, 0 if i % 2 else 3) for i, r in enumerate(rim[1:-1])])
            for p, q in zip(rim, rim[1:]): c.line(p, q, (255, 214, 140), glow=True)
    return fn


def kimono(k):  # длинный подол с золотой каймой закрывает ноги
    c, s, P = k['c'], k['s'], k['P']; h, f, w = k['hip'], k['side'], k['w']; lo = k['gy'] - 1 if not P.get('air') else min(k['gy'] - 1, h[1] + 24 * s)
    sway = math.sin(P['phase']) * 1.4 * s; back = (9 + P['wind'] * 3.2) * s; fr = (6.5 + abs(P['front'][0]) * .25) * s
    a, b = (h[0] - back + sway, lo), (h[0] + fr, lo)
    c.poly([ang(h, f, -w * .55), ang(h, f, w * .56), (b[0] - 1 * s, h[1] + 10 * s), b, ((a[0] + b[0]) / 2, lo - 1.5 * s), a, (a[0] + 4 * s, h[1] + 11 * s)], k['m']['robe'],
           folds=[(h, (h[0] - 2 * s, lo), 0), (ang(h, f, w * .3), (h[0] + 3.5 * s, lo), 2), (ang(h, f, -w * .4), (a[0] + 5 * s, lo), 0)])
    c.line((a[0], lo - 1), ((a[0] + b[0]) / 2, lo - 2 * s), (232, 176, 96), width=2); c.line(((a[0] + b[0]) / 2, lo - 2 * s), (b[0], lo - 1), (232, 176, 96), width=2)
    for x, y in ((-4.5, 15), (2.6, 17.5), (-.6, 8.5), (-8, 19), (4.6, 11)):  # паучьи лилии
        q = (h[0] + x * s, h[1] + y * s)
        if q[1] > lo - 4: continue
        for d in (-150, -115, -65, -30): c.line(q, ang(q, d, 2.3 * s), (255, 150, 130))
        c.dot(q, (255, 226, 170), glow=False)


LAMP = dict(scale=1.06, leg=7.8, torso=9.4, width=9.4, arm=5.8, arm_w=2.3, thigh=2.7, shin=2.1, skirt=8.5, knot=7, drape=3.6, fall=.46,
    mat=dict(trim=ramp((92, 60, 60), (206, 154, 118)), wrap=ramp((68, 56, 58), (158, 136, 122)), torso=ramp((56, 30, 44), (122, 66, 74), (170, 102, 98)), skirt=ramp((38, 22, 40), (86, 48, 68), (122, 74, 90)), leg=ramp((30, 20, 34), (64, 42, 56)), shin=ramp((56, 46, 54), (128, 110, 106)), boot=ramp((26, 18, 24), (84, 60, 50)),
             sleeve=ramp((52, 28, 42), (114, 62, 72), (162, 98, 96)), skin=ramp((60, 48, 54), (148, 126, 116)), sash=ramp((94, 66, 40), (200, 148, 84)), hat=ramp((64, 46, 48), (142, 106, 84), (190, 152, 116))),
    behind=[], body=[patches], face=[straw_hat], front=[], weapon=lamp_pole(20, 16), rim=(255, 170, 130), rim_power=.36)

SHADE = dict(scale=1.0, leg=8.6, torso=8.8, width=7.6, arm=6.0, arm_w=1.8, thigh=2.2, shin=1.8, skirt=4.6, knot=11, fall=.36,
    mat=dict(wrap=ramp((40, 28, 48), (112, 88, 122)), plate=ramp((18, 12, 28), (54, 38, 66), (112, 84, 122)), torso=ramp((26, 18, 38), (62, 46, 80), (102, 80, 124)), skirt=ramp((20, 14, 32), (50, 36, 66), (82, 62, 102)), leg=ramp((18, 14, 30), (44, 34, 60)), shin=ramp((30, 22, 40), (76, 60, 90)), boot=ramp((12, 10, 20), (36, 28, 46)),
             sleeve=ramp((24, 18, 36), (58, 44, 76), (98, 78, 120)), skin=ramp((40, 30, 44), (104, 82, 92)), sash=RED, hood=ramp((22, 16, 34), (54, 40, 72), (92, 72, 114))),
    behind=[scarf(RED, 20, 4)], body=[runes((255, 70, 84))], face=[shade_hood], front=[sode(.78)], weapon=katana(15, (255, 214, 214), (190, 90, 104), guard=(90, 40, 54)), rim=(230, 130, 160), rim_power=.42)

WIDOW = dict(scale=1.3, leg=8.8, torso=9.4, width=7.6, arm=6.2, arm_w=2.7, thigh=2.2, shin=1.8, skirt=0, knot=15, drape=9.0, fall=.4,
    mat=dict(trim=ramp((120, 74, 44), (240, 190, 110), (255, 232, 170)), torso=ramp((74, 12, 34), (170, 32, 52), (226, 78, 78)), robe=ramp((66, 10, 34), (156, 28, 50), (214, 70, 74)), skirt=ramp((66, 10, 34), (156, 28, 50)), leg=ramp((40, 10, 26), (90, 20, 40)), shin=ramp((90, 70, 90), (200, 184, 196)), boot=ramp((24, 14, 22), (66, 34, 40)),
             sleeve=ramp((80, 14, 36), (184, 38, 56), (236, 92, 86)), skin=ramp((130, 108, 130), (234, 220, 226), (255, 250, 250)), sash=ramp((92, 62, 38), (218, 168, 92), (255, 226, 150)), hair=ramp((12, 8, 18), (40, 26, 46), (92, 62, 92)), mask=ramp((150, 130, 150), (238, 228, 234), (255, 252, 252))),
    behind=[], body=[kimono], face=[widow_head], front=[], weapon=fan(11), rim=(255, 170, 170), rim_power=.4)


def lamplighter():
    size, foot = (144, 80), (72, 79)
    idle = P(lean=8, arm=(64, -20), off=(90, 30), blade=-58, bob=1.4, **STEP)
    return rows_for(LAMP, [('idle', breathe(idle)), ('walk', walk_of(P(lean=12, arm=(66, -16), off=(100, 40), blade=-54, bob=1.8, wind=1.2), 12, 6, 3, 8)),
      ('throw', strike(idle, P(lean=-18, arm=(-150, -170), off=(20, -20), blade=-150, bob=3, wind=1, head=8, back=(-9, 0), front=(8, 0)), P(lean=26, arm=(6, -10), off=(150, 170), blade=-14, bob=3.4, wind=4, head=-10, lamp=False, back=(-12, 0), front=(10, 0)), P(lean=22, arm=(46, 20), off=(130, 150), blade=30, bob=4, wind=2, lamp=False, **WIDE))),
      ('sweep', strike(idle, P(lean=-10, arm=(-150, 176), off=(40, 0), blade=170, bob=4, wind=1, **WIDE), P(lean=26, arm=(20, 14), off=(150, 170), blade=12, bob=5, wind=5, head=-12, back=(-13, 0), front=(11, 0)), P(lean=22, arm=(70, 90), off=(140, 160), blade=80, bob=5, wind=2.5, **WIDE))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, lamp=False, **STEP)))], size, foot)


def shade():
    idle = P(lean=16, arm=(110, 160), off=(80, 20), blade=172, bob=4, wind=1.2, head=-8, back=(-8, 0), front=(7, 0))
    hang = P(lean=6, arm=(100, 170), off=(60, -10), blade=176, bob=9.5, wind=.4, head=-26, back=(-8, 0), front=(8, 0))
    air = lambda **k: P(**{**dict(back=(-6, 8), front=(5, 10), bob=0), **k})
    drop = strike(hang, P(**{**hang, 'bob': 11, 'blade': -160, 'arm': (60, -150)}), air(lean=16, arm=(70, 80), off=(-150, -120), blade=86, wind=-3, two=False), P(lean=34, arm=(60, 60), blade=50, bob=8.5, wind=3, back=(-12, 0), front=(11, 0)))
    rows = rows_for(SHADE, [('idle', breathe(idle, 8, 1.1)), ('walk', cycle(12, 9.5, 6, P(lean=30, bob=3, arm=(150, 176), off=(160, 180), blade=178, wind=4, head=-18), 1.2, 1.4, 10)), ('hang', breathe(hang, 6, .7)),
      ('slash', strike(idle, P(lean=2, arm=(-150, 170), off=(20, 0), blade=-170, bob=5, wind=1, **WIDE), P(lean=36, arm=(6, 2), off=(170, 190), blade=4, bob=5.6, wind=6, head=-22, back=(-16, 0), front=(12, 0)), P(lean=28, arm=(40, 40), off=(150, 170), blade=44, bob=5, wind=3, **WIDE))),
      ('drop', drop), ('leap', strike(idle, P(lean=26, arm=(120, 170), off=(120, 150), blade=178, bob=9, wind=.6, **WIDE), air(lean=24, arm=(-30, 10), off=(160, 190), blade=20, wind=4), P(lean=34, arm=(60, 60), blade=50, bob=8, wind=3, back=(-12, 0), front=(11, 0)))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))])
    # висит вниз головой: ступни у верхнего края кадра; замах падения — тоже
    flip = lambda im: im.transpose(Image.FLIP_TOP_BOTTOM)
    return [(n, [flip(f) for f in fr] if n == 'hang' else [flip(f) if i < 3 else f for i, f in enumerate(fr)] if n == 'drop' else fr) for n, fr in rows]


def widow():
    size, foot = (176, 112), (88, 111)
    idle = P(lean=3, arm=(70, -20), off=(110, 60), blade=-50, fan_b=110, bob=.4, wind=.3, back=(-3, 0), front=(4, 0))
    rest = P(lean=10, head=14, arm=(80, 60), off=(80, 60), blade=70, fan_b=80, closed=True, bob=.6, wind=.1, back=(-3, 0), front=(3, 0))
    walk = [P(lean=8, arm=(74, -10), off=(110, 60), blade=-40, fan_b=120, bob=.6 + abs(math.sin(i * .785)) * .8, wind=1.3, phase=i * .785, back=(-4, 0), front=(4 + 2 * math.sin(i * .785), 0)) for i in range(8)]
    aloft = lambda i=0, **k: P(**{**dict(air=True, bob=-1, lean=4, arm=(-50, -70), off=(-130, -110), blade=-60, fan_b=-120, wind=1.4 + math.sin(i) * .5, phase=i, back=(-3, 4), front=(3, 6)), **k})
    fall = lambda: keys([P(lean=-26, head=18, arm=(-10, -40), off=(150, 190), blade=-30, fan_b=170, bob=3, wind=-1, eye=(255, 200, 120)), P(lean=30, head=24, arm=(80, 84), off=(70, 80), blade=80, fan_b=60, bob=7.6, wind=1, eye=(110, 30, 50), closed=True)], 4)
    return rows_for(WIDOW, [('idle', breathe(idle, 8, .8, 4)), ('walk', walk), ('rest', breathe(rest, 8, .4, 0)),
      ('fan', strike(idle, P(lean=-12, arm=(-140, -160), off=(-160, 170), blade=-160, fan_b=170, bob=1.6, wind=.6, head=8), P(lean=26, arm=(10, 4), off=(30, 10), blade=6, fan_b=30, bob=2.4, wind=3.4, head=-10, front=(8, 0)), P(lean=22, arm=(60, 70), off=(80, 90), blade=70, fan_b=90, bob=2.4, wind=2))),
      ('slash_up', strike(P(lean=20, arm=(70, 80), off=(90, 90), blade=80, fan_b=100, bob=2.6, wind=1), P(lean=22, arm=(100, 120), off=(110, 130), blade=140, fan_b=150, bob=3.4, wind=1), P(lean=-2, arm=(-40, -56), off=(-10, -30), blade=-50, fan_b=-20, bob=-.6, wind=3.6), P(lean=-6, arm=(-80, -96), off=(-60, -80), blade=-100, fan_b=-70, bob=-.4, wind=1.6))),
      ('needles', strike(idle, P(lean=-10, head=6, arm=(-170, -120), off=(120, 60), blade=-110, fan_b=100, closed=True, bob=1, wind=1), P(lean=16, arm=(-4, 0), off=(150, 170), blade=0, fan_b=170, closed=True, bob=1.6, wind=3, head=-6), P(lean=12, arm=(20, 10), off=(130, 150), blade=10, fan_b=150, closed=True, bob=1.4, wind=1.6))),
      ('threads', strike(idle, P(lean=-4, head=10, arm=(70, 60), off=(90, 80), blade=60, fan_b=90, closed=True, bob=2.6, wind=.6), P(lean=-8, head=16, arm=(-70, -84), off=(-110, -96), blade=-80, fan_b=-100, closed=True, bob=-.8, wind=4), P(lean=-4, head=8, arm=(-50, -60), off=(-120, -110), blade=-60, fan_b=-120, closed=True, bob=0, wind=2))),
      ('hang', [aloft(i * 1.05) for i in range(6)]),
      ('cast', strike(aloft(), aloft(lean=-10, arm=(-150, -130), blade=-120, closed=True), aloft(lean=20, arm=(40, 50), blade=54, closed=True, wind=3), aloft(lean=12, arm=(60, 60), blade=60, closed=True, wind=2))),
      ('dive', strike(aloft(), aloft(lean=-14, arm=(-100, -90), off=(-80, -90), blade=-100, fan_b=-80, bob=-3), aloft(lean=24, arm=(60, 66), off=(80, 76), blade=66, fan_b=96, wind=-1), P(lean=26, arm=(50, 40), off=(130, 150), blade=30, fan_b=150, bob=5, wind=4.5))),
      ('stagger', STAGGER()), ('fallen', fall()), ('roar', [P(lean=-12 - i % 2 * 3, head=16, arm=(-20, -50 - i % 2 * 8), off=(-150, -130 + i % 2 * 8), blade=-40, fan_b=-140, bob=0, wind=3 + i % 2, phase=i * 1.6) for i in range(4)]),
      ('death', keys([P(lean=-14, head=14, arm=(-20, -40), off=(150, 170), blade=-20, fan_b=160, bob=1, wind=-1), P(lean=16, head=22, arm=(80, 84), off=(70, 80), blade=80, fan_b=60, closed=True, bob=7, eye=(120, 30, 50)), P(lean=60, head=20, arm=(70, 50), off=(80, 60), closed=True, blade=40, fan_b=50, bob=8, eye=(70, 30, 44)), P(lean=84, head=4, arm=(30, 8), off=(60, 20), closed=True, weapon=False, blade=4, bob=8.6, eye=(50, 26, 40))], 9))], size, foot)



# --- Проклятые шахты -----------------------------------------------------------
CRYSTAL = ramp((58, 40, 130), (134, 112, 236), (214, 206, 255)); EMBER = (255, 150, 60)


def pickaxe(k):
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']
    if not k['P'].get('weapon', True): return
    tip = ang(h, a, 15 * s); c.line(ang(h, a + 180, 6 * s), tip, (118, 82, 62), width=2, sep=True)
    for d, l in ((78, 8.5), (-78, 8.5)): c.capsule(tip, ang(tip, a + d + (14 if d < 0 else -14), l * s), 1.5 * s, .5 * s, ramp((44, 46, 66), (134, 140, 168), (206, 212, 232)), sep=d > 0)


def miner_cap(k):  # соломенная повязка, фонарь на лбу
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(-.4, 1.8), 4.4 * s, 3.2 * s, m['hat']); c.line(pt(-4.4, .4), pt(4.4, .4), m['sash'][2], width=max(1, round(1.3 * s)))
    c.ellipse(pt(4.0, 2.2), 1.7 * s, 1.7 * s, ramp((90, 80, 160), (190, 180, 255), (250, 248, 255))); c.dot(pt(4.2, 2.2), (255, 255, 255))
    c.line(pt(1.8, -1.0), pt(3.4, -1.0), k['P'].get('eye', (190, 170, 255)), glow=True)


def growth(k):  # кристаллы, проросшие сквозь спину и плечи
    c, s, u, f = k['c'], k['s'], k['up'], k['side']
    for t, d, a, l, w in ((.15, -.5, 205, 11, 2.6), (.45, -.55, 180, 12, 2.9), (.8, -.5, 160, 8, 2.2), (.0, -.2, 238, 9, 2.0)):
        p = ang(mix(k['chest'], k['hip'], t), f, k['w'] * d); a += k['P']['lean'] * .6; e = ang(p, a, l * s)
        c.poly([ang(p, a + 90, w * s), ang(mix(p, e, .7), a + 90, w * .8 * s), e, ang(mix(p, e, .7), a - 90, w * .8 * s), ang(p, a - 90, w * s)], CRYSTAL, base=1, folds=[(p, e, 3)])


def chest_crust(k):
    c, s = k['c'], k['s']
    for t, d, r in ((.1, .3, 2.6), (.45, .1, 3.0), (.8, .35, 2.2)):
        p = ang(mix(k['chest'], k['hip'], t), k['side'], k['w'] * d); c.poly([ang(p, a, r * s * q) for a, q in ((-90, 1.3), (-20, .9), (60, 1.1), (130, .9), (200, 1.1))], CRYSTAL, base=2)


MINER = dict(scale=1.12, leg=7.4, torso=9.4, width=10.4, arm=6.0, arm_w=2.6, thigh=2.9, shin=2.3, skirt=5.0, knot=6, fall=.46,
    mat=dict(wrap=ramp((58, 50, 56), (146, 126, 114)), torso=ramp((40, 34, 48), (98, 82, 88), (146, 124, 118)), skirt=ramp((32, 28, 42), (74, 64, 78)), leg=ramp((28, 26, 40), (64, 60, 80)), shin=ramp((52, 46, 54), (120, 106, 104)), boot=ramp((24, 20, 28), (76, 60, 58)),
             sleeve=ramp((44, 38, 52), (106, 92, 98), (156, 136, 130)), skin=ramp((56, 52, 72), (136, 128, 150)), sash=ramp((80, 62, 48), (178, 142, 96)), hat=ramp((58, 48, 50), (128, 104, 88), (176, 146, 116))),
    behind=[growth], body=[patches, chest_crust], face=[miner_cap], front=[], weapon=pickaxe, rim=(190, 180, 255), rim_power=.36)
MINER_BARE = {**MINER, 'behind': [], 'body': [patches]}


def miner(style=MINER):
    size, foot = (144, 80), (72, 79)
    idle = P(lean=14, head=8, arm=(74, -10), off=(96, 50), blade=-58, bob=1.0, **STEP)
    return rows_for(style, [('idle', breathe(idle)), ('walk', walk_of(P(lean=18, head=6, arm=(76, -8), off=(100, 50), blade=-54, bob=1.2, wind=.8), 12, 5.5, 2.6, 9)),
      ('hack', strike(idle, P(lean=-10, arm=(-140, -170), off=(20, -10), blade=-170, bob=2.6, **WIDE), P(lean=28, arm=(14, 10), off=(150, 170), blade=12, bob=4, wind=4, head=-10, back=(-12, 0), front=(10, 0)), P(lean=24, arm=(66, 80), off=(140, 160), blade=80, bob=4, wind=2, **WIDE))),
      ('slam', strike(idle, P(lean=-18, arm=(-100, -96), blade=-120, two=True, bob=-.4, head=12, **STEP), P(lean=42, arm=(44, 42), blade=40, two=True, bob=6, wind=4, head=-18, back=(-12, 0), front=(9, 0)), P(lean=40, arm=(50, 48), blade=44, two=True, bob=6.4, wind=1, head=-10, back=(-12, 0), front=(9, 0)))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))], size, foot)


def lens():
    """Осколок-линза: кристалл в обломке оправы. Внутри чей-то глаз."""
    ring = ramp((40, 40, 58), (112, 114, 146), (176, 180, 214))
    def one(t, open_=.4, tilt=0.0, spread=0.0, glow=0.0, k=1.0):
        c = Canvas(64, 64); x, y = 32, 30 + math.sin(t) * 1.2; q = lambda a, r: ang((x, y), a + tilt, r * k)
        for i in range(4):  # мелкие осколки кружат вокруг
            a = t * 57.3 * .5 + i * 90; p = (x + math.cos(math.radians(a)) * (16 + spread) * k, y + math.sin(math.radians(a)) * (8 + spread * .5) * k); c.poly([ang(p, a, 3.4), ang(p, a + 100, 1.6), ang(p, a + 180, 2.6), ang(p, a - 100, 1.6)], CRYSTAL, base=2)
        c.poly([q(-90, 16), q(-35, 9.5), q(35, 9.5), q(90, 17), q(145, 9.5), q(215, 9.5)], CRYSTAL, base=1, folds=[(q(-90, 16), q(35, 9.5), 3), (q(-90, 16), q(145, 9.5), 2), (q(90, 17), q(215, 9.5), 0)])
        for a in range(100, 261, 20): c.capsule(q(a, 12.4), q(a + 20, 12.4), 1.5, 1.5, ring, sep=False)
        c.ellipse(q(0, 2.4), 4.6 * k, max(.7, 3.6 * open_ + .4) * k, ramp((230, 226, 250), (255, 255, 255)))
        c.ellipse(q(0, 3.6), 1.9 * k, max(.6, 2.6 * open_) * k, ramp((90, 20, 60), (226, 60, 110)) if glow < .5 else ramp((255, 120, 170), (255, 236, 246)), sep=False)
        return c.finish((226, 220, 255), .4)
    tau = 2 * math.pi
    def fade(im, a):
        v = np.array(im); v[..., 3] = (v[..., 3] * a).astype('uint8'); return Image.fromarray(v)
    calm = [one(i / 10 * tau, .9 if i != 7 else .1) for i in range(10)]
    beam = [one(i * .6, o, spread=sp, glow=g) for i, (o, sp, g) in enumerate(((.6, -2, 0), (.35, -5, 0), (.2, -7, 1), (1.4, 5, 1), (1.5, 7, 1), (1.4, 6, 1), (.9, 3, 0), (.7, 1, 0), (.8, 0, 0)))]
    hurt = [one(i * 1.4, 1.5, tilt=30 - i * 14, spread=4) for i in range(3)]
    dead = [fade(one(i * .8, .1, tilt=20 + i * 16, spread=i * 3.2, k=1 - i * .08), 1 - i / 8) for i in range(8)]
    return [('idle', calm), ('walk', calm), ('beam', beam), ('stagger', hurt), ('death', dead)]


MW, MH, MF = 208, 128, (104, 127)


def tetsubo(length):
    """Железная палица с шипами."""
    def fn(k):
        c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']; iron = k['m']['club']
        c.line(ang(h, a + 180, 7 * s), ang(h, a, 4 * s), (58, 38, 44), width=round(1.8 * s), sep=True); c.capsule(ang(h, a, 4 * s), ang(h, a, length * s), 1.3 * s, 2.7 * s, iron)
        for i in range(5):
            p = ang(h, a, (8 + i * (length - 9) / 4.4) * s)
            for d in (-90, 90): c.line(ang(p, a + d, 1.9 * s), ang(p, a + d, 3.7 * s), iron[3], width=2)
        c.ellipse(ang(h, a + 180, 7 * s), 1.5 * s, 1.5 * s, k['m']['gold'])
        if k['P'].get('hot'): c.line(ang(h, a, 9 * s), ang(h, a, (length - 1) * s), EMBER, width=2, glow=True)
    return fn


def monk_face(k):  # железная маска будды с закрытыми глазами
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(-.3, 1.0), 4.7 * s, 4.7 * s, m['helm'])
    for a, b in ((-3, 4.2), (-.6, 5.2), (1.8, 4.8), (-1.8, 2.8), (.8, 3.4), (3.2, 3.0)): c.ellipse(pt(a, b), 1.0 * s, .9 * s, m['helm'], shade=.1)
    c.poly([pt(-.4, 1.6), pt(4.6, 1.6), pt(4.8, -1.6), pt(3.2, -4.4), pt(.6, -4.0)], m['mask'], base=2); c.capsule(pt(-2.6, .4), pt(-2.8, -3.6), 1.1 * s, 1.3 * s, m['helm'])
    e = k['P'].get('eye', (255, 170, 80)); c.line(pt(1.0, -.4), pt(2.2, -.7), e, width=2, glow=True); c.line(pt(3.2, -.7), pt(4.2, -.4), e, width=2, glow=True); c.line(pt(1.8, -3.0), pt(3.6, -3.0), m['mask'][0]); c.dot(pt(2.7, 1.2), (255, 214, 130))


def beads(k):  # чётки из черепов-рукоятей
    c, s = k['c'], k['s']; a, b = ang(k['chest'], k['side'], -k['w'] * .5), ang(k['chest'], k['side'], k['w'] * .5); low = ang(mix(k['chest'], k['hip'], .62), k['side'], k['w'] * .15)
    for i in range(11):
        t = i / 10; p = mix(mix(a, low, t), mix(low, b, t), t); c.ellipse(p, 1.45 * s, 1.45 * s, k['m']['gold'] if i % 5 == 0 else k['m']['bead'])


def kesa(k):  # монашеская накидка через плечо и длинные полы
    c, s, P = k['c'], k['s'], k['P']; h, f, w = k['hip'], k['side'], k['w']; lo = min(h[1] + 11.5 * s, k['gy'] - 2)
    sway = math.sin(P['phase']) * 1.2 * s; b = (h[0] - (6 + P['wind'] * 1.6) * s + sway, lo); e = (h[0] + (6.4 + abs(P['front'][0]) * .16) * s, lo)
    c.poly([ang(h, f, -w * .58), ang(h, f, w * .58), e, ((b[0] + e[0]) / 2, lo - 2 * s), b], k['m']['robe'], folds=[(h, ((b[0] + e[0]) / 2, lo), 0), (ang(h, f, w * .3), (e[0] - 3 * s, lo), 2), (ang(h, f, -w * .3), (b[0] + 3 * s, lo), 0), (mix(ang(h, f, -w * .58), b, .45), mix(ang(h, f, w * .58), e, .45), 0), (mix(ang(h, f, -w * .58), b, .8), mix(ang(h, f, w * .58), e, .8), 0)], hem=k['m']['gold'][1])
    c.poly([ang(k['chest'], f, -w * .6), ang(k['chest'], f, -w * .1), ang(h, f, w * .56), ang(h, f, -w * .1)], k['m']['robe'], folds=[(ang(k['chest'], f, -w * .3), ang(h, f, w * .3), 2)])


def cracks(k):  # раскалённые трещины в расколотом железе
    c, s, f = k['c'], k['s'], k['side']; w = k['w']
    for pts in (((.0, .1), (.25, .3), (.45, .1), (.75, .35)), ((.25, .3), (.4, .46)), ((.45, .1), (.62, -.2), (.9, -.1)), ((.08, -.35), (.3, -.2), (.4, -.4))):
        q = [ang(mix(k['chest'], k['hip'], t), f, w * d) for t, d in pts]
        for a, b in zip(q, q[1:]): c.line(a, b, EMBER, width=2, glow=True)
    h = k['head']; c.line(ang(h, k['up'], 4 * s), ang(ang(h, k['up'], .5 * s), f, 2 * s), EMBER, width=2, glow=True)
    for a, b in ((k['shoulder_f'], k['hand_f']),): c.line(mix(a, b, .1), mix(a, b, .5), EMBER, width=2, glow=True)


IRON = ramp((34, 38, 56), (98, 108, 136), (168, 182, 210))
MONK = dict(scale=1.95, leg=7.6, torso=10.2, width=13.4, arm=6.2, arm_w=3.1, thigh=3.3, shin=2.8, skirt=0, head=3.6,
    mat=dict(torso=IRON, skirt=IRON, leg=ramp((30, 30, 46), (76, 80, 106)), shin=IRON, boot=ramp((24, 22, 34), (72, 66, 80)), sleeve=IRON, skin=IRON, sash=ramp((92, 48, 30), (206, 122, 58), (248, 184, 104)), helm=IRON, mask=ramp((60, 62, 82), (150, 158, 184), (214, 224, 242)),
             club=ramp((30, 30, 44), (88, 90, 112), (150, 156, 182)), gold=ramp((100, 66, 36), (214, 160, 80), (252, 220, 140)), bead=ramp((50, 26, 30), (128, 70, 60), (184, 118, 90)), robe=ramp((84, 34, 26), (184, 86, 44), (232, 140, 76))),
    behind=[], body=[kesa, beads], face=[monk_face], front=[], weapon=tetsubo(21), rim=(255, 190, 130), rim_power=.34)
MONK_CRACKED = {**MONK, 'body': [kesa, beads, cracks]}


def monk(style=MONK):
    w = dict(back=(-8, 0), front=(8, 0)); st = dict(back=(-5, 0), front=(6, 0)); air = lambda **k: P(**{**dict(back=(-5, 7), front=(5, 9), bob=-1), **k})
    idle = P(lean=5, arm=(80, 40), off=(96, 20), blade=-64, bob=.6, **st)
    rest = P(lean=8, head=12, arm=(60, 10), off=(70, 0), blade=-88, bob=6.2, back=(-8, 0), front=(6, 0), eye=(120, 80, 60))
    up = P(lean=-14, arm=(-104, -98), blade=-116, two=True, bob=-.6, head=10, **st); down = P(lean=40, arm=(46, 44), blade=34, two=True, bob=6, wind=3, head=-16, back=(-11, 0), front=(9, 0), hot=True)
    fallen = keys([P(lean=-22, head=18, arm=(130, 100), off=(150, 120), blade=100, bob=2, back=(-8, 0), front=(4, 2)), P(lean=26, head=24, arm=(76, 84), off=(66, 80), blade=12, bob=7, back=(-9, 0), front=(4, 0), eye=(120, 60, 40)), P(lean=28, head=26, arm=(76, 84), off=(66, 80), blade=10, bob=7.4, back=(-9, 0), front=(4, 0), eye=(120, 60, 40))], 5)
    return rows_for(style, [('idle', breathe(idle, 8, .8)), ('walk', cycle(12, 6.5, 3.4, P(lean=9, arm=(80, 36), off=(98, 30), blade=-58, bob=1, wind=1), 1, 1, 8)), ('rest', breathe(rest, 8, .4, 0)),
      ('swing', strike(idle, P(lean=-12, arm=(-140, -168), off=(-120, 178), blade=-172, bob=2.4, **w), P(lean=26, arm=(10, 6), off=(150, 170), blade=8, bob=3.4, wind=4, head=-10, back=(-11, 0), front=(10, 0)), P(lean=24, arm=(60, 70), off=(140, 160), blade=74, bob=3.4, wind=2, **w))),
      ('swing_back', strike(P(lean=26, arm=(60, 64), blade=70, two=True, bob=4, **w), P(lean=22, arm=(110, 118), blade=150, two=True, bob=4.4, wind=1, **w), P(lean=2, arm=(-24, -34), blade=-34, two=True, bob=.6, wind=4, **w), P(lean=-4, arm=(-70, -84), blade=-94, two=True, bob=.4, wind=2, **st))),
      ('slam', strike(idle, up, down, P(lean=38, arm=(50, 48), blade=38, two=True, bob=6.2, wind=1, head=-10, back=(-11, 0), front=(9, 0)))),
      ('leap', strike(idle, P(lean=22, arm=(110, 130), off=(120, 140), blade=150, bob=6, **w), air(lean=6, arm=(-90, -88), blade=-100, two=True, wind=3), P(**{**down, 'blade': 36}))),
      ('toll', strike(idle, P(lean=-8, head=14, arm=(-60, -80), off=(-50, -70), blade=94, two=True, bob=-.8, **st), P(lean=6, head=10, arm=(50, 40), blade=90, two=True, bob=3, wind=4, hot=True, **w), P(lean=6, head=14, arm=(54, 44), blade=90, two=True, bob=3.2, wind=2, hot=True, **w))),
      ('stagger', keys([P(lean=-24, head=18, arm=(130, 100), off=(150, 120), blade=100, bob=2, wind=-2, back=(-8, 0), front=(4, 2)), P(lean=-14, head=20, arm=(110, 90), off=(140, 110), blade=90, bob=4, **w), P(lean=-10, head=22, arm=(104, 88), off=(130, 100), blade=88, bob=4.4, **w)], 4)),
      ('fallen', fallen), ('roar', [P(lean=-12 - i % 2 * 3, head=18, arm=(-40, -70 - i % 2 * 6), off=(-140, -110 + i % 2 * 6), blade=-76, bob=1.6, wind=3 + i % 2, phase=i * 1.6, hot=True, **w) for i in range(4)]),
      ('death', keys([fallen[0], fallen[-1], P(lean=60, head=10, arm=(100, 80), off=(60, 40), blade=20, bob=8.2, hip=-2, weapon=False, back=(-13, 0), front=(-5, 0), eye=(80, 40, 40)), P(lean=86, arm=(30, 8), off=(60, 20), blade=4, hip=-4, bob=8.0, weapon=False, back=(-16, 0), front=(-12, 0), eye=(44, 26, 34))], 9))], (MW, MH), MF)


# --- Гора мёртвых --------------------------------------------------------------
FROST = ramp((66, 92, 140), (150, 196, 232), (226, 246, 255))


def mirror_face(k):  # гладкая маска-зеркало вместо лица
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.6, 3.4), 9 * s, 4, 165 - k['P']['wind'] * 8, 18, k['P']['phase'] + 1, 1.5 * s, .6 * s, m['hair'], droop=40)
    c.ellipse(pt(-.8, 1.3), 4.0 * s, 3.3 * s, m['hair']); c.ellipse(pt(-2.6, 4.4), 1.6 * s, 1.4 * s, m['hair'])
    c.poly([pt(-.4, 1.2), pt(3.9, 1.2), pt(3.7, -3.2), pt(.8, -3.8)], m['mask'], base=2)
    c.line(pt(.6, .4), pt(3.2, -2.8), (255, 255, 255), glow=True); c.line(pt(2.4, .6), pt(3.6, -.8), (150, 190, 230), glow=True)
    e = k['P'].get('eye')
    if e: c.dot(pt(2.6, -.6), e); c.dot(pt(3.5, -.6), e)


MIRROR = {**REI, 'scale': 1.16,
    'mat': dict(REI['mat'], trim=ramp((120, 140, 180), (222, 234, 250)), wrap=ramp((96, 108, 146), (196, 208, 232)), plate=ramp((84, 98, 138), (170, 190, 224), (240, 248, 255)), torso=ramp((92, 102, 138), (182, 196, 224), (236, 244, 255)), skirt=ramp((70, 80, 116), (146, 162, 198), (204, 220, 246)), leg=ramp((58, 66, 100), (124, 138, 176)), shin=ramp((70, 78, 112), (150, 164, 200)), boot=ramp((40, 44, 70), (92, 102, 136)),
        sleeve=ramp((90, 100, 136), (186, 200, 228), (240, 248, 255)), skin=ramp((90, 98, 126), (198, 206, 224)), sash=ramp((40, 50, 90), (84, 104, 160), (150, 176, 226)), sheath=(74, 84, 122), hair=ramp((96, 104, 136), (192, 202, 226), (244, 250, 255)), mask=ramp((96, 120, 164), (186, 216, 242), (246, 252, 255))),
    'behind': [cape(ramp((60, 70, 110), (120, 138, 184), (180, 200, 236)), 15, .9), scarf(ramp((56, 70, 118), (110, 138, 196), (184, 212, 248)), 18)], 'face': [mirror_face, scarf_wrap(ramp((56, 70, 118), (110, 138, 196), (184, 212, 248)))], 'front': [sode(.82, (110, 138, 196))],
    'weapon': katana(19, (255, 255, 255), (150, 176, 220), guard=(110, 126, 170)), 'rim': (230, 244, 255), 'rim_power': .4}


def ronin():
    size, foot = (128, 80), (64, 79)
    keep = {'idle': 'idle', 'run': 'walk', 'slash': 'slash', 'slash_up': 'slash_up', 'heavy': 'heavy', 'thrust': 'iai', 'guard': 'stance', 'air_slam': 'leap', 'launch': 'riposte', 'hurt': 'stagger', 'death': 'death'}
    rows = [(keep[n], poses) for n, poses in rei_poses() if n in keep]
    rest = P(lean=16, head=16, arm=(80, 84), off=(70, 80), blade=90, bob=7.2, back=(-8, 0), front=(6, 0))
    rows += [('rest', breathe(rest, 8, .4, 0)), ('roar', [P(lean=-10 - i % 2 * 3, head=14, arm=(150, 175), off=(20, -30), blade=170, bob=1.6, wind=3 + i % 2, phase=i * 1.6, eye=(255, 90, 110), **WIDE) for i in range(4)])]
    return rows_for(MIRROR, rows, size, foot)


def executioner_face(k):  # белая маска целиком и красные глаза
    rei_head(k); c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-.4, 3.0), pt(3.8, 2.8), pt(4.2, .2), pt(3.2, -3.4), pt(.8, -3.2)], m['mask'], base=2)
    c.line(pt(1.0, .8), pt(4.0, .6), (26, 10, 18)); c.dot(pt(2.4, .7), (255, 70, 60)); c.dot(pt(3.6, .6), (255, 70, 60)); c.line(pt(2.6, -.2), pt(2.4, -2.6), (150, 24, 36))


EXECUTIONER = {**REI, 'scale': 1.12,
    'mat': dict(REI['mat'], trim=ramp((60, 10, 20), (164, 30, 42), (220, 70, 70)), wrap=ramp((40, 38, 46), (108, 104, 116)), plate=ramp((10, 9, 14), (36, 34, 44), (92, 88, 104)), torso=ramp((12, 11, 16), (38, 36, 46), (84, 82, 98)), skirt=ramp((10, 9, 14), (30, 28, 38), (68, 66, 80)), leg=ramp((10, 9, 14), (28, 26, 36)), shin=ramp((14, 13, 20), (44, 42, 54)), boot=ramp((8, 7, 12), (26, 24, 32)),
        sleeve=ramp((14, 13, 18), (46, 44, 56), (98, 96, 112)), skin=ramp((60, 56, 64), (150, 144, 150)), sheath=(30, 12, 18), mask=ramp((130, 126, 132), (224, 222, 222), (252, 252, 250))),
    'behind': [cape(ramp((8, 7, 12), (24, 22, 30), (54, 52, 66)), 17, 1.0), scarf(ramp((40, 8, 16), (118, 20, 32), (196, 52, 56)), 18)], 'face': [executioner_face, scarf_wrap(ramp((40, 8, 16), (118, 20, 32), (196, 52, 56)))], 'front': [sode(.9)],
    'weapon': katana(21, (255, 226, 220), (206, 40, 48), guard=(70, 60, 66)), 'rim': (226, 222, 230), 'rim_power': .4}


def executioner(style=EXECUTIONER):
    """Палач — Рэй при жизни: все его движения, только в чёрном."""
    size, foot = (128, 80), (64, 79)
    names = {'run': 'walk', 'hurt': 'stagger', 'guard': 'stance', 'launch': 'riposte'}
    rows = [(names.get(n, n), poses) for n, poses in rei_poses() if n not in ('cling', 'land', 'air_slash')]
    rest = P(lean=16, head=16, arm=(80, 84), off=(70, 80), blade=90, bob=7.2, back=(-8, 0), front=(6, 0))
    rows += [('rest', breathe(rest, 8, .4, 0)), ('roar', [P(lean=-10 - i % 2 * 3, head=14, arm=(150, 175), off=(20, -30), blade=170, bob=1.6, wind=3 + i % 2, phase=i * 1.6, **WIDE) for i in range(4)])]
    return rows_for(style, rows, size, foot)


def novice_face(k):  # бритая голова, чётки льда и закрытые глаза
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-4.2, .5), pt(-3, 4.6), pt(1, 5.2), pt(3.6, 3.0), pt(4.0, .8)], FROST, base=2)
    for a, l in ((-2.6, 5), (.4, 6.4), (2.6, 4)): c.poly([pt(a - 1, 3.6), pt(a, 3.6 + l * .8), pt(a + 1, 3.6)], FROST, base=2)
    c.line(pt(1.2, -.4), pt(2.2, -.5), (170, 236, 255), glow=True); c.line(pt(3.0, -.5), pt(3.8, -.4), (170, 236, 255), glow=True)
    c.poly([pt(.6, -3.2), pt(3.6, -3.0), pt(2.4, -7.0)], FROST, base=2)


def ice_shell(k):  # лёд на плече, груди и подоле
    c, s = k['c'], k['s']; p = k['shoulder_b']
    for a, l in ((-150, 8), (-122, 10), (-96, 7)): t = ang(p, a, l * s); c.poly([ang(p, a - 90, 1.8 * s), t, ang(p, a + 90, 1.8 * s)], FROST, base=2)
    q = mix(k['chest'], k['hip'], .5); w = k['w']
    c.poly([ang(q, k['side'], -w * .4), ang(ang(q, k['side'], w * .1), k['up'], 3 * s), ang(q, k['side'], w * .5), ang(ang(q, k['side'], w * .1), k['up'], -3.4 * s)], FROST, base=1)
    for i in range(4): x = k['hip'][0] + (-5 + i * 3.4) * s; y = k['hip'][1] + 7.6 * s; c.poly([(x - 1.2 * s, y), (x + 1.2 * s, y), (x, y + (3 + i % 2 * 2) * s)], FROST, base=2)


def ice_fist(k):  # кулаки, обросшие льдом
    c, s = k['c'], k['s']
    c.ellipse(k['hand_f'], 2.7 * s, 2.5 * s, FROST)
    for d in (-40, 0, 40): t = ang(k['hand_f'], k['P']['arm'][1] + d, 4.6 * s); c.line(k['hand_f'], t, FROST[3])


NOVICE = dict(scale=1.12, leg=7.8, torso=9.6, width=9.6, arm=6.2, arm_w=2.6, thigh=2.8, shin=2.2, skirt=8.6, knot=7, drape=3.6, fall=.44,
    mat=dict(trim=ramp((74, 66, 80), (184, 170, 164)), wrap=ramp((74, 90, 126), (168, 194, 220)), torso=ramp((58, 48, 62), (130, 104, 104), (184, 156, 142)), skirt=ramp((46, 40, 58), (104, 86, 98), (152, 132, 136)), leg=ramp((36, 34, 52), (78, 72, 92)), shin=ramp((56, 62, 86), (124, 138, 166)), boot=ramp((34, 32, 48), (90, 86, 104)),
             sleeve=ramp((54, 46, 62), (124, 100, 104), (178, 152, 142)), skin=ramp((70, 84, 116), (150, 176, 204), (210, 232, 246)), sash=ramp((52, 78, 124), (124, 174, 218))),
    behind=[ice_shell], body=[patches], face=[novice_face], front=[ice_fist], weapon=lambda k: k['c'].ellipse(k['hand_b'], 2.5 * k['s'], 2.3 * k['s'], FROST), weapon_behind_arm=True, rim=(190, 226, 255), rim_power=.4)


def novice():
    size, foot = (112, 80), (56, 79)
    idle = P(lean=6, arm=(60, -40), off=(70, -20), bob=1.6, back=(-7, 0), front=(6, 0))
    stance = P(lean=-2, arm=(10, -70), off=(20, -60), bob=3.4, wind=.4, back=(-9, 0), front=(8, 0))
    return rows_for(NOVICE, [('idle', breathe(idle)), ('walk', walk_of(P(lean=11, arm=(66, -20), off=(80, -10), bob=1.6, wind=1), 12, 6, 3, 10)),
      ('palm', strike(idle, P(lean=-10, arm=(150, 60), off=(20, -30), bob=3, wind=.6, **WIDE), P(lean=30, arm=(4, 0), off=(150, 170), bob=4, wind=4, head=-14, back=(-14, 0), front=(11, 0)), P(lean=22, arm=(30, 20), off=(130, 150), bob=3.6, wind=2, **WIDE))),
      ('stance', strike(idle, stance, stance, stance)),
      ('riposte', strike(stance, P(lean=20, arm=(110, 100), off=(20, 0), bob=6, wind=.6, **WIDE), P(lean=2, arm=(-50, -70), off=(150, 170), bob=-1, wind=5, **STEP), P(lean=-4, arm=(-70, -84), off=(140, 160), bob=0, wind=2, **STEP))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), bob=3, **STEP)))], size, foot)


def raven():
    """Снежный ворон: перья в инее, клюв и глаза светятся."""
    out = []; size = 80; BODY = ramp((38, 46, 76), (104, 122, 166), (178, 200, 234)); WING = ramp((30, 36, 64), (84, 100, 146), (156, 182, 226))
    def bird(flap, tilt=0.0, open_=0.0, fold=0.0, y=0.0):
        c = Canvas(size, size); o = (40, 40 + y); f = tilt
        def pt(a, b): return ang(ang(o, f, a), f - 90, b)
        def wing(root, a, l, mat, sh):
            tip = ang(root, a, l); back = ang(root, f + 180, 9)
            c.poly([root, tip, ang(tip, f + 180, 6), ang(mix(root, tip, .66), f + 170, 12), ang(mix(root, tip, .33), f + 176, 13), back], mat, base=sh, folds=[(root, tip, 3), (root, ang(tip, f + 180, 5), 0)])
        span = 23 - fold * 8
        wing(pt(-1, 2), f - 90 - 28 + flap * 60 + fold * -50, span, WING, 0)
        c.poly([pt(-7, 1), pt(-19, 4), pt(-20, -1), pt(-17, -3), pt(-7, -3)], WING, base=1)
        c.capsule(pt(-7, 0), pt(6, 1), 4.0, 4.8, BODY); c.ellipse(pt(9, 4), 4.2, 3.9, BODY)
        c.poly([pt(12, 5.5), pt(20, 3.0 + open_), pt(12, 3.2)], FROST, base=2); c.poly([pt(12, 3.0), pt(18, 1.0 - open_ * 1.6), pt(11, 1.6)], FROST, base=1)
        c.dot(pt(10.4, 5), (255, 110, 120)); c.dot(pt(11.4, 5), (255, 190, 190))
        for d in (-1, 2): c.line(pt(d, -4), pt(d + 2, -8 + fold * 3), (150, 170, 210))
        wing(pt(1, 2), f - 90 - 12 + flap * 74 + fold * -66, span + 2, WING, 1)
        for i in range(3): c.line(pt(-3 + i * 3, 4.4), pt(-5 + i * 3, 5.6), (232, 246, 255))
        return c.finish((190, 220, 255), .45)
    s_ = lambda i, n: math.sin(i / n * 2 * math.pi)
    out.append(('idle', [bird(s_(i, 8), 0, 0, 0, -s_(i, 8) * 2) for i in range(8)])); out.append(('walk', [bird(s_(i, 8), 12, 0, 0, -s_(i, 8) * 2) for i in range(8)]))
    out.append(('dive', [bird(-.7, -14, 1, 0), bird(-1.0, -22, 1.6, 0, -2), bird(-1.1, -26, 2, 0, -3), bird(.2, 42, .4, 1.0), bird(.26, 46, .4, 1.0), bird(.2, 42, .4, 1.0), bird(.9, 6, 0, .3, 6), bird(.4, 0, 0, .2, 4), bird(-.2, -6, 0, 0, 0)]))
    out.append(('stagger', [bird(-.9, -40, 2, .3), bird(-.4, -30, 1.4, .5), bird(.4, -16, .8, .6)])); out.append(('grounded', [bird(1.2, 4, 1.2, .5, 22), bird(1.1, 6, .4, .5, 22), bird(1.25, 2, 1.0, .5, 22), bird(1.1, 6, .2, .5, 22)]))
    out.append(('death', [bird(-.8, -30, 2, .3, i * 3) if i < 3 else bird(1.2, 160, 1, .8, min(6 + i * 3, 26)) for i in range(8)]))
    return out


# --- Империя теней -------------------------------------------------------------
BLOOD = (255, 70, 84)
SHADOW = ramp((16, 12, 28), (46, 36, 68), (92, 76, 124))


def smoke(length=20):  # подол, который расходится дымом
    def fn(k):
        c, s = k['c'], k['s']
        for i, x in enumerate((-4.6, -1.8, 1.2, 4.0)): ribbon(c, (k['hip'][0] + x * s, k['hip'][1] + 2 * s), length * (.8 + i % 2 * .3) * s, 5, 100 + k['P']['wind'] * 12 - x, 20, k['P']['phase'] + i * 1.7, 2.8 * s, .4 * s, SHADOW)
    return fn


def guard_helm(k):  # шлем с полумесяцем и пустота вместо лица
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    for d in (-1, 1): a = pt(1.2 + d * 1.2, 4.2); b = ang(a, u + d * 44, 4.6 * s); c.line(a, b, m['gold'][2], width=max(1, round(s))); c.line(b, ang(b, u + d * 4, 3.4 * s), m['gold'][3])
    c.ellipse(pt(0, 1.4), 4.7 * s, 3.9 * s, m['helm']); c.poly([pt(-6.2, -2.4), pt(-4.6, 1.6), pt(5.0, 1.6), pt(5.2, .5), pt(-1.8, .1), pt(-2.8, -3.6)], m['helm'], base=1)
    c.poly([pt(.2, .2), pt(4.2, .2), pt(3.8, -3.6), pt(1.0, -3.8)], [(8, 5, 14)] * 4); c.dot(pt(2.2, -.9), BLOOD); c.dot(pt(3.4, -.9), BLOOD)


GUARD = dict(scale=1.14, leg=8.0, torso=9.4, width=9.6, arm=5.8, arm_w=2.3, thigh=2.7, shin=2.2, skirt=3.0, fall=.4,
    mat=dict(torso=ramp((26, 20, 38), (64, 50, 82)), skirt=SHADOW, leg=ramp((20, 16, 32), (48, 38, 66)), shin=ramp((32, 26, 44), (84, 68, 100)), boot=ramp((14, 10, 22), (40, 32, 52)), sleeve=ramp((28, 22, 42), (70, 54, 90)), skin=ramp((20, 16, 30), (52, 42, 68)), sash=RED,
             plate=ramp((34, 26, 46), (92, 72, 108), (150, 122, 158)), helm=ramp((30, 24, 42), (82, 64, 98), (140, 114, 150)), gold=ramp((92, 62, 38), (204, 160, 86), (250, 220, 140))),
    behind=[smoke(17)], body=[armour(3, (160, 36, 50))], face=[guard_helm], front=[pauldron(1.0)], weapon=katana(27, (255, 206, 210), (176, 60, 82), guard=(204, 160, 86)), rim=(255, 120, 136), rim_power=.38)


def shadow_guard():
    size, foot = (160, 96), (80, 95)
    idle = P(lean=6, arm=(84, 40), off=(100, 50), blade=54, bob=1, wind=.8, **STEP)
    low = P(lean=20, head=10, arm=(100, 90), off=(90, 80), blade=100, bob=7, wind=1, back=(-8, 0), front=(7, 0))
    return rows_for(GUARD, [('idle', breathe(idle)), ('walk', walk_of(P(lean=11, arm=(86, 44), off=(100, 50), blade=58, bob=1.2, wind=1.8), 12, 6.5, 3, 10)),
      ('slash', strike(idle, P(lean=-12, arm=(-120, -104), blade=-160, two=True, bob=2.4, head=8, **WIDE), P(lean=32, arm=(16, 12), blade=20, two=True, bob=4.6, wind=5, head=-14, back=(-13, 0), front=(11, 0)), P(lean=30, arm=(56, 60), blade=66, two=True, bob=5, wind=2, **WIDE))),
      ('slash_up', strike(P(lean=26, arm=(60, 64), blade=70, two=True, bob=4, **WIDE), P(lean=22, arm=(104, 112), blade=146, two=True, bob=5, wind=1, **WIDE), P(lean=4, arm=(-26, -38), blade=-42, two=True, bob=0, wind=4, **WIDE), P(lean=0, arm=(-70, -84), blade=-100, two=True, bob=0, wind=2, **STEP))),
      ('vanish', strike(idle, low, low, idle)), ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))], size, foot)


def longbow(k):
    c, s, P = k['c'], k['s'], k['P']; h, a = k['hand_f'], P['blade']; draw_ = P.get('draw', 0.0); pts = []
    for i in range(-6, 7): t = i / 6; pts.append(ang(ang(h, a - 90, t * 17 * s), a + 180, (t * t * 6.5 - 1) * s))
    for p, q in zip(pts, pts[1:]): c.line(p, q, (168, 56, 66), width=2, sep=True)
    m = k['hand_b'] if draw_ else mix(pts[0], pts[-1], .5)
    c.line(pts[0], m, (232, 214, 220)); c.line(m, pts[-1], (232, 214, 220))
    if P.get('arrow'): c.line(m, ang(h, a, 6 * s), BLOOD, glow=True); c.line(ang(h, a, 4 * s), ang(h, a, 7 * s), (255, 220, 220), width=2, glow=True)


def court_hat(k):  # высокая чёрная шапка придворного и бумага с печатью на лице
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-3.6, 1.6), pt(3.6, 1.8), pt(2.2, 8.6), pt(-1.4, 10.4), pt(-3.4, 8)], m['hat'], base=1); c.capsule(pt(-3.6, 1.8), pt(3.7, 1.9), 1.1 * s, 1.0 * s, m['hat'])
    c.poly([pt(.2, 1.2), pt(4.2, 1.2), pt(4.0, -5.4), pt(.4, -5.0)], ramp((120, 108, 124), (222, 210, 208), (250, 244, 236)), base=2); c.line(pt(2.2, .2), pt(2.2, -3.6), (190, 34, 50)); c.line(pt(1.2, -1.2), pt(3.2, -1.2), (190, 34, 50))


ARCHER = dict(scale=1.08, leg=8.2, torso=9.4, width=8.8, arm=6.2, arm_w=2.4, thigh=2.5, shin=2.0, skirt=11.0, knot=9, drape=7.0, fall=.42,
    mat=dict(trim=ramp((104, 70, 42), (222, 176, 98)), torso=ramp((62, 18, 36), (140, 40, 58), (198, 84, 84)), skirt=ramp((26, 20, 38), (66, 52, 84), (108, 90, 128)), leg=ramp((20, 16, 30), (48, 38, 62)), shin=ramp((40, 32, 50), (100, 84, 110)), boot=ramp((14, 12, 22), (44, 36, 52)),
             sleeve=ramp((58, 16, 34), (132, 38, 56), (190, 78, 82)), skin=ramp((60, 48, 62), (150, 130, 138)), sash=ramp((92, 62, 38), (204, 160, 86)), hat=ramp((14, 10, 22), (42, 32, 56), (88, 72, 106))),
    behind=[], body=[patches], face=[court_hat], front=[], weapon=longbow, rim=(255, 140, 150), rim_power=.36)


def archer():
    size, foot = (112, 80), (56, 79)
    idle = P(lean=2, arm=(60, 20), off=(100, 60), blade=6, bob=.6, back=(-5, 0), front=(5, 0))
    aim = P(lean=-3, arm=(-2, 0), off=(168, -10), blade=0, draw=1.0, arrow=True, bob=1.4, **WIDE)
    return rows_for(ARCHER, [('idle', breathe(idle, 8, .8, 1)), ('walk', walk_of(P(lean=8, arm=(64, 24), off=(100, 60), blade=10, bob=1, wind=1), 12, 6, 3, 10)),
      ('shoot', strike(idle, aim, P(lean=4, arm=(0, 0), off=(170, 176), blade=0, bob=1.6, wind=3, **WIDE), P(lean=4, arm=(14, 6), off=(150, 160), blade=4, bob=1.4, wind=1, **WIDE))),
      ('kick', strike(idle, P(lean=-12, arm=(60, 20), off=(120, 90), blade=10, bob=1, back=(-5, 0), front=(2, 9)), P(lean=-18, arm=(80, 40), off=(140, 120), blade=20, bob=1, wind=3, back=(-6, 0), front=(15, 11)), P(lean=0, arm=(60, 20), blade=8, bob=1.6, wind=1, **WIDE))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))], size, foot)


def crown(k):  # золотая корона-солнце, под ней пустая маска
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    for d, l in ((-3.4, 24), (-1.2, 28)): ribbon(c, pt(d, 1.0), l * s, 6, 108 - k['P']['wind'] * 8, 12, k['P']['phase'] + d, 2.4 * s, .5 * s, m['hair'], droop=20)
    c.ellipse(pt(-.6, 1.4), 4.6 * s, 4.0 * s, m['hair'])
    for a in (-64, -38, -13, 13, 38, 64): b = ang(pt(-.2, 2.6), u + a, 3.6 * s); c.line(b, ang(b, u + a, (6.6 if abs(a) < 30 else 4.6) * s), m['gold'][2], width=2, sep=True); c.dot(ang(b, u + a, 5.6 * s), m['gold'][3])
    c.capsule(pt(-3.8, 2.8), pt(3.9, 2.8), 1.2 * s, 1.2 * s, m['gold']); c.dot(pt(3.2, 2.9), BLOOD); c.dot(pt(2.4, 2.9), BLOOD)
    c.poly([pt(-.2, 1.6), pt(4.4, 1.6), pt(4.3, -2.2), pt(2.6, -4.6), pt(.6, -3.6)], m['mask'], base=2)
    e = k['P'].get('eye', BLOOD); c.line(pt(1.0, -.1), pt(2.2, -.5), e, width=2, glow=True); c.line(pt(3.0, -.5), pt(4.0, -.1), e, width=2, glow=True); c.line(pt(2.0, -2.8), pt(3.4, -2.8), (70, 20, 36))


def regalia(k):  # чёрная мантия с золотой каймой, расходится тенью
    c, s, P = k['c'], k['s'], k['P']; h, f, w = k['hip'], k['side'], k['w']; lo = k['gy'] - 1
    for i, x in enumerate((-9, -6, -2, 5)): ribbon(c, (h[0] + x * .6 * s, h[1] + 6 * s), (15 + i % 2 * 4) * s, 5, 96 + P['wind'] * 11 - x, 18, P['phase'] + i * 1.6, 3.2 * s, .5 * s, SHADOW)
    sway = math.sin(P['phase']) * 1.3 * s; a = (h[0] - (9 + P['wind'] * 2.4) * s + sway, lo); b = (h[0] + (7.6 + abs(P['front'][0]) * .2) * s, lo)
    c.poly([ang(h, f, -w * .58), ang(h, f, w * .6), (b[0] - s, h[1] + 9 * s), b, ((a[0] + b[0]) / 2, lo - 2 * s), a, (a[0] + 4 * s, h[1] + 10 * s)], k['m']['robe'], folds=[(h, (h[0] - 2 * s, lo), 0), (ang(h, f, w * .3), (h[0] + 4 * s, lo), 2), (ang(h, f, -w * .4), (a[0] + 5 * s, lo), 0)])
    c.line((a[0], lo - 1), ((a[0] + b[0]) / 2, lo - 2.4 * s), k['m']['gold'][2], width=2); c.line(((a[0] + b[0]) / 2, lo - 2.4 * s), (b[0], lo - 1), k['m']['gold'][2], width=2)
    for i in range(5):
        x, y = a[0] + (b[0] - a[0]) * (.16 + i * .17), lo - (5.5 + i % 2 * 3.4) * s
        if y < h[1] + 3 * s: continue
        for d in (0, 1): c.line(ang((x, y + d * 2), 200, 2.4 * s), (x, y - 1.2 * s + d * 2), k['m']['gold'][1 - d]); c.line((x, y - 1.2 * s + d * 2), ang((x, y + d * 2), -20, 2.4 * s), k['m']['gold'][1 - d])
    q = k['chest']; c.poly([ang(q, f, -w * .5), ang(q, f, -w * .1), mix(k['hip'], ang(h, f, w * .3), .6), ang(h, f, -w * .1)], RED, base=1); c.line(ang(q, f, w * .4), ang(h, f, w * .1), k['m']['gold'][2], width=2)
    d = mix(q, h, .4); c.ellipse(ang(d, f, w * .2), 1.9 * s, 1.9 * s, k['m']['gold']); c.ellipse(ang(d, f, w * .2), 1.0 * s, 1.0 * s, RED)


EMPEROR = dict(scale=1.72, leg=8.4, torso=10.0, width=10.6, arm=6.4, arm_w=2.8, thigh=2.6, shin=2.2, skirt=0, head=3.6,
    mat=dict(torso=ramp((22, 16, 34), (58, 44, 76), (104, 84, 128)), robe=ramp((18, 12, 28), (50, 36, 66), (96, 74, 116)), skirt=SHADOW, leg=ramp((16, 12, 26), (40, 30, 54)), shin=ramp((30, 22, 40), (76, 60, 90)), boot=ramp((14, 10, 22), (48, 36, 56)),
             sleeve=ramp((26, 18, 38), (66, 48, 84), (114, 90, 136)), skin=ramp((74, 60, 82), (176, 160, 180), (226, 216, 230)), sash=ramp((100, 66, 36), (214, 164, 84), (252, 222, 140)), hair=ramp((70, 66, 88), (164, 160, 184), (226, 224, 240)), mask=ramp((120, 104, 126), (222, 210, 222), (255, 248, 250)), plate=ramp((40, 28, 48), (104, 78, 112), (170, 136, 164)), gold=ramp((104, 68, 36), (222, 172, 86), (255, 228, 146))),
    behind=[cape(ramp((50, 10, 26), (120, 26, 44), (172, 54, 62)), 24, 1.2), pauldron(1.1, 'shoulder_b')], body=[regalia], face=[crown], front=[pauldron(1.2)],
    weapon=katana(27, (255, 232, 226), (226, 60, 78), guard=(222, 172, 86), width=3), rim=(255, 130, 130), rim_power=.36)


def emperor(style=EMPEROR):
    size, foot = (208, 128), (104, 127); w = dict(back=(-9, 0), front=(9, 0)); st = dict(back=(-4, 0), front=(5, 0)); air = lambda **k: P(**{**dict(back=(-4, 8), front=(4, 10), bob=-2), **k})
    idle = P(lean=2, arm=(84, 50), off=(100, 60), blade=66, bob=.4, wind=.8, **st)
    rest = P(lean=-4, head=8, arm=(80, 82), off=(80, 80), blade=90, bob=.2, wind=.4, eye=(120, 40, 56), **st)
    low = P(lean=14, head=14, arm=(100, 96), off=(80, 80), blade=100, bob=5, wind=1.4, **w)
    return rows_for(style, [('idle', breathe(idle, 8, .8)), ('walk', cycle(12, 6, 2, P(lean=8, arm=(86, 54), off=(104, 60), blade=70, bob=.6, wind=2), .8, .8, 6)), ('rest', breathe(rest, 8, .3, 0)),
      ('sweep', strike(idle, P(lean=-12, arm=(-130, -160), off=(-60, -90), blade=-168, bob=1.8, **w), P(lean=26, arm=(10, 6), off=(150, 170), blade=8, bob=3, wind=5, head=-10, back=(-12, 0), front=(11, 0)), P(lean=22, arm=(60, 70), off=(140, 160), blade=76, bob=3, wind=2, **w))),
      ('sweep_back', strike(P(lean=24, arm=(62, 66), blade=72, two=True, bob=3.4, **w), P(lean=20, arm=(108, 116), blade=150, two=True, bob=4, wind=1, **w), P(lean=2, arm=(-26, -38), blade=-40, two=True, bob=0, wind=5, **w), P(lean=-4, arm=(-70, -84), blade=-96, two=True, bob=0, wind=2, **st))),
      ('slam', strike(idle, P(lean=-12, arm=(-102, -96), blade=-112, two=True, bob=-1, head=10, wind=.6, **st), P(lean=36, arm=(46, 44), blade=36, two=True, bob=5.4, wind=4, head=-16, back=(-12, 0), front=(10, 0)), P(lean=34, arm=(50, 48), blade=40, two=True, bob=5.6, wind=2, **w))),
      ('command', strike(idle, P(lean=-6, head=8, arm=(-40, -70), off=(-140, -110), blade=-86, bob=-.6, wind=1, **st), P(lean=8, head=-4, arm=(20, -10), off=(40, 10), blade=-30, bob=1.4, wind=5, **w), P(lean=4, arm=(40, 10), off=(60, 30), blade=0, bob=1, wind=3, **w))),
      ('vanish', strike(idle, low, low, idle)), ('strike', strike(low, P(lean=-10, arm=(-120, -104), blade=-150, two=True, bob=1, wind=1, **w), P(lean=30, arm=(24, 20), blade=28, two=True, bob=4, wind=5, head=-14, back=(-12, 0), front=(11, 0)), P(lean=28, arm=(56, 60), blade=62, two=True, bob=4.4, wind=2, **w))),
      ('stagger', keys([P(lean=-24, head=18, arm=(130, 100), off=(150, 120), blade=100, bob=2, wind=-2, back=(-7, 0), front=(4, 2)), P(lean=14, head=22, arm=(80, 84), off=(70, 80), blade=88, bob=5, **w), P(lean=16, head=24, arm=(80, 84), off=(70, 80), blade=88, bob=5.4, **w)], 4)),
      ('roar', [P(lean=-12 - i % 2 * 3, head=16, arm=(-20, -50 - i % 2 * 8), off=(-150, -130 + i % 2 * 8), blade=-60, bob=0, wind=4 + i % 2, phase=i * 1.6, **w) for i in range(4)]),
      ('death', keys([P(lean=-14, head=14, arm=(-20, -40), off=(150, 170), blade=-20, bob=1, wind=-1, **st), P(lean=18, head=24, arm=(80, 84), off=(70, 80), blade=88, bob=7, eye=(120, 30, 50), **w), P(lean=60, head=20, arm=(70, 50), off=(80, 60), blade=30, bob=8, weapon=False, eye=(70, 20, 40)), P(lean=84, head=4, arm=(30, 8), off=(60, 20), weapon=False, blade=4, bob=8.4, eye=(40, 20, 34))], 9))], size, foot)


def guardian(style=BOSS):
    S = lambda **k: P(**{**dict(has_shield=True, shield=(10, -12.5, 3)), **k}); N = lambda **k: P(**{**dict(has_shield=False, eye=(255, 190, 90)), **k})
    wide = dict(back=(-8, 0), front=(8, 0)); st = dict(back=(-6, 0), front=(6, 0))
    idle = S(lean=5, arm=(100, 60), off=(40, 20), blade=62, **st); idle2 = N(lean=12, arm=(60, -10), off=(110, 60), blade=-48, bob=1.6, wind=.8, **wide)
    ch = lambda f, base: [{**p, 'arm': base['arm'], 'off': base['off']} for p in cycle(f, 8.5, 5, base, 0, 1.2, 0)]
    down = keys([S(lean=-8, arm=(110, 70), blade=60, bob=2, has_shield=False, **st), N(bob=6, lean=22, arm=(70, 80), off=(60, 60), blade=88, head=12, back=(-7, 0), front=(4, 0)), N(bob=6.4, lean=26, arm=(74, 84), off=(60, 60), blade=90, head=26, eye=(140, 50, 44), back=(-8, 0), front=(4, 0)),
                 N(bob=8.4, lean=66, arm=(100, 80), off=(60, 40), blade=20, hip=-2, eye=(70, 34, 40), weapon=False, back=(-13, 0), front=(-5, 0)), N(bob=8.2, lean=86, arm=(30, 8), off=(60, 20), blade=4, hip=-4, eye=(44, 26, 34), weapon=False, back=(-16, 0), front=(-12, 0))], 9)
    def attack(ready, wind, hit, end): return strike(ready, wind, hit, end)
    t = [('idle', breathe(idle, 8, .7)), ('walk', cycle(12, 6, 3, S(lean=9, arm=(100, 60), off=(40, 20), blade=60, bob=.8, wind=.8), .8, .8, 6)),
      ('sweep', attack(idle, S(lean=-12, arm=(-130, -160), off=(140, 110), blade=-168, bob=2, shield=(-6, -12, -8), **wide), S(lean=26, arm=(12, 8), off=(150, 130), blade=10, bob=3, wind=3, head=-10, shield=(-9, -12, -10), back=(-10, 0), front=(10, 0)), S(lean=26, arm=(50, 50), off=(150, 130), blade=44, bob=3.6, wind=1.5, shield=(-9, -12, -10), back=(-10, 0), front=(10, 0)))),
      ('bash', attack(idle, S(lean=-10, arm=(120, 100), off=(20, 0), blade=90, bob=2.6, shield=(5, -13, -6), **wide), S(lean=22, arm=(130, 120), off=(10, 0), blade=110, bob=2.4, wind=3, shield=(18.5, -13.5, 8), back=(-10, 0), front=(9, 0)), S(lean=14, arm=(120, 100), off=(20, 10), blade=95, bob=2, wind=1, shield=(15, -13, 5), **wide))),
      ('charge', [blend(idle, S(lean=12, arm=(150, 170), off=(30, 10), blade=176, bob=4, shield=(9, -12, 4), **wide), v) for v in (.4, .75, .95, 1)] + ch(8, S(lean=30, arm=(150, 172), off=(20, 0), blade=178, bob=2.8, wind=4.5, head=-16, shield=(15, -13, 12))) + [S(lean=20, arm=(130, 140), blade=130, bob=3, wind=1, shield=(13, -12, 6), **wide), S(lean=16, arm=(120, 120), blade=115, bob=2.5, **wide), S(lean=12, arm=(110, 100), blade=100, bob=2, **wide), S(lean=8, arm=(104, 80), blade=80, bob=1, **st)]),
      ('stagger', keys([S(lean=-24, head=18, arm=(130, 100), off=(150, 120), blade=100, bob=2, wind=-2, shield=(-7, -11, -26), back=(-8, 0), front=(4, 2)), S(lean=-14, head=24, arm=(110, 88), off=(140, 100), blade=88, bob=5, shield=(-8, -9, -34), back=(-9, 0), front=(5, 0)), S(lean=-10, head=26, arm=(108, 88), off=(140, 100), blade=88, bob=5.6, shield=(-8, -9, -34), back=(-9, 0), front=(5, 0))], 4)),
      ('idle_2', breathe(idle2, 6, 1.1)), ('walk_2', cycle(12, 7.5, 4, N(lean=20, arm=(64, 0), off=(110, 60), blade=-40, bob=1.6, wind=2.4), 1.2, 1.2, 14)),
      ('cleave', attack(idle2, N(lean=-14, arm=(-124, -110), blade=-172, two=True, bob=1.6, head=8, **wide), N(lean=32, arm=(14, 10), blade=16, two=True, bob=3.6, wind=5, head=-16, back=(-12, 0), front=(10, 0)), N(lean=30, arm=(54, 56), blade=60, two=True, bob=4, wind=2.5, back=(-11, 0), front=(10, 0)))),
      ('cleave_up', attack(N(lean=28, arm=(60, 60), blade=66, two=True, bob=4, **wide), N(lean=22, arm=(104, 110), blade=142, two=True, bob=4.6, wind=1, **wide), N(lean=6, arm=(-24, -36), blade=-36, two=True, bob=.4, wind=5, **wide), N(lean=0, arm=(-68, -84), blade=-92, two=True, bob=.6, wind=2, **st))),
      ('slam', attack(idle2, N(lean=-12, arm=(-96, -92), blade=-104, two=True, bob=-.8, wind=.5, head=10, **st), N(lean=40, arm=(46, 44), blade=36, two=True, bob=6.4, wind=5, head=-18, back=(-12, 0), front=(9, 0)), N(lean=38, arm=(50, 48), blade=39, two=True, bob=6.6, wind=2, head=-12, back=(-12, 0), front=(9, 0)))),
      ('charge_2', [blend(idle2, N(lean=10, arm=(170, 30), off=(150, 60), blade=2, bob=4, **wide), v) for v in (.4, .75, .95, 1)] + ch(8, N(lean=36, arm=(4, 0), off=(160, 190), blade=0, bob=3, wind=6, head=-22)) + [N(lean=24, arm=(26, 20), blade=18, bob=3, wind=2, **wide), N(lean=21, arm=(33, 15), blade=4, bob=2.5, **wide), N(lean=18, arm=(40, 10), blade=-10, bob=2, **wide), N(lean=14, arm=(54, -4), blade=-36, bob=1.6, **wide)]),
      ('stagger_2', keys([N(lean=-24, head=18, arm=(130, 100), off=(150, 120), blade=100, bob=2, wind=-2, back=(-8, 0), front=(4, 2)), N(lean=16, head=24, arm=(80, 84), off=(70, 70), blade=88, bob=5, back=(-9, 0), front=(5, 0)), N(lean=18, head=28, arm=(80, 84), off=(70, 70), blade=88, bob=5.6, back=(-9, 0), front=(5, 0))], 4)),
      ('roar', [N(lean=-14 - 4 * math.sin(i * 1.57), head=20, arm=(150 + i % 2 * 5, 170), off=(20 - i % 2 * 5, -30), blade=150, bob=2 + i % 2 * .5, wind=2 + i % 2, phase=i * 1.6, **wide) for i in range(4)]),
      ('death', down)]
    return rows_for(style, t, (GW, GH), GF)


def dummy():
    frames = []
    for t in (0, 9, -6, 4, -2):
        c = Canvas(W, H); gx, gy = FOOT; u = -90 - t; f = -t
        wood, straw = ramp((52, 34, 38), (122, 86, 66)), ramp((84, 62, 48), (184, 150, 98), (228, 202, 146))
        c.capsule((gx - 7, gy - 1), (gx + 7, gy - 1), 1.6, 1.6, wood); base = (gx, gy - 2)
        p = ang(base, u, 27); c.capsule(base, p, 1.7, 1.5, wood)
        a = ang(base, u, 21); c.capsule(ang(a, f, -13), ang(a, f, 13), 1.6, 1.6, wood)
        lo, hi = ang(base, u, 9), ang(base, u, 21); c.capsule(lo, hi, 5.2, 6.0, straw)
        for k, col in ((.05, (112, 84, 58)), (.5, (166, 40, 50)), (.95, (112, 84, 58))):
            q = mix(lo, hi, k); c.line(ang(q, f, -5.6), ang(q, f, 5.6), col, width=2 if k == .5 else 1)
        h = ang(base, u, 31); c.ellipse(h, 4.6, 4.9, straw); c.line(ang(h, f, -4), ang(h, f, 4), (166, 40, 50)); c.line(ang(ang(h, f, -4), u, 0), ang(ang(h, f, -8), u, -4), (166, 40, 50))
        frames.append(c.finish((170, 170, 200), .3))
    return [('idle', frames[:1]), ('stagger', frames[1:])]


# --- Рэй с другим оружием: тело и ритм те же, меняются клинки и хват ---------------
def twin(k):  # два коротких клинка, второй — в дальней руке
    c, s, P = k['c'], k['s'], k['P']
    for hand, a, hi, lo in ((k['hand_b'], P.get('blade2', P['blade'] + 24), (150, 196, 232), (64, 112, 168)), (k['hand_f'], P['blade'], (232, 248, 255), (110, 180, 236))):
        c.line(ang(hand, a + 180, 3 * s), ang(hand, a, 1.5 * s), (84, 30, 44), width=2, sep=True)
        root = ang(hand, a, 2 * s); tip = ang(root, a, 12 * s); o = ang((0, 0), a + 90 if math.cos(math.radians(a)) >= 0 else a - 90, 1)
        c.line((root[0] + o[0], root[1] + o[1]), (tip[0] + o[0], tip[1] + o[1]), lo, glow=True); c.line(root, tip, hi, glow=True)
        c.line(ang(root, a + 90, 1.6 * s), ang(root, a - 90, 1.6 * s), (190, 150, 84))


def sickle(k):  # серп: рукоять и загнутое лезвие, у пояса свёрнута цепь
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']
    top = ang(h, a, 9 * s); c.line(ang(h, a + 180, 4 * s), top, (98, 66, 54), width=2, sep=True)
    turn = 1 if math.cos(math.radians(a)) >= 0 else -1
    pts = [ang(top, a + turn * d, r * s) for d, r in ((20, 1), (48, 5), (78, 8), (108, 10))]
    for p, q in zip(pts, pts[1:]): c.line(p, q, (228, 246, 255), width=2, glow=True)
    c.line(pts[1], pts[3], (104, 176, 226), glow=True)


def chain_coil(k):
    c, s, hip = k['c'], k['s'], k['hip']
    for i in range(6):
        a = 200 + i * 28 - k['P']['wind'] * 3; c.dot(ang((hip[0] - 1, hip[1] + 1), a - 60, 4.4 * s), (150, 160, 190) if i % 2 else (84, 92, 124), glow=False)
    ribbon(c, (hip[0] - 3 * s, hip[1] + 2 * s), 9 * s, 5, 100 - k['P']['wind'] * 9, 10, k['P']['phase'], .7, .7, ramp((70, 78, 106), (156, 168, 200)))
    end = ang((hip[0] - 3 * s, hip[1] + 2 * s), 100 - k['P']['wind'] * 9, 10 * s); c.ellipse(end, 1.8, 1.8, ramp((54, 58, 84), (150, 160, 196)))


def armed(change, size=(W, H), foot=FOOT, **look):
    table = [(name, [change(name, i, dict(p)) for i, p in enumerate(poses)]) for name, poses in rei_poses() + swim_row()]
    return rows_for({**REI, **look, 'mat': {k: v for k, v in REI['mat'].items() if k != 'sheath'}}, table, size, foot)


def rei_twin():
    def change(name, i, p):
        swing = p.pop('two', False)
        if name == 'guard': p.update(arm=(20, -40), off=(34, -70), blade=-60, blade2=-128)
        elif swing:  # дальняя рука идёт следом за ближней
            a, b = p['arm']; lag = -50 if name in ('slash', 'heavy', 'air_slash', 'air_slam') else 46
            p.update(off=(a + lag * .7, b + lag * .7), blade2=p['blade'] + lag)
        elif name in ('idle', 'land'): p.update(blade=30, off=(112, 48), blade2=150)
        elif name in ('run', 'dodge'): p.update(blade2=p['blade'] + 14)
        else: p.update(blade2=p['blade'] - 40)
        return p
    return armed(change, weapon=twin)


def rei_nodachi():
    def change(name, i, p):
        if name == 'idle': p.update(arm=(64, -58), off=(112, 50), blade=-146 + math.sin(p['phase']) * 1.5)
        if name == 'run': p.update(arm=(70, -40), blade=-158)
        return p
    return armed(change, (160, 112), (80, 87), weapon=katana(29, (232, 248, 255), (110, 172, 226), guard=(190, 150, 84), wrap=(96, 30, 44), width=2))


def rei_kusarigama():
    def change(name, i, p):
        if p.pop('two', False) and name != 'guard': p.update(off=(p['arm'][0] * .4 + 60, 10))
        if name == 'idle': p.update(blade=-50, arm=(66, 6))
        if name == 'guard': p.update(two=False, off=(30, -20))
        return p
    return armed(change, weapon=sickle, front=[sode(.82), chain_coil])


# --- Главы на двоих --------------------------------------------------------------
def brother(cloth, metal, light, cape_colors):  # братья-привратники: один уголь, другой лёд
    return dict(BOSS, mat=dict(BOSS['mat'], torso=ramp(*cloth), skirt=ramp(*cloth), sleeve=ramp(*cloth), plate=ramp(*metal), helm=ramp(*metal), shin=ramp(*metal), kneepad=ramp(*metal), shield=ramp(*metal), mask=ramp(*light)),
        behind=[cape(ramp(*cape_colors), 23, 1.2, torn=2.6), pauldron(1.15, 'shoulder_b')], body=[armour(4, light[1]), tassels], face=[skull_helm(1.25, light[2])], rim=light[2])


BROTHER_EMBER = brother(((40, 22, 22), (92, 48, 38)), ((52, 34, 32), (138, 84, 60), (206, 146, 100)), ((120, 40, 14), (230, 104, 36), (255, 186, 96)), ((70, 22, 10), (170, 64, 24), (224, 122, 52)))
BROTHER_FROST = brother(((22, 28, 48), (50, 66, 100)), ((36, 46, 70), (90, 112, 150), (156, 182, 214)), ((26, 72, 110), (76, 168, 222), (186, 236, 255)), ((18, 40, 78), (44, 92, 150), (96, 150, 206)))


def keyring(k):  # связка ключей и цепь поперёк груди
    m, s = k['m'], k['s']; a, b = k['shoulder_b'], k['hip']
    for i in range(7): c = mix(a, b, i / 6 + .02); k['c'].ellipse(c, 1.1 * s, .8 * s, m['club'], shade=.1 if i % 2 else 0)
    c = (b[0] + 4 * s, b[1] + 2 * s)
    for i in (-1, 0, 1): k['c'].line(c, (c[0] + i * 2.2 * s, c[1] + 4.6 * s), m['gold'][1], width=2)


def cage_helm(k):  # железная клетка вместо лица, внутри огонёк
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(0, .8), 4.8 * s, 5.0 * s, m['boot']); e = k['P'].get('eye', (120, 220, 200)); c.dot(pt(1.6, .2), e)
    c.line(pt(.6, .2), pt(2.8, .2), e, width=3, glow=True)
    for a in (-3.2, -.8, 1.6, 4.0): c.line(pt(a, 4.6), pt(a, -4.0), m['mask'][1], width=2)
    for b in (4.4, .2, -4.0): c.line(pt(-4.4, b), pt(4.8, b), m['mask'][0], width=2)


RUST = ramp((38, 34, 40), (92, 84, 88), (160, 148, 140))
JAILER = dict(MONK, mat=dict(MONK['mat'], torso=ramp((24, 34, 38), (58, 80, 82), (104, 134, 128)), skirt=ramp((24, 30, 36), (54, 70, 74), (92, 114, 112)), sleeve=ramp((30, 40, 44), (72, 94, 94), (120, 150, 142)), shin=RUST, helm=RUST, skin=ramp((60, 66, 62), (134, 146, 130), (184, 196, 176)),
    mask=ramp((52, 50, 58), (134, 130, 134), (206, 200, 192)), robe=ramp((22, 48, 48), (48, 104, 98), (96, 164, 148)), club=RUST, sash=ramp((62, 44, 30), (142, 104, 62), (206, 164, 104))), body=[kesa, keyring], face=[cage_helm], rim=(150, 230, 210), rim_power=.34)


def seal_mask(k):  # белая шапка жреца и лист с печатью на всё лицо
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(0, .6), 4.0 * s, 4.2 * s, m['hair']); c.poly([pt(-3.4, 3.0), pt(3.4, 3.0), pt(1.6, 10.6), pt(-3.0, 9.6)], m['robe'], base=2); c.line(pt(-3.6, 3.2), pt(3.8, 3.2), m['gold'][1], width=2)
    c.poly([pt(-.4, 3.2), pt(4.6, 3.0), pt(4.4, -5.4), pt(.2, -5.0)], m['mask'], base=2)
    e = k['P'].get('eye', (232, 60, 44)); c.line(pt(2.1, 1.4), pt(2.1, -3.6), e, width=2); c.line(pt(.8, .6), pt(3.4, .4), e, width=2); c.line(pt(.8, -1.6), pt(3.4, -1.8), e, width=2)


WHITE = ramp((84, 76, 96), (196, 186, 194), (250, 242, 236))
KEEPER = dict(EMPEROR, mat=dict(EMPEROR['mat'], torso=ramp((70, 62, 84), (164, 152, 168), (232, 222, 224)), robe=WHITE, skirt=ramp((66, 58, 80), (156, 144, 162), (222, 212, 216)), sleeve=WHITE, leg=ramp((60, 52, 72), (130, 118, 138)), hair=ramp((24, 20, 34), (62, 54, 76), (110, 98, 124)), plate=ramp((92, 58, 34), (196, 138, 70), (248, 208, 130))),
    behind=[cape(ramp((86, 22, 22), (186, 58, 44), (236, 120, 82)), 22, 1.2), pauldron(1.0, 'shoulder_b')], face=[seal_mask], weapon=katana(27, (255, 244, 214), (240, 170, 70), guard=(236, 190, 100), width=3), rim=(255, 226, 170), rim_power=.3)


# --- Квартал красных фонарей ------------------------------------------------------
def long_robe(edge, flower, petals=(-90, -18, 54, 126, 198)):  # длинный подол с каймой и крупными цветами
    def fn(k):
        c, s, P = k['c'], k['s'], k['P']; h, f, w = k['hip'], k['side'], k['w']; lo = k['gy'] - 1
        sway = math.sin(P['phase']) * .8 * s; back = (7 + P['wind'] * 2.4) * s; fr = (6 + abs(P['front'][0]) * .25) * s
        a, b = (h[0] - back + sway, lo), (h[0] + fr, lo)
        c.poly([ang(h, f, -w * .55), ang(h, f, w * .56), (b[0] - 1 * s, h[1] + 9 * s), b, ((a[0] + b[0]) / 2, lo - 1.2 * s), a, (a[0] + 3 * s, h[1] + 9 * s)], k['m']['robe'],
               folds=[(h, (h[0] - 2 * s, lo), 0), (ang(h, f, w * .3), (h[0] + 3 * s, lo), 2)])
        c.line((a[0], lo - 1), ((a[0] + b[0]) / 2, lo - 1.6 * s), edge, width=2); c.line(((a[0] + b[0]) / 2, lo - 1.6 * s), (b[0], lo - 1), edge, width=2)
        if not flower: return
        for x, y in ((-3.6, 12.5), (2.8, 9.0), (.4, 15.0)):
            q = (h[0] + x * s, h[1] + y * s)
            if q[1] > lo - 2.4 * s: continue
            for d in petals: c.ellipse(ang(q, d, 1.1 * s), .8 * s, .8 * s, flower, sep=False)
            c.dot(q, (255, 226, 150), glow=False)
    return fn


CAMELLIA = ramp((110, 20, 40), (204, 48, 66), (250, 128, 120))


def camellia_head(k):  # открытое лицо, узел волос и красная камелия
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(-3.0, 1.4), 2.9 * s, 3.0 * s, m['hair']); c.ellipse(pt(-.7, 2.0), 3.9 * s, 3.0 * s, m['hair']); c.ellipse(pt(-1.6, 5.6), 2.8 * s, 1.9 * s, m['hair'])
    c.line(pt(-5.4, 6.6), pt(1.8, 5.0), (240, 196, 110), width=max(1, round(.6 * s)))
    c.ellipse(pt(.9, 4.2), 1.6 * s, 1.5 * s, CAMELLIA); c.dot(pt(.9, 4.2), (255, 226, 150), glow=False)
    if not k['P'].get('shut'): c.line(pt(2.0, .2), pt(3.1, .2), (44, 26, 40))
    else: c.line(pt(1.8, -.2), pt(3.1, .1), (110, 70, 84))
    c.dot(pt(3.0, -2.2), (196, 44, 60), glow=False)


ORIN = dict(scale=1.0, leg=8.0, torso=8.8, width=7.0, arm=5.4, arm_w=2.3, thigh=2.2, shin=1.8, skirt=0, knot=9, drape=7.0, fall=.38,
    mat=dict(trim=ramp((120, 84, 96), (238, 206, 200), (255, 240, 230)), torso=ramp((58, 40, 82), (132, 104, 164), (196, 170, 216)), robe=ramp((54, 38, 80), (126, 98, 160), (190, 164, 212)), skirt=ramp((54, 38, 80), (126, 98, 160)), leg=ramp((40, 28, 56), (86, 66, 110)), shin=ramp((90, 70, 90), (200, 184, 196)), boot=ramp((40, 24, 26), (120, 78, 60)),
             sleeve=ramp((62, 44, 88), (142, 114, 174), (206, 180, 224)), skin=ramp((150, 112, 108), (240, 206, 188), (255, 236, 222)), sash=ramp((110, 22, 42), (200, 52, 68), (246, 132, 120)), hair=ramp((14, 10, 20), (46, 32, 50), (104, 78, 104))),
    behind=[], body=[long_robe((236, 200, 150), CAMELLIA)], face=[camellia_head], front=[], weapon=lambda k: None, rim=(255, 200, 190), rim_power=.34)


def orin():
    idle = P(lean=4, arm=(74, -8), off=(80, 4), blade=0, bob=.4, wind=.2, back=(-2, 0), front=(3, 0))
    wait = P(lean=8, head=14, arm=(70, -30), off=(76, -24), blade=0, bob=.6, wind=.1, shut=True, back=(-2, 0), front=(3, 0))
    bow = P(lean=34, head=18, arm=(76, 60), off=(80, 64), blade=0, bob=1.6, wind=.2, shut=True, back=(-3, 0), front=(3, 0))
    return rows_for(ORIN, [('idle', breathe(idle, 8, .7, 0)), ('rest', breathe(wait, 8, .5, 0)), ('bow', keys([idle, bow, bow, idle], 12)),
      ('throw', strike(idle, P(lean=-14, arm=(-130, -150), off=(60, 20), blade=0, bob=1, wind=1, **STEP), P(lean=20, arm=(-10, 0), off=(110, 90), blade=0, bob=1.6, wind=4, head=-8, **WIDE), P(lean=14, arm=(50, 40), off=(96, 70), blade=0, bob=1, wind=1.6, **STEP))), ('walk', walk_of(P(lean=6, arm=(74, 10), off=(80, 20), blade=0, bob=.6, wind=1), 12, 5, 2.4, 8))])


def smith_head(k):  # седая грива, повязка на лбу, опалённая борода
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.6, 2.4), 7 * s, 3, 140 - k['P']['wind'] * 8, 12, k['P']['phase'], 1.8 * s, .8 * s, m['hair'], droop=30)
    c.ellipse(pt(-.9, 1.8), 4.0 * s, 3.3 * s, m['hair'])
    c.line(pt(-3.8, 2.0), pt(3.9, 1.6), (196, 190, 200), width=max(2, round(1.3 * s)))
    c.line(pt(1.7, .2), pt(3.2, .2), (52, 30, 30))
    ribbon(c, pt(2.4, -2.4), 6.5 * s, 3, 96 - k['P']['wind'] * 6, 8, k['P']['phase'] + 1, 2.1 * s, .8 * s, m['hair'])


def apron(k):  # кожаный фартук в подпалинах
    c, s, h, f, w = k['c'], k['s'], k['hip'], k['side'], k['w']; q = mix(k['chest'], h, .3)
    lo = min(k['gy'] - 4 * s, h[1] + 9 * s); fr = max(k['P']['front'][0], 2) * s
    c.poly([ang(q, f, -w * .1), ang(q, f, w * .5), ang(h, f, w * .62), (h[0] + fr * .7 + 2 * s, lo), (h[0] - 2.4 * s, lo - 1 * s), ang(h, f, -w * .2)], k['m']['apron'], folds=[(q, (h[0], lo), 0)])
    c.dot((h[0] + 1.6 * s, h[1] + 4 * s), k['m']['apron'][0], glow=False)


def hammer(k):
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']; tip = ang(h, a, 9.5 * s); iron = ramp((44, 46, 60), (122, 128, 150), (204, 212, 228))
    c.line(ang(h, a + 180, 3 * s), tip, (118, 82, 56), width=max(2, round(1.4 * s)), sep=True)
    c.capsule(ang(tip, a + 90, 2.9 * s), ang(tip, a - 90, 2.9 * s), 2.0 * s, 2.0 * s, iron)


SMITH = dict(scale=1.05, leg=7.4, torso=9.2, width=10.2, arm=5.8, arm_w=2.7, thigh=2.7, shin=2.2, skirt=5.0, fall=.4,
    mat=dict(wrap=ramp((70, 60, 62), (168, 150, 138)), torso=ramp((40, 48, 62), (92, 108, 126), (150, 168, 180)), skirt=ramp((34, 38, 52), (78, 88, 106)), leg=ramp((32, 34, 46), (70, 76, 92)), shin=ramp((60, 52, 54), (144, 126, 112)), boot=ramp((30, 22, 24), (90, 66, 52)), apron=ramp((52, 32, 28), (124, 80, 58), (178, 128, 90)),
             sleeve=ramp((104, 66, 56), (196, 142, 114), (236, 190, 156)), skin=ramp((104, 66, 56), (200, 146, 118), (238, 194, 160)), sash=ramp((110, 70, 40), (208, 156, 92)), hair=ramp((92, 90, 104), (190, 188, 200), (240, 238, 246))),
    behind=[], body=[apron], face=[smith_head], front=[], weapon=hammer, rim=(255, 196, 140), rim_power=.36)


def smith():
    idle = P(lean=12, arm=(84, 60), off=(100, 60), blade=70, bob=1.2, back=(-5, 0), front=(5, 0))
    sit = P(lean=30, head=16, arm=(60, 30), off=(70, 30), blade=0, weapon=False, bob=6.4, back=(-7, 0), front=(8, 0))
    bow = P(lean=36, head=14, arm=(80, 70), off=(84, 72), blade=70, weapon=False, bob=2.4, back=(-5, 0), front=(5, 0))
    return rows_for(SMITH, [('idle', breathe(idle)), ('rest', breathe(sit, 8, .5, 0)), ('bow', keys([{**idle, 'weapon': False}, bow, bow, {**idle, 'weapon': False}], 12)),
      ('run', cycle(12, 8.5, 5.0, P(lean=20, bob=1.6, arm=(110, 40), off=(80, 20), blade=30, wind=2, head=-8), sway=1.5, bob=1.8, arms=36)),
      ('hammer', strike(idle, P(lean=-14, arm=(-112, -100), off=(60, -10), blade=-140, bob=1.4, head=10, **WIDE), P(lean=34, arm=(34, 30), off=(120, 90), blade=36, bob=5, wind=3, head=-10, **WIDE), P(lean=28, arm=(50, 40), off=(110, 80), blade=50, bob=4, wind=1, **WIDE)))])


def mask_of(kind):
    """Праздничные маски: joy — смеющаяся, anger — красный демон, sorrow — плачущая, empty — гладкая."""
    def fn(k):
        c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; kind_ = k['P'].get('mask', kind)
        pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
        face = {'joy': ramp((150, 132, 132), (244, 232, 222), (255, 252, 246)), 'anger': ramp((90, 10, 22), (206, 44, 44), (255, 122, 92)), 'sorrow': ramp((50, 74, 118), (138, 176, 220), (224, 240, 255)), 'empty': ramp((96, 92, 108), (206, 202, 212), (248, 246, 252))}[kind_]
        c.poly([pt(-.6, 3.8), pt(3.6, 3.6), pt(4.9, .4), pt(3.8, -4.2), pt(.6, -4.4), pt(-.8, -1)], face, base=2)
        w = max(1, round(.7 * s)); ink = (40, 22, 34)
        if kind_ == 'joy': c.line(pt(1.0, 1.0), pt(2.0, 1.6), ink, width=w); c.line(pt(3.0, 1.6), pt(4.2, 1.0), ink, width=w); c.line(pt(1.2, -1.8), pt(2.6, -2.8), (206, 40, 56), width=w); c.line(pt(2.6, -2.8), pt(4.2, -1.6), (206, 40, 56), width=w); c.dot(pt(1.0, -.6), (240, 140, 140), glow=False)
        elif kind_ == 'anger':
            for d in (.4, 3.2): c.poly([pt(d - .8, 3.4), pt(d + .2, 7.4), pt(d + 1.0, 3.2)], ramp((120, 90, 50), (240, 206, 130)), base=2)
            c.line(pt(.8, 2.0), pt(2.0, 1.0), (255, 230, 120), width=w, glow=True); c.line(pt(3.0, 1.0), pt(4.4, 2.0), (255, 230, 120), width=w, glow=True); c.line(pt(1.0, -2.4), pt(4.2, -2.4), (250, 240, 220), width=w)
        elif kind_ == 'sorrow':
            c.line(pt(1.0, 1.0), pt(2.1, 2.0), ink, width=w); c.line(pt(3.0, 2.0), pt(4.2, 1.0), ink, width=w); c.line(pt(1.6, .4), pt(1.6, -2.4), (90, 190, 255), width=w, glow=True); c.line(pt(3.6, .4), pt(3.6, -2.0), (90, 190, 255), width=w, glow=True); c.line(pt(1.8, -3.0), pt(3.4, -3.0), ink, width=w)
    return fn


def guest_hair(k):
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.ellipse(pt(-1.0, 1.4), 4.0 * s, 3.6 * s, m['hair']); c.ellipse(pt(-2.0, 5.2), 2.0 * s, 1.7 * s, m['hair'])


def guest_style(cloth, sash, kind, flower=None, **more):
    robe = ramp(*cloth)
    return dict(dict(scale=.98, leg=8.0, torso=8.8, width=7.8, arm=5.4, arm_w=2.2, thigh=2.2, shin=1.8, skirt=0, knot=7, drape=5.0, fall=.42,
        mat=dict(trim=ramp((90, 76, 90), (204, 190, 190)), torso=robe, robe=robe, skirt=robe, leg=ramp((30, 24, 40), (70, 58, 82)), shin=ramp((90, 76, 90), (190, 176, 186)), boot=ramp((36, 22, 24), (106, 70, 56)), sleeve=robe, skin=ramp((100, 88, 104), (190, 176, 186)), sash=ramp(*sash), hair=ramp((16, 12, 24), (46, 36, 58), (92, 76, 104))),
        behind=[], body=[long_robe(tuple(sash[1]), flower)], face=[guest_hair, mask_of(kind)], front=[], weapon=lambda k: None, rim=(255, 176, 150), rim_power=.36), **more)


GUEST_M = guest_style(((30, 38, 64), (72, 88, 132), (120, 140, 184)), ((92, 62, 36), (210, 158, 88)), 'joy')
GUEST_F = guest_style(((82, 30, 48), (172, 74, 88), (228, 134, 130)), ((38, 60, 74), (96, 146, 160)), 'joy', ramp((150, 120, 90), (250, 226, 170)), width=7.2)


def guest(style):
    idle = P(lean=4, arm=(84, 20), off=(94, 40), blade=0, bob=.5, wind=.2, back=(-3, 0), front=(3, 0))
    dance = [P(lean=6 * math.sin(i * .524), arm=(-40 + 50 * math.sin(i * .524), -80), off=(-120 - 40 * math.sin(i * .524), -100), blade=0, bob=.6 + abs(math.sin(i * .524)) * 1.4, wind=1, phase=i * .524, back=(-3, 0), front=(3 + 2 * math.sin(i * .524), 0)) for i in range(12)]
    return rows_for(style, [('idle', breathe(idle, 8, .7, 0)), ('rest', dance)])


def drum(k):  # барабан на боку и палочка
    c, s, P = k['c'], k['s'], k['P']; q = (k['hip'][0] + 8.5 * s, k['hip'][1] - .5 * s); wood = ramp((70, 24, 28), (164, 58, 52), (222, 116, 88))
    c.capsule((q[0] - 1.5 * s, q[1]), (q[0] + 2.6 * s, q[1]), 5.0 * s, 5.0 * s, wood); c.ellipse((q[0] + 3.2 * s, q[1]), 2.2 * s, 5.0 * s, ramp((140, 116, 96), (232, 214, 184)))
    c.line(k['hand_f'], ang(k['hand_f'], P['blade'], 7 * s), (230, 206, 160), width=2, sep=True)


DRUMMER = {**guest_style(((36, 28, 46), (86, 66, 96), (136, 108, 142)), ((112, 24, 40), (206, 54, 64)), 'sorrow'), 'weapon': drum}


def drummer():
    idle = P(lean=6, arm=(20, -40), off=(70, 10), blade=-10, bob=.8, back=(-5, 0), front=(4, 0)); hit = {**idle, 'arm': (50, 20), 'blade': 44, 'bob': 1.6}
    return rows_for(DRUMMER, [('idle', keys([idle, {**idle, 'arm': (0, -70), 'blade': -50}, hit, idle], 12)), ('rest', breathe({**idle, 'head': 16, 'arm': (80, 60), 'blade': 70}))])


def feast_pole(k):  # праздничный шест: гроздь фонарей и бубенцы
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']; tip = ang(h, a, 21 * s)
    c.line(ang(h, a + 180, 13 * s), tip, (150, 44, 48), width=max(2, round(1.2 * s)), sep=True)
    for t in (5, 11): c.line(ang(ang(h, a, t * s), a + 90, 1 * s), ang(ang(h, a, t * s), a - 90, 1 * s), (240, 196, 110), width=2)
    for d, l in ((0, 0), (90, 4.2), (-90, 4.2)):
        q = ang(ang(tip, a + 180, l * .5 * s), a + d, l * s) if l else ang(tip, a, 2 * s)
        c.ellipse(q, 2.6 * s, 3.2 * s, ramp((130, 24, 30), (232, 84, 58), (255, 190, 120))); c.line((q[0], q[1] - 1.6 * s), (q[0], q[1] + 1.6 * s), (255, 224, 150), width=max(1, round(.8 * s)), glow=True)
    if k['P'].get('sparks'): c.line(ang(tip, a + 40, 6 * s), ang(tip, a - 40, 6 * s), (255, 214, 140), width=2, glow=True)


def spare_masks(k):  # запасные маски на поясе
    c, s = k['c'], k['s']; b = ang(k['hip'], k['side'], -k['w'] * .3)
    for i, tone in enumerate((ramp((90, 10, 22), (206, 44, 44)), ramp((50, 74, 118), (138, 176, 220)), ramp((150, 132, 132), (244, 232, 222)))):
        q = (b[0] - i * 2.9 * s, b[1] + (3.4 + i % 2 * 1.4) * s); c.ellipse(q, 1.7 * s, 2.0 * s, tone); c.dot((q[0] + .6 * s, q[1]), (30, 20, 30), glow=False)


HOST = dict(scale=1.42, leg=8.4, torso=9.8, width=10.6, arm=6.2, arm_w=2.9, thigh=2.7, shin=2.2, skirt=12.0, knot=12, drape=9.0, fall=.42,
    mat=dict(plate=ramp((60, 34, 40), (150, 92, 62), (232, 178, 104)), trim=ramp((120, 74, 44), (244, 198, 112), (255, 236, 176)), wrap=ramp((90, 70, 80), (210, 190, 190)), torso=ramp((26, 24, 56), (66, 60, 118), (120, 112, 178)), skirt=ramp((92, 16, 34), (188, 44, 56), (236, 104, 86)), leg=ramp((60, 14, 30), (130, 34, 48)), shin=ramp((80, 66, 78), (190, 172, 180)), boot=ramp((26, 16, 22), (86, 54, 48)),
             sleeve=ramp((30, 28, 64), (76, 70, 132), (134, 126, 192)), skin=ramp((110, 96, 110), (214, 200, 206)), sash=ramp((110, 76, 40), (226, 176, 92), (255, 232, 156)), hair=ramp((120, 116, 132), (222, 218, 230), (255, 255, 255))),
    behind=[cape(ramp((80, 12, 32), (168, 36, 52), (226, 92, 80)), 20, 1.1), scarf(ramp((120, 74, 44), (240, 190, 110)), 14, 4)], body=[spare_masks], face=[guest_hair, mask_of('joy')], front=[sode(1.0, (244, 198, 112))], weapon=feast_pole, rim=(255, 190, 150), rim_power=.38)


def host():
    size, foot = (208, 128), (104, 127)
    base = P(lean=4, arm=(64, -40), off=(110, 50), blade=-76, bob=.6, wind=.5, back=(-5, 0), front=(6, 0)); rows = []
    for mood in ('joy', 'anger', 'sorrow', 'empty'):
        i = {**base, 'mask': mood, **({'lean': 14, 'bob': 2.4, 'blade': -100} if mood == 'anger' else {'lean': 10, 'head': 12, 'blade': -84} if mood == 'sorrow' else {})}
        rows += [('idle_' + mood if mood != 'joy' else 'idle', breathe(i, 8, 1.0, 3)), ('walk_' + mood if mood != 'joy' else 'walk', walk_of({**i, 'wind': 1.4}, 12, 6.5, 3.6, 8))]
    M = lambda m, **k: P(mask=m, **k)
    rows += [('swap', keys([{**base, 'mask': 'empty'}, M('empty', lean=-8, head=10, arm=(70, -30), off=(-60, -70), blade=-80, wind=2, back=(-6, 0), front=(6, 0)), M('empty', lean=6, arm=(66, -36), off=(-20, -96), blade=-78, wind=1, back=(-6, 0), front=(6, 0)), {**base, 'mask': 'empty'}], 12)),
      ('spin', strike({**base}, M('joy', lean=-10, arm=(-150, 170), blade=178, two=True, bob=2, wind=1, **WIDE), M('joy', lean=24, arm=(8, 4), blade=4, two=True, bob=3.4, wind=5, head=-12, sparks=True, back=(-12, 0), front=(10, 0)), M('joy', lean=20, arm=(60, 80), blade=96, two=True, bob=3, wind=3, **WIDE))),
      ('spin_up', strike(M('joy', lean=20, arm=(60, 80), blade=96, two=True, bob=3, wind=2, **WIDE), M('joy', lean=18, arm=(100, 112), blade=136, two=True, bob=3.4, wind=1, **WIDE), M('joy', lean=-2, arm=(-36, -50), blade=-50, two=True, bob=0, wind=4, sparks=True, **WIDE), M('joy', lean=-6, arm=(-80, -92), blade=-104, two=True, bob=0, wind=2, **STEP))),
      ('slam', strike(M('anger', lean=10, arm=(-60, -70), blade=-90, two=True, bob=2, **STEP), M('anger', lean=-18, arm=(-112, -104), blade=-160, two=True, bob=2.6, wind=1, head=10, back=(-10, 0), front=(8, 0)), M('anger', lean=38, arm=(30, 26), blade=34, two=True, bob=6, wind=5, head=-18, sparks=True, back=(-14, 0), front=(12, 0)), M('anger', lean=36, arm=(50, 44), blade=44, two=True, bob=6, wind=2, back=(-13, 0), front=(12, 0)))),
      ('leap', strike(M('anger', lean=22, bob=6, arm=(70, 60), blade=-60, two=True, **WIDE), M('anger', lean=26, bob=7, arm=(80, 70), blade=-70, two=True, wind=1, **WIDE), M('anger', lean=10, arm=(-90, -96), blade=-120, two=True, bob=-2, wind=-3, back=(-6, 6), front=(6, 9)), M('anger', lean=36, arm=(40, 36), blade=40, two=True, bob=6.4, wind=5, sparks=True, back=(-13, 0), front=(12, 0)))),
      ('throw', strike({**base, 'mask': 'sorrow'}, M('sorrow', lean=-12, arm=(-120, -140), blade=-150, bob=1.4, head=10, wind=1, **STEP), M('sorrow', lean=22, arm=(-10, -4), off=(150, 170), blade=-10, bob=2, wind=4, sparks=True, **WIDE), M('sorrow', lean=16, arm=(20, 10), blade=10, bob=1.8, wind=2, **WIDE))),
      ('stagger', keys([M('empty', lean=-26, head=18, arm=(130, 100), off=(10, -30), blade=110, bob=3, wind=-3, back=(-9, 0), front=(4, 2)), M('empty', lean=-18, head=22, arm=(110, 90), off=(60, 40), blade=100, bob=5, back=(-10, 0), front=(5, 0))], 3)),
      ('roar', [M('empty', lean=-12 - i % 2 * 3, head=14, arm=(-60, -80 - i % 2 * 6), off=(-120, -100 + i % 2 * 8), blade=-100, bob=0, wind=3 + i % 2, phase=i * 1.6, sparks=True) for i in range(4)]),
      ('death', fall_down(M('empty', lean=-20, arm=(120, 90), blade=110, bob=2, **STEP)))]
    for name, poses in rows:
        if name in ('death',):
            for q in poses: q['mask'] = 'empty'
    return rows_for(HOST, rows, size, foot)


def umbrella(k):  # меч-зонт: сложен — тонкий клинок в бамбуке, раскрыт — щит из вощёной бумаги
    c, s, h, a, P = k['c'], k['s'], k['hand_f'], k['P']['blade'], k['P']; paper = ramp((96, 16, 34), (196, 46, 58), (246, 122, 98))
    if P.get('open'):
        tip = ang(h, a, 15 * s); c.line(ang(h, a + 180, 4 * s), tip, (150, 116, 78), width=2, sep=True)
        rim = [ang(ang(tip, a, (-7.5 + 1.6 * math.cos(math.radians(d * 1.8))) * s), a + 90, d / 50 * 15 * s) for d in range(-50, 51, 20)]
        c.poly([ang(tip, a, 1.4 * s)] + rim, paper, base=2, folds=[(tip, r, 0 if i % 2 else 3) for i, r in enumerate(rim[1:-1])])
        for p, q in zip(rim, rim[1:]): c.line(p, q, (255, 220, 160))
        c.line(tip, ang(tip, a, 4 * s), (236, 246, 255), glow=True); return
    c.line(ang(h, a + 180, 4.6 * s), ang(h, a, 2 * s), (126, 86, 56), width=max(2, round(1.4 * s)), sep=True)
    root = ang(h, a, 2.4 * s); c.capsule(root, ang(root, a, 11 * s), 1.7 * s, .8 * s, paper); c.line(root, ang(root, a, 10 * s), paper[0])
    c.line(ang(root, a, 10.5 * s), ang(root, a, 17.5 * s), (232, 246, 255), width=max(1, round(.7 * s)), glow=True)


def rei_umbrella():
    def change(name, i, p):
        if name == 'guard': p.update(two=False, arm=(16, -8), off=(90, 20), blade=-14, open=True)
        elif name == 'idle': p.update(blade=64, arm=(76, 40))
        elif p.pop('two', False): p.update(off=(p['arm'][0] * .5 + 70, 40))
        return p
    rows = armed(change, (128, 80), (64, 63), weapon=umbrella)
    glide = [P(lean=2, bob=-1, back=(-4, 6 + i % 2), front=(4, 4), arm=(-70, -84), off=(110, 90), blade=-90, wind=-1.8, phase=i * 1.9, skirt=1, open=True) for i in range(4)]
    return rows + rows_for({**REI, 'weapon': umbrella, 'mat': {k: v for k, v in REI['mat'].items() if k != 'sheath'}}, [('glide', glide)], (128, 80), (64, 63))


# --- Рисовые поля -------------------------------------------------------------------
STRAW = ramp((78, 56, 44), (176, 138, 82), (232, 200, 134))


def naginata(k):  # древко и изогнутый клинок на конце
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']; turn = 1 if math.cos(math.radians(a)) >= 0 else -1
    tip = ang(h, a, 17 * s); c.line(ang(h, a + 180, 15 * s), tip, (104, 38, 48), width=2, sep=True); c.line(ang(h, a + 180, 15 * s), ang(h, a + 180, 13 * s), (206, 166, 92), width=2)
    for t in (12, 14.5): c.line(ang(ang(h, a, t * s), a + 90, 1 * s), ang(ang(h, a, t * s), a - 90, 1 * s), (224, 184, 104))
    pts = [ang(ang(tip, a, d * s), a - 90 * turn, b * s) for d, b in ((0, 0), (4, .5), (8, 2.0), (11.5, 4.4))]
    for p_, q in zip(pts, pts[1:]): c.line((p_[0], p_[1] + 1), (q[0], q[1] + 1), (104, 176, 236), glow=True); c.line(p_, q, (232, 248, 255), width=2 if q is not pts[-1] else 1, glow=True)
    ribbon(c, tip, 5 * s, 3, 100 - k['P']['wind'] * 10, 16, k['P']['phase'], 1.0 * s, .6 * s, RED)


def rei_naginata():
    def change(name, i, p):
        two = p.get('two', False)
        if name == 'idle': p.update(arm=(60, -20), off=(96, 20), blade=-74 + math.sin(p['phase']) * 1.5)
        elif name == 'run': p.update(arm=(110, 130), blade=164)
        elif name in ('dodge', 'cling', 'jump'): p.update(blade=p['blade'] + 4)
        elif two and name == 'guard': p.update(blade=-70, arm=(30, -10))
        return p
    return armed(change, (192, 112), (96, 87), weapon=naginata)


def mask_face(k):  # маска палача поверх женского лица, длинный хвост волос
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.8, 3.8), 17 * s, 6, 148 - k['P']['wind'] * 9, 18, k['P']['phase'] + 1, 2.0 * s, .6 * s, m['hair'], droop=46)
    c.ellipse(pt(-.8, 1.5), 4.1 * s, 3.4 * s, m['hair']); c.ellipse(pt(-2.6, 4.4), 1.7 * s, 1.5 * s, m['hair']); c.line(pt(-3.6, 3.4), pt(-1.8, 5.2), (196, 44, 56), width=max(1, round(s)))
    c.poly([pt(-.4, 3.0), pt(3.7, 2.6), pt(4.2, -.4), pt(3.2, -4.2), pt(.8, -4.4), pt(-.5, -1)], m['mask'], base=2)
    for d in (1.0, 2.8): c.line(pt(d, .6), pt(d + 1.0, .4), (226, 44, 48), glow=True)
    c.line(pt(1.4, -.4), pt(1.2, -3.0), (180, 34, 44)); c.line(pt(2.8, 2.4), pt(2.0, 1.4), (90, 80, 92))  # трещина и красный след


YUKARI = {**REI, 'scale': 1.06, 'width': 7.6, 'skirt': 7.4,
    'mat': dict(REI['mat'], trim=ramp((96, 60, 72), (206, 160, 164)), wrap=ramp((60, 40, 52), (150, 116, 124)), plate=ramp((26, 18, 30), (74, 54, 76), (146, 118, 146)), torso=ramp((44, 24, 44), (106, 60, 88), (174, 112, 140)), skirt=ramp((30, 18, 36), (76, 46, 74), (126, 84, 118)), leg=ramp((26, 16, 32), (62, 40, 62)), shin=ramp((36, 24, 40), (90, 64, 86)), boot=ramp((14, 10, 20), (48, 34, 46)),
        sleeve=ramp((48, 26, 46), (116, 68, 96), (186, 124, 152)), skin=ramp((130, 96, 96), (232, 196, 180)), sash=ramp((92, 74, 50), (206, 176, 112)), sheath=(56, 22, 34), hair=ramp((18, 10, 20), (56, 34, 52), (116, 80, 104)), mask=ramp((136, 128, 134), (230, 226, 224), (254, 252, 250))),
    'behind': [scarf(ramp((40, 24, 40), (110, 66, 92), (170, 116, 136)), 14, 4)], 'face': [mask_face], 'front': [], 'weapon': lambda k: None if k['P'].get('empty') else katana(20, (250, 238, 240), (190, 120, 140), guard=(120, 92, 70))(k), 'rim': (255, 196, 160), 'rim_power': .42}


def yukari(style=YUKARI):
    size, foot = (128, 80), (64, 79)
    names = {'run': 'walk', 'hurt': 'stagger', 'guard': 'stance', 'launch': 'riposte'}
    rows = [(names.get(n, n), poses) for n, poses in rei_poses() if n not in ('cling', 'land', 'air_slash')]
    calm = P(lean=2, head=4, arm=(82, 80), off=(92, 88), blade=96, bob=.4, wind=.8, back=(-3, 0), front=(4, 0))
    rows += [('reach', breathe(P(lean=52, head=-22, arm=(74, 66), off=(150, 170), blade=0, bob=8.2, wind=1.6, back=(-12, 0), front=(4, 0), empty=True), 8, .8, 0)),
      ('rest', breathe(calm, 8, .5, 0)), ('roar', [P(lean=-6 - i % 2 * 2, head=8, arm=(30, 10), off=(120, 140), blade=-30, bob=1.6, wind=2.4 + i % 2, phase=i * 1.6, **WIDE) for i in range(4)])]
    if style is YUKARI_OPEN: rows.append(('walk_empty', walk_of(P(lean=6, head=2, arm=(86, 70), off=(92, 74), blade=0, bob=.8, wind=1.4, empty=True), 12, 6, 3.2, 16)))  # без меча: сцены после концовок
    return rows_for(style, rows, size, foot)


def stakes(k):  # шест вместо хребта и солома из рукавов и ворота
    c, s, P = k['c'], k['s'], k['P']; h, f, w = k['hip'], k['side'], k['w']
    c.line(ang(k['neck'], k['up'], 1 * s), ang(h, k['up'] + 180, 6 * s), (110, 78, 58), width=max(2, round(1.3 * s)), sep=True)
    for i in range(6):
        q = ang(ang(k['chest'], f, (-.5 + i * .2) * w), k['up'], .6 * s); c.capsule(q, ang(q, 100 - i * 6 + math.sin(P['phase'] + i) * 4, (3.4 + i % 2) * s), .8 * s, .5 * s, STRAW, sep=False, shade=.1 - (i % 2) * .3)


def straw_hands(k):
    c, s = k['c'], k['s']
    for hand, a in ((k['hand_b'], k['P']['off'][1]), (k['hand_f'], k['P']['arm'][1])):
        for d in (-26, 0, 26): c.capsule(hand, ang(hand, a + d, 4.2 * s), .9 * s, .4 * s, STRAW, sep=False)


def rag_head(k):  # мешок вместо головы: пришитые глаза и рот стежками
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; sack = ramp((74, 60, 58), (178, 154, 124), (228, 208, 172)); n = k['P'].get('turn', 1)
    pt = lambda a, b: ang(ang(h, f, a * n * s), u, b * s)
    c.ellipse(pt(0, .4), 4.4 * s, 4.6 * s, sack); c.line(pt(-3.2, -3.4), pt(3.2, -3.4), (120, 66, 52), width=max(1, round(s)))
    e = k['P'].get('eye', (255, 110, 60)); w = max(1, round(.8 * s))
    for d in (.6, 2.8): c.line(pt(d - .7, 1.6), pt(d + .7, .4), (50, 28, 34), width=w); c.line(pt(d + .7, 1.6), pt(d - .7, .4), e, width=w, glow=True)
    c.line(pt(0, -1.6), pt(3.6, -1.2), (60, 34, 38), width=w)
    c.poly([pt(-8.4, 2.2), pt(-1.6, 7.4), pt(1.6, 7.4), pt(8.4, 2.2), pt(0, 3.8)], STRAW, base=2, folds=[(pt(0, 7), pt(-4, 3), 1), (pt(0, 7), pt(4, 3), 1)])


SCARECROW = dict(scale=1.06, leg=8.4, torso=9.4, width=8.4, arm=6.4, arm_w=2.2, thigh=1.5, shin=1.1, skirt=7.0, drape=5.0, fall=.44,
    mat=dict(torso=ramp((52, 36, 50), (124, 84, 92), (176, 130, 122)), skirt=ramp((44, 32, 46), (102, 72, 82), (150, 110, 108)), leg=ramp((70, 50, 42), (140, 104, 72)), shin=ramp((70, 50, 42), (150, 112, 76)), boot=STRAW, sleeve=ramp((56, 40, 52), (132, 92, 96), (184, 138, 128)), skin=STRAW, sash=ramp((92, 66, 44), (196, 158, 92)), wrap=STRAW),
    behind=[], body=[stakes], face=[rag_head], front=[straw_hands], weapon=lambda k: None, rim=(255, 190, 140), rim_power=.36)


def scarecrow():
    still = P(lean=0, arm=(4, -4), off=(176, 184), blade=0, bob=-.6, wind=.2, back=(-1, 0), front=(1, 0), eye=(70, 40, 44), turn=-1)
    ready = P(lean=12, arm=(-10, -40), off=(150, 200), blade=0, bob=2, wind=.8, **STEP)
    jump = P(lean=24, arm=(-60, -20), off=(-120, -60), blade=0, bob=-2, wind=4, back=(-8, 7), front=(5, 9))
    hit = P(lean=44, arm=(36, 30), off=(50, 44), blade=0, bob=6, wind=5, head=-16, back=(-14, 0), front=(11, 0))
    return rows_for(SCARECROW, [('rest', breathe(still, 8, .2, 0)), ('idle', breathe(ready)), ('walk', cycle(12, 6, 6, P(lean=14, bob=1, arm=(0, -20), off=(170, 190), blade=0, wind=1.4), sway=2.4, bob=2.6, arms=10)),
      ('wake', keys([still, {**still, 'turn': 1, 'eye': (255, 110, 60), 'head': 10}, ready], 8)), ('pounce', strike(ready, P(lean=-8, arm=(-120, -100), off=(-110, -100), blade=0, bob=7, wind=.6, head=8, **WIDE), jump, hit)),
      ('claw', strike(ready, P(lean=-12, arm=(-130, -150), off=(120, 160), blade=0, bob=3, wind=.8, **WIDE), P(lean=30, arm=(14, 10), off=(150, 170), blade=0, bob=4, wind=4, head=-10, **WIDE), P(lean=26, arm=(60, 74), off=(140, 160), blade=0, bob=4, wind=2, **WIDE))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=0, bob=3, **STEP)))], (96, 80), (48, 79))


def two_sickles(k):
    if k['P'].get('empty_hands'): return
    sickle({**k, 'hand_f': k['hand_b'], 'P': {**k['P'], 'blade': k['P'].get('blade2', k['P']['blade'] + 30)}}); sickle(k)


def farmer_head(kind):
    """hat — соломенная шляпа, band — повязка на лбу, old — седая борода."""
    def fn(k):
        c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
        pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
        c.ellipse(pt(-1.0, 1.4), 3.9 * s, 3.4 * s, m['hair'])
        c.line(pt(1.6, .2), pt(2.6, .1), k['P'].get('eye', (48, 28, 34)), glow='eye' in k['P'])
        if 'old' in kind: ribbon(c, pt(2.2, -2.6), 7.5 * s, 4, 96 - k['P']['wind'] * 6, 9, k['P']['phase'] + 1, 1.8 * s, .5 * s, m['beard'])
        if 'band' in kind: c.line(pt(-3.8, 2.2), pt(3.8, 1.8), (214, 206, 200), width=max(2, round(1.2 * s)))
        if 'top' in kind: c.ellipse(pt(-2.4, 5.0), 1.7 * s, 1.5 * s, m['hair'])
        if 'hat' in kind: c.poly([pt(-8.0, 1.6), pt(-1, 6.6), pt(1, 6.6), pt(8.0, 1.6), pt(0, 2.8)], STRAW, base=2, folds=[(pt(0, 6), pt(-5, 2), 1), (pt(0, 6), pt(4.5, 2), 1), (pt(0, 6), pt(0, 3), 1)])
    return fn


def farmer(cloth, kind, sash=((70, 50, 42), (160, 124, 86)), hair=((20, 14, 22), (58, 44, 54), (100, 80, 88)), **more):
    return dict(dict(scale=1.0, leg=7.8, torso=8.8, width=8.4, arm=5.6, arm_w=2.2, thigh=2.4, shin=1.9, skirt=5.0, knot=5, fall=.42,
        mat=dict(torso=ramp(*cloth), skirt=ramp(*cloth), sleeve=ramp(*cloth), leg=ramp((36, 32, 44), (82, 74, 88)), shin=ramp((60, 50, 52), (140, 118, 104)), wrap=ramp((80, 68, 62), (176, 156, 128)), boot=STRAW, skin=ramp((104, 70, 62), (204, 154, 126), (240, 200, 166)), sash=ramp(*sash), hair=ramp(*hair), beard=ramp((116, 110, 122), (214, 208, 214), (250, 246, 248))),
        behind=[], body=[patches], face=[farmer_head(kind)], front=[], weapon=lambda k: None, rim=(255, 200, 150), rim_power=.36), **more)


REAPER = farmer(((40, 42, 54), (88, 92, 104), (138, 142, 146)), 'hat', weapon=two_sickles, scale=1.06, body=[patches, straw_coat])
REAPER['mat'] = dict(REAPER['mat'], skin=ramp((64, 60, 70), (146, 134, 134)))
VILLAGER = farmer(((48, 52, 74), (104, 112, 142), (156, 164, 184)), 'band')
HEADMAN = farmer(((66, 40, 38), (146, 92, 76), (200, 144, 112)), 'old top', sash=((40, 30, 48), (110, 84, 116)), hair=((92, 88, 100), (186, 182, 194), (236, 234, 242)), width=9.2, skirt=9.6, drape=5.0, front=[])
OLD_MAN = farmer(((52, 58, 48), (116, 126, 96), (170, 178, 140)), 'old hat', hair=((100, 96, 108), (196, 192, 200), (240, 238, 244)), width=7.6)
MILLER = farmer(((74, 64, 60), (170, 150, 128), (222, 206, 178)), 'band', sash=((30, 44, 62), (76, 108, 140)))


def reaper():
    e = dict(eye=(255, 150, 80)); idle = P(lean=22, head=8, arm=(80, 30), off=(90, 30), blade=30, blade2=50, bob=3, **STEP, **e)
    return rows_for(REAPER, [('idle', breathe(idle)), ('walk', walk_of(P(lean=24, head=6, arm=(84, 34), off=(92, 34), blade=34, blade2=54, bob=2.6, wind=1.2, **e), 12, 6.5, 3.2, 20)),
      ('rest', keys([P(lean=46, arm=(70, 40), off=(80, 50), blade=30, blade2=70, bob=5, **WIDE, **e), P(lean=52, arm=(110, 100), off=(100, 90), blade=110, blade2=120, bob=5.6, wind=1, **WIDE, **e), P(lean=46, arm=(70, 40), off=(80, 50), blade=30, blade2=70, bob=5, **WIDE, **e)], 12)),
      ('slash', strike(idle, P(lean=-6, arm=(-120, -140), off=(60, 0), blade=-130, blade2=-20, bob=2, wind=.8, **WIDE, **e), P(lean=32, arm=(26, 20), off=(150, 170), blade=30, blade2=160, bob=4.6, wind=4, head=-10, back=(-13, 0), front=(11, 0), **e), P(lean=30, arm=(70, 80), off=(140, 160), blade=80, blade2=150, bob=4.6, wind=2, **WIDE, **e))),
      ('slash_up', strike(idle, P(lean=28, arm=(110, 120), off=(100, 110), blade=130, blade2=120, bob=6, wind=.8, **WIDE, **e), P(lean=2, arm=(-24, -36), off=(-10, -30), blade=-40, blade2=-20, bob=0, wind=4, **WIDE, **e), P(lean=-2, arm=(-70, -84), off=(-50, -70), blade=-96, blade2=-70, bob=0, wind=2, **STEP, **e))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))], (112, 64), (56, 63))


def peasant(style):
    idle = P(lean=8, arm=(84, 60), off=(96, 66), blade=0, bob=.8, wind=.2, back=(-4, 0), front=(4, 0)); bow = {**idle, 'lean': 40, 'head': 16, 'arm': (84, 78), 'off': (88, 80), 'bob': 2.2}
    sit = P(lean=20, head=14, arm=(60, 20), off=(70, 24), blade=0, bob=8.6, back=(-7, 0), front=(9, 0))
    return rows_for(style, [('idle', breathe(idle, 8, .7, 0)), ('rest', breathe(sit, 8, .5, 0)), ('bow', keys([idle, bow, bow, idle], 12)), ('run', cycle(12, 8.0, 5.0, P(lean=16, bob=1.4, arm=(100, 60), off=(80, 20), blade=0, wind=2, head=-6), sway=1.5, bob=1.8, arms=36))])


CLOTHES = [ramp((40, 50, 80), (92, 112, 160), (146, 170, 206)), ramp((84, 34, 44), (170, 82, 84), (222, 140, 122)), ramp((52, 62, 44), (116, 132, 90), (170, 182, 130)), ramp((88, 70, 48), (188, 156, 100), (234, 208, 150)), ramp((56, 38, 72), (124, 90, 148), (180, 146, 196)), ramp((80, 72, 80), (184, 172, 172), (236, 228, 222))]


def many_clothes(k):  # тело из одежды тех, кого забрали: слои рукавов и подолов
    c, s, P = k['c'], k['s'], k['P']; h, f, w = k['hip'], k['side'], k['w']; lo = k['gy'] - 1
    for i in range(7):  # подол
        a = ang(h, f, (-.6 + i * .2) * w); x = h[0] + (-9 + i * 3 + math.sin(P['phase'] + i) * .7 - P['wind'] * .7) * s; y = lo - (i * 37 % 3) * s
        c.poly([ang(a, f, -1.7 * s), ang(a, f, 1.7 * s), (x + 2.5 * s, y), (x - 2.2 * s, y - 1.2 * s)], CLOTHES[i % 6], base=1, folds=[(a, (x, y), 0)])
    for row in range(3):  # пояса из чужих рукавов
        q = mix(k['chest'], h, .15 + row * .32)
        for i in range(4):
            a = ang(q, f, (-.52 + i * .34) * w); b = ang(a, 78 + i * 9 + math.sin(P['phase'] + i + row) * 5 + P['wind'] * 4, (5.4 + (i + row) % 2 * 1.4) * s)
            c.capsule(a, b, 1.9 * s, 1.5 * s, CLOTHES[(row * 2 + i) % 6], shade=.12 - row * .1)
    for i in range(5): q = ang(ang(k['chest'], f, (-.5 + i * .25) * w), k['up'], 1.2 * s); c.capsule(q, ang(q, -120 + i * 16 + P['lean'], 3.4 * s), .7 * s, .3 * s, STRAW, sep=False)


def mother_head(k):  # соломенная голова в платке, глаз не видно — только щели света
    c, s, h, u, f, P = k['c'], k['s'], k['head'], k['up'], k['side'], k['P']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    for i in range(7): c.capsule(pt(-3.6, 2.0 - i), ang(pt(-3.6, 2.0 - i), 150 - i * 4 - P['wind'] * 8, (6 + i % 3) * s), .8 * s, .3 * s, STRAW, sep=False, shade=-.1 + (i % 2) * .2)
    c.ellipse(pt(0, .6), 4.6 * s, 5.0 * s, STRAW); c.poly([pt(-4.8, 1), pt(-3.6, 5.8), pt(1.4, 6.6), pt(4.6, 3.2), pt(1.2, 3.0), pt(-2.0, -2), pt(-4.4, -4.6)], CLOTHES[1], base=1, folds=[(pt(0, 6), pt(-3, -2), 0)])
    e = P.get('eye', (255, 170, 80))
    for d in (.8, 3.0): c.line(pt(d - .6, .9), pt(d + .7, .4), e, width=max(2, round(.7 * s)), glow=True)
    m = P.get('mouth', 0); c.line(pt(.4, -2.4), pt(3.6, -2.2), (64, 32, 30), width=max(2, round((.6 + m) * s)))
    if m: c.line(pt(1.0, -2.4), pt(3.0, -2.3), (255, 140, 70), width=max(1, round(m * .7 * s)), glow=True)
    c.poly([pt(-9.4, 4.6), pt(-1.8, 10), pt(2.0, 10), pt(9.6, 4.2), pt(0, 6.0)], STRAW, base=2, folds=[(pt(0, 9.6), pt(a, 5), 1) for a in (-6, -2.4, 2.4, 6)])


def harvest_arms(k):  # руки-грабли из серпов
    c, s, P = k['c'], k['s'], k['P']
    for hand, a in ((k['hand_b'], P['off'][1]), (k['hand_f'], P['arm'][1])):
        c.ellipse(hand, 2.4 * s, 2.4 * s, STRAW)
        for d in (-34, 0, 34):
            q = ang(hand, a + d, 2.6 * s); r = ang(q, a + d * .6, 4.6 * s); t = ang(r, a + d * .3 + 46, 4.0 * s)
            c.line(q, r, (150, 144, 156), width=2, sep=True); c.line(r, t, (240, 232, 226), width=2, glow=True)


MOTHER = dict(scale=1.86, leg=8.0, torso=11.0, width=12.4, arm=8.2, arm_w=2.7, thigh=2.0, shin=1.6, skirt=0, drape=8.0, fall=.4,
    mat=dict(torso=ramp((56, 40, 52), (132, 94, 98), (190, 146, 132)), skirt=ramp((50, 36, 48), (112, 80, 88)), leg=STRAW, shin=STRAW, boot=STRAW, sleeve=ramp((64, 46, 44), (156, 114, 84), (212, 170, 122)), skin=STRAW, sash=ramp((100, 72, 44), (206, 162, 92)), trim=ramp((110, 80, 60), (222, 190, 136))),
    behind=[cape(ramp((40, 28, 42), (92, 62, 80), (140, 100, 112)), 20, 1.2, torn=2.6)], body=[many_clothes], face=[mother_head], front=[], weapon=harvest_arms, rim=(255, 186, 120), rim_power=.36)


def mother():
    size, foot = (240, 144), (120, 143); FAR = dict(back=(-12, 0), front=(11, 0))
    idle = P(lean=14, arm=(70, 40), off=(110, 80), blade=0, bob=1.4, wind=.6, back=(-7, 0), front=(6, 0))
    return rows_for(MOTHER, [('idle', breathe(idle, 8, 1.2)), ('walk', walk_of(P(lean=18, arm=(74, 44), off=(104, 74), blade=0, bob=1.6, wind=1.2), 12, 6.0, 3.0, 16)),
      ('sweep', strike(idle, P(lean=-12, arm=(-170, -196), off=(60, 20), blade=0, bob=3, wind=1, head=8, **FAR), P(lean=34, arm=(26, 14), off=(150, 180), blade=0, bob=5, wind=4.4, head=-14, **FAR), P(lean=30, arm=(96, 130), off=(140, 170), blade=0, bob=4.4, wind=2.4, **FAR))),
      ('sweep_back', strike(P(lean=30, arm=(96, 130), off=(140, 170), blade=0, bob=4.4, **FAR), P(lean=34, arm=(130, 160), off=(120, 140), blade=0, bob=5, wind=.8, **FAR), P(lean=16, arm=(-10, -24), off=(160, 190), blade=0, bob=2, wind=4.4, **FAR), P(lean=4, arm=(-70, -110), off=(140, 170), blade=0, bob=2, wind=2, **FAR))),
      ('leap', strike(idle, P(lean=30, arm=(120, 130), off=(130, 140), blade=0, bob=8, wind=.6, **FAR), P(lean=16, arm=(-80, -70), off=(-110, -100), blade=0, bob=-3, wind=5, back=(-8, 8), front=(6, 10)), P(lean=40, arm=(50, 60), off=(70, 80), blade=0, bob=7, wind=3, head=-10, **FAR))),
      ('throw', strike(idle, P(lean=-8, head=10, arm=(20, -40), off=(60, -30), blade=0, bob=2, wind=1, mouth=1, **FAR), P(lean=10, head=-4, arm=(-50, -80), off=(-120, -100), blade=0, bob=1, wind=6, mouth=2.4, **FAR), P(lean=12, arm=(20, -10), off=(110, 60), blade=0, bob=2, wind=3, mouth=1, **FAR))),
      ('embrace', strike(idle, P(lean=-10, head=10, arm=(-20, -50), off=(200, 230), blade=0, bob=1, wind=1.6, mouth=1.6, **FAR), P(lean=20, arm=(-8, -30), off=(20, -20), blade=0, bob=3, wind=-4, mouth=2, **FAR), P(lean=34, arm=(40, 100), off=(50, 110), blade=0, bob=5, wind=2, **FAR))),
      ('stagger', keys([P(lean=-22, head=16, arm=(130, 110), off=(10, -20), blade=0, bob=3, wind=-3, back=(-10, 0), front=(6, 2)), P(lean=36, head=20, arm=(96, 90), off=(100, 94), blade=0, bob=9, back=(-10, 0), front=(8, 0))], 3)),
      ('roar', [P(lean=-10 - i % 2 * 3, head=16, arm=(-30, -60), off=(-150, -120), blade=0, bob=2, wind=4 + i % 2, mouth=2.6, phase=i * 1.6, **FAR) for i in range(4)]),
      ('death', fall_down(P(lean=-14, head=14, arm=(110, 90), blade=0, bob=3, **STEP)))], size, foot)


# --- Гавань утонувших лодок -------------------------------------------------------------------
def claws(k):  # железные когти на обеих руках
    c, s, P = k['c'], k['s'], k['P']
    for hand, a, hi, lo in ((k['hand_b'], P.get('claw_b', P['off'][1]), (150, 176, 204), (70, 92, 128)), (k['hand_f'], P.get('claw_f', P['arm'][1]), (236, 248, 255), (112, 170, 220))):
        c.capsule(ang(hand, a + 180, 1.6 * s), ang(hand, a, 1.0 * s), 1.7 * s, 1.5 * s, ramp((34, 28, 40), (92, 80, 96), (160, 146, 160)))
        turn = 1 if math.cos(math.radians(a)) >= 0 else -1
        for d in (-1.7, 0, 1.7):
            q = ang(ang(hand, a, 1.2 * s), a + 90, d * s); r = ang(q, a + d * 4, 5.0 * s); t = ang(r, a + turn * 26, 3.0 * s)
            c.line((q[0], q[1] + 1), (r[0], r[1] + 1), lo, glow=True); c.line(q, r, hi, width=1 + (d == 0), glow=True); c.line(r, t, hi, glow=True)


def rei_claws():
    def change(name, i, p):
        swing = p.pop('two', False)
        if name == 'guard': p.update(arm=(14, -44), off=(30, -66), claw_f=-64, claw_b=-96)
        elif swing:
            a, b = p['arm']; lag = -56 if name in ('slash', 'heavy', 'air_slash', 'air_slam') else 52
            p.update(off=(a + lag * .7, b + lag * .7))
        elif name in ('idle', 'land'): p.update(arm=(66, 8), off=(100, 30), lean=p['lean'] + 6, bob=p['bob'] + 1)
        elif name in ('run', 'dodge'): p.update(arm=(140, 160), off=(150, 172), lean=p['lean'] + 6)
        elif name == 'thrust' and 4 <= i < 8: p.update(off=(8, 6))
        elif name == 'cling': p.update(arm=(-62, -78), off=(-20, -60), claw_f=-86, claw_b=-70)
        return p
    return armed(change, weapon=claws)


KELP = ramp((16, 34, 34), (44, 84, 70), (96, 146, 112)); PALE = ramp((44, 66, 78), (122, 158, 160), (190, 218, 210)); CORAL = ramp((96, 34, 44), (196, 86, 84), (250, 158, 136))


def drowned_head(k):  # мокрые пряди закрывают лицо, один глаз светится
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.line(pt(1.8, .4), pt(3.0, .2), k['P'].get('eye', (150, 255, 226)), width=max(1, round(s)), glow=True); c.line(pt(1.4, -2.4), pt(3.0, -2.2), (26, 40, 50), width=max(1, round(s)))
    c.ellipse(pt(-1.0, 1.8), 4.3 * s, 3.4 * s, m['hair'])
    for d, l in ((-3.4, 9), (-2.0, 8), (.4, 6), (3.4, 5)): ribbon(c, pt(d, 1.8), l * s, 4, 94 - k['P']['wind'] * 8, 9, k['P']['phase'] + d, 1.2 * s, .5 * s, m['hair'])


def kelp_rags(k):  # водоросли и обрывок верёвки
    c, s, P, f, w = k['c'], k['s'], k['P'], k['side'], k['w']
    for i, d in enumerate((-.5, -.1, .4)): ribbon(c, ang(k['chest'], f, d * w), (9 + i * 2) * s, 5, 98 - P['wind'] * 8, 12, P['phase'] + i, 1.0 * s, .5 * s, KELP)
    a = ang(k['chest'], f, -.5 * w); b = ang(k['hip'], f, .45 * w); c.line(a, b, (150, 124, 92), width=max(1, round(s)))


def wet_hands(k):
    c, s = k['c'], k['s']
    for hand, a in ((k['hand_b'], k['P']['off'][1]), (k['hand_f'], k['P']['arm'][1])):
        for d in (-22, 0, 22): c.capsule(hand, ang(hand, a + d, 3.4 * s), .8 * s, .4 * s, PALE, sep=False)


DROWNED = dict(scale=1.06, leg=8.0, torso=9.2, width=8.4, arm=6.4, arm_w=2.1, thigh=2.4, shin=1.9, skirt=6.0, drape=4.0, knot=5, fall=.4,
    mat=dict(torso=ramp((22, 34, 50), (56, 82, 100), (104, 138, 146)), skirt=ramp((20, 30, 46), (48, 70, 90), (92, 122, 134)), sleeve=ramp((24, 36, 52), (62, 90, 106), (112, 146, 152)), leg=PALE, shin=PALE, wrap=PALE, boot=PALE, skin=PALE, sash=ramp((70, 54, 48), (150, 122, 92)), hair=ramp((8, 16, 22), (26, 46, 52), (62, 92, 90))),
    behind=[], body=[patches, kelp_rags], face=[drowned_head], front=[wet_hands], weapon=lambda k: None, rim=(150, 230, 236), rim_power=.4)


def drowned():
    size, foot = (112, 64), (56, 63); idle = P(lean=16, head=14, arm=(84, 66), off=(96, 74), blade=0, bob=2, wind=.4, **STEP)
    return rows_for(DROWNED, [('idle', breathe(idle, 8, 1.2, 0)), ('walk', walk_of(P(lean=20, head=12, arm=(30, 14), off=(50, 34), blade=0, bob=2.2, wind=1), 12, 5.6, 2.6, 8)),
      ('slash', strike(idle, P(lean=-8, arm=(-120, -150), off=(-90, -120), blade=0, bob=2, wind=.6, **WIDE), P(lean=36, arm=(20, 12), off=(34, 24), blade=0, bob=4.6, wind=4, head=-12, back=(-13, 0), front=(12, 0)), P(lean=34, arm=(70, 80), off=(80, 90), blade=0, bob=4.6, wind=2, **WIDE))),
      ('slash_up', strike(idle, P(lean=30, arm=(110, 120), off=(130, 140), blade=0, bob=6, wind=.6, **WIDE), P(lean=6, arm=(-26, -40), off=(-10, -20), blade=0, bob=1, wind=4, **WIDE), P(lean=2, arm=(-70, -90), off=(-50, -70), blade=0, bob=1, wind=2, **STEP))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=0, bob=3, **STEP)))], size, foot)


def harpoon(k):  # длинный гарпун с зазубриной
    c, s, h, P = k['c'], k['s'], k['hand_f'], k['P']; a = P['blade']
    if P.get('thrown'): return
    tip = ang(h, a, 15 * s); c.line(ang(h, a + 180, 12 * s), tip, (104, 78, 62), width=2, sep=True); c.line(tip, ang(tip, a, 5 * s), (226, 240, 246), width=2, glow=True)
    c.line(ang(tip, a, 3 * s), ang(tip, a + 150, 2.6 * s), (196, 216, 226)); c.line(ang(tip, a, 3 * s), ang(tip, a - 150, 2.6 * s), (196, 216, 226))


def rope_coil(k):
    c, s = k['c'], k['s']; q = ang(k['hip'], k['side'], -k['w'] * .35)
    for r in (3.4, 2.2): c.ellipse(ang(q, 90, 2 * s), r * s, (r + .6) * s, ramp((74, 56, 46), (164, 132, 92), (214, 184, 136))) if r > 3 else c.ellipse(ang(q, 90, 2 * s), r * s * .7, r * s * .8, ramp((28, 26, 40), (56, 52, 66)))


def sailor_head(k):  # повязка и низкий капюшон от брызг
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s); hood = ramp((58, 34, 34), (134, 72, 60), (190, 116, 88))
    c.line(pt(1.6, .2), pt(3.0, 0), k['P'].get('eye', (150, 255, 226)), width=max(1, round(s)), glow=True)
    c.poly([pt(-4.4, -3.4), pt(-4.6, 2), pt(-1.6, 5.4), pt(2.0, 4.8), pt(4.0, 1.6), pt(.6, 1.2), pt(-1.2, -2)], hood, base=1, folds=[(pt(-2, 5), pt(-3, -3), 0)]); c.capsule(pt(-3.4, -3.8), pt(2.8, -3.8), 1.6 * s, 1.4 * s, hood)


HARPOONER = dict(DROWNED, scale=1.1, width=9.2, body=[patches, rope_coil], face=[sailor_head], front=[], weapon=harpoon,
    mat=dict(DROWNED['mat'], torso=ramp((40, 32, 44), (94, 76, 84), (150, 126, 122)), sleeve=ramp((44, 34, 46), (104, 84, 90), (160, 136, 130)), skirt=ramp((34, 28, 42), (80, 66, 78), (130, 110, 112))))


def harpooner():
    size, foot = (112, 80), (56, 79); idle = P(lean=6, arm=(64, 20), off=(100, 60), blade=-60, bob=1, back=(-5, 0), front=(5, 0))
    return rows_for(HARPOONER, [('idle', breathe(idle, 8, .8, 1)), ('walk', walk_of(P(lean=10, arm=(70, 24), off=(100, 60), blade=-54, bob=1.4, wind=1), 12, 6, 3, 10)),
      ('shoot', strike(idle, P(lean=-16, arm=(-150, -170), off=(0, -10), blade=-6, bob=2, wind=.6, **WIDE), P(lean=30, arm=(10, 4), off=(130, 150), blade=0, bob=3, wind=4, thrown=True, back=(-13, 0), front=(11, 0)), P(lean=26, arm=(50, 50), off=(130, 150), blade=0, bob=3, wind=2, thrown=True, **WIDE))),
      ('kick', strike(idle, P(lean=-8, arm=(140, 60), off=(150, 90), blade=40, bob=2, **WIDE), P(lean=22, arm=(10, -30), off=(60, 20), blade=-70, bob=2, wind=3, **WIDE), P(lean=16, arm=(20, -20), off=(70, 30), blade=-76, bob=2, wind=1, **WIDE))),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=3, **STEP)))], size, foot)


def anchor(c, at, a, s, big=1.0):  # четырёхлапый якорь икари
    I = ramp((26, 36, 44), (74, 98, 104), (146, 178, 172)); L = 9 * s * big; tip = ang(at, a, L)
    c.capsule(at, tip, 1.5 * s * big, 1.8 * s * big, I)
    for d in (-1, 1):
        q = ang(ang(tip, a + 90 * d, 5.2 * s * big), a, -1.4 * s * big); c.capsule(tip, q, 1.7 * s * big, 1.3 * s * big, I); c.capsule(q, ang(q, a + 180 - 24 * d, 3.8 * s * big), 1.3 * s * big, .4 * s * big, I)
    c.ellipse(ang(at, a, -.6 * s), 1.7 * s * big, 1.7 * s * big, I); c.dot(ang(at, a, -.6 * s), (20, 24, 34)); c.ellipse(ang(tip, a, -3 * s), 1.1 * s, .9 * s, CORAL)


def captain_anchor(k):
    c, s, P = k['c'], k['s'], k['P']; h, a = k['hand_f'], P['blade']
    if P.get('bell'):  # корабельный колокол в поднятой руке
        B = ramp((44, 62, 52), (120, 146, 104), (220, 236, 178)); b = ang(h, 90 + math.sin(P['phase'] * 2) * 14, 2 * s); c.line(h, b, (150, 124, 92), width=2)
        c.poly([ang(b, 180, 1.8 * s), ang(b, 0, 1.8 * s), (b[0] + 4.8 * s, b[1] + 9 * s), (b[0] - 4.8 * s, b[1] + 9 * s)], B, base=2, folds=[(b, (b[0] - 2.2 * s, b[1] + 8 * s), 0)]); c.capsule((b[0] - 5.4 * s, b[1] + 9.2 * s), (b[0] + 5.4 * s, b[1] + 9.2 * s), 1.1 * s, 1.1 * s, B); c.ellipse((b[0], b[1] + 10.8 * s), 1.4 * s, 1.4 * s, B)
        return
    chain_from = ang(h, a + 180, 1 * s); n = 7
    for i in range(n): q = mix(k['hip'], chain_from, i / (n - 1)); c.ellipse((q[0], q[1] + math.sin(i / (n - 1) * math.pi) * 5 * s), 1.0 * s, .8 * s, ramp((40, 48, 58), (110, 128, 134), (180, 198, 196)))
    if not P.get('thrown'): anchor(c, h, a, s, 1.25)


def captain_head(k):  # лицо утопленника, борода из водорослей, кораллы вместо шлема
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s); P = k['P']
    c.ellipse(pt(-1, .6), 4.3 * s, 4.2 * s, m['hair']); c.ellipse(pt(.8, 0), 3.4 * s, 3.8 * s, PALE)
    e = P.get('eye', (150, 255, 220))
    for d in (1.2, 3.2): c.line(pt(d - .5, .9), pt(d + .6, .6), e, width=max(2, round(.8 * s)), glow=True)
    c.line(pt(.4, 2.0), pt(3.8, 1.4), (28, 44, 54), width=max(1, round(.8 * s)))
    for i, d in enumerate((-1.2, .2, 1.6, 3.0)): ribbon(c, pt(d, -2.0), (10 - abs(i - 1.6) * 1.6) * s, 5, 96 - P['wind'] * 7, 11, P['phase'] + i * .8, 1.7 * s, .5 * s, KELP)
    K = ramp((40, 30, 38), (104, 76, 74), (166, 130, 110))  # широкая шляпа, пробитая кораллом
    c.poly([pt(-9.4, 1.8), pt(-3.4, 5.6), pt(-1.8, 9.0), pt(2.4, 9.2), pt(3.8, 5.6), pt(9.2, 2.4), pt(0, 3.6)], K, base=1, folds=[(pt(0, 9), pt(-4, 3), 0), (pt(0, 9), pt(4, 3), 2)]); c.line(pt(-3.2, 5.4), pt(3.8, 5.4), (150, 112, 70), width=max(2, round(.9 * s)))
    for a, l, x in ((-128, 5.2, -4.4), (-104, 7.4, -3.0), (-84, 4.4, -1.8)): q = pt(x, 6); r = ang(q, a, l * s); c.capsule(q, r, 1.1 * s, .7 * s, CORAL); c.capsule(mix(q, r, .55), ang(mix(q, r, .55), a + 48, 2.6 * s), .8 * s, .5 * s, CORAL)


def barnacles(k):  # ракушки и рёбра старой лодки на плече
    c, s, w = k['c'], k['s'], k['w']; Wd = ramp((46, 36, 40), (110, 86, 74), (166, 138, 108)); SH = ramp((90, 92, 100), (190, 192, 184), (240, 240, 226))
    for i in range(4): a = ang(ang(k['shoulder_b'], k['side'], (-1.6 + i * 1.7) * s), k['up'], (1.4 - i * .3) * s); c.capsule(a, ang(a, -124 + i * 11, (8.6 - i * 1.5) * s), 1.2 * s, .7 * s, Wd)
    for t, d in ((.1, -.3), (.35, .3), (.6, -.1), (.75, .36)): c.ellipse(ang(mix(k['chest'], k['hip'], t), k['side'], d * w), 1.0 * s, .8 * s, SH, sep=False)


def captain_coat(k):  # длинный мокрый плащ-хаори, подол стекает водой
    c, s, P, f, w = k['c'], k['s'], k['P'], k['side'], k['w']; lo = k['gy'] - 1
    for i in range(6):
        a = ang(k['hip'], f, (-.55 + i * .22) * w); x = a[0] + (-6 + i * 2.4 + math.sin(P['phase'] + i * .9) * .8 - P['wind'] * 1.0) * s; y = lo - (i * 5 % 3) * s
        c.poly([ang(a, f, -1.6 * s), ang(a, f, 1.6 * s), (x + 2.2 * s, y), (x - 2.0 * s, y - 1.4 * s)], k['m']['skirt'], base=1, folds=[(a, (x, y), 0 if i % 2 else 3)])
    c.poly([ang(k['chest'], f, -.5 * w), ang(k['chest'], f, .5 * w), ang(k['hip'], f, .5 * w), ang(k['hip'], f, -.5 * w)], k['m']['torso'], base=1, folds=[(ang(k['chest'], f, .1 * w), ang(k['hip'], f, .06 * w), 0)])
    c.line(ang(k['hip'], f, -.5 * w), ang(k['hip'], f, .5 * w), (196, 160, 92), width=max(2, round(1.3 * s)))


CAPTAIN = dict(scale=1.62, leg=8.0, torso=10.4, width=12.6, arm=6.8, arm_w=3.0, thigh=3.0, shin=2.6, skirt=0, drape=6.0, head=3.6, fall=.4,
    mat=dict(torso=ramp((14, 26, 42), (38, 66, 88), (86, 126, 140)), skirt=ramp((14, 24, 40), (34, 58, 80), (80, 116, 132)), sleeve=ramp((16, 30, 46), (46, 78, 98), (98, 142, 152)), leg=ramp((18, 24, 36), (48, 58, 74)), shin=ramp((30, 32, 42), (78, 76, 84)), boot=ramp((20, 20, 30), (58, 54, 64)), wrap=PALE, skin=PALE, sash=ramp((96, 70, 44), (200, 160, 92)), hair=ramp((10, 22, 28), (32, 58, 60), (74, 110, 100)), trim=ramp((96, 76, 52), (196, 164, 104))),
    behind=[cape(ramp((10, 20, 34), (28, 50, 70), (66, 100, 116)), 18, 1.15, torn=2.6)], body=[captain_coat, barnacles], face=[captain_head], front=[], weapon=captain_anchor, rim=(150, 236, 240), rim_power=.42)


def captain():
    size, foot = (240, 144), (120, 143); FAR = dict(back=(-12, 0), front=(11, 0))
    idle = P(lean=10, arm=(74, 36), off=(112, 84), blade=30, bob=1.4, wind=.6, back=(-7, 0), front=(6, 0))
    return rows_for(CAPTAIN, [('idle', breathe(idle, 8, 1.2)), ('walk', walk_of(P(lean=15, arm=(78, 40), off=(108, 80), blade=34, bob=1.8, wind=1.4), 12, 6.0, 3.0, 12)),
      ('swing', strike(idle, P(lean=-14, arm=(-160, 178), off=(60, 20), blade=-176, bob=3, wind=1, head=8, **FAR), P(lean=32, arm=(16, 8), off=(150, 170), blade=8, bob=4.6, wind=4.6, head=-14, **FAR), P(lean=28, arm=(90, 120), off=(140, 160), blade=126, bob=4, wind=2.6, **FAR))),
      ('swing_back', strike(P(lean=28, arm=(90, 120), off=(140, 160), blade=126, bob=4, **FAR), P(lean=32, arm=(120, 146), off=(120, 140), blade=150, bob=5, wind=.8, **FAR), P(lean=12, arm=(-6, -16), off=(160, 180), blade=-14, bob=2, wind=4.4, **FAR), P(lean=2, arm=(-70, -100), off=(140, 170), blade=-110, bob=2, wind=2, **FAR))),
      ('slam', strike(idle, P(lean=-18, arm=(-104, -96), off=(-120, -110), blade=-104, bob=0, wind=1.4, head=14, **FAR), P(lean=40, arm=(44, 52), off=(60, 60), blade=60, bob=7, wind=5.4, head=-16, **FAR), P(lean=38, arm=(56, 62), off=(80, 80), blade=66, bob=7, wind=2.4, **FAR))),
      ('throw', strike(idle, P(lean=-20, arm=(-150, -168), off=(-10, -20), blade=-170, bob=3, wind=1, head=10, **FAR), P(lean=30, arm=(4, 0), off=(150, 170), blade=0, bob=4, wind=5, thrown=True, **FAR), P(lean=22, arm=(24, 10), off=(120, 140), blade=0, bob=3, wind=2.4, thrown=True, **FAR))),
      ('bell', strike(idle, P(lean=-6, head=8, arm=(-50, -80), off=(110, 90), blade=0, bob=.6, wind=1.4, bell=True, **FAR), P(lean=-10, head=14, arm=(-64, -86), off=(150, 130), blade=0, bob=0, wind=4, bell=True, **FAR), P(lean=0, arm=(-40, -70), off=(120, 90), blade=0, bob=1, wind=2, bell=True, **FAR))),
      ('spout', strike(idle, P(lean=22, arm=(80, 80), off=(100, 100), blade=88, bob=6, wind=.8, head=8, **FAR), P(lean=-8, arm=(60, 60), off=(-70, -90), blade=80, bob=0, wind=5, head=12, **FAR), P(lean=0, arm=(70, 64), off=(-40, -60), blade=76, bob=1, wind=3, **FAR))),
      ('stagger', keys([P(lean=-22, head=16, arm=(130, 110), off=(10, -20), blade=110, bob=3, wind=-3, back=(-10, 0), front=(6, 2)), P(lean=34, head=20, arm=(96, 90), off=(100, 94), blade=90, bob=9, back=(-10, 0), front=(8, 0))], 3)),
      ('roar', [P(lean=-12 - i % 2 * 3, head=16, arm=(-30, -60), off=(-150, -120), blade=0, bell=True, bob=1.4, wind=4 + i % 2, phase=i * 1.6, **FAR) for i in range(4)]),
      ('death', fall_down(P(lean=-14, head=14, arm=(110, 90), blade=100, bob=3, **STEP)))], size, foot)


def ferry_pole(k):  # длинный шест и фонарь на конце
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']; top = ang(h, a, 19 * s); c.line(ang(h, a + 180, 13 * s), top, (116, 86, 64), width=2, sep=True)
    l = (top[0] + 2.4 * s, top[1] + 3.6 * s); c.line(top, (top[0] + 2.4 * s, top[1]), (116, 86, 64)); c.ellipse(l, 2.0 * s, 2.6 * s, ramp((40, 110, 116), (150, 236, 224), (236, 255, 246))); c.line((l[0] - .6 * s, l[1]), (l[0] + .6 * s, l[1]), (240, 255, 250), width=max(1, round(1.4 * s)), glow=True)


def ferry_rows(style):  # стоит, опираясь на шест
    idle = P(lean=6, head=8, arm=(56, 10), off=(100, 70), blade=-88, bob=.8, wind=.5, back=(-4, 0), front=(4, 0))
    return rows_for(style, [('idle', breathe(idle, 8, .8, 1)), ('bow', keys([idle, {**idle, 'lean': 30, 'head': 18, 'bob': 2}, {**idle, 'lean': 30, 'head': 18, 'bob': 2}, idle], 12))], (96, 80), (48, 79))


FERRYMAN = farmer(((26, 34, 46), (62, 80, 96), (108, 132, 142)), 'old hat', sash=((60, 48, 44), (140, 116, 88)), hair=((92, 96, 108), (186, 194, 204), (236, 242, 246)), width=8.6, skirt=10.0, drape=6.0, weapon=ferry_pole, body=[patches, straw_coat], rim=(150, 230, 236))
TAMI = farmer(((58, 48, 72), (126, 108, 146), (182, 166, 196)), 'band', sash=((92, 60, 44), (190, 142, 96)), hair=((60, 56, 68), (134, 130, 144), (196, 194, 206)), width=7.2, skirt=10.4, drape=5.0)


# --- Конец первой части ---------------------------------------------------------------------------
STEEL_FAN = ramp((30, 34, 58), (92, 108, 156), (196, 216, 246)); BLUE_FAN = ramp((24, 36, 78), (62, 98, 176), (150, 190, 246))


def war_fans(k):  # железные веера: сложены за спиной руки или раскрыты в ударе
    c, s, P = k['c'], k['s'], k['P']; a = P['blade']; size = 8.4
    for h, b in ((k['hand_b'], P.get('fan_b', a + 44)), (k['hand_f'], a)):
        if P.get('closed'): c.line(ang(h, b + 180, 1.6 * s), ang(h, b, 8 * s), STEEL_FAN[2], width=2, sep=True, glow=True); continue
        rim = [ang(h, b + d, size * s) for d in range(-64, 65, 16)]
        c.poly([h] + rim, BLUE_FAN, base=1, folds=[(h, r, 0 if i % 2 else 3) for i, r in enumerate(rim[1:-1])])
        for q, r in zip(rim, rim[1:]): c.line(q, r, (226, 242, 255), glow=True)
        c.ellipse(ang(h, b, size * .62 * s), 1.5 * s, 1.5 * s, RED, sep=False)


def rei_fans():
    def change(name, i, p):
        swing = p.pop('two', False)
        if name == 'guard': p.update(arm=(10, -40), off=(24, -60), blade=-30, fan_b=-84)
        elif swing:
            a, b = p['arm']; lag = -64 if name in ('slash', 'heavy', 'air_slash', 'air_slam') else 60
            p.update(off=(a + lag * .7, b + lag * .7), fan_b=p['blade'] + lag)
        elif name in ('idle', 'land'): p.update(arm=(62, -30), off=(110, 60), blade=-40, fan_b=96, lean=p['lean'] - 3)
        elif name in ('run', 'dodge', 'jump', 'fall', 'swim', 'cling', 'hurt', 'death'): p.update(closed=True, fan_b=p['blade'] + 12)
        elif name == 'thrust': p.update(closed=i < 4, fan_b=p['blade'] + 24)
        return p
    return armed(change, weapon=war_fans)


def yumi(k):  # длинный асимметричный лук и колчан
    c, s, P = k['c'], k['s'], k['P']; h, a = k['hand_b'] if P.get('draw') else k['hand_f'], P['blade']; pts = []
    if P.get('draw'): h = k['hand_f']
    for i in range(-5, 8): t = i / 7; pts.append(ang(ang(h, a - 90, t * 17 * s), a + 180, (t * t * 6.4 - 1) * s))
    for q, r in zip(pts, pts[1:]): c.line((q[0] + 1, q[1] + 1), (r[0] + 1, r[1] + 1), (52, 34, 48), width=2); c.line(q, r, (196, 122, 84), width=2, sep=True)
    for i in (2, 5, 9): c.dot(pts[i], (236, 214, 168), glow=False)
    m = k['hand_b'] if P.get('draw') else mix(pts[0], pts[-1], .5)
    c.line(pts[0], m, (206, 226, 246)); c.line(m, pts[-1], (206, 226, 246))
    if P.get('arrow'): c.line(m, ang(h, a, 6 * s), (226, 236, 250), glow=True); c.line(ang(h, a, 4 * s), ang(h, a, 7 * s), (140, 206, 255), width=2, glow=True)


def quiver(k):
    c, s = k['c'], k['s']; q = ang(k['shoulder_b'], k['side'], -1.4 * s); e = ang(q, 118, 9 * s); top = ang(q, -62, 3 * s)
    for d in (-1.2, 0, 1.2): t = ang(ang(top, 28, d * s), -62, 4.4 * s); c.line(ang(top, 28, d * s), t, (170, 150, 130)); c.line(ang(t, 118, 2.6 * s), t, (150, 206, 250), width=2)
    c.capsule(top, e, 2.1 * s, 1.6 * s, ramp((40, 26, 40), (104, 70, 84), (164, 120, 122)))


def rei_bow():
    aim = P(lean=-4, arm=(-4, 0), off=(170, -8), blade=0, draw=1.0, arrow=True, bob=1.6, **WIDE)
    calm = P(back=(-5, 0), front=(5, 0), lean=5, arm=(70, 28), off=(120, 60), blade=24, bob=.6, wind=.4)
    def shot(tilt, **air):
        t = lambda q: {**q, **air}
        return strike(t(calm), t({**aim, 'arm': (tilt - 4, tilt), 'blade': tilt, 'off': (170 + tilt, tilt - 8)}), t(P(lean=5, arm=(tilt, tilt), off=(172 + tilt, 178), blade=tilt, bob=1.8, wind=4, **WIDE)), t(P(lean=5, arm=(tilt + 14, tilt + 6), off=(150, 160), blade=tilt + 4, bob=1.6, wind=2, **WIDE)))
    def change(name, i, p):
        swing = p.pop('two', False)
        if name == 'guard': p.update(arm=(20, -60), off=(60, 20), blade=-20)
        elif swing: p.update(blade=p['blade'] + (20 if name != 'launch' else 0))
        elif name in ('idle', 'land'): p.update(blade=24)
        elif name in ('run', 'dodge'): p.update(blade=200)
        return p
    look = dict(weapon=yumi, front=[sode(.82)], behind=REI['behind'] + [quiver])
    return armed(change, (128, 96), (64, 87), **look) + rows_for({**REI, **look, 'mat': {k: v for k, v in REI['mat'].items() if k != 'sheath'}}, [('shoot', shot(0)), ('air_shoot', shot(32, back=(-6, 7), front=(5, 10), bob=0))], (128, 96), (64, 87))


def ink_hands(k):  # чернила на пальцах видно с первой встречи
    c, s = k['c'], k['s']
    for hand in (k['hand_b'], k['hand_f']): c.ellipse(ang(hand, 60, .8 * s), 1.1 * s, 1.0 * s, ramp((10, 8, 20), (26, 22, 44), (70, 62, 110)), sep=False)


def brush_ear(k):  # кисть за ухом
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    farmer_head('old top')(k); c.line(pt(-4.2, 3.6), pt(2.6, 2.2), (150, 104, 70)); c.line(pt(2.6, 2.2), pt(4.4, 1.8), (22, 18, 34), width=2)


SCRIBE = farmer(((30, 28, 54), (74, 70, 118), (126, 122, 172)), 'old top', sash=((90, 84, 100), (190, 184, 196)), hair=((120, 118, 132), (208, 206, 218), (248, 246, 252)), width=7.6, scale=1.02, body=[long_robe((150, 146, 186), None)], face=[brush_ear], front=[ink_hands], rim=(190, 190, 255))
SCRIBE['mat']['robe'] = ramp((28, 26, 50), (68, 64, 110), (118, 114, 164)); SCRIBE['mat']['skin'] = ramp((120, 92, 92), (222, 186, 166), (248, 222, 200))


def biwa(k):  # лютня на коленях
    c, s, P = k['c'], k['s'], k['P']; a = -38; b = mix(k['chest'], k['hip'], .62); b = (b[0] + 3.4 * s, b[1] + .6 * s); W = ramp((62, 34, 30), (164, 98, 62), (226, 164, 104))
    n = ang(b, a, 11 * s); c.line(ang(b, a, 3 * s), n, (112, 66, 48), width=max(2, round(1.3 * s)), sep=True); c.line(n, ang(n, a - 110, 2.6 * s), (112, 66, 48), width=2)
    c.ellipse(b, 4.0 * s, 3.3 * s, W); c.ellipse(ang(b, a, 2.4 * s), 2.6 * s, 2.2 * s, W, sep=False)
    for d in (-.6, .4): c.line(ang(b, a + 90, d * s), ang(n, a + 90, d * s * .5), (248, 232, 196))


BARD = farmer(((70, 28, 50), (156, 74, 96), (212, 132, 138)), 'top', sash=((74, 60, 36), (190, 156, 92)), hair=((16, 12, 24), (52, 42, 62), (102, 86, 112)), width=7.8, skirt=8.0, front=[biwa])


def bard():
    sit = P(lean=12, head=10, arm=(50, -6), off=(80, 20), blade=0, bob=8.6, back=(-7, 0), front=(9, 0))
    play = [{**sit, 'arm': (50 + math.sin(i / 8 * 2 * math.pi) * 14, -6 + math.sin(i / 8 * 4 * math.pi) * 16), 'phase': i * .8, 'head': 10 + math.sin(i / 8 * 2 * math.pi) * 5} for i in range(8)]
    return rows_for(BARD, [('idle', breathe(sit, 8, .4, 0)), ('rest', play), ('bow', keys([sit, {**sit, 'lean': 34, 'head': 20}, {**sit, 'lean': 34, 'head': 20}, sit], 12))]) + rows_for(dict(BARD, front=[biwa, strings]), [('song', strike(P(lean=8, arm=(50, -6), off=(80, 20), blade=0, bob=1), P(lean=-8, arm=(-40, -70), off=(80, 20), blade=0, bob=.6, head=-8, ring=4, **STEP), P(lean=14, arm=(70, 30), off=(80, 20), blade=0, bob=2, head=12, ring=15, **WIDE), P(lean=10, arm=(56, 0), off=(80, 20), blade=0, bob=1.4, ring=22, **STEP)))])


TERU = farmer(((62, 74, 112), (146, 170, 214), (214, 230, 250)), 'top', sash=((90, 40, 60), (206, 96, 112)), hair=((24, 26, 48), (66, 74, 116), (128, 142, 186)), scale=.72, width=7.8, leg=7.0, torso=8.0, body=[], rim=(190, 220, 255), rim_power=.5)
TERU['mat']['skin'] = ramp((110, 120, 156), (206, 216, 238), (244, 248, 255))
WARDEN = dict(FALLEN, scale=1.08, behind=[cape(ramp((16, 18, 34), (38, 44, 72), (74, 84, 118)), 14, .8, torn=1.8)], face=[straw_hat], front=[pauldron(.9)], weapon=lamp_pole(15, 13), rim=(255, 206, 140), rim_power=.4,
    mat=dict(FALLEN['mat'], torso=ramp((26, 30, 48), (66, 76, 104), (120, 134, 162)), skirt=ramp((22, 24, 42), (52, 58, 88)), sleeve=ramp((24, 28, 46), (62, 70, 98)), plate=ramp((34, 38, 56), (92, 102, 128), (164, 176, 198)), hat=ramp((36, 34, 48), (92, 88, 106), (152, 148, 164)), sash=ramp((80, 54, 34), (184, 134, 76))))


def warden():
    size, foot = (112, 80), (56, 79); idle = P(lean=6, arm=(52, -20), off=(96, 40), blade=-52, bob=1.2, back=(-5, 0), front=(5, 0))
    return rows_for(WARDEN, [('idle', breathe(idle)), ('walk', walk_of(P(lean=9, arm=(54, -16), off=(100, 50), blade=-50, bob=1.4, wind=1), 12, 6, 3, 8)),
      ('alarm', keys([idle, P(lean=-10, arm=(-50, -80), off=(20, -10), blade=-84, bob=0, wind=3, **WIDE), P(lean=-8, arm=(-44, -76), off=(26, -6), blade=-82, bob=.6, wind=1, **WIDE)], 6))], size, foot)


INK = ramp((12, 9, 24), (34, 29, 60), (104, 94, 164)); INK_EYE = (240, 246, 255); PAPER = ramp((112, 104, 118), (222, 216, 210), (252, 248, 236))


def hound():
    """Чернильный пёс: зверь из мокрой туши, на загривке — листы из журнала."""
    W2, H2, GY = 208, 112, 110
    BASE_D = dict(x=0.0, y=0.0, tilt=0.0, neck=-24.0, jaw=6.0, legs=((0, 0), (0, 0), (0, 0), (0, 0)), tail=205.0, sink=0.0, phase=0.0, stretch=1.0, drip=1.0)
    def beast(**k):
        d = {**BASE_D, **k}; c = Canvas(W2, H2); ph = d['phase']; t = d['tilt']; c.light_from(24, GY, .4)
        hipp = (74 + d['x'], 66 + d['y'] + d['sink']); chest = ang(hipp, t, 46 * d['stretch']); gy = GY - 1
        def leg(at, dx, lift, back, mat_shade):
            foot = (at[0] + dx, min(gy - lift, gy)); mid = mix(at, foot, .5); knee = (mid[0] + (-7 if back else 5), mid[1] - 1)
            c.capsule(at, knee, 7.2 if back else 6.2, 4.0, INK, shade=mat_shade); c.capsule(knee, foot, 3.8, 2.6, INK, shade=mat_shade); c.capsule((foot[0] - 2, foot[1]), (foot[0] + 6, foot[1]), 2.8, 1.8, INK, shade=mat_shade)
            for i in (0, 3, 6): c.line((foot[0] + 2 + i, foot[1] - 1), (foot[0] + 5 + i, foot[1] + 1), (190, 186, 226))
        if d['sink'] < 24: L = d['legs']; leg((hipp[0] + 4, hipp[1] + 2), *L[0], True, -.35); leg((chest[0] - 4, chest[1] + 4), *L[1], False, -.35)
        ribbon(c, hipp, 44, 8, d['tail'], 26, ph, 6.0, 1.0, INK, droop=18)  # хвост-мазок
        for i in range(4): ribbon(c, ang(hipp, t, 6 + i * 10), 14 + i % 2 * 5, 4, 196 + i * 6 + math.sin(ph + i) * 9, 16, ph + i, 4.2, .6, INK, droop=26)
        c.capsule(hipp, ang(hipp, t, 22), 13, 12, INK); c.capsule(ang(hipp, t, 18), chest, 12, 16.5, INK)
        if d['sink'] < 24: leg((hipp[0] - 4, hipp[1] + 3), *L[2], True, .05); leg((chest[0] + 2, chest[1] + 6), *L[3], False, .05)
        n = ang(chest, t + d['neck'], 21); c.capsule(ang(chest, t - 60, 5), n, 13, 9.5, INK)
        for i in range(5):  # листы с именами на загривке
            q = ang(mix(ang(hipp, t - 90, 11), ang(n, t - 90, 8), i / 4.4), t, i * 1.0); a = t - 118 + math.sin(ph + i * 1.3) * 14 - i * 5; l = 12 + i % 3 * 3
            c.poly([ang(q, a - 90, 3.2), ang(ang(q, a - 90, 3), a, l), ang(ang(q, a + 90, 3), a - 6, l + 1), ang(q, a + 90, 3.2)], PAPER, base=2)
            for j in range(3): m = ang(ang(q, a, 3 + j * 3), a + 90, 0); c.line(ang(m, a - 90, 1.6), ang(m, a + 90, 1.6), (150, 26, 44) if (i + j) % 4 == 0 else (54, 46, 76))
        h = t + d['neck'] + 26; jw = d['jaw']
        c.poly([ang(n, h + 60, 6), ang(ang(n, h + jw, 24), h - 90, 1), ang(n, h + jw + 10, 21), ang(n, h + 100, 8)], INK, base=1)
        for i in range(4): q = ang(n, h + jw - 3, 11 + i * 3.6); c.line(q, ang(q, h - 80, 3.6), PAPER[3])
        c.poly([ang(n, h - 110, 9), ang(n, h - 62, 11), ang(ang(n, h, 14), h - 90, 7), ang(ang(n, h, 28), h - 90, 2.4), ang(n, h + 2, 28), ang(n, h + 12, 12), ang(n, h + 110, 6)], INK, base=1, folds=[(ang(n, h - 40, 10), ang(n, h - 6, 26), 3)])
        for i in range(5): q = ang(n, h + 1, 10 + i * 4); c.line(q, ang(q, h + 82, 4.2 - (i % 2)), PAPER[3])
        for e in (-104, -76): q = ang(n, h - 100, 8); c.poly([ang(q, h, 3), ang(q, h + 180, 3), ang(q, h + e - 30, 13)], INK, base=1)
        eye = ang(ang(n, h, 11), h - 90, 4.6); c.line(ang(eye, h + 160, 3), ang(eye, h - 10, 3.4), INK_EYE, width=2, glow=True); c.line(ang(eye, h + 160, 9), ang(eye, h + 160, 3), (150, 140, 220), glow=True)
        for i in range(7):  # капает
            q = mix(hipp, chest, i / 6); y = q[1] + 12 + (math.sin(ph * 1.7 + i * 2.1) + 1) * 7 * d['drip']; c.capsule((q[0], q[1] + 9), (q[0], min(y, gy)), 1.8, .8, INK, sep=False)
        if d['sink'] > 0: c.poly([(34 + d['x'], gy), (60 + d['x'], gy - 4), (130 + d['x'], gy - 5), (164 + d['x'], gy)], INK, base=2)
        if d['sink'] > 0: cut = int((GY) * c.z); c.a[cut:] = False
        return c.finish((150, 150, 230), .5)
    def tween(poses, n):
        out = []
        for a, b in zip(poses, poses[1:]): out += [blend(a, b, i / n) for i in range(n)]
        return out
    fr = lambda ds: [beast(**{**d, 'phase': i * .8}) for i, d in enumerate(ds)]
    D = lambda **k: {**BASE_D, **k}
    gait = lambda n, w, l, off: [tuple((math.sin((i / n + o) * 2 * math.pi) * w, max(0, math.cos((i / n + o) * 2 * math.pi)) * l) for o in off) for i in range(n)]
    idle = [D(y=math.sin(i / 8 * 2 * math.pi) * 1.6, neck=-22 + math.sin(i / 8 * 2 * math.pi) * 3, tail=205 + math.sin(i / 8 * 2 * math.pi) * 9) for i in range(8)]
    walk = [D(legs=g, y=abs(math.sin(i / 12 * 2 * math.pi)) * -2, neck=-14, tail=200 + i % 6 * 2) for i, g in enumerate(gait(12, 11, 7, (0, .5, .5, 0)))]
    run = [D(legs=g, y=-6 + math.sin(i / 8 * 2 * math.pi) * 5, tilt=math.sin(i / 8 * 2 * math.pi) * 7, neck=2, jaw=16, tail=184, stretch=1.08) for i, g in enumerate(gait(8, 24, 16, (0, .55, .1, .65)))]
    hit3 = lambda a, b, c_: tween([D(), a], 4) + tween([b, b], 4) + tween([c_, D()], 4)
    crouch = ((6, 0), (-8, 0), (2, 0), (-4, 0)); lunge = ((-20, 0), (18, 8), (-26, 0), (22, 4))
    out = [('idle', fr(idle)), ('walk', fr(walk)), ('run', fr(run)),
      ('bite', fr(hit3(D(x=-12, y=8, neck=-44, jaw=26, legs=crouch), D(x=16, y=4, neck=8, jaw=2, legs=lunge, stretch=1.1, tail=184), D(x=8, y=3, neck=2, jaw=8, legs=lunge)))),
      ('bite_up', fr(hit3(D(x=0, y=10, neck=24, jaw=12, legs=crouch), D(x=12, y=-4, tilt=-14, neck=-52, jaw=30, legs=lunge, tail=220), D(x=8, y=-2, tilt=-8, neck=-40, jaw=10, legs=lunge)))),
      ('charge', fr(tween([D(), D(x=-14, y=12, tilt=6, neck=0, jaw=8, legs=crouch)], 4) + run[:4] + tween([D(x=6, y=6, tilt=8, neck=16, legs=lunge), D()], 4))),
      ('dive', fr(tween([D(), D(y=12, tilt=16, neck=30, jaw=10, legs=crouch)], 4) + [D(sink=18 + i * 14, tilt=12, neck=20, drip=0) for i in range(4)] + [D(sink=72, drip=0)] * 4)),
      ('erupt', fr([D(sink=70 - i * 4, tilt=-40, neck=-20, jaw=34, drip=0) for i in range(4)] + [D(sink=24 - i * 8, y=-14 - i * 2, tilt=-34, neck=-26, jaw=38, legs=((-10, 20), (16, 26), (-16, 18), (20, 24)), tail=240) for i in range(4)] + tween([D(y=-8, tilt=-10, neck=-20, jaw=16), D()], 4))),
      ('howl', fr(tween([D(), D(y=4, tilt=-8, neck=-60, jaw=20)], 4) + [D(y=2, tilt=-10, neck=-72 + (i % 2) * 5, jaw=34, tail=226) for i in range(4)] + tween([D(neck=-40, jaw=12), D()], 4))),
      ('roar', fr([D(y=1, tilt=-6, neck=-46 + (i % 2) * 7, jaw=36, tail=222 + i * 4) for i in range(4)])),
      ('stagger', fr([D(y=12, tilt=8, neck=26 + i * 4, jaw=22, legs=((-10, 0), (12, 0), (-14, 0), (8, 0)), tail=170) for i in range(3)])),
      ('death', fr([D(y=6 + i * 2, sink=i * 9.0, tilt=6 + i * 2, neck=20 + i * 5, jaw=20, tail=170 - i * 4) for i in range(8)]))]
    return out


# --- Море и порт живых -------------------------------------------------------------

def kanabo_club(k):  # гранёная палица с шипами
    c, s, h, a = k['c'], k['s'], k['hand_f'], k['P']['blade']; IRON = ramp((22, 22, 34), (74, 80, 102), (158, 170, 194))
    c.line(ang(h, a + 180, 5 * s), ang(h, a, 6 * s), (112, 44, 50), width=2, sep=True); c.dot(ang(h, a + 180, 5.4 * s), (206, 166, 92), glow=False)
    c.capsule(ang(h, a, 6 * s), ang(h, a, 21 * s), 1.4 * s, 2.7 * s, IRON)
    for i in range(4):
        q = ang(h, a, (9 + i * 3.6) * s); w = (2.0 + i * .34) * s
        for d in (-90, 90): c.line(ang(q, a + d, w * .8), ang(q, a + d, w + 1.5 * s), (226, 234, 248))
        c.dot(q, (206, 216, 234), glow=False)
    c.line(ang(ang(h, a, 7 * s), a - 90, .6 * s), ang(ang(h, a, 20 * s), a - 90, 1.4 * s), (190, 204, 228))


def rei_kanabo():
    def change(name, i, p):
        if name == 'idle': p.update(arm=(66, -64), off=(112, 50), blade=-142 + math.sin(p['phase']) * 1.5, lean=p['lean'] + 3)
        if name == 'run': p.update(arm=(72, -44), blade=-154)
        if name == 'guard': p.update(arm=(30, -20), blade=-96)
        return p
    return armed(change, (144, 96), (72, 79), weapon=kanabo_club)


def hunter_head(k):  # широкая шляпа охотника, седая прядь, шрам и живой румянец
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.6, 1.8), 10 * s, 5, 154 - k['P']['wind'] * 8, 16, k['P']['phase'] + 1, 1.7 * s, .5 * s, m['hair'], droop=40)
    c.ellipse(pt(-1.0, 1.0), 4.0 * s, 3.2 * s, m['hair'])
    c.line(pt(1.4, .4), pt(3.6, .2), (40, 24, 30)); c.line(pt(2.2, 1.0), pt(2.9, -2.4), (178, 78, 74)); c.dot(pt(1.4, -1.6), (232, 140, 116), glow=False)
    c.poly([pt(-9.4, .6), pt(-3.4, 4.6), pt(-1.2, 6.0), pt(1.4, 6.0), pt(3.6, 4.4), pt(9.2, .4), pt(0, 2.2)], m['hat'], base=2, folds=[(pt(-1, 6), pt(-6, 1.4), 1), (pt(1, 6), pt(5.8, 1.2), 1), (pt(0, 6), pt(0, 2.6), 1)])
    c.line(pt(-3.4, 3.4), pt(3.6, 3.2), (206, 72, 56), width=max(1, round(s)))


def hunter_blade(k):
    P = k['P']
    if P.get('empty'): return
    (katana(11, (255, 244, 224), (224, 168, 110), guard=(150, 110, 60)) if P.get('short') else katana(24, (255, 244, 224), (224, 168, 110), guard=(206, 160, 80)))(k)


def hunter_gear(k):  # бубенцы и связка ножей на поясе
    c, s = k['c'], k['s']; q = ang(k['hip'], k['side'], 2.6 * s)
    for i in range(3): t = ang(q, 70 + i * 18, (3.4 + i * .4) * s); c.line(q, t, (176, 186, 206)); c.dot(t, (240, 200, 104), glow=False)


HAYAO = dict(scale=1.16, leg=8.2, torso=9.4, width=8.8, arm=6.0, arm_w=2.3, thigh=2.6, shin=2.0, skirt=8.4, knot=7, drape=4.6, fall=.42,
    mat=dict(torso=ramp((62, 44, 44), (150, 104, 78), (212, 164, 116)), skirt=ramp((38, 40, 58), (84, 90, 118), (138, 146, 172)), sleeve=ramp((66, 46, 46), (160, 112, 84), (220, 174, 126)), leg=ramp((34, 34, 50), (74, 78, 102)), shin=ramp((56, 48, 52), (136, 118, 108)), wrap=ramp((80, 68, 62), (184, 164, 136)), boot=STRAW, plate=ramp((44, 34, 40), (110, 82, 74), (176, 140, 112)),
             trim=ramp((80, 30, 34), (186, 74, 60), (236, 134, 98)), skin=ramp((112, 70, 60), (216, 160, 128), (250, 208, 172)), sash=ramp((86, 28, 34), (196, 66, 56)), hair=ramp((40, 34, 42), (108, 100, 108), (186, 180, 188)), hat=ramp((62, 46, 40), (156, 118, 82), (216, 180, 126))),
    behind=[cape(ramp((46, 36, 44), (106, 82, 82), (164, 130, 114)), 13, .7)], body=[hunter_gear], face=[hunter_head], front=[], weapon=hunter_blade, rim=(255, 214, 160), rim_power=.42)


HAYAO_FACE = farmer(((62, 44, 44), (150, 104, 78), (212, 164, 116)), 'band', hair=((40, 34, 42), (108, 100, 108), (186, 180, 188)))


def hayao():
    size, foot = (144, 96), (72, 95)
    idle = P(lean=6, arm=(66, 20), off=(118, 60), blade=44, bob=1.4, wind=.5, back=(-6, 0), front=(6, 0))
    low = P(lean=16, arm=(30, -10), off=(150, 120), blade=-6, bob=3.4, wind=.6, back=(-10, 0), front=(8, 0), short=True)
    sh = lambda **k: P(short=True, **k)
    kneel = P(lean=16, head=18, arm=(80, 84), off=(70, 78), blade=0, bob=7.4, back=(-9, 0), front=(6, 0), empty=True, wind=.3)
    return rows_for(HAYAO, [('idle', breathe(idle)), ('walk', walk_of(P(lean=16, arm=(80, 40), off=(110, 60), blade=30, bob=1.4, wind=2), 12, 8.5, 4.5, 26)),
      ('idle_short', breathe(low)), ('walk_short', walk_of(sh(lean=26, arm=(40, 0), off=(150, 120), blade=0, bob=2.6, wind=2.6, head=-10), 12, 9, 5, 18)),
      ('slash', strike(idle, P(lean=-8, arm=(-120, -84), blade=-140, two=True, bob=1.6, wind=1, **STEP), P(lean=24, arm=(18, 14), blade=26, two=True, bob=3, wind=3.4, head=-8, **WIDE), P(lean=20, arm=(50, 62), blade=74, two=True, bob=3, wind=2, **WIDE))),
      ('slash_up', strike(P(lean=22, arm=(84, 76), blade=100, two=True, bob=3, **WIDE), P(lean=20, arm=(116, 106), blade=146, two=True, bob=4, wind=1, **WIDE), P(lean=4, arm=(-26, -38), blade=-42, two=True, bob=0, wind=3.4, **WIDE), P(lean=-2, arm=(-74, -84), blade=-94, two=True, bob=0, wind=2, **STEP))),
      ('dash', strike(P(lean=26, arm=(120, 150), blade=172, bob=5, **WIDE), P(lean=36, arm=(150, 170), off=(60, 20), blade=178, bob=6.6, wind=1, head=-16, **WIDE), P(lean=44, arm=(6, 2), off=(170, 190), blade=2, bob=6, wind=6.5, head=-26, back=(-17, 1), front=(12, 0)), P(lean=26, arm=(-20, -30), off=(150, 170), blade=-34, bob=4, wind=3, **WIDE))),
      ('throw', strike(idle, P(lean=-14, arm=(110, 80), off=(-150, -120), blade=96, bob=2, wind=1, head=8, **STEP), P(lean=26, arm=(120, 90), off=(-4, 0), blade=110, bob=3, wind=4, head=-10, **WIDE), P(lean=18, arm=(100, 70), off=(40, 30), blade=80, bob=2.4, wind=2, **WIDE))),
      ('slam', strike(sh(lean=22, arm=(90, 60), off=(100, 60), blade=60, bob=7, **WIDE), sh(lean=26, arm=(110, 90), off=(110, 80), blade=120, bob=8, wind=0, **WIDE), sh(lean=26, arm=(-60, -30), off=(-90, -60), blade=20, bob=-1, wind=5, back=(-8, 9), front=(6, 12)), sh(lean=34, arm=(60, 64), off=(120, 140), blade=72, bob=7, wind=2, **WIDE))),
      ('stab', strike(low, sh(lean=8, arm=(160, 20), off=(20, 0), blade=0, bob=4, wind=1, **WIDE), sh(lean=36, arm=(2, 0), off=(160, 190), blade=0, bob=5, wind=5, head=-22, back=(-15, 0), front=(12, 0)), sh(lean=26, arm=(20, 10), off=(150, 170), blade=6, bob=4, wind=2, **WIDE))),
      ('stab_back', strike(sh(lean=26, arm=(20, 10), off=(150, 170), blade=6, bob=4, **WIDE), sh(lean=14, arm=(140, 60), off=(10, -20), blade=30, bob=5, wind=1, **WIDE), sh(lean=34, arm=(-8, -14), off=(170, 200), blade=-14, bob=5, wind=5, head=-20, back=(-13, 0), front=(13, 0)), sh(lean=24, arm=(-20, -30), off=(150, 170), blade=-30, bob=4, wind=2, **WIDE))),
      ('cut', strike(sh(lean=10, arm=(-20, -30), off=(150, 170), blade=-30, bob=4, **WIDE), sh(lean=-12, arm=(-110, -120), off=(40, 0), blade=-150, bob=2, wind=1, **STEP), sh(lean=32, arm=(30, 34), off=(170, 200), blade=44, bob=6, wind=5, head=-14, **WIDE), sh(lean=24, arm=(70, 80), off=(140, 150), blade=100, bob=4, wind=2, **WIDE))),
      ('disarm', keys([P(lean=-22, head=12, arm=(-70, -90), off=(30, -10), blade=0, bob=1, wind=-3, empty=True, **STEP), P(lean=-10, head=6, arm=(20, 60), off=(60, 20), blade=0, bob=4, wind=0, empty=True, **WIDE), sh(lean=14, arm=(80, 100), off=(150, 120), blade=60, bob=5, wind=1, **WIDE), low], 4)),
      ('roar', [P(lean=-6 - i % 2 * 2, head=8, arm=(100, 80), off=(120, 140), blade=96, bob=1.4, wind=2.4 + i % 2, phase=i * 1.6, **WIDE) for i in range(4)]),
      ('kneel', breathe(kneel, 8, .5, 0)), ('rest', breathe({**kneel, 'lean': 10, 'head': 4}, 8, .5, 0)),
      ('stagger', keys([P(lean=-22, head=14, arm=(120, 90), off=(10, -30), blade=110, bob=2, wind=-3, **STEP), P(lean=-14, head=16, arm=(110, 80), off=(60, 30), blade=100, bob=4, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(P(lean=-20, head=14, arm=(120, 90), blade=120, bob=2, **STEP)))], size, foot)


def avenger_blade(k):
    if not k['P'].get('empty'): katana(17, (222, 226, 234), (120, 116, 128), guard=(92, 72, 60))(k)


AVENGER = farmer(((40, 38, 46), (94, 90, 100), (150, 144, 150)), 'old top', sash=((60, 26, 30), (146, 60, 58)), hair=((96, 94, 104), (196, 194, 202), (242, 240, 246)), width=7.8, skirt=9.6, drape=5.4, weapon=avenger_blade, rim=(255, 214, 180))


def avenger():
    idle = P(lean=12, head=6, arm=(78, 70), off=(92, 80), blade=84, bob=1.6, wind=.3, back=(-4, 0), front=(4, 0))
    up = P(lean=-6, head=4, arm=(-100, -86), blade=-130, two=True, bob=.6, wind=.6, **STEP)
    drop = P(lean=30, head=22, arm=(82, 84), off=(74, 80), blade=0, bob=5.6, empty=True, wind=.2, back=(-7, 0), front=(6, 0))
    shake = [{**up, 'blade': -130 + (i % 2) * 5, 'arm': (-100 + (i % 2) * 2, -86), 'phase': i * .8} for i in range(8)]
    return rows_for(AVENGER, [('idle', breathe(idle, 8, .7, 1)), ('raise', shake), ('drop', breathe(drop, 8, .6, 0)),
        ('rest', breathe({**drop, 'bob': 8.6, 'lean': 16, 'head': 10}, 8, .5, 0)), ('bow', keys([idle, {**idle, 'lean': 36, 'head': 16, 'bob': 2.4}, {**idle, 'lean': 36, 'head': 16, 'bob': 2.4}, idle], 12))])


def lady_head(kind):  # собранные волосы со шпилькой; kerchief — платок хозяйки, bare — без него
    def fn(k):
        c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
        pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
        c.ellipse(pt(-1.1, 1.3), 4.1 * s, 3.5 * s, m['hair']); c.ellipse(pt(-3.4, 3.4), 2.3 * s, 2.0 * s, m['hair'])
        c.line(pt(-5.6, 4.8), pt(-1.4, 3.2), (240, 206, 120)); c.dot(pt(-5.8, 5.0), (226, 96, 96) if kind == 'kerchief' else (150, 200, 240), glow=False)
        c.line(pt(1.7, .2), pt(2.7, .1), (48, 28, 34)); c.dot(pt(2.4, -1.8), (206, 92, 84), glow=False)
        if kind == 'kerchief': c.poly([pt(-4.2, 2.0), pt(-2.0, 5.0), pt(1.6, 4.8), pt(3.2, 2.2), pt(-.4, 2.8)], ramp((120, 124, 140), (214, 218, 226), (250, 250, 252)), base=2)
    return fn


def lady(cloth, skirt, sash, kind, **more):
    d = farmer(cloth, 'band', sash=sash, hair=((22, 14, 22), (62, 40, 48), (120, 84, 86)), width=7.0, skirt=10.6, drape=5.4, knot=8, body=[], **more)
    return dict(d, face=[lady_head(kind)], mat=dict(d['mat'], skirt=ramp(*skirt)))


MIHARU = lady(((58, 74, 70), (132, 164, 142), (198, 220, 190)), ((54, 66, 70), (118, 146, 138), (178, 204, 182)), ((112, 52, 40), (222, 128, 84)), 'kerchief')
SAYO = lady(((54, 62, 96), (128, 148, 196), (200, 216, 242)), ((50, 56, 92), (114, 132, 184), (184, 202, 234)), ((110, 90, 60), (226, 198, 142)), 'bare', rim=(200, 220, 255))


def cup(k):  # чашка в ладонях
    c, s = k['c'], k['s']; h = mix(k['hand_f'], k['hand_b'], .5)
    if k['P'].get('cup'): c.capsule(ang(h, 0, 1.6 * s), ang(h, 0, 3.6 * s), 1.4 * s, 1.4 * s, ramp((90, 110, 140), (196, 212, 230), (250, 252, 255))); c.dot(ang(ang(h, 0, 2.6 * s), -90, 2.6 * s), (240, 244, 250), glow=False)


def tea_lady(style):
    def fn():
        st = dict(style, front=[cup]); idle = P(lean=6, arm=(66, 0), off=(70, 4), blade=0, bob=.7, wind=.3, cup=True, back=(-3, 0), front=(3, 0))
        rows = peasant(st); rest = P(lean=8, head=6, arm=(58, -6), off=(62, -2), blade=0, bob=8.4, cup=True, back=(-6, 0), front=(7, 0))
        return rows_for(st, [('idle', breathe(idle, 8, .7, 0))]) + [r for r in rows if r[0] in ('bow', 'run')] + rows_for(st, [('rest', breathe(rest, 8, .5, 0))])
    return fn


KIKU = farmer(((110, 48, 60), (226, 116, 112), (255, 178, 156)), 'top', sash=((110, 86, 40), (240, 206, 112)), hair=((24, 16, 24), (62, 44, 54), (116, 88, 96)), scale=.7, width=7.6, leg=6.8, torso=7.8, body=[])


def paper_mask(k):  # бумажная маска палача: белый лист и две дырки
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-.6, 3.2), pt(4.0, 2.8), pt(4.4, -.4), pt(3.2, -4.0), pt(.4, -4.2)], ramp((150, 146, 150), (236, 232, 224), (255, 254, 250)), base=2)
    for d in (1.0, 2.8): c.dot(pt(d, .6), (40, 30, 44), glow=False)
    c.line(pt(1.0, -2.0), pt(3.4, -2.2), (200, 60, 60))


BOY = farmer(((40, 60, 84), (96, 140, 176), (164, 204, 226)), 'top', sash=((90, 60, 40), (190, 142, 92)), hair=((28, 20, 26), (74, 54, 58), (132, 104, 100)), scale=.7, width=7.6, leg=6.8, torso=7.8, body=[])
BOY = dict(BOY, face=BOY['face'] + [paper_mask])
TAMI_SON = farmer(((36, 52, 70), (84, 120, 150), (148, 184, 206)), 'old band', sash=((86, 58, 40), (184, 138, 88)), hair=((86, 84, 94), (174, 172, 182), (228, 228, 234)), width=9.0, body=[patches])
FISHER = farmer(((58, 66, 66), (138, 154, 146), (206, 216, 200)), 'hat', sash=((40, 60, 80), (96, 140, 170)), width=9.0, body=[])
TRADER = farmer(((92, 60, 34), (206, 146, 80), (246, 204, 134)), 'band', sash=((50, 40, 70), (118, 98, 150)), width=8.8, body=[])


def barefaced(k):  # Маска без маски: впервые видно лицо, маска висит за плечом
    lady_head('bare')(k); c, s = k['c'], k['s']; q = ang(k['shoulder_b'], k['side'], -2.4 * s)
    c.poly([ang(q, -60, 3.2 * s), ang(q, 20, 2.6 * s), ang(q, 80, 3.6 * s), ang(q, 150, 3.0 * s)], ramp((136, 128, 134), (230, 226, 224), (254, 252, 250)), base=2); c.line(ang(q, -20, 1.0 * s), ang(q, 60, 1.6 * s), (180, 34, 44))


def yukari_eats():
    st = {**YUKARI, 'face': [barefaced], 'weapon': lambda k: None, 'front': [cup]}
    eat = [P(lean=16 + (4 if i in (3, 4) else 0), head=6, arm=(60, -40 - (30 if i in (3, 4) else 0)), off=(66, 0), blade=0, bob=8.6, back=(-7, 0), front=(9, 0), cup=True, phase=i * .8) for i in range(8)]
    return rows_for(st, [('idle', eat), ('rest', breathe(P(lean=10, head=2, arm=(62, 0), off=(66, 4), blade=0, bob=8.6, back=(-7, 0), front=(9, 0), cup=True), 8, .5, 0))])


def dog():
    """Портовая собака: спит, поднимает голову и не замечает Рэя."""
    FUR = ramp((74, 46, 36), (184, 124, 78), (240, 196, 138)); W2, H2 = 64, 48
    def pose(head=0.0, tail=0.0, breath=0.0, up=False):
        c = Canvas(W2, H2); c.light_from(10, H2 - 2, .3); gy = H2 - 2; y = gy - (11 if up else 4) - breath
        if up:
            for x in (24, 26, 36, 38): c.capsule((x, y + 1), (x, gy), 1.3, .9, FUR, shade=-.25 if x in (24, 36) else 0)
        ribbon(c, (22, y - 1), 8, 5, 250 + tail, 18, 0.0, 1.6, .8, FUR)
        c.capsule((24, y), (37, y - .5), 3.4, 3.8, FUR)
        hx, hy = (42, y - 6 - head) if up else (42, gy - 3 - head)
        c.capsule((38, y - 1), (hx, hy), 2.7, 2.6, FUR); c.capsule((hx, hy + .6), (hx + 4, hy + 1.2), 2.1, 1.2, FUR); c.poly([(hx - 2, hy - 1), (hx - 1.4, hy - 5), (hx + 1, hy - 2)], FUR, base=1)
        c.dot((hx + 5, hy + .8), (30, 20, 28), glow=False); c.dot((hx + 1.4, hy - .2), (40, 24, 30), glow=False)
        return c.finish((255, 220, 170), .4)
    return [('idle', [pose(breath=math.sin(i / 8 * 2 * math.pi) * .6) for i in range(8)]), ('rest', [pose(breath=math.sin(i / 8 * 2 * math.pi) * .6, head=2 if i > 4 else 0) for i in range(8)]), ('wag', [pose(up=True, tail=math.sin(i / 8 * 4 * math.pi) * 26) for i in range(8)])]


# --- Чайные холмы -------------------------------------------------------------------

PAPER = ramp((150, 138, 128), (232, 222, 200), (255, 252, 240)); PETALS = [ramp((120, 40, 60), (226, 96, 118), (255, 176, 180)), ramp((130, 96, 40), (240, 196, 96), (255, 238, 170)), ramp((110, 110, 130), (226, 226, 240), (255, 255, 255))]


def nun_head(k):  # белый платок монахини, строгое лицо, седая прядь
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']
    pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.8, .6), 11 * s, 4, 150 - k['P']['wind'] * 9, 14, k['P']['phase'] + 1, 2.6 * s, 1.5 * s, m['hood'], droop=40)
    c.poly([pt(-4.6, -3.0), pt(-4.6, 2.4), pt(-2.4, 5.4), pt(1.6, 5.2), pt(3.0, 3.0), pt(1.4, 2.0), pt(.6, -1.2), pt(1.2, -4.8)], m['hood'], base=2, folds=[(pt(-2, 5), pt(-3.4, -2.6), 0), (pt(.6, 5), pt(-.4, -3.4), 1)])
    c.line(pt(1.5, .5), pt(3.0, .1), (44, 26, 36)); c.line(pt(1.4, 1.5), pt(3.0, 1.0), (150, 146, 156)); c.dot(pt(2.6, -2.0), (170, 84, 80), glow=False); c.line(pt(1.6, 2.6), pt(2.8, 2.2), (196, 194, 204))


def nun_beads(k):  # чётки на груди и чёрная накидка через плечо
    c, s = k['c'], k['s']; a, b = ang(k['neck'], k['side'], 2.2 * s), ang(k['hip'], k['side'], 1.2 * s); m = mix(a, b, .5)
    c.poly([ang(k['neck'], k['side'], -2.6 * s), ang(k['neck'], k['side'], .4 * s), ang(k['hip'], k['side'], 3.4 * s), ang(k['hip'], k['side'], -.6 * s)], ramp((26, 22, 34), (62, 54, 76), (116, 104, 134)), base=1)
    for i in range(6): t = i / 5; q = mix(a, b, t); c.dot((q[0] + math.sin(t * math.pi) * 1.8 * s, q[1]), (222, 150, 74), glow=False)


def nun_pole(k):
    if not k['P'].get('empty'): naginata(k)
    if k['P'].get('charm'):
        q = k['hand_b']
        for d in (-26, 0, 26): e = ang(q, k['P']['off'][1] + d, 7 * k['s']); c = k['c']; c.line(ang(q, k['P']['off'][1] + d, 2 * k['s']), e, (255, 250, 232), width=2, glow=True); c.dot(e, (220, 60, 60), glow=False)


OSEI = dict(scale=1.12, leg=8.4, torso=9.4, width=8.2, arm=6.0, arm_w=2.6, thigh=2.5, shin=1.9, skirt=11.0, knot=4, drape=6.4, fall=.46,
    mat=dict(torso=ramp((86, 78, 92), (196, 188, 194), (244, 240, 238)), skirt=ramp((74, 68, 86), (176, 168, 180), (232, 226, 228)), sleeve=ramp((92, 84, 98), (206, 198, 202), (250, 246, 242)), leg=ramp((40, 36, 50), (92, 84, 100)), shin=ramp((80, 72, 80), (180, 170, 168)), wrap=ramp((96, 84, 76), (200, 182, 156)), boot=STRAW, plate=ramp((44, 38, 52), (104, 94, 120)),
             trim=ramp((60, 50, 74), (130, 116, 150)), skin=ramp((128, 92, 86), (228, 190, 168), (252, 224, 202)), sash=ramp((92, 48, 30), (214, 124, 62), (250, 182, 110)), hair=ramp((110, 106, 118), (206, 204, 212)), hood=ramp((120, 114, 128), (226, 222, 224), (255, 254, 250))),
    behind=[], body=[nun_beads], face=[nun_head], front=[], weapon=nun_pole, rim=(255, 224, 170), rim_power=.46)


OSEI_FACE = farmer(((86, 78, 92), (196, 188, 194), (244, 240, 238)), 'band', hair=((110, 106, 118), (206, 204, 212), (240, 240, 244)))


def osei():
    size, foot = (192, 112), (96, 111)
    idle = P(lean=3, arm=(56, -10), off=(96, 30), blade=-82, bob=.8, wind=.6, back=(-5, 0), front=(5, 0))
    kneel = P(lean=22, head=20, arm=(82, 86), off=(74, 80), blade=0, bob=8.0, back=(-9, 0), front=(6, 0), empty=True, wind=.3)
    sit = P(lean=10, head=14, arm=(70, 14), off=(72, 18), blade=0, bob=8.4, back=(-7, 0), front=(8, 0), empty=True, wind=.4)
    return rows_for(OSEI, [('idle', breathe(idle, 8, .8, 1)), ('walk', walk_of(P(lean=9, arm=(64, 0), off=(100, 40), blade=-76, bob=1, wind=1.8), 12, 6.5, 3, 14)),
      ('sweep', strike(idle, P(lean=-12, arm=(-150, -160), off=(-100, -130), blade=-196, two=True, bob=2, wind=1, **WIDE), P(lean=24, arm=(10, 6), off=(30, 20), blade=10, two=True, bob=3.4, wind=5, head=-8, **WIDE), P(lean=20, arm=(60, 76), off=(80, 90), blade=74, two=True, bob=3, wind=2.4, **WIDE))),
      ('sweep_back', strike(P(lean=18, arm=(66, 80), blade=84, two=True, bob=3, **WIDE), P(lean=20, arm=(120, 130), off=(100, 110), blade=150, two=True, bob=3.6, wind=1, **WIDE), P(lean=2, arm=(-30, -36), off=(0, -10), blade=-30, two=True, bob=1, wind=5, **WIDE), P(lean=-6, arm=(-80, -90), off=(-50, -60), blade=-98, two=True, bob=.6, wind=2, **STEP))),
      ('thrust', strike(idle, P(lean=-10, arm=(150, 176), off=(40, 20), blade=0, two=True, bob=3, wind=1, head=6, **WIDE), P(lean=30, arm=(4, 0), off=(30, 10), blade=0, two=True, bob=4, wind=5, head=-18, back=(-15, 0), front=(12, 0)), P(lean=20, arm=(24, 10), off=(50, 30), blade=-4, two=True, bob=3, wind=2, **WIDE))),
      ('charms', strike(idle, P(lean=-8, arm=(70, 30), off=(-120, -140), blade=-80, bob=1, wind=1, head=6, charm=True, **STEP), P(lean=18, arm=(80, 40), off=(-6, 0), blade=-70, bob=2, wind=4, charm=True, **WIDE), P(lean=12, arm=(76, 30), off=(30, 20), blade=-76, bob=1.6, wind=2, **STEP))),
      ('pray', strike(idle, P(lean=4, head=16, arm=(60, -50), off=(56, -56), blade=-90, bob=1.4, wind=.6, **STEP), P(lean=-8, head=-10, arm=(-60, -80), off=(-110, -96), blade=-88, bob=-.6, wind=5, charm=True, **STEP), P(lean=-2, arm=(10, -40), off=(-150, -120), blade=-84, bob=.4, wind=3, **STEP))),
      ('save', cycle(8, 10.0, 6.0, P(lean=30, bob=2, arm=(10, -10), off=(-14, -30), blade=-150, wind=5, head=-14), sway=1.5, bob=1.8, arms=4)),
      ('hurt', breathe(P(lean=26, head=18, arm=(90, 90), off=(40, -60), blade=88, bob=4.4, wind=.6, **WIDE), 8, 1.0, 1)),
      ('roar', [P(lean=-8 - i % 2 * 2, head=-6, arm=(-40, -70), off=(-140, -110), blade=-90, bob=.2, wind=4 + i % 2, phase=i * 1.6, charm=True, **WIDE) for i in range(4)]),
      ('kneel', breathe(kneel, 8, .6, 0)), ('rest', breathe(sit, 8, .5, 0)),
      ('stagger', keys([P(lean=-20, head=14, arm=(110, 80), off=(10, -30), blade=-60, bob=1.6, wind=-3, **STEP), P(lean=-10, head=14, arm=(90, 60), off=(60, 30), blade=-70, bob=3, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(P(lean=-16, head=14, arm=(120, 90), blade=-60, bob=2, **STEP)))], size, foot)


def paper_head(k):  # сложенный лист вместо лица, на нём одно имя
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-4.0, 0), pt(-.2, 5.2), pt(4.4, .6), pt(2.6, -4.2), pt(-2.0, -4.4)], PAPER, base=2, folds=[(pt(-.2, 5.2), pt(.4, -4.2), 0), (pt(-4, 0), pt(4.4, .6), 1)])
    c.line(pt(1.6, 2.2), pt(1.8, -2.6), (60, 40, 60)); c.line(pt(.8, 1.0), pt(2.8, 1.2), (60, 40, 60)); c.line(pt(1.0, -.8), pt(2.6, -.6), (190, 50, 54))


def paper_creases(k):
    c, s = k['c'], k['s']; a, b, f = k['neck'], k['hip'], k['side']
    c.line(ang(a, f, 2.4 * s), ang(b, f, -1.6 * s), (176, 164, 152)); c.line(ang(a, f, -2.0 * s), ang(b, f, 2.6 * s), (255, 253, 244))


GUEST_P = dict(scale=1.02, leg=8.0, torso=9.0, width=8.4, arm=6.2, arm_w=2.6, thigh=2.3, shin=1.7, skirt=9.0, knot=0, drape=4.8, fall=.5,
    mat={n: PAPER for n in ('torso', 'skirt', 'sleeve', 'leg', 'shin', 'wrap', 'boot', 'plate', 'trim', 'skin', 'hair', 'mask')} | dict(sash=ramp((110, 34, 40), (214, 74, 70), (250, 140, 120))),
    behind=[], body=[paper_creases], face=[paper_head], front=[], weapon=lambda k: None, rim=(255, 236, 190), rim_power=.5)


def paper_guest():
    idle = P(lean=6, head=6, arm=(80, 60), off=(96, 74), blade=0, bob=1, wind=.8, back=(-5, 0), front=(5, 0)); claw = lambda **k: P(blade=0, **k)
    return rows_for(GUEST_P, [('idle', breathe(idle, 8, 1.2, 0)), ('walk', walk_of(P(lean=14, head=4, arm=(70, 40), off=(84, 50), blade=0, bob=1.2, wind=1.6), 12, 6, 4, 18)),
      ('slash', strike(idle, claw(lean=-14, arm=(-120, -150), off=(-100, -130), bob=1.6, wind=1, head=8, **STEP), claw(lean=28, arm=(20, 30), off=(10, 16), bob=3, wind=4, head=-10, **WIDE), claw(lean=22, arm=(60, 80), off=(50, 70), bob=3, wind=2, **WIDE))),
      ('slash_up', strike(claw(lean=22, arm=(60, 80), off=(50, 70), bob=3, **WIDE), claw(lean=26, arm=(120, 130), off=(110, 120), bob=4, wind=1, **WIDE), claw(lean=2, arm=(-30, -50), off=(-10, -30), bob=.6, wind=4, **WIDE), claw(lean=-4, arm=(-80, -90), off=(-60, -70), bob=.4, wind=2, **STEP))),
      ('stagger', keys([claw(lean=-26, head=18, arm=(130, 100), off=(10, -30), bob=2, wind=-3, **STEP), claw(lean=-16, head=18, arm=(110, 90), off=(60, 40), bob=4, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(claw(lean=-20, arm=(120, 90), bob=2, **STEP)))])


def paper_crane():
    """Бумажный журавль с воронку величиной: сгибы вместо перьев, красная нить на шее."""
    out = []; size = 80; SH = ramp((120, 112, 120), (206, 198, 190), (246, 240, 228))
    def bird(flap, tilt=0.0, open_=0.0, fold=0.0, y=0.0):
        c = Canvas(size, size); o = (40, 40 + y); f = tilt; pt = lambda a, b: ang(ang(o, f, a), f - 90, b)
        def wing(root, a, l, mat, sh):
            tip = ang(root, a, l); back = ang(root, f + 180, 11); c.poly([root, tip, back], mat, base=sh, folds=[(mix(root, back, .5), tip, 1 - sh)])
        span = 27 - fold * 11
        wing(pt(0, 2), f - 90 - 30 + flap * 60 + fold * -50, span, SH, 0)
        c.poly([pt(-5, 0), pt(-20, 9), pt(-8, -4)], SH, base=1); c.poly([pt(-9, 1), pt(1, 5), pt(9, 2), pt(1, -6)], PAPER, base=2, folds=[(pt(1, 5), pt(1, -6), 0)])
        c.poly([pt(5, 1), pt(16, 9 + open_), pt(9, -1)], PAPER, base=2); c.poly([pt(14.5, 9 + open_), pt(22, 5.4), pt(15, 6.4)], PAPER, base=1)
        c.line(pt(9.6, 5), pt(11.4, 2.4), (220, 60, 64), width=2); c.dot(pt(16.4, 7.6), (60, 40, 60), glow=False)
        wing(pt(2, 2), f - 90 - 12 + flap * 74 + fold * -66, span + 2, PAPER, 2)
        return c.finish((255, 236, 190), .5)
    s_ = lambda i, n: math.sin(i / n * 2 * math.pi)
    out.append(('idle', [bird(s_(i, 8), 0, 0, 0, -s_(i, 8) * 2) for i in range(8)])); out.append(('walk', [bird(s_(i, 8), 12, 0, 0, -s_(i, 8) * 2) for i in range(8)]))
    out.append(('dive', [bird(-.7, -14, 1, 0), bird(-1.0, -22, 1.6, 0, -2), bird(-1.1, -26, 2, 0, -3), bird(.2, 42, .4, 1.0), bird(.26, 46, .4, 1.0), bird(.2, 42, .4, 1.0), bird(.9, 6, 0, .3, 6), bird(.4, 0, 0, .2, 4), bird(-.2, -6, 0, 0, 0)]))
    out.append(('stagger', [bird(-.9, -40, 2, .3), bird(-.4, -30, 1.4, .5), bird(.4, -16, .8, .6)])); out.append(('grounded', [bird(1.2, 4, 1.2, .5, 24), bird(1.1, 6, .4, .5, 24), bird(1.25, 2, 1.0, .5, 24), bird(1.1, 6, .2, .5, 24)]))
    out.append(('death', [bird(-.8, -30, 2, .3, i * 3) if i < 3 else bird(1.2, 160, 1, .8, min(6 + i * 3, 26)) for i in range(8)]))
    return out


def hush_hand(k):  # ладонь у лица, палец поперёк губ
    if not k['P'].get('hush'): return
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s); SKIN = ramp((150, 110, 110), (240, 208, 196), (255, 236, 226))
    c.capsule(k['hand_f'], pt(5.4, -7.0), 1.8 * s, 1.7 * s, k['m']['sleeve']); c.ellipse(pt(5.2, -5.4), 2.0 * s, 1.8 * s, SKIN); c.line(pt(4.9, -4.4), pt(4.7, .4), (255, 240, 230), width=2)


def echo_hush():
    """Эхо, которое отказалось: идёт, роняет меч, встаёт на колени и подносит палец к губам."""
    size, foot = (96, 80), (48, 79); st = {**REI, 'front': REI['front'] + [hush_hand], 'weapon': lambda k: None if k['P'].get('empty') else katana(18, (226, 246, 255), (104, 176, 236))(k)}
    idle = P(lean=5, arm=(80, 60), off=(100, 60), blade=70, bob=1.2, wind=.8, **STEP); bare = P(lean=8, head=6, arm=(86, 76), off=(96, 80), blade=0, bob=1.2, wind=.8, empty=True, **STEP)
    knee = P(lean=2, head=-6, arm=(84, 70), off=(86, 74), blade=0, bob=7.4, wind=.5, empty=True, back=(-9, 0), front=(6, 0)); hush = {**knee, 'arm': (34, -40), 'head': -2, 'hush': True}
    return rows_for(st, [('idle', breathe(idle, 8, .8, 1)), ('walk', walk_of(P(lean=8, arm=(84, 66), off=(98, 60), blade=78, bob=1, wind=1.2), 12, 6, 3.4, 12)),
      ('walk_empty', walk_of(P(lean=6, head=4, arm=(90, 78), off=(92, 76), blade=0, bob=1, wind=1, empty=True), 12, 6, 3.4, 16)),
      ('kneel_down', keys([bare, {**bare, 'lean': 16, 'bob': 4}, knee, knee], 12)), ('hush', keys([knee, {**hush, 'hush': False}], 4) + [hush] * 4)], size, foot)


def truth_face(k):  # без маски: светлое лицо, глаза опущены, прядь и шрам
    if not k['P'].get('open'): return mask_face(k)
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.8, 2.6), 17 * s, 6, 140 - k['P']['wind'] * 9, 18, k['P']['phase'] + 1, 2.2 * s, .6 * s, m['hair'], droop=46)
    c.poly([pt(-.6, 3.0), pt(3.4, 2.6), pt(4.0, -.2), pt(3.0, -3.8), pt(.6, -4.0), pt(-.8, -1)], ramp((168, 120, 112), (246, 212, 194), (255, 238, 226)), base=2)
    c.ellipse(pt(-1.4, 1.6), 3.4 * s, 3.4 * s, m['hair']); c.capsule(pt(-1.0, 4.0), pt(3.0, 3.0), 1.4 * s, 1.0 * s, m['hair']); c.line(pt(1.0, 2.6), pt(.6, -3.4), (56, 34, 52))
    c.line(pt(1.8, .1), pt(3.2, -.1), (60, 34, 46)); c.line(pt(2.4, -1.0), pt(2.2, -2.0), (196, 104, 104)); c.dot(pt(3.2, -2.4), (214, 96, 96), glow=False)
    q = ang(k['shoulder_b'], k['side'], -2.4 * s); c.poly([ang(q, -60, 3.2 * s), ang(q, 20, 2.6 * s), ang(q, 80, 3.6 * s), ang(q, 150, 3.0 * s)], m['mask'], base=2); c.line(ang(q, -20, 1.0 * s), ang(q, 60, 1.6 * s), (180, 34, 44))


def mask_truth():
    """Маска: клинок замирает у горла, опускается, и она впервые снимает маску при Рэе."""
    size, foot = (128, 80), (64, 79); st = {**YUKARI, 'face': [truth_face]}
    idle = P(lean=8, arm=(66, 20), off=(118, 60), blade=30, bob=1.6, wind=1.4, **STEP)
    raise_ = P(lean=-10, arm=(-120, -100), blade=-150, two=True, bob=1.4, wind=1, **STEP); stop = P(lean=20, arm=(26, 16), blade=24, two=True, bob=3, wind=2, head=2, **WIDE)
    low = P(lean=10, head=16, arm=(84, 86), off=(92, 90), blade=96, bob=1.4, wind=.8, back=(-5, 0), front=(5, 0))
    hand = {**low, 'off': (30, -90), 'head': 8}; away = {**low, 'open': True, 'off': (40, 20), 'head': 10}; bare = {**low, 'open': True, 'lean': 6, 'head': 8}
    shake = [{**stop, 'blade': 24 + (i % 2) * 3, 'arm': (26 + (i % 2), 16), 'phase': i * .8} for i in range(10)]
    return rows_for(st, [('idle', breathe(idle, 8, .9, 2)), ('stop', keys([idle, raise_, stop], 6) + shake), ('unmask', keys([stop, low, hand, hand], 9) + keys([away, bare], 5)), ('bare', breathe(bare, 8, .6, 1))], size, foot)


def flowers(k):  # охапка цветов в руках
    c, s = k['c'], k['s']; h = mix(k['hand_f'], k['hand_b'], .5)
    if k['P'].get('cup') is False: return
    for i, d in enumerate((-34, -12, 10, 30)): e = ang(h, -90 + d, (6 + i % 2 * 1.6) * s); c.line(h, e, (76, 132, 74)); c.ellipse(e, 1.7 * s, 1.5 * s, PETALS[i % 3]); c.dot(e, (255, 246, 190), glow=False)


def pilgrim(style):  # стоит в очереди с цветами
    def fn():
        st = dict(style, front=[flowers]); idle = P(lean=7, arm=(62, -8), off=(66, 0), blade=0, bob=.7, wind=.3, back=(-3, 0), front=(3, 0))
        return rows_for(st, [('idle', breathe(idle, 8, .7, 0))]) + [r for r in peasant(style) if r[0] in ('rest', 'bow', 'run')]
    return fn


PILGRIM_M = farmer(((44, 58, 74), (104, 132, 156), (166, 194, 206)), 'band', sash=((96, 60, 40), (204, 140, 86)), hair=((28, 20, 26), (72, 52, 56), (130, 102, 98)), width=8.6, body=[])
PILGRIM_W = lady(((92, 52, 62), (206, 128, 130), (248, 190, 176)), ((78, 46, 60), (178, 108, 120), (230, 166, 164)), ((90, 80, 40), (214, 190, 110)), 'bare')
PILGRIM_O = farmer(((70, 60, 54), (156, 138, 116), (210, 192, 160)), 'old hat', sash=((60, 70, 50), (130, 146, 104)), hair=((100, 96, 108), (196, 192, 200), (240, 238, 244)), width=8.0, body=[])
WELL_GIRL = farmer(((70, 40, 66), (156, 92, 128), (216, 150, 172)), 'top', sash=((96, 74, 44), (222, 186, 110)), hair=((18, 10, 20), (56, 34, 52), (116, 80, 104)), scale=.68, width=7.4, leg=6.6, torso=7.6, body=[])


def well_girl():
    sit = P(lean=16, head=10, arm=(50, -10), off=(56, -4), blade=0, bob=7.8, back=(-6, 0), front=(8, 0)); hush = {**sit, 'arm': (34, -40), 'hush': True}; st = dict(WELL_GIRL, front=[hush_hand])
    return peasant(WELL_GIRL) + rows_for(st, [('hush', keys([sit, {**hush, 'hush': False}], 4) + [hush] * 4)])


# --- Бумажный город -----------------------------------------------------------------

NAMELESS = farmer(((88, 82, 100), (182, 174, 184), (236, 230, 228)), 'band', sash=((20, 18, 40), (56, 48, 84)), hair=((24, 20, 34), (62, 54, 78), (122, 110, 138)), width=7.0, body=[long_robe((150, 140, 156), None)], face=[brush_ear], rim=(210, 214, 255))
NAMELESS['mat']['robe'] = ramp((88, 82, 100), (182, 174, 184), (236, 230, 228)); NAMELESS['mat']['skin'] = ramp((132, 104, 108), (226, 196, 182), (250, 230, 214))


def blank_face(k):  # гладкий лист вместо лица: черт нет, только сгиб
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-.9, 3.6), pt(2.4, 3.9), pt(4.3, .6), pt(3.4, -3.6), pt(.4, -4.4), pt(-1.2, -1.2)], PAPER, base=2, folds=[(pt(1.6, 3.6), pt(2.2, -3.8), 0)])


def with_blank(style):  # знакомый человек, но без лица
    return dict(style, face=style['face'] + [blank_face], rim=(214, 226, 255), rim_power=.5)


def blank_head(k):  # голова самого листа: угол к углу, по краю подтёк туши
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-4.4, .4), pt(-.4, 6.2), pt(4.8, 1.0), pt(2.8, -4.8), pt(-2.4, -4.6)], PAPER, base=2, folds=[(pt(-.4, 6.2), pt(.6, -4.8), 0), (pt(-4.4, .4), pt(4.8, 1.0), 1)])
    for i, d in enumerate((-2.6, -.4, 1.8)): a = pt(d, -4.0); c.capsule(a, ang(a, 90, (2.6 + math.sin(k['P']['phase'] + i * 2) * 1.2) * s), .8 * s, .4 * s, INK)


def blank_sheets(k):  # тело — листы, сложенные друг на друга, между ними тушь
    c, s, P_ = k['c'], k['s'], k['P']; a, b, f, w = k['chest'], k['hip'], k['side'], k['w']
    for i in range(5):
        q = mix(a, b, .1 + i * .24); d = (i % 2 * 2 - 1) * (1.2 + math.sin(P_['phase'] + i) * .5) * s
        c.poly([ang(ang(q, f, -w * .62), 0, d), ang(ang(q, f, w * .6), 0, d), ang(ang(q, 90, 4.0 * s), f, w * .74), ang(ang(q, 90, 3.4 * s), f, -w * .8)], PAPER, base=2 if i % 2 else 1, folds=[(ang(q, f, -w * .5), ang(ang(q, 90, 3 * s), f, w * .5), 0)])
        c.line(ang(q, f, -w * .5), ang(q, f, w * .46), (70, 60, 110))


BLANK = dict(GUEST_P, scale=1.16, width=9.4, body=[blank_sheets], face=[blank_head], rim=(206, 214, 255), rim_power=.6)


def strings(k):  # струны звенят кольцами
    if not k['P'].get('ring'): return
    c, q = k['c'], mix(k['hand_f'], k['hand_b'], .5); r = k['P']['ring'] * k['s']
    for i in range(18): c.dot(ang(q, i * 20, r), (186, 208, 255))


def blank_page():
    """Чистый лист: стоит сложенным листом, а бьёт в облике тех, кого Рэй вернул."""
    size, foot = (144, 88), (72, 87); out = []; sm, orn, brd, yuk = with_blank(SMITH), with_blank(ORIN), with_blank(dict(BARD, front=[biwa, strings])), with_blank(YUKARI)
    idle = P(lean=5, arm=(92, 70), off=(104, 84), blade=0, bob=1, wind=.8, back=(-4, 0), front=(4, 0)); claw = lambda **k: P(blade=0, **k)
    out += rows_for(BLANK, [('idle', breathe(idle, 8, 1.4, 0)), ('walk', walk_of(P(lean=12, head=4, arm=(86, 60), off=(98, 70), blade=0, bob=1.2, wind=2), 12, 6, 3.6, 12)),
      ('swap', strike(idle, claw(lean=-6, arm=(-30, -60), off=(-150, -120), bob=.4, wind=3, **WIDE), claw(lean=0, arm=(-70, -80), off=(-110, -100), bob=-1, wind=6, **WIDE), claw(lean=6, arm=(60, 30), off=(70, 40), bob=1, wind=2, **STEP))),
      ('roar', [claw(lean=-12 - i % 2 * 3, head=-10, arm=(-20, -50), off=(-160, -130), bob=.2, wind=6 + i % 2, phase=i * 1.7, **WIDE) for i in range(4)]),
      ('hurt', breathe(claw(lean=30, head=20, arm=(96, 96), off=(70, 60), bob=5, wind=.6, **WIDE), 8, 1.2, 1)),
      ('stagger', keys([claw(lean=-26, head=18, arm=(130, 100), off=(10, -30), bob=2, wind=-3, **STEP), claw(lean=-14, head=18, arm=(110, 90), off=(60, 40), bob=4, back=(-10, 0), front=(5, 0))], 3)),
      ('death', fall_down(claw(lean=-20, arm=(120, 90), bob=2, **STEP)))], size, foot)
    for name, st, pose in (('smith', sm, P(lean=12, arm=(84, 60), off=(100, 60), blade=70, bob=1.2, back=(-5, 0), front=(5, 0))), ('o_rin', orn, P(lean=5, arm=(74, -8), off=(80, 4), blade=0, bob=.6, wind=.6, back=(-3, 0), front=(3, 0))),
                           ('bard', brd, P(lean=8, arm=(50, -6), off=(80, 20), blade=0, bob=1, wind=.6, back=(-4, 0), front=(4, 0))), ('yukari', yuk, P(lean=8, arm=(66, 20), off=(118, 60), blade=30, bob=1.6, wind=1.4, **STEP))):
        out += rows_for(st, [('idle_' + name, breathe(pose, 8, .9, 1)), ('walk_' + name, walk_of({**pose, 'lean': pose['lean'] + 6, 'wind': 2}, 12, 5.5, 3, 10))], size, foot)
    si = P(lean=12, arm=(84, 60), off=(100, 60), blade=70, bob=1.2, back=(-5, 0), front=(5, 0))
    out += rows_for(sm, [('slam', strike(si, P(lean=-16, arm=(-116, -104), off=(-90, -100), blade=-146, bob=1, head=10, **WIDE), P(lean=38, arm=(32, 28), off=(40, 36), blade=34, bob=6, wind=4, head=-12, **WIDE), P(lean=32, arm=(50, 40), off=(56, 46), blade=50, bob=5, wind=1, **WIDE)))], size, foot)
    oi = P(lean=5, arm=(74, -8), off=(80, 4), blade=0, bob=.6, wind=.6)
    out += rows_for(orn, [('throw', strike(oi, P(lean=-14, arm=(-130, -150), off=(60, 20), blade=0, bob=1, wind=1, **STEP), P(lean=20, arm=(-10, 0), off=(110, 90), blade=0, bob=1.6, wind=4, head=-8, **WIDE), P(lean=14, arm=(50, 40), off=(96, 70), blade=0, bob=1, wind=1.6, **STEP)))], size, foot)
    bi = P(lean=8, arm=(50, -6), off=(80, 20), blade=0, bob=1)
    out += rows_for(brd, [('song', strike(bi, P(lean=-8, arm=(-40, -70), off=(80, 20), blade=0, bob=.6, head=-8, wind=1, ring=4, **STEP), P(lean=14, arm=(70, 30), off=(80, 20), blade=0, bob=2, head=12, wind=5, ring=15, **WIDE), P(lean=10, arm=(56, 0), off=(80, 20), blade=0, bob=1.4, wind=2, ring=22, **STEP)))], size, foot)
    yi = P(lean=8, arm=(66, 20), off=(118, 60), blade=30, bob=1.6, wind=1.4, **STEP)
    out += rows_for(yuk, [('slash', strike(yi, P(lean=-12, arm=(-130, -150), blade=-170, two=True, bob=1.4, wind=1, **STEP), P(lean=28, arm=(16, 10), blade=14, two=True, bob=4, wind=6, head=-10, **WIDE), P(lean=22, arm=(70, 80), blade=84, two=True, bob=3.4, wind=2, **WIDE))),
      ('slash_up', strike(P(lean=22, arm=(70, 80), blade=84, two=True, bob=3.4, **WIDE), P(lean=26, arm=(120, 130), blade=140, two=True, bob=4, wind=1, **WIDE), P(lean=0, arm=(-30, -40), blade=-36, two=True, bob=.6, wind=6, **WIDE), P(lean=-6, arm=(-80, -96), blade=-104, two=True, bob=.4, wind=2, **STEP)))], size, foot)
    return out


def paper_tiger():
    """Тигр-оригами: широкие сгибы вместо мышц, полосы — строчки туши."""
    W2, H2, GY = 112, 72, 71; SH = ramp((118, 108, 122), (202, 192, 190), (244, 238, 228)); DK = ramp((92, 84, 104), (164, 154, 164), (214, 204, 206))
    def beast(x=0.0, y=0.0, tilt=0.0, head=0.0, legs=(0, 0, 0, 0), tail=0.0, jaw=0.0, flat=0.0):
        c = Canvas(W2, H2); o = (54 + x, GY - 25 + y + flat * 16); pt = lambda a, b: ang(ang(o, tilt, a), tilt - 90, b * (1 - flat * .5))
        def leg(a, d, mat, sh):
            hip = pt(a, -2); knee = ang(hip, 90 + d * .6, 11); foot = ang(knee, 90 + d - (8 if a < 0 else -4), 13); foot = (foot[0], min(foot[1], GY - 1.0))
            c.poly([ang(hip, 0, -6), ang(hip, 0, 6), ang(knee, 0, 3), ang(foot, 0, 5), ang(foot, 180, 2.4), ang(knee, 180, 3.4)], mat, base=sh, folds=[(hip, foot, 0)])
        leg(-17, legs[0], DK, 0); leg(17, legs[1], DK, 0)
        t0 = pt(-25, 6); t1 = ang(t0, 205 + tail, 14); t2 = ang(t1, 250 + tail * 1.6, 12); c.poly([ang(t0, 90, 3), ang(t0, -90, 3), t1], SH, base=1); c.poly([ang(t1, 40, 3), ang(t1, 220, 3), t2], PAPER, base=2); c.line(mix(t0, t1, .5), mix(t0, t1, .8), (60, 50, 90), width=2)
        c.poly([pt(-27, 5), pt(-12, 13), pt(6, 10), pt(-6, -8), pt(-22, -7)], PAPER, base=1, folds=[(pt(-12, 13), pt(-22, -7), 0)]); c.poly([pt(-12, 13), pt(20, 15), pt(27, 3), pt(14, -9), pt(-6, -8)], PAPER, base=2, folds=[(pt(4, 12), pt(14, -9), 1), (pt(-12, 13), pt(-6, -8), 0)])
        for a in (-19, -12, -4, 4, 11): c.poly([pt(a, 11.5), pt(a + 3, 11.8), pt(a + .4, 1.5)], INK, base=1)
        leg(-14, legs[2], PAPER, 2); leg(20, legs[3], PAPER, 2)
        h = ang(pt(27, 10), tilt + head, 5); q = lambda a, b: ang(ang(h, tilt + head, a), tilt + head - 90, b)
        c.poly([q(-7, 8), q(-9, 14), q(-2, 9)], SH, base=1); c.poly([q(1, 8.4), q(2, 15), q(6, 7)], PAPER, base=2)
        c.poly([q(0, -5 - jaw * .4), q(12, -4 - jaw), q(6, -8 - jaw)], SH, base=1)
        c.poly([q(-9, 2), q(-5, 9), q(6, 8.4), q(15, 0), q(10, -5), q(-3, -6)], PAPER, base=2, folds=[(q(6, 8.4), q(-3, -6), 0), (q(6, 8.4), q(10, -5), 1)])
        if jaw > 2: c.line(q(3, -5.4), q(11, -5.4), (30, 22, 50), width=2)
        c.line(q(5.4, 3.2), q(9, 2.0), (226, 62, 62), width=2, glow=True); c.line(q(-4, 7), q(-2, 2), (60, 50, 90), width=2); c.line(q(0, 8), q(1, 4), (60, 50, 90), width=2); c.dot(q(14, -.4), (60, 50, 90), glow=False)
        return c.finish((214, 226, 255), .5)
    sn = lambda i, n, f=0.0: math.sin(i / n * 2 * math.pi + f); out = []
    out.append(('idle', [beast(y=sn(i, 8) * .8, head=sn(i, 8, 1) * 3, tail=sn(i, 8) * 14, legs=(4, -4, -4, 4)) for i in range(8)]))
    out.append(('walk', [beast(y=abs(sn(i, 12)) * -1.6, head=sn(i, 12) * 3, tail=sn(i, 12) * 18, legs=(sn(i, 12) * 30, sn(i, 12, 3.14) * 30, sn(i, 12, 3.6) * 30, sn(i, 12, .4) * 30)) for i in range(12)]))
    low = dict(y=8, tilt=-6, head=8, legs=(34, -36, 30, -34), jaw=1); fly = dict(y=-10, tilt=-10, head=6, legs=(54, -58, 60, -66), jaw=7, tail=-20); land = dict(y=5, tilt=12, head=-10, legs=(20, -26, 14, -30), jaw=3)
    out.append(('pounce', [beast(**{**low, 'y': 3 + i * 1.8, 'tail': i * 8}) for i in range(4)] + [beast(**{**fly, 'y': -6 - i * 1.5, 'tilt': -14 + i * 6}) for i in range(4)] + [beast(**{**land, 'y': 6 - i * 1.6, 'tilt': 12 - i * 3}) for i in range(4)]))
    rear = dict(y=-3, tilt=-28, head=6, legs=(4, -60, 0, -84), jaw=3); swipe = dict(y=3, tilt=8, head=-4, legs=(12, -20, 8, -46), jaw=6)
    out.append(('claw', [beast(**{**rear, 'tilt': -8 - i * 7}) for i in range(4)] + [beast(**{**swipe, 'x': i * 1.0}) for i in range(4)] + [beast(**{**swipe, 'tilt': 8 - i * 2, 'jaw': 2}) for i in range(4)]))
    out.append(('stagger', [beast(y=2, tilt=-16, head=-24, legs=(20, 20, 24, 26), x=-3), beast(y=4, tilt=-10, head=-20, legs=(16, 14, 18, 20), x=-2), beast(y=3, tilt=-4, head=-8, legs=(8, 4, 8, 8))]))
    out.append(('death', [beast(y=min(i * 2.0, 8), tilt=-10 + i * 2, head=-20 - i * 4, legs=(30 + i * 7, -30 - i * 7, 34 + i * 7, -34 - i * 7), flat=i / 7) for i in range(8)]))
    return out


# --- Колодец имён и та ночь ------------------------------------------------------------

SOOT = ramp((58, 52, 74), (132, 124, 142), (206, 198, 206)); SMEAR = ramp((14, 11, 26), (42, 36, 66), (104, 94, 150))


def paper_scraps(k):  # по краям тела отстают листки, по бумаге течёт тушь
    c, s = k['c'], k['s']; f = k['side']; w = k['w']; ph = k['P']['phase']
    for i, t in enumerate((.08, .4, .74)):
        q = mix(k['chest'], k['hip'], t); d = -1 if i % 2 else 1; e = ang(q, f, d * w * .62); r = (4.4 + math.sin(ph + i * 2)) * s
        c.poly([ang(e, 90, 2.6 * s), ang(e, -90, 2.2 * s), ang(ang(e, f, d * r), -60 + i * 40, 2 * s)], PAPER, base=2, folds=[(e, ang(e, f, d * r), 0)])
    q = mix(k['chest'], k['hip'], .3); c.line(ang(q, f, -w * .3), ang(ang(q, f, w * .2), 90, 7 * s), (24, 18, 40), width=max(1, round(s))); c.line(ang(q, f, w * .1), ang(ang(q, f, w * .3), 90, 5 * s), (150, 30, 44))


LAST_EXECUTIONER = {**EXECUTIONER, 'mat': dict(EXECUTIONER['mat'], torso=SOOT, skirt=ramp((46, 40, 62), (106, 98, 120), (176, 168, 182)), sleeve=SOOT, leg=SMEAR, shin=SMEAR, boot=SMEAR, wrap=PAPER, plate=PAPER, trim=PAPER, skin=PAPER, mask=ramp((170, 160, 160), (244, 238, 228), (255, 255, 250))),
    'behind': [cape(ramp((30, 24, 46), (76, 68, 98), (140, 130, 158)), 17, 1.0, torn=2.0), scarf(ramp((60, 8, 20), (160, 26, 42), (226, 74, 74)), 18)], 'body': [paper_scraps], 'rim': (255, 236, 206), 'rim_power': .5}


def open_face(k):  # Юкари без маски: она оставила её на подушке
    c, s, h, u, f, m = k['c'], k['s'], k['head'], k['up'], k['side'], k['m']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    ribbon(c, pt(-2.8, 3.4), 17 * s, 6, 146 - k['P']['wind'] * 9, 18, k['P']['phase'] + 1, 2.1 * s, .6 * s, m['hair'], droop=46)
    c.poly([pt(-.6, 3.0), pt(3.4, 2.6), pt(4.0, -.2), pt(3.0, -3.8), pt(.6, -4.0), pt(-.8, -1)], ramp((168, 120, 112), (246, 212, 194), (255, 238, 226)), base=2)
    c.ellipse(pt(-1.4, 1.6), 3.4 * s, 3.4 * s, m['hair']); c.capsule(pt(-1.0, 4.0), pt(3.0, 3.2), 1.4 * s, 1.0 * s, m['hair']); c.line(pt(-3.6, 3.4), pt(-1.8, 5.2), (196, 44, 56), width=max(1, round(s)))
    c.line(pt(1.8, .4), pt(3.3, .2), (60, 34, 46)); c.dot(pt(2.8, -.4), (70, 40, 50), glow=False); c.line(pt(2.4, -1.4), pt(2.2, -2.4), (196, 104, 104))


YUKARI_OPEN = {**YUKARI, 'face': [open_face]}


def name_face(k):  # вместо лица табличка с именем, имя светится
    c, s, h, u, f = k['c'], k['s'], k['head'], k['up'], k['side']; pt = lambda a, b: ang(ang(h, f, a * s), u, b * s)
    c.poly([pt(-3.4, 1.0), pt(-2.6, 5.6), pt(3.8, 5.2), pt(4.2, -4.0), pt(-2.0, -4.2)], SOOT, base=2, folds=[(pt(.4, 5.4), pt(1.0, -4.0), 0)])
    for a, b in ((2.0, 3.4), (2.0, 1.2), (2.0, -1.2)): c.line(pt(a - 1.2, b), pt(a + 1.2, b - .3), (255, 196, 110), glow=True)
    c.line(pt(2.0, 4.0), pt(2.1, -2.8), (255, 176, 90), glow=True)


SHADE_NAME = dict(GUEST_P, scale=1.08, mat={n: SMEAR for n in GUEST_P['mat']} | dict(skin=SOOT, wrap=SOOT, trim=SOOT, sash=ramp((120, 70, 30), (226, 150, 76), (255, 214, 150))), body=[paper_scraps], face=[name_face],
    weapon=lambda k: None if k['P'].get('empty') else katana(18, (236, 226, 214), (190, 150, 110), guard=(80, 60, 60))(k), rim=(255, 206, 140), rim_power=.5)


def name_shade():
    """Тень имени: бьёт тем, чем бился человек, — мечом, молотом сверху или выпадом."""
    idle = P(lean=6, head=8, arm=(74, 34), off=(104, 70), blade=60, bob=1, wind=.8, **STEP)
    return rows_for(SHADE_NAME, [('idle', breathe(idle, 8, 1.1, 1)), ('walk', walk_of(P(lean=14, head=4, arm=(84, 60), off=(94, 60), blade=78, bob=1.2, wind=1.8), 12, 6.4, 3.8, 14)),
      ('cut', strike(idle, P(lean=-10, arm=(-120, -90), blade=-146, two=True, bob=1.4, wind=1, **STEP), P(lean=26, arm=(16, 12), blade=20, two=True, bob=3, wind=5, head=-10, **WIDE), P(lean=22, arm=(60, 70), blade=80, two=True, bob=3, wind=2, **WIDE))),
      ('smash', strike(idle, P(lean=-18, arm=(-106, -98), blade=-172, two=True, bob=1, wind=1, head=10, back=(-9, 0), front=(7, 0)), P(lean=38, arm=(30, 24), blade=34, two=True, bob=6, wind=6, head=-18, **WIDE), P(lean=34, arm=(54, 50), blade=54, two=True, bob=6, wind=2, head=-10, **WIDE))),
      ('thrust', strike(idle, P(lean=2, arm=(168, 12), off=(20, 0), blade=0, bob=4, wind=1, **WIDE), P(lean=36, arm=(2, 0), off=(160, 190), blade=0, bob=5, wind=6, head=-22, back=(-16, 0), front=(11, 0)), P(lean=24, arm=(20, 8), blade=6, bob=4, wind=2, back=(-12, 0), front=(9, 0)))),
      ('bow', keys([{**idle, 'empty': True}, P(lean=6, head=6, arm=(88, 82), off=(92, 86), blade=0, bob=.4, wind=.4, empty=True), P(lean=44, head=24, arm=(96, 100), off=(98, 102), blade=0, bob=1.2, wind=.4, empty=True), P(lean=40, head=22, arm=(96, 100), off=(98, 102), blade=0, bob=1.2, wind=.4, empty=True)], 12)),
      ('stagger', STAGGER()), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=2, **STEP)))])


def great_brush(k):  # кисть в рост человека, с волоса капает тушь
    if k['P'].get('empty'): return
    c, s, h = k['c'], k['s'], k['hand_f']; a = k['P']['blade']; base = ang(h, a, -15 * s); neck = ang(h, a, 15 * s); tip = ang(h, a, 27 * s); ph = k['P']['phase']
    c.capsule(base, neck, 1.3 * s, 1.5 * s, ramp((70, 34, 30), (158, 88, 62), (230, 164, 116))); c.line(ang(base, a, 1 * s), ang(base, a, 4 * s), (226, 70, 74), width=max(1, round(s)))
    c.capsule(ang(neck, a, -1 * s), ang(neck, a, 2 * s), 2.1 * s, 2.3 * s, ramp((96, 66, 34), (214, 166, 86), (255, 228, 150)))
    c.poly([ang(ang(neck, a, 1.6 * s), a + 90, 2.6 * s), ang(mix(neck, tip, .5), a + 90, 3.2 * s), tip, ang(mix(neck, tip, .5), a - 90, 3.2 * s), ang(ang(neck, a, 1.6 * s), a - 90, 2.6 * s)], INK, base=1, folds=[(ang(neck, a, 2 * s), tip, 2)])
    for i in range(3): q = mix(neck, tip, .5 + i * .24); c.capsule(q, ang(q, 90, (2.5 + math.sin(ph * 1.3 + i * 2) * 1.6) * s), .7 * s, .35 * s, INK, sep=False)


SCRIBE_BOSS = dict(SCRIBE, scale=1.24, weapon=great_brush, rim=(206, 200, 255), rim_power=.5)


def scribe_boss():
    """Писарь Содзю: не воин, он пишет по воздуху, и написанное бьёт."""
    size, foot = (144, 96), (72, 95)
    idle = P(lean=8, head=6, arm=(66, 30), off=(96, 60), blade=-62, bob=1, wind=.6, back=(-4, 0), front=(4, 0))
    return rows_for(SCRIBE_BOSS, [('idle', breathe(idle, 8, .9, 2)), ('walk', walk_of(P(lean=12, head=4, arm=(70, 40), off=(92, 60), blade=-54, bob=1, wind=1.4), 12, 5, 3, 10)),
      ('stroke', strike(idle, P(lean=-12, arm=(-130, -160), blade=-176, two=True, bob=1.4, wind=1, head=8, **STEP), P(lean=26, arm=(14, 8), blade=10, two=True, bob=3.6, wind=5, head=-10, **WIDE), P(lean=22, arm=(64, 74), blade=78, two=True, bob=3.4, wind=2, **WIDE))),
      ('stroke_up', strike(P(lean=22, arm=(64, 74), blade=78, two=True, bob=3.4, **WIDE), P(lean=26, arm=(112, 118), blade=130, two=True, bob=4, wind=1, **WIDE), P(lean=2, arm=(-32, -44), blade=-44, two=True, bob=.6, wind=5, **WIDE), P(lean=-4, arm=(-76, -90), blade=-98, two=True, bob=.4, wind=2, **STEP))),
      ('write', strike(idle, P(lean=-8, arm=(-70, -96), off=(60, 20), blade=-110, bob=.6, wind=1, head=-10, **STEP), P(lean=12, arm=(-16, -4), off=(-30, -50), blade=-10, bob=1.4, wind=3, head=-8, **WIDE), P(lean=8, arm=(30, 20), off=(70, 40), blade=26, bob=1.2, wind=1.4, **STEP))),
      ('plant', strike(idle, P(lean=-16, arm=(-100, -92), blade=-80, two=True, bob=.4, wind=1, head=-12, **WIDE), P(lean=26, arm=(70, 74), blade=84, two=True, bob=5, wind=5, head=-10, **WIDE), P(lean=24, arm=(74, 76), blade=86, two=True, bob=5, wind=1, **WIDE))),
      ('erase', strike(idle, P(lean=-14, arm=(-158, 176), off=(-30, -50), blade=170, bob=1, wind=1.6, head=-8, **WIDE), P(lean=14, arm=(-20, -12), off=(40, 10), blade=-10, bob=1.6, wind=6, head=-8, **WIDE), P(lean=10, arm=(10, 4), off=(80, 50), blade=4, bob=1.4, wind=2, **STEP))),
      ('roar', [P(lean=-10 - i % 2 * 3, head=-8, arm=(-60, -80), off=(-120, -100), blade=-90, bob=.4, wind=4 + i % 2, phase=i * 1.7, **WIDE) for i in range(4)]),
      ('stagger', STAGGER()), ('kneel', breathe(P(lean=26, head=22, arm=(84, 80), off=(92, 86), blade=0, bob=8, wind=.4, empty=True, back=(-10, 0), front=(6, 0)), 8, .6, 0)),
      ('shield', breathe(P(lean=-4, head=-10, arm=(150, 176), off=(20, -10), blade=0, bob=.6, wind=2.4, empty=True, **WIDE), 8, .8, 0)),
      ('last', breathe(P(lean=20, head=16, arm=(52, 20), off=(80, 50), blade=40, bob=3, wind=.4, **STEP), 8, .5, 3)), ('death', fall_down(P(lean=-20, arm=(120, 90), blade=110, bob=2, **STEP)))], size, foot)


YOUNG_SCRIBE = farmer(((36, 52, 84), (84, 112, 160), (146, 176, 214)), 'top', sash=((90, 84, 100), (190, 184, 196)), hair=((18, 14, 26), (48, 42, 64), (96, 90, 120)), width=8.0, body=[], front=[ink_hands])


def paper_knife(k):
    if k['P'].get('knife'): c, s, h = k['c'], k['s'], k['hand_f']; c.line(h, ang(h, k['P']['blade'], 7 * s), (236, 240, 250), width=2); c.line(h, ang(h, k['P']['blade'], -2 * s), (110, 70, 50), width=2)


def young_scribe():  # видит всё из дверей, берёт нож и вырезает строку
    st = dict(YOUNG_SCRIBE, weapon=paper_knife); look = P(lean=4, head=2, arm=(84, 78), off=(90, 84), blade=0, bob=.5, wind=.3); scroll = P(lean=18, head=18, arm=(56, 20), off=(60, 10), blade=60, bob=1.6, knife=True, wind=.3, back=(-4, 0), front=(4, 0))
    return peasant(YOUNG_SCRIBE) + rows_for(st, [('cut', keys([look, scroll, scroll, {**scroll, 'arm': (72, 50), 'blade': 84}], 12))])


def rei_masked():
    """Рэй в ту ночь: маска палача, меч в ножнах, в конце — палец у губ."""
    bare = lambda k: None if k['P'].get('sheathed') else katana(18, (255, 226, 220), (206, 40, 48), guard=(70, 60, 66))(k); st = {**EXECUTIONER, 'scale': 1.0, 'front': EXECUTIONER['front'] + [hush_hand], 'weapon': bare}
    calm = {**P(back=(-3, 0), front=(4, 0), lean=3, arm=(84, 74), off=(94, 84), blade=0, bob=.5, wind=.4), 'sheathed': True}; rows = []
    for n, poses in rei_poses() + swim_row():
        if n == 'idle': poses = breathe(calm)
        elif n == 'run': poses = walk_of(P(lean=8, arm=(88, 76), off=(94, 80), blade=0, bob=1, wind=1.4), 12, 8, 4.4, 20)
        if n in ('idle', 'run', 'jump', 'fall', 'land', 'dodge'): poses = [{**q, 'sheathed': True} for q in poses]
        rows.append((n, poses))
    up = P(lean=-10, arm=(-104, -96), blade=-150, two=True, bob=1, wind=.6, **STEP); hush = {**calm, 'arm': (34, -40), 'head': -2}
    return rows_for(st, rows + [('raised', keys([calm | {'sheathed': False, 'blade': 60}, up, up], 10)), ('hush', keys([up, {**calm, 'sheathed': False, 'blade': 96}, calm, hush], 14) + [{**hush, 'hush': True}] * 4)])


SHEETS = (('last_executioner', lambda: executioner(LAST_EXECUTIONER), 128, 80), ('yukari_open', lambda: yukari(YUKARI_OPEN), 128, 80), ('name_shade', name_shade, W, H), ('scribe_boss', scribe_boss, 144, 96), ('young_scribe', young_scribe, W, H), ('rei_masked', rei_masked, W, H),
    ('nameless', lambda: peasant(NAMELESS), W, H), ('blank_page', blank_page, 144, 88), ('paper_tiger', paper_tiger, 112, 72),
    ('o_sei', osei, 192, 112), ('paper_guest', paper_guest, W, H), ('paper_crane', paper_crane, 80, 80), ('echo_hush', echo_hush, 96, 80), ('mask_truth', mask_truth, 128, 80),
    ('pilgrim_man', pilgrim(PILGRIM_M), W, H), ('pilgrim_woman', pilgrim(PILGRIM_W), W, H), ('pilgrim_old', pilgrim(PILGRIM_O), W, H), ('well_girl', well_girl, W, H),
    ('rei_kanabo', rei_kanabo, 144, 96), ('hayao', hayao, 144, 96), ('avenger', avenger, W, H), ('miharu', tea_lady(MIHARU), W, H), ('sayo', tea_lady(SAYO), W, H), ('kiku', lambda: peasant(KIKU), W, H), ('boy', lambda: peasant(BOY), W, H),
    ('tami_son', lambda: peasant(TAMI_SON), W, H), ('fisher', lambda: peasant(FISHER), W, H), ('trader', lambda: peasant(TRADER), W, H), ('yukari_bare', yukari_eats, W, H), ('dog', dog, 64, 48),
    ('rei_fans', rei_fans, W, H), ('rei_bow', rei_bow, 128, 96), ('scribe', lambda: peasant(SCRIBE), W, H), ('bard', bard, W, H), ('teru', lambda: peasant(TERU), W, H), ('warden', warden, 112, 80), ('ink_hound', hound, 208, 112),
    ('rei_claws', rei_claws, W, H), ('drowned', drowned, 112, 64), ('harpooner', harpooner, 112, 80), ('drowned_captain', captain, 240, 144), ('ferryman', lambda: ferry_rows(FERRYMAN), 96, 80), ('tami', lambda: peasant(TAMI), W, H),
    ('rei_naginata', rei_naginata, 192, 112), ('mask', yukari, 128, 80), ('scarecrow', scarecrow, 96, 80), ('reaper', reaper, 112, 64), ('villager', lambda: peasant(VILLAGER), W, H), ('headman', lambda: peasant(HEADMAN), W, H), ('old_man', lambda: peasant(OLD_MAN), W, H), ('miller', lambda: peasant(MILLER), W, H), ('harvest_mother', mother, 240, 144),
    ('rei', rei, W, H), ('rei_umbrella', rei_umbrella, 128, 80), ('o_rin', orin, W, H), ('smith', smith, W, H), ('guest_man', lambda: guest(GUEST_M), W, H), ('guest_woman', lambda: guest(GUEST_F), W, H), ('drummer', drummer, W, H), ('festival_host', host, 208, 128), ('rei_twin', rei_twin, W, H), ('rei_nodachi', rei_nodachi, 160, 112), ('rei_kusarigama', rei_kusarigama, W, H), ('fallen_warrior', warrior, W, H), ('duelist', duelist, W, H), ('echo_hunter', hunter, W, H), ('fallen_guardian', guardian, GW, GH), ('training_dummy', dummy, W, H),
    ('faceless_spearman', spearman, 176, 64), ('voice_spirit', spirit, 64, 64), ('blind_master', master, 144, 80), ('master_before', teacher, 144, 80),
    ('lamplighter', lamplighter, 144, 80), ('roof_shade', shade, W, H), ('red_widow', widow, 176, 112),
    ('cursed_miner', miner, 144, 80), ('cursed_miner_bare', lambda: miner(MINER_BARE), 144, 80), ('crystal_lens', lens, 64, 64),
    ('iron_monk', monk, MW, MH), ('iron_monk_cracked', lambda: monk(MONK_CRACKED), MW, MH),
    ('mirror_ronin', ronin, 128, 80), ('executioner', executioner, 128, 80), ('frozen_novice', novice, 112, 80), ('snow_raven', raven, 80, 80),
    ('shadow_guard', shadow_guard, 160, 96), ('palace_archer', archer, 112, 80), ('shadow_emperor', emperor, 208, 128),
    ('brother_ember', lambda: guardian(BROTHER_EMBER), GW, GH), ('brother_frost', lambda: guardian(BROTHER_FROST), GW, GH), ('jailer', lambda: monk(JAILER), MW, MH), ('seal_keeper', lambda: emperor(KEEPER), 208, 128))

FINE = 'assets/characters_fine/'  # те же бойцы вдвое подробнее, см. scripts/ui/fine_art.gd


def make_sheet(job):
    entry, zoom = job; name, make, w, h = SHEETS[entry]; Canvas.zoom = zoom; rows = make()
    if zoom == 1: return name, zoom, dict(w=w, h=h, rows=save_sheet(OUT + name + '.png', rows, w, h))
    cells = save_packed(FINE + name + '.png', rows, zoom)
    body = ',\n'.join('&"%s": PackedInt32Array(%s)' % (k, ', '.join(map(str, v))) for k, v in cells.items())
    open(FINE + name + '.tres', 'w').write(f'''[gd_resource type="Resource" script_class="FineSheet" format=3]

[ext_resource type="Script" path="res://scripts/ui/fine_sheet.gd" id="1"]
[ext_resource type="Texture2D" path="res://{FINE}{name}.png" id="2"]

[resource]
script = ExtResource("1")
texture = ExtResource("2")
zoom = {zoom}
frame_size = Vector2i({w}, {h})
cells = Dictionary[StringName, PackedInt32Array]({{
{body}
}})
''')
    return name, zoom, None


if __name__ == '__main__':  # python3 tools/art/characters.py [имя ...] — только эти бойцы, обычные и подробные
    from multiprocessing import Pool
    os.makedirs(OUT, exist_ok=True); os.makedirs(FINE, exist_ok=True); META.update(json.load(open('tools/art/frames.json')))
    names = [a for a in sys.argv[1:] if not a.startswith('--')]; zooms = [2] if '--fine' in sys.argv else [1, 2]
    jobs = [(i, z) for z in zooms for i, e in enumerate(SHEETS) if not names or e[0] in names]
    with Pool() as pool:
        for name, zoom, meta in pool.imap_unordered(make_sheet, jobs, 1):
            if meta: META[name] = meta
    json.dump(META, open('tools/art/frames.json', 'w'), indent=1)
