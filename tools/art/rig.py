"""Скелетный пиксель-арт: поза -> кадр. Свет сверху-спереди, 4 цвета на материал,
между ними ещё три промежуточных тона. Низ фигуры темнее верха.

Углы в градусах: 0 — вперёд (вправо), 90 — вниз, -90 — вверх.
Все размеры в пикселях при масштабе 1; у крупных бойцов scale больше.
"""
import math
import numpy as np
from PIL import Image, ImageDraw

LIGHT = np.array([0.42, -0.74, 0.52])
INK = (9, 8, 17)


def ramp(dark, light, hi=None):
    """Четыре тона от тени к свету. Тень уходит в холодный фиолетовый."""
    a, b = np.array(dark, float), np.array(light, float)
    tones = [a, a + (b - a) * 0.45, b, np.array(hi, float) if hi else np.minimum(b * 1.35 + 14, 255)]
    return [tuple(int(v) for v in t) for t in tones]


def ang(p, a, l):
    return p[0] + math.cos(math.radians(a)) * l, p[1] + math.sin(math.radians(a)) * l


def mix(a, b, t):
    if isinstance(a, (tuple, list)):
        return tuple(mix(x, y, t) for x, y in zip(a, b))
    return a + (b - a) * t


def blend(p, q, t):
    """Поза между двумя позами."""
    out = dict(p)
    for k, v in q.items():
        out[k] = mix(p[k], v, t) if k in p and isinstance(v, (int, float, tuple, list)) and not isinstance(v, bool) else (v if t > 0.5 or k not in p else p[k])
    return out


