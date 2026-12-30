"""Портреты для разговоров. Те же бойцы, что и в игре, только близко: python3 tools/art/portraits.py"""
import math, os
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


SKIN = ramp((158, 108, 104), (238, 200, 180), (255, 234, 218)); INK = (46, 26, 40)


def orin(c):
    m = ch.ORIN['mat']; hair = m['hair']
    c.ellipse((42, 34), 24, 26, hair); c.ellipse((41, 10), 14, 9, hair)
    c.poly([(6, 88), (10, 72), (30, 62), (56, 62), (76, 72), (82, 88)], m['torso'], base=2, round_=8); c.poly([(35, 50), (52, 50), (54, 68), (44, 80), (33, 68)], SKIN, base=1)
    for a, b in (((30, 61), (45, 86)), ((57, 61), (43, 86))): c.capsule(a, b, 3.4, 3.4, m['trim'])
    c.capsule((26, 63), (41, 88), 1.8, 1.8, ch.CAMELLIA); c.capsule((61, 63), (47, 88), 1.8, 1.8, ch.CAMELLIA)
    c.poly([(28, 26), (62, 26), (63, 42), (57, 54), (47, 61), (37, 56), (29, 44)], SKIN, base=2, round_=7)
    c.poly([(24, 34), (28, 18), (46, 14), (62, 20), (66, 36), (61, 30), (52, 23), (40, 24), (31, 30), (28, 44)], hair, base=1, round_=5); c.capsule((24, 34), (26, 50), 3.4, 2.0, hair); c.capsule((66, 34), (65, 48), 2.4, 1.4, hair)
    for x in (38, 54):  # полуопущенные глаза
        c.line((x - 5, 39), (x, 41), INK, width=2); c.line((x, 41), (x + 5, 39), INK, width=2); c.rect(x - 2, 41, x + 2, 44, (92, 56, 70)); c.line((x - 4, 33), (x + 3, 32), (92, 60, 72))
    c.line((47, 45), (48, 49), SKIN[0]); c.line((43, 53), (47, 54), (196, 48, 62), width=2); c.line((47, 54), (51, 53), (196, 48, 62), width=2); c.rect(34, 46, 38, 48, (240, 172, 160)); c.rect(55, 46, 59, 48, (240, 172, 160))
    c.line((20, 6), (60, 18), (240, 200, 116), width=2); c.line((62, 19), (64, 28), (240, 200, 116)); c.spot(64, 29, 1.6, 1.6, (250, 110, 100))
    for d in range(5): x, y = ch.ang((28, 18), d * 72 - 90, 5); c.ellipse((x, y), 4.4, 4.2, ch.CAMELLIA)
    c.ellipse((28, 18), 2.4, 2.4, ramp((180, 120, 50), (255, 226, 130)))


def smith(c):
    m = ch.SMITH['mat']; hair = m['hair']; skin = ramp((92, 56, 48), (186, 126, 98), (232, 182, 146))
    c.ellipse((40, 34), 27, 27, hair); c.capsule((18, 40), (12, 62), 6, 3, hair); c.capsule((64, 40), (68, 60), 5, 3, hair)
    c.poly([(2, 88), (6, 70), (28, 60), (58, 60), (80, 70), (86, 88)], m['torso'], base=2, round_=8); c.poly([(26, 88), (30, 70), (56, 70), (60, 88)], m['apron'], base=1); c.line((30, 72), (18, 62), m['apron'][1], width=3); c.line((56, 72), (68, 62), m['apron'][1], width=3)
    c.poly([(26, 24), (62, 24), (64, 42), (58, 56), (44, 62), (32, 56), (26, 42)], skin, base=2, round_=8)
    c.poly([(20, 20), (66, 18), (67, 27), (20, 29)], ramp((110, 106, 120), (206, 202, 212), (246, 244, 250)), base=2); c.poly([(20, 20), (30, 8), (54, 7), (66, 18)], hair, base=2)
    for x in (37, 54):  # густые брови, усталые глаза
        c.capsule((x - 6, 35), (x + 5, 34), 2.2, 1.6, hair); c.line((x - 4, 40), (x + 4, 40), INK, width=2); c.rect(x - 1, 40, x + 1, 42, (60, 40, 40)); c.line((x - 4, 45), (x + 3, 46), skin[0])
    c.poly([(44, 38), (50, 38), (52, 48), (43, 48)], skin, base=2, round_=2); c.line((60, 38), (62, 48), (150, 74, 60), width=2)  # старый ожог
    c.poly([(28, 48), (40, 51), (47, 50), (54, 51), (63, 47), (61, 64), (52, 76), (46, 82), (38, 74), (30, 64)], hair, base=1, round_=6, folds=[((40, 56), (43, 78), 0), ((50, 55), (49, 76), 0), ((34, 54), (36, 68), 0)]); c.line((42, 55), (52, 55), (110, 60, 56), width=2)


