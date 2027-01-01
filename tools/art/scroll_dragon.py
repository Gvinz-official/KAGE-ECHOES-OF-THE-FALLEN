"""Тысяча: дракон из свитков. Голова, челюсть, кусок тела, хвост."""
import math, random
from thing import make, ramp

PAPER = ramp((118, 104, 116), (226, 212, 194), (255, 249, 234)); SHADE = ramp((80, 70, 92), (168, 152, 158), (220, 206, 200)); DARK = ramp((18, 13, 34), (52, 42, 78), (116, 102, 158))
RED = ramp((92, 14, 30), (196, 42, 52), (250, 126, 106)); WOOD = ramp((70, 34, 30), (158, 88, 62), (230, 164, 116)); INK = (42, 32, 68)


def text(c, x0, y0, x1, y1, step=5, seed=3):
    """Столбцы имён. Каждое — чья-то жизнь, поэтому они плотные."""
    r = random.Random(seed)
    for x in range(int(x0), int(x1), step):
        y = y0 + r.randint(0, 3)
        while y < y1:
            n = r.randint(2, 4); c.line((x, y), (x, min(y + n, y1)), INK); c.line((x - 1, y + 1), (x + 1, y + 1), INK); y += n + 2


def head(c):  # смотрит вправо: морда из сложенных листов, рога — кисти, грива — ленты
    for i, (x, y, a, l) in enumerate(((52, 30, 196, 54), (46, 44, 184, 58), (44, 58, 172, 56), (48, 72, 160, 50), (58, 84, 146, 42))):
        px, py = x, y
        for q in range(6):
            a += math.sin(q * 1.2 + i) * 15; nx, ny = px + math.cos(math.radians(a)) * l / 6, py + math.sin(math.radians(a)) * l / 6
            c.capsule((px, py), (nx, ny), 5.4 - q * .7, 4.8 - q * .7, RED if i % 2 else PAPER, sep=q == 0); px, py = nx, ny
    for x, y, tx, ty in ((66, 32, 30, 2), (82, 28, 56, -2)):  # рога-кисти
        c.capsule((x, y), (tx + 10, ty + 9), 4, 3, WOOD); c.capsule((tx + 12, ty + 10), (tx + 8, ty + 7), 4.2, 4.2, ramp((96, 66, 34), (214, 166, 86), (255, 228, 150))); c.poly([(tx + 9, ty + 12), (tx - 6, ty + 2), (tx + 12, ty + 4)], DARK, base=1)
    c.poly([(40, 34), (62, 22), (92, 26), (104, 44), (92, 86), (62, 92), (42, 74)], SHADE, base=1, round_=8, folds=[((62, 22), (62, 92), 0), ((92, 26), (70, 88), 1)])
    c.poly([(60, 30), (84, 24), (112, 36), (150, 50), (160, 60), (152, 70), (112, 74), (84, 70), (62, 56)], PAPER, base=2, round_=5, folds=[((84, 24), (84, 70), 0), ((112, 36), (112, 74), 0), ((62, 56), (158, 60), 1)])
    text(c, 66, 36, 82, 54, 5, 1); text(c, 88, 52, 110, 68, 5, 2); text(c, 116, 56, 138, 68, 5, 5)
    c.poly([(134, 46), (148, 42), (158, 52), (150, 58), (138, 56)], RED, base=2); c.ellipse((150, 52), 2.6, 2, DARK)  # ноздря
    c.poly([(80, 28), (102, 32), (112, 40), (96, 42), (82, 38)], RED, base=2, folds=[((80, 28), (112, 40), 1)])  # бровь
    for i in range(6): x = 96 + i * 9.6; c.poly([(x, 69), (x + 7, 69), (x + 4, 82 - i % 2 * 3)], PAPER, base=2)
    for d in (0, 5):  # усы
        px, py, a = 148, 62 + d, 30 + d * 6
        for q in range(7): nx, ny = px + math.cos(math.radians(a)) * 6, py + math.sin(math.radians(a)) * 6; c.capsule((px, py), (nx, ny), 1.8 - q * .18, 1.6 - q * .18, RED, sep=q == 0); px, py = nx, ny; a += 16 if d else 22


def jaw(c):
    c.poly([(0, 4), (24, 6), (62, 8), (92, 14), (84, 26), (52, 30), (16, 26), (2, 18)], SHADE, base=2, round_=6, folds=[((24, 6), (20, 27), 0), ((62, 8), (54, 30), 0)]); text(c, 24, 14, 76, 25, 6, 9)
    for i in range(6): x = 32 + i * 9; c.poly([(x, 9 + i * .8), (x + 6, 9.5 + i * .8), (x + 3, 0 + i % 2 * 2)], PAPER, base=2)
    for i, x in enumerate((8, 20, 34)): c.capsule((x, 24), (x - 6, 40 - i * 3), 3.4, .8, RED)


def body(c):
    """Кусок свитка: по длине стыкуется сам с собой."""
    c.box(0, 0, 96, 48, PAPER, base=1, r=.6); c.box(0, 0, 96, 6, RED, base=1, r=.6); c.box(0, 42, 96, 48, SHADE, base=0, r=.6); c.line((0, 7), (96, 7), (255, 214, 150)); c.line((0, 41), (96, 41), (120, 100, 116))
    text(c, 4, 11, 94, 38, 6, 12)
    for x in (0, 48): c.line((x, 7), (x + 5, 41), (150, 134, 138)); c.line((x + 1, 7), (x + 6, 41), (255, 250, 238))


def tail(c):
    c.poly([(0, 4), (40, 12), (86, 24), (44, 34), (0, 42)], PAPER, base=2, folds=[((0, 22), (84, 24), 0)]); text(c, 6, 14, 44, 32, 6, 4)
    for a, y in ((-28, 16), (4, 24), (32, 32)): c.capsule((60, y * .4 + 14), (60 + 36 * math.cos(math.radians(a)), 23 + 30 * math.sin(math.radians(a))), 4, .6, RED)


def eye(c):
    c.poly([(1, 7), (8, 1), (19, 4), (22, 8), (12, 12), (4, 11)], DARK, base=0); c.flat([(6, 7), (11, 3.4), (17, 6), (12, 9.6)], (255, 90, 70), glow=True); c.flat([(10, 6.4), (12, 4.6), (14, 6.4), (12, 8.4)], (255, 232, 190), glow=True)


def scroll_dragon():
    state = random.getstate(); random.seed(351); rim = dict(folder='objects', rim=(255, 226, 180))
    make('dragon_head', 176, 100, head, power=.5, **rim); make('dragon_jaw', 96, 42, jaw, power=.4, **rim); make('dragon_body', 96, 48, body, power=0, **rim); make('dragon_tail', 98, 48, tail, power=.4, **rim); make('dragon_eye', 24, 14, eye, power=0, **rim); random.setstate(state)