class Canvas:
    """Координаты — в пикселях мира. zoom = 2 рисует то же самое вдвое подробнее."""
    zoom = 1

    def __init__(self, w, h):
        self.z = Canvas.zoom; w, h = w * self.z, h * self.z
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), float)
        self.a = np.zeros((h, w), bool)
        self.glow = np.zeros((h, w), bool)  # светящиеся пиксели: без контура и бликов
        ys, xs = np.mgrid[0:h, 0:w]
        self.x, self.y = (xs + 0.5) / self.z, (ys + 0.5) / self.z
        self.fall = np.zeros((h, w))  # насколько здесь темнее из-за высоты

    def light_from(self, top, bottom, power=0.5):
        """Сверху светлее, к ступням темнее: фигура стоит на земле, а не наклеена."""
        t = np.clip((self.y - top) / max(bottom - top, 1), 0, 1)
        self.fall = 0.16 - power * t ** 1.5

    def _put(self, mask, color, sep=True, glow=False):
        if sep:  # тень на том, что под частью тела
            d = mask.copy()
            d[1:] |= mask[:-1]; d[:-1] |= mask[1:]; d[:, 1:] |= mask[:, :-1]; d[:, :-1] |= mask[:, 1:]
            edge = d & ~mask & self.a & ~self.glow
            self.rgb[edge] *= 0.5
            low = np.zeros_like(mask); low[2:] = mask[:-2]  # мягкая тень под нависающей частью
            self.rgb[low & ~d & self.a & ~self.glow] *= 0.8
        self.rgb[mask] = color[mask] if getattr(color, "ndim", 0) == 3 else color
        self.a |= mask
        self.glow[mask] = glow

    def capsule(self, p, q, r0, r1, mat, sep=True, shade=0.0):
        px, py = q[0] - p[0], q[1] - p[1]
        ll = max(px * px + py * py, 1e-6)
        t = np.clip(((self.x - p[0]) * px + (self.y - p[1]) * py) / ll, 0, 1)
        r = r0 + (r1 - r0) * t
        dx, dy = (self.x - p[0] - px * t) / r, (self.y - p[1] - py * t) / r
        d2 = dx * dx + dy * dy
        mask = d2 <= 1.0
        nz = np.sqrt(np.clip(1 - d2, 0, 1))
        self._put(mask, self._tone(dx * LIGHT[0] + dy * LIGHT[1] + nz * LIGHT[2] + shade, mat), sep)

    def ellipse(self, c, rx, ry, mat, sep=True, shade=0.0):
        dx, dy = (self.x - c[0]) / rx, (self.y - c[1]) / ry
        d2 = dx * dx + dy * dy
        nz = np.sqrt(np.clip(1 - d2, 0, 1))
        self._put(d2 <= 1, self._tone(dx * LIGHT[0] + dy * LIGHT[1] + nz * LIGHT[2] + shade, mat), sep)

    def _tone(self, v, mat):
        return self._level(np.interp(v, (-0.45, 0.3, 0.68, 0.97), (0, 1, 2, 3)), mat)

    def _level(self, t, mat):
        """Уровень света 0..3 -> цвет. Шаг в полтона: видно пиксели, а не размытие."""
        t = np.clip(np.round((t + self.fall) * 2) / 2, 0, 3)
        m = np.array(mat, float); lo = np.floor(t).astype(int); hi = np.minimum(lo + 1, 3)
        k = (t - lo)[..., None]
        return m[lo] * (1 - k) + m[hi] * k

    def _mask(self, points):
        im = Image.new('L', (self.w * 4, self.h * 4))
        ImageDraw.Draw(im).polygon([(x * 4 * self.z, y * 4 * self.z) for x, y in points], fill=255)
        return np.array(im.resize((self.w, self.h), Image.BOX)) > 118

    def poly(self, points, mat, sep=True, folds=(), base=1, round_=3.4, hem=None):
        """Ткань или пластина: объём от края к середине, складки и кайма.
        folds — (откуда, куда, тон 0..3), hem — цвет нижней каймы."""
        m = self._mask(points); round_ = round_ * self.z
        if not m.any(): return
        dist = m.astype(float); cur = m
        for _ in range(int(round_ * 2)):  # расстояние до края
            n = cur.copy()
            n[1:] &= cur[:-1]; n[:-1] &= cur[1:]; n[:, 1:] &= cur[:, :-1]; n[:, :-1] &= cur[:, 1:]
            if not n.any(): break
            dist += n; cur = n
        q = np.clip(dist / round_, 0, 1); height = np.sqrt(1 - (1 - q) ** 2) * round_
        for _ in range(2):  # сгладить, чтобы свет не шёл лесенкой
            height = (height * 2 + np.roll(height, 1, 0) + np.roll(height, -1, 0) + np.roll(height, 1, 1) + np.roll(height, -1, 1)) / 6
        gy, gx = np.gradient(height)
        t = base + .25 - (gx * LIGHT[0] + gy * LIGHT[1]) * 1.9
        for a, b, tone in folds:
            line = self._line(a, b) & m
            lit = np.zeros_like(line)
            if tone < base: lit[:, 1:] = line[:, :-1]  # у тёмной складки светлый гребень
            t[lit & m] += .5
            t[line] = tone + .2
        down = np.zeros_like(m); down[:-1] = m[1:]
        self._put(m, self._level(t, mat), sep)
        if hem is not None:
            edge = m & ~down
            self.rgb[edge] = np.array(hem, float)

    def _line(self, a, b, width=1):
        im = Image.new('L', (self.w, self.h))
        z = self.z
        ImageDraw.Draw(im).line([(a[0] * z - .5, a[1] * z - .5), (b[0] * z - .5, b[1] * z - .5)], fill=255, width=width if z == 1 else max(1, round(width * z * .65)))
        return np.array(im) > 0

    def line(self, a, b, color, width=1, sep=False, glow=False):
        self._put(self._line(a, b, width), color, sep, glow)

    def dot(self, p, color, glow=True):
        x, y = int(p[0]), int(p[1])
        z = self.z; q = np.s_[y * z:(y + 1) * z, x * z:(x + 1) * z]
        if x >= 0 and y >= 0:
            self.rgb[q] = color; self.a[q] = True; self.glow[q] = glow

    def finish(self, rim=(120, 140, 200), rim_power=0.45):
        """Лунный свет по верхнему и переднему краю, цветная тёмная обводка снаружи."""
        a = self.a; h, w = self.h, self.w
        up = np.zeros_like(a); up[1:] = a[:-1]
        front = np.zeros_like(a); front[:, :-1] = a[:, 1:]
        rim = np.array(rim, float)
        for edge, power in ((a & ~up & ~self.glow, rim_power), (a & up & ~front & ~self.glow, rim_power * .45)):
            k = power * np.clip(1.0 + self.fall, .4, 1.1)[edge][:, None]
            self.rgb[edge] = self.rgb[edge] * (1 - k) + rim * k
        # обводка берёт оттенок соседнего цвета: силуэт мягче, но читается
        n = np.zeros_like(a); tint = np.zeros((h, w, 3)); count = np.zeros((h, w, 1))
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sa, sc = np.roll(a & ~self.glow, (dy, dx), (0, 1)), np.roll(self.rgb, (dy, dx), (0, 1))
            if dy: sa[0 if dy > 0 else -1] = False
            if dx: sa[:, 0 if dx > 0 else -1] = False
            n |= sa; tint += sc * sa[..., None]; count += sa[..., None]
        ring = n & ~a
        glow_ring = np.zeros_like(a); g = self.glow & a
        glow_ring[1:] |= g[:-1]; glow_ring[:-1] |= g[1:]; glow_ring[:, 1:] |= g[:, :-1]; glow_ring[:, :-1] |= g[:, 1:]
        out = np.zeros((h, w, 4), np.uint8)
        out[glow_ring & ~a] = INK + (255,)
        tone = np.array(INK) * .8 + (tint / np.maximum(count, 1)) * .17
        out[ring, :3] = np.clip(tone[ring], 0, 255); out[ring, 3] = 255
        out[a, :3] = np.clip(self.rgb[a], 0, 255); out[a, 3] = 255
        return Image.fromarray(out, 'RGBA')