def lamplighter(c):  # лица под шляпой не видно, только глаза-угольки
    m = ch.LAMP['mat']; c.poly([(6, 88), (10, 68), (30, 58), (56, 58), (76, 68), (82, 88)], m['torso'], base=1, round_=8); c.capsule((28, 60), (44, 86), 3, 3, m['trim']); c.capsule((60, 60), (46, 86), 3, 3, m['trim'])
    c.poly([(28, 32), (60, 32), (58, 54), (48, 62), (38, 60), (30, 52)], ramp((22, 14, 24), (52, 34, 44)), base=1, round_=6)
    for x in (39, 52): c.spot(x, 43, 3, 2, (255, 150, 70), glow=True); c.spot(x, 43, 1.4, 1, (255, 236, 170), glow=True)
    c.poly([(2, 38), (36, 6), (52, 6), (86, 38), (66, 34), (44, 32), (22, 34)], m['hat'], base=2, folds=[((44, 6), (x, 35), 0) for x in (14, 28, 44, 60, 74)])


def peasant(look, hat=False, beard=False, band=False, stern=False, tired=0):
    """Крестьянин анфас: шляпа, борода, повязка, суровые брови, усталость."""
    def fn(c):
        m = look['mat']; hair = m['hair']; beard_ = m['beard']; skin = ramp((104, 66, 56), (206, 152, 120), (242, 200, 164))
        c.ellipse((43, 36), 23, 25, hair); c.poly([(4, 88), (9, 72), (30, 61), (56, 61), (78, 72), (84, 88)], m['torso'], base=2, round_=8); c.poly([(35, 50), (52, 50), (54, 66), (44, 78), (33, 66)], skin, base=1)
        for a, b in (((30, 61), (45, 86)), ((57, 61), (43, 86))): c.capsule(a, b, 3.0, 3.0, m['torso'], shade=.3)
        c.poly([(26, 26), (62, 26), (63, 42), (57, 54), (46, 60), (35, 55), (27, 44)], skin, base=2, round_=8)
        if not hat: c.poly([(23, 34), (26, 16), (44, 9), (61, 16), (66, 34), (60, 26), (44, 23), (29, 27)], hair, base=1, round_=5)
        if look is ch.HEADMAN: c.ellipse((44, 7), 8, 6, hair); c.line((36, 11), (52, 11), (150, 60, 62), width=2)
        if band: c.poly([(23, 24), (65, 22), (66, 29), (23, 31)], ramp((120, 114, 118), (216, 210, 206), (250, 248, 244)), base=2)
        brow = beard_ if beard else hair; low = 3 if stern else -1
        for x, side in ((36, 1), (54, -1)):
            c.capsule((x - 5 * side, 35 - low * .4), (x + 5 * side, 35 + low), 1.7, 1.3, brow); c.line((x - 4, 40), (x + 4, 40), INK, width=2); c.rect(x - 1, 40, x + 1, 43 if not tired else 42, (58, 36, 40)); 
            if tired: c.line((x - 4, 46), (x + 3, 47), skin[0]); c.line((x - 8 * side, 38), (x - 10 * side, 36), skin[0])
        c.poly([(43, 38), (48, 38), (50, 48), (42, 48)], skin, base=2, round_=2)
        if beard: c.poly([(29, 47), (39, 50), (45, 49), (52, 50), (61, 47), (59, 62), (51, 76), (44, 84), (37, 74), (31, 62)], beard_, base=1, round_=6, folds=[((40, 54), (42, 80), 0), ((49, 54), (47, 78), 0)]); c.line((40, 54), (50, 54), (120, 66, 60), width=2)
        else: c.line((40, 53), (50, 53 if tired else 52), (140, 72, 64), width=2)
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
    c.poly([(26, 24), (62, 24), (64, 40), (58, 54), (44, 62), (31, 54), (25, 40)], skin, base=2, round_=8)
    c.poly([(23, 40), (43, 45), (65, 38), (62, 54), (45, 66), (28, 56)], M, base=2, round_=5); c.line((43, 46), (44, 63), M[0], width=1)
    for x, side in ((35, 1), (53, -1)): c.capsule((x - 6 * side, 30), (x + 5 * side, 33), 1.8, 1.4, hair); c.line((x - 4, 37), (x + 4, 37), INK, width=2)
    c.rect(34, 37, 36, 39, (70, 90, 130)); c.rect(52, 36, 55, 39, (120, 214, 255), glow=True)
    for a in ([(20, 36), (22, 14), (42, 6), (62, 13), (67, 34), (60, 22), (54, 30), (47, 20), (38, 31), (32, 21), (27, 34)],): c.poly(a, hair, base=1, round_=4)
    c.capsule((22, 68), (64, 67), 6.5, 6.5, scarf); c.capsule((62, 68), (84, 60), 5, 3, scarf); c.line((26, 66), (60, 65), scarf[-1], width=1)


