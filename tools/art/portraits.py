"""Портреты для разговоров. Те же бойцы, что и в игре, только близко: python3 tools/art/portraits.py"""
import os
import characters as ch
from rig import Canvas, draw, ramp
from thing import Thing

SIZE = 88
#  имя: (внешность, поза, насколько крупно, сдвиг головы от середины)
FACES = {
    'guest_man': (ch.GUEST_M, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 5.0, (-3, 6)),
    'guest_woman': (ch.GUEST_F, dict(lean=3, arm=(88, 40), off=(96, 60), weapon=False), 5.0, (-3, 6)),
    'drummer': (ch.DRUMMER, dict(lean=3, head=6, arm=(88, 40), off=(96, 60), weapon=False), 5.0, (-3, 6)),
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


DRAWN = {'o_rin': (orin, (255, 190, 180)), 'smith': (smith, (255, 186, 130)), 'lamplighter': (lamplighter, (255, 170, 120))}


if __name__ == '__main__':
    os.makedirs('assets/portraits', exist_ok=True); Canvas.zoom = 1
    for name, look in FACES.items(): portrait(*look).save(f'assets/portraits/{name}.png', optimize=True)
    for name, (fn, rim) in DRAWN.items():
        c = Thing(SIZE, SIZE); fn(c); c.finish(rim, .35).save(f'assets/portraits/{name}.png', optimize=True)