def knee(hip, foot, l1, l2, bend=1):
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = min(max(math.hypot(dx, dy), abs(l1 - l2) + .1), l1 + l2 - .05)
    a = math.atan2(dy, dx)
    c = math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
    return hip[0] + math.cos(a - c * bend) * l1, hip[1] + math.sin(a - c * bend) * l1


# --- Ткань помнит прошлый кадр ------------------------------------------------
class Cloth:
    """Плащ, шарф и волосы тянутся за телом: каждый узел догоняет своё место с опозданием.
    Полотна узнаются по порядку рисования, поэтому он не должен меняться внутри анимации."""
    def __init__(self): self.reset()
    def reset(self): self.memory = {}; self.index = 0; self.on = False
    def begin(self): self.memory = {}; self.index = 0; self.on = True
    def frame(self): self.index = 0

    def follow(self, pts, stiff=.82, soft=.42):
        if not self.on: return pts
        key = self.index; self.index += 1
        old = self.memory.get(key)
        if old and len(old) == len(pts):
            out = [pts[0]]; n = len(pts) - 1
            for i in range(1, len(pts)):
                q = mix(old[i], pts[i], mix(stiff, soft, i / n))
                length = math.dist(pts[i], pts[i - 1]); d = max(math.dist(q, out[-1]), 1e-3)
                out.append((out[-1][0] + (q[0] - out[-1][0]) / d * length, out[-1][1] + (q[1] - out[-1][1]) / d * length))
            pts = out
        self.memory[key] = pts
        return pts


CLOTH = Cloth()


def chain(start, length, n, angle, wave, phase, droop=0.0):
    pts = [start]; p = start
    for i in range(n):
        a = angle + math.sin(phase - i * 1.0) * wave * (i + 1) / n + droop * (i / n)
        p = ang(p, a, length / n); pts.append(p)
    return CLOTH.follow(pts)


def ribbon(c, start, length, n, angle, wave, phase, w0, w1, mat, droop=0.0):
    """Развевающаяся ткань: шарф, хвост волос, плащ."""
    pts = chain(start, length, n, angle, wave, phase, droop)
    for i in range(n - 1, -1, -1):
        bend = pts[i + 1][1] - pts[i][1]  # что идёт вниз, то в тени
        c.capsule(pts[i], pts[i + 1], mix(w0, w1, i / n), mix(w0, w1, (i + 1) / n), mat, sep=False, shade=.14 - .3 * max(min(bend / (length / n), 1), -.4))
    return pts