def ferryman(c):  # глаза под шляпой светятся зеленью, лицо водой не тронуто
    peasant(ch.FERRYMAN, hat=True, beard=True, tired=1)(c)
    for x in (36, 54): c.line((x - 3, 41), (x + 3, 41), (150, 246, 226), width=2, glow=True)
    G = ramp((40, 110, 116), (150, 236, 224), (236, 255, 246)); c.line((79, 88), (74, 18), (116, 86, 64), width=4, sep=True); c.ellipse((73, 26), 6, 8, G); c.line((70, 26), (76, 26), (244, 255, 250), width=4, glow=True)


def tami(c):  # мать: седая, в платке, письмо в руках
    peasant(ch.TAMI, band=True, tired=1)(c)
    P = ramp((122, 112, 116), (222, 210, 188), (254, 248, 232)); c.poly([(26, 74), (56, 70), (59, 87), (29, 88)], P, base=2, folds=[((26, 74), (43, 82), 0), ((56, 70), (43, 82), 0)]); c.ellipse((43, 82), 3, 3, ramp((80, 16, 28), (196, 48, 58), (246, 118, 108)))


def scribe(c):  # писарь: добрый старик, кисть за ухом, пальцы в туши
    peasant(ch.SCRIBE, beard=True, tired=1)(c); W = ramp((60, 34, 40), (150, 96, 66), (214, 160, 108))
    c.capsule((62, 40), (80, 18), 1.6, 1.4, W); c.capsule((60, 43), (63, 38), 2.6, 1.2, ramp((10, 10, 22), (30, 28, 56))); c.line((29, 31), (39, 30), (232, 228, 240), width=2)
    S = ch.SCRIBE['mat']['skin']; c.capsule((20, 87), (27, 74), 5, 4, S)
    for i in range(3): c.capsule((26 + i * 4, 76 - i), (28 + i * 5, 68 - i), 2.0, 1.6, S); c.ellipse((28 + i * 5, 68 - i), 2.2, 2.6, ramp((8, 8, 20), (28, 26, 52)))


