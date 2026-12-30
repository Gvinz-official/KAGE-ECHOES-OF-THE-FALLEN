"""Основа предметов: холст с фактурой дерева, камня, металла и ткани.
Каждый предмет рисуется дважды: обычный (1) и подробный (2), см. scripts/ui/fine_art.gd."""
import json, math, random
import numpy as np
from PIL import Image
from rig import Canvas, LIGHT, ramp

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
FINE = {}  # подробные картинки этого запуска: путь обычной -> картинка


class Mat(list):
    """Четыре тона и вид фактуры: wood, stone, iron, cloth или без неё."""
    def __init__(self, tones, kind=None): super().__init__(tones); self.kind = kind


def wood(*a): return Mat(ramp(*a), 'wood')
def stone(*a): return Mat(ramp(*a), 'stone')
def iron(*a): return Mat(ramp(*a), 'iron')
def cloth(*a): return Mat(ramp(*a), 'cloth')


GRAIN = {}


def grain(kind, h, w):
    """Рисунок материала -1..1, вдоль оси x. Стыкуется сам с собой."""
    if (kind, h, w) not in GRAIN:
        rng = np.random.default_rng(sum(map(ord, kind)))
        def field(sx, sy):
            f = np.fft.fft2(rng.normal(size=(h, w))); fy, fx = np.fft.fftfreq(h)[:, None] * sy, np.fft.fftfreq(w)[None] * sx
            v = np.real(np.fft.ifft2(f * np.exp(-(fx ** 2 + fy ** 2) * 14))); return np.clip(v / (np.std(v) * 2), -1, 1)
        if kind == 'wood': v = field(9, .5) * .55 + field(16, 1.4) * .4
        elif kind == 'stone':
            v = field(2.2, 2.2) * .5 + field(.5, .5) * .25; crack = np.abs(field(4, 4)); v[(crack < .035) & (field(6, 6) > .1)] = -1
        elif kind == 'iron': v = field(1.2, 1.2) * .28 + field(6, .3) * .2
        else: v = field(3, 3) * .2 + field(.3, .3) * .12
        GRAIN[kind, h, w] = v
    return GRAIN[kind, h, w]


class Thing(Canvas):
    axis = 'x'; parts = 0

    @property
    def fine(self): return self.z > 1

    def _level(self, t, mat):
        kind = getattr(mat, 'kind', None)
        if kind and self.fine:
            self.parts += 1; k = self.parts
            v = grain(kind, self.h, self.w) if self.axis == 'x' else grain(kind, self.w, self.h).T
            t = t + np.roll(v, (k * 37, k * 53), (0, 1)) * .8
        return super()._level(t, mat)

    def capsule(self, p, q, *a, **k):
        self.axis = 'x' if abs(q[0] - p[0]) > abs(q[1] - p[1]) else 'y'; super().capsule(p, q, *a, **k)

    def poly(self, points, *a, axis=None, **k):
        xs, ys = [p[0] for p in points], [p[1] for p in points]
        self.axis = axis or ('x' if max(xs) - min(xs) >= max(ys) - min(ys) else 'y'); super().poly(points, *a, **k)

    def box(self, x0, y0, x1, y1, mat, base=1, r=1.6, **k):
        """Брус или доска: правый и нижний край не входят."""
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], mat, base=base, round_=r, **k)

    def area(self, x0, y0, x1, y1): return (self.x > x0) & (self.x < x1) & (self.y > y0) & (self.y < y1)

    def flat(self, points, color, sep=False, glow=False): self._put(self._mask(points), color, sep, glow)

    def rect(self, x0, y0, x1, y1, color, sep=False, glow=False): self._put(self.area(x0, y0, x1, y1), color, sep, glow)

    def spot(self, x, y, rx, ry, color, sep=False, glow=False):
        self._put(((self.x - x) / rx) ** 2 + ((self.y - y) / ry) ** 2 <= 1, color, sep, glow)

    def shade(self, mask, v, colors, glow=False, dither=1.0):
        """v 0..1 -> палитра, переход решёткой."""
        b = np.tile(BAYER, (self.h // 4 + 1, self.w // 4 + 1))[:self.h, :self.w]
        k = np.clip(v, 0, .9999) * (len(colors) - 1); i = np.floor(k) + ((k - np.floor(k)) > (b * dither + (1 - dither) * .5))
        self._put(mask, np.array(colors, float)[np.clip(i, 0, len(colors) - 1).astype(int)], False, glow)

    def round_(self, x0, y0, x1, y1, mat, mask=None):
        """Круглый столб, стоящий ровно."""
        n = np.clip((self.x - (x0 + x1) / 2) / ((x1 - x0) / 2), -1, 1); self.axis = 'y'
        m = self.area(x0, y0, x1, y1) if mask is None else mask
        self._put(m, self._tone(n * LIGHT[0] + np.sqrt(1 - n * n) * LIGHT[2] + .16, mat))

    def cut(self, points): m = self._mask(points); self.a[m] = False; self.glow[m] = False

    def tint(self, k): self.rgb *= np.array(k)


def make(name, w, h, fn, folder='props', rim=(140, 160, 220), power=.35):
    """Обычная картинка идёт в свою папку, подробная — в общий лист."""
    state = random.getstate(); path = f'assets/{folder}/{name}.png'
    for zoom in (2, 1):
        random.setstate(state); Canvas.zoom = zoom; c = Thing(w, h); Canvas.zoom = 1
        fn(c); im = c.finish(rim, power)
        if zoom == 1: im.save(path)
        else: FINE[path] = im


def save_fine():
    """Все подробные предметы одним листом: игра режет его при запуске."""
    width, pad, x, y, tall = 1024, 1, 0, 0, 0; cells = {}
    for path, im in sorted(FINE.items(), key=lambda e: (-e[1].height, e[0])):
        if x + im.width > width: x = 0; y += tall + pad; tall = 0
        cells[path] = (x, y, im.width, im.height); x += im.width + pad; tall = max(tall, im.height)
    sheet = Image.new('RGBA', (width, y + tall))
    for path, im in FINE.items(): sheet.paste(im, cells[path][:2])
    sheet.save('assets/props_fine/props.png', optimize=True)
    body = ',\n'.join('"res://%s": Rect2i(%d, %d, %d, %d)' % ((p,) + cells[p]) for p in sorted(cells))
    open('assets/props_fine/props.tres', 'w').write(f'''[gd_resource type="Resource" script_class="FineProps" format=3]

[ext_resource type="Script" path="res://scripts/ui/fine_props.gd" id="1"]
[ext_resource type="Image" path="res://assets/props_fine/props.png" id="2"]

[resource]
script = ExtResource("1")
image = ExtResource("2")
cells = Dictionary[String, Rect2i]({{
{body}
}})
''')