def cloak(c, a, b, length, angle, wave, phase, spread, mat, floor=None, n=5, hem=None, torn=1.6):
    """Полотно между точками a (сзади) и b (спереди): волна бежит вниз, подол рваный."""
    left = chain(a, length, n, angle + spread * .5, wave, phase, 10); right = chain(b, length * .94, n, angle - spread * .5, wave * .8, phase - .7, 6)
    if floor is not None:
        left, right = [[(x, min(y, floor)) for x, y in side] for side in (left, right)]
    e0, e1 = left[-1], right[-1]
    edge = []
    for i in range(1, 6):
        q = mix(e1, e0, i / 6); edge.append((q[0], q[1] - (torn if i % 2 else -torn * .2)))
    folds = [(mix(left[i], right[i], t), mix(left[i + 1], right[i + 1], t + math.sin(phase - i) * .05), tone) for t, tone in ((.3, 0), (.62, 0)) for i in range(n)]
    c.poly(left + list(reversed([right[-1]] + edge[::1]))[:0] + [e0] + edge[::-1] + [e1] + right[::-1], mat, folds=folds, round_=4.5, hem=hem)
    return left, right


# Нейтральная стойка. foot — смещение ступней от центра (x, подъём).
BASE = dict(hip=0.0, lean=4.0, bob=0.0, head=0.0, back=(-5, 0), front=(5, 0),
            arm=(78, 20), off=(95, 40), blade=22.0, wind=0.0, phase=0.0, roll=0.0, skirt=0.0, shield=(8, -13, 0), two=False)