def bard(c):  # музыкантша без песни: веки опущены, у плеча гриф бивы
    peasant(ch.BARD, tired=1)(c); W = ramp((66, 32, 36), (160, 92, 60), (226, 160, 104)); c.capsule((70, 88), (80, 30), 3.4, 2.4, W); c.capsule((80, 30), (72, 20), 2.6, 1.8, W)
    for i in range(3): c.capsule((74 + i, 34 + i * 6), (83 + i, 32 + i * 6), 1.2, 1.2, W)
    c.line((40, 53), (50, 53), (206, 54, 70), width=2); D = ch.CAMELLIA; c.ellipse((25, 20), 5, 5, D); c.ellipse((25, 20), 1.6, 1.6, ramp((180, 130, 60), (250, 220, 130)))


def lady(look, kerchief=False, tired=0):  # женщина с убранными волосами и шпилькой
    def fn(c):
        peasant({**look, 'mat': dict(look['mat'], beard=look['mat']['hair'])}, tired=tired)(c); hair = look['mat']['hair']; skin = ramp((112, 72, 64), (220, 168, 138), (252, 216, 184))
        c.ellipse((44, 6), 11, 8, hair); c.line((28, 11), (60, 1), (240, 206, 120), width=2); c.ellipse((27, 11), 3, 3, ramp((110, 30, 40), (226, 96, 96), (255, 190, 170)))
        c.poly([(24, 30), (28, 14), (44, 8), (60, 14), (65, 32), (57, 24), (46, 20), (36, 25), (29, 40)], hair, base=1, round_=5, folds=[((44, 9), (34, 24), 3), ((46, 9), (58, 22), 3)])
        if kerchief: c.poly([(23, 22), (30, 9), (45, 4), (60, 9), (66, 22), (44, 14)], ramp((120, 124, 140), (214, 218, 226), (250, 250, 252)), base=2, round_=4)
        c.line((41, 53), (49, 53), (200, 72, 74), width=2); c.dot((31, 48), (232, 150, 128), glow=False); c.dot((58, 48), (232, 150, 128), glow=False)
    return fn


def saya(c):  # Саё видна как сквозь пар: лицо, которое почти забыто
    lady(ch.SAYO)(c)
    for i in range(3): c.line((14 + i * 5, 80 - i * 4), (18 + i * 5, 60 - i * 5), (220, 232, 250), glow=True)


def bare(c):  # Юкари без маски: шрам на щеке, маска на плече
    lady(ch.YUKARI, tired=0)(c); c.line((58, 42), (54, 53), (176, 92, 88), width=2); MASK_ = ramp((136, 128, 134), (230, 226, 224), (254, 252, 250))
    c.poly([(8, 60), (22, 56), (28, 66), (24, 82), (12, 84), (5, 72)], MASK_, base=2, round_=4); c.line((10, 68), (15, 67), (226, 44, 48), width=2); c.line((19, 66), (24, 65), (226, 44, 48), width=2)


def hunter(c):  # Хаяо: широкая шляпа, шрам через глаз, краска ветра на щеках
    peasant(ch.HAYAO_FACE, stern=True)(c); H = ch.HAYAO['mat']['hat']; c.line((54, 28), (51, 52), (190, 86, 80), width=2)
    c.poly([(0, 30), (30, 6), (57, 6), (87, 30), (64, 25), (44, 23), (23, 25)], H, base=2, folds=[((44, 7), (x, 27), 0) for x in (12, 28, 44, 60, 76)]); c.line((26, 20), (62, 20), (206, 72, 56), width=3)
    c.poly([(26, 62), (60, 62), (66, 72), (44, 80), (22, 72)], ramp((86, 28, 34), (196, 66, 56), (240, 128, 96)), base=2, round_=6)


def paper_boy(c):  # ребёнок в бумажной маске палача
    peasant(ch.BOY)(c); c.poly([(25, 25), (64, 24), (66, 42), (57, 58), (46, 62), (34, 58), (25, 44)], ramp((150, 146, 150), (236, 232, 224), (255, 254, 250)), base=2, round_=3)
    for x in (36, 54): c.ellipse((x, 39), 4, 3, ramp((20, 16, 28), (40, 30, 44), (70, 56, 74)))
    c.line((38, 52), (52, 50), (206, 60, 62), width=2); c.line((44, 25), (45, 60), (190, 184, 180))


def wave(c):  # море, у которого проступило лицо
    SEA = ramp((10, 22, 38), (24, 54, 76), (84, 140, 152)); F = ramp((60, 104, 124), (150, 204, 212), (232, 252, 248)); FOAM = ramp((70, 120, 134), (166, 216, 214), (238, 254, 250))
    c.poly([(0, 88), (6, 52), (20, 22), (44, 8), (68, 20), (82, 50), (88, 88)], SEA, base=1, round_=8); c.ellipse((44, 48), 21, 27, F)
    for x, sd in ((35, 1), (54, -1)): c.line((x - 5, 44), (x + 5, 45), (30, 70, 92), width=2); c.line((x - 5, 35), (x + 4, 34), (96, 150, 166))
    c.line((40, 62), (49, 62), (54, 96, 116), width=2)
    for i in range(9): x = 12 + i * 8; c.capsule((x, 32 - 18 * math.sin((i + .5) / 9 * math.pi)), (x - 3, 48 - 12 * math.sin((i + .5) / 9 * math.pi)), 3.6, 1.4, FOAM)


DRAWN = {'miharu': (lady(ch.MIHARU, kerchief=True), (255, 214, 170)), 'sayo': (saya, (200, 220, 255)), 'yukari': (bare, (255, 206, 180)), 'hayao': (hunter, (255, 214, 160)), 'boy': (paper_boy, (255, 226, 190)), 'kiku': (peasant(ch.KIKU), (255, 214, 180)), 'sea': (wave, (180, 240, 240)),
    'avenger': (peasant(ch.AVENGER, beard=True, stern=True, tired=1), (255, 214, 180)), 'tami_son': (peasant(ch.TAMI_SON, beard=True, band=True), (255, 226, 190)), 'fisher': (peasant(ch.FISHER, hat=True), (255, 226, 190)), 'trader': (peasant(ch.TRADER, band=True), (255, 226, 190)), 'scribe': (scribe, (190, 190, 255)), 'bard': (bard, (255, 180, 190)), 'teru': (peasant(ch.TERU), (190, 220, 255)), 'puppeteer': (peasant(ch.MILLER, stern=True, tired=1), (255, 170, 150)), 'ferryman': (ferryman, (150, 230, 236)), 'tami': (tami, (180, 200, 236)), 'rei': (rei, (150, 200, 255)), 'headman': (peasant(ch.HEADMAN, beard=True, stern=True), (255, 190, 140)), 'old_man': (peasant(ch.OLD_MAN, hat=True, beard=True, tired=1), (255, 200, 150)), 'miller': (peasant(ch.MILLER, band=True, tired=1), (255, 200, 150)), 'villager': (peasant(ch.VILLAGER, band=True), (255, 200, 150)), 'mask': (mask, (255, 170, 150)),
    'o_rin': (orin, (255, 190, 180)), 'smith': (smith, (255, 186, 130)), 'lamplighter': (lamplighter, (255, 170, 120))}


if __name__ == '__main__':
    os.makedirs('assets/portraits', exist_ok=True); Canvas.zoom = 1
    for name, look in FACES.items(): portrait(*look).save(f'assets/portraits/{name}.png', optimize=True)
    for name, (fn, rim) in DRAWN.items():
        c = Thing(SIZE, SIZE); fn(c); c.finish(rim, .35).save(f'assets/portraits/{name}.png', optimize=True)