def draw(style, pose, size, foot):
    """style — внешний вид, pose — поза, foot — где на кадре стоит боец."""
    c = Canvas(*size); s = style['scale']; P = {**BASE, **pose}; CLOTH.frame()
    gx, gy = foot
    leg = style['leg'] * s
    hip = (gx + P['hip'] * s, gy - leg * 1.86 + P['bob'] * s)
    up = P['lean'] - 90
    chest = ang(hip, up, style['torso'] * s)
    neck = ang(chest, up, 1.5 * s)
    head = ang(neck, up + P['head'], 4.0 * s)
    c.light_from(min(head[1] - 4 * s, gy - 20 * s), gy, style.get('fall', .62))
    w = style['width'] * s
    side = up + 90
    small = s * c.z < 1.25  # на мелкой фигуре — крупные формы, без тонких линий
    m = style['mat']

    shoulder_f = ang(ang(chest, side, w * .35), up + 180, 1.5 * s)
    shoulder_b = ang(ang(chest, side, -w * .25), up + 180, 1.5 * s)
    el_f = ang(shoulder_f, P['arm'][0], style['arm'] * s); hand_f = ang(el_f, P['arm'][1], style['arm'] * s)
    if P['two']:  # вторая рука держит конец рукояти
        hand_b = ang(hand_f, P['blade'] + 180, 3.0 * s)
        el_b = knee(shoulder_b, hand_b, style['arm'] * s, style['arm'] * s, -1)
    else:
        el_b = ang(shoulder_b, P['off'][0], style['arm'] * s); hand_b = ang(el_b, P['off'][1], style['arm'] * s)

    ctx = dict(c=c, s=s, P=P, hip=hip, chest=chest, neck=neck, head=head, up=up, side=side, w=w, m=m, gy=gy, gx=gx,
               hand_f=hand_f, hand_b=hand_b, shoulder_f=shoulder_f, shoulder_b=shoulder_b, style=style)
    for fn in style.get('behind', ()): fn(ctx)

    def limb(p, q, r, a, b, mat, shade):
        c.capsule(p, q, a * s, b * s, mat, shade=shade); c.capsule(q, r, b * s, b * .8 * s, mat, sep=False, shade=shade)
    limb(shoulder_b, el_b, hand_b, style['arm_w'], style['arm_w'] * .8, m['sleeve'], -.3)
    c.ellipse(hand_b, 1.3 * s, 1.3 * s, m['skin'], sep=False, shade=-.2)
    if P.get('scabbard', True) and 'sheath' in m:
        c.line(ang(hip, 165 + P['lean'] * .5, 12 * s), ang(hip, -15 + P['lean'] * .5, 4 * s), m['sheath'], width=max(1, round(1.6 * s)), sep=True)

    knees = {}
    for name, shade in (('back', -.28), ('front', 0.0)):
        fx, fy = P[name]
        f = (gx + fx * s, gy - fy * s - 1.2 * s)
        h = (hip[0] + (-1.2 if name == 'back' else 1.0) * s, hip[1])
        k = knee(h, f, leg, leg, 1); knees[name] = (k, f)
        a, b = style['thigh'], style['shin']
        c.capsule(h, k, a * s, b * 1.05 * s, m['leg'], shade=shade)
        c.capsule(k, f, b * s, b * .72 * s, m['shin'], sep=False, shade=shade)
        c.capsule((f[0] - .8 * s, f[1] + .2 * s), (f[0] + 2.2 * s, f[1] + .3 * s), 1.2 * s, 1.0 * s, m['boot'], shade=shade)
        if 'wrap' in m:  # обмотки на голени
            for t in ((.35, .75) if small else (.3, .55, .8)):
                q = mix(k, f, t); d = math.degrees(math.atan2(f[1] - k[1], f[0] - k[0])) + 90
                c.line(ang(q, d, b * .8 * s), ang(q, d + 180, b * .8 * s), m['wrap'][(1 if small else 2) if name == 'front' else 0])
        if 'kneepad' in m: c.ellipse(k, 2.2 * s, 2.2 * s, m['kneepad'], shade=shade)
    ctx['knees'] = knees

    # полы одежды от пояса, следуют за коленями
    sk = style['skirt'] * s
    if sk:
        kb, kf = knees['back'][0], knees['front'][0]
        lo = min(kb[0], kf[0], hip[0] - w * .6) - (1.4 + P['skirt'] * .5) * s; hi = max(kb[0], kf[0], hip[0] + w * .6) + 1.2 * s
        y = hip[1] + sk
        hem = [(hi, y - 1.0 * s), ((lo + hi) / 2 + 1 * s, y + .8 * s), (lo - P['skirt'] * .6 * s, y - P['skirt'] * .35 * s)]
        hem = [hem[0]] + CLOTH.follow([hem[0], hem[1], hem[2]], .8, .55)[1:]
        pleats = [(ang(hip, side, w * t), mix(hem[2], hem[0], .5 + t * .82), 0) for t in ((-.1,) if small else (-.34, -.04, .3) if sk > 4 * s else (0,))]
        c.poly([ang(hip, side, -w * .62), ang(hip, side, w * .62)] + hem, m['skirt'], folds=pleats, hem=(m['skirt'][0] if small else m['trim'][1]) if 'trim' in m else None)
    # торс
    c.poly([ang(chest, side, -w * .55), ang(chest, side, w * .55), ang(hip, side, w * .56), ang(hip, side, -w * .56)], m['torso'], base=2 if style.get('bright') else 1,
           folds=[(ang(chest, side, w * .15), ang(hip, side, w * .5), 3), (ang(chest, side, -w * .5), ang(hip, side, -w * .1), 0)])
    c.capsule(ang(chest, side, -w * .34), ang(chest, side, w * .34), 1.9 * s, 1.9 * s, m['torso'], sep=False)
    if 'trim' in m:  # запах одежды: светлый ворот к поясу
        for d, tone in (((0, 1),) if small else ((0, 2), (1, 0))): c.line(ang(ang(chest, side, w * .3 - d), up, 1.4 * s), ang(hip, side, -w * .02 - d), m['trim'][tone])
    c.capsule(ang(hip, side, -w * .5), ang(hip, side, w * .5), 1.15 * s, 1.15 * s, m['sash'])
    if style.get('knot'):  # узел и хвосты пояса
        k0 = ang(hip, side, -w * .42)
        for d in ((1,) if small else (0, 1)): ribbon(c, k0, (style['knot'] - d * 2) * s, 3, 104 - d * 16 + P['wind'] * 13, 14, P['phase'] - d * .8, 1.0 * s, .6 * s, m['sash'])
        c.ellipse(k0, 1.3 * s, 1.2 * s, m['sash'], sep=not small)
    for fn in style.get('body', ()): fn(ctx)
    c.capsule(chest, head, 1.6 * s, 1.6 * s, m['skin'], sep=False, shade=-.4)
    c.ellipse(head, style.get('head', 3.7) * s, 4.0 * s, m['skin'])
    for fn in style.get('face', ()): fn(ctx)

    def weapon():
        if P.get('weapon', True): style['weapon'](ctx)
    if style.get('weapon_behind_arm', True): weapon()
    limb(shoulder_f, el_f, hand_f, style['arm_w'] * 1.08, style['arm_w'] * .85, m['sleeve'], .12)
    if style.get('drape'):  # широкий рукав свисает с предплечья
        q = mix(el_f, hand_f, .72); d = style['drape'] * s
        low = CLOTH.follow([q, (q[0] - 1.6 * s - P['wind'] * .35 * s, q[1] + d)], .7, .6)[1]
        c.poly([mix(shoulder_f, el_f, .7), el_f, q, (low[0] + 1.6 * s, low[1]), (low[0] - 1.4 * s, low[1] - .6 * s)], m['sleeve'], folds=[(el_f, low, 0)], base=1.4, hem=m['trim'][1] if 'trim' in m and not small else None)
        c.capsule(mix(el_f, hand_f, .55), hand_f, style['arm_w'] * .72 * s, style['arm_w'] * .62 * s, m.get('wrap', m['skin']), sep=False)
    c.ellipse(hand_f, 1.45 * s, 1.45 * s, m['skin'], sep=False)
    for fn in style.get('front', ()): fn(ctx)
    return c.finish(style.get('rim', (120, 140, 200)), style.get('rim_power', .45))


def katana(length, hi, lo, guard=(150, 120, 70), wrap=(40, 28, 44), width=1, glow=True):
    def fn(k):
        c, s, P = k['c'], k['s'], k['P']; h = k['hand_f']; a = P['blade']
        c.line(ang(h, a + 180, 4.6 * s), ang(h, a, 1.5 * s), wrap, width=max(2, round(1.5 * s)), sep=True)
        root = ang(h, a, 2 * s)
        blade(c, root, a, length * s, hi, lo, width, glow)
        c.line(ang(root, a + 90, 1.6 * s), ang(root, a - 90, 1.6 * s), guard, sep=False)
    return fn


def blade(c, root, a, length, hi, lo, width=1, glow=True, curve=5):
    """Изогнутый клинок: светлое лезвие, тёмный обух под ним и блик у острия."""
    down = 1 if math.cos(math.radians(a)) >= 0 else -1
    mid = ang(root, a + curve * .5 * down, length * .5); tip = ang(mid, a - curve * down, length * .5)
    flat = abs(math.cos(math.radians(a))) > .7071
    for n in range(width * c.z, 0, -1):  # сдвиг ровно на пиксель: край без зубцов
        i = n / c.z
        o = (0, i) if flat else (-i * (1 if math.cos(math.radians(a)) * math.sin(math.radians(a)) > 0 else -1), 0)
        end = ang(mid, a - curve * down, length * (.5 - .07 * i))
        for p, q in ((root, mid), (mid, end)): c.line((p[0] + o[0], p[1] + o[1]), (q[0] + o[0], q[1] + o[1]), lo if i <= 1 or width < 3 else tuple(v * .72 for v in lo), glow=glow)
    c.line(root, mid, tuple(mix(hi, lo, .3)), glow=glow); c.line(mid, tip, hi, glow=glow)
    if glow: c.dot(ang(mid, a - curve * down, length * .3), (255, 255, 255))


def smooth(t):
    return t * t * (3 - 2 * t)


def keys(poses, count, loop=False, ease=smooth):
    """count кадров по ключевым позам. loop — последняя поза переходит в первую."""
    seq = poses + ([poses[0]] if loop else [])
    out = []
    for i in range(count):
        v = i / count * (len(seq) - 1) if loop else i / max(count - 1, 1) * (len(seq) - 1)
        k = min(int(v), len(seq) - 2) if len(seq) > 1 else 0
        out.append(blend(seq[k], seq[k + 1], ease(v - k)) if len(seq) > 1 else dict(seq[0]))
    return out


def strike(ready, wind, hit, end):
    """Удар: замах, сам удар и возврат по 4 кадра.
    Первый кадр удара уже почти на полном размахе: на нём игра замирает при попадании."""
    over = blend(wind, hit, 1.06)  # лёгкий перелёт: удар с весом
    a = [blend(ready, wind, t) for t in (.42, .8, .96, 1.0)]
    b = [blend(wind, hit, .84), over, hit, blend(hit, end, .4)]
    c = [end, blend(end, ready, .22), blend(end, ready, .52), blend(end, ready, .82)]
    return a + b + c


def cycle(count, stride, lift, base, sway=0.0, bob=1.0, arms=22):
    """Шаг: ступни идут по земле назад и возвращаются по воздуху."""
    out = []
    for i in range(count):
        t = i / count
        def foot(u):
            u %= 1.0
            if u < .5: return stride * (1 - 4 * u), 0.0
            v = (u - .5) * 2
            return stride * (-1 + 2 * smooth(v)), math.sin(v * math.pi) * lift
        p = dict(base); w = math.sin(t * 2 * math.pi)
        p['front'], p['back'] = foot(t), foot(t + .5)
        p['bob'] = base.get('bob', 0) - abs(w) * bob + bob * .5
        p['phase'] = t * 2 * math.pi
        p['lean'] = base.get('lean', 4) + sway * math.sin(t * 4 * math.pi)
        a, o = base.get('arm', BASE['arm']), base.get('off', BASE['off'])
        p['arm'] = (a[0] + w * arms * .35, a[1] + w * arms * .35); p['off'] = (o[0] - w * arms, o[1] - w * arms)
        out.append(p)
    return out


def save_sheet(path, rows, w, h):
    n = max(len(f) for _, f in rows)
    im = Image.new('RGBA', (w * n, h * len(rows)))
    for r, (_, frames) in enumerate(rows):
        for i, f in enumerate(frames): im.paste(f, (i * w, r * h))
    im.save(path, optimize=True)
    return {name: (r, len(f)) for r, (name, f) in enumerate(rows)}


def save_packed(path, rows, z):
    """Подробный лист: пустые края срезаны, кадры уложены плотно.
    Возвращает для каждой анимации числа x, y, ширина, высота, отступ x, отступ y."""
    items = []
    for name, frames in rows:
        for i, f in enumerate(frames):
            x0, y0, x1, y1 = f.getbbox() or (0, 0, z, z)
            box = (x0 // z * z, y0 // z * z, -(-x1 // z) * z, -(-y1 // z) * z)  # ровно по пикселям мира
            items.append((name, i, box, f.crop(box)))
    width, pad, x, y, tall = 2048, 2, 2, 2, 0; place = {}
    for name, i, box, f in sorted(items, key=lambda e: -e[3].height):
        if x + f.width + pad > width: x = pad; y += tall + pad; tall = 0
        place[name, i] = (x, y, f.width, f.height, box[0], box[1]); x += f.width + pad; tall = max(tall, f.height)
    height = -(-(y + tall + pad) // z) * z
    im = Image.new('RGBA', (width, height))
    for name, i, box, f in items: im.paste(f, place[name, i][:2])
    im.save(path, optimize=True)
    return {name: [v for i in range(len(frames)) for v in place[name, i]] for name, frames in rows}
