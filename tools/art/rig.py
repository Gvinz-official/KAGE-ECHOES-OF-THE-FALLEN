"""Скелетный пиксель-арт: поза -> кадр. Свет сверху-спереди, 4 тона на материал.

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
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), float)
        self.a = np.zeros((h, w), bool)
        self.glow = np.zeros((h, w), bool)  # светящиеся пиксели: без контура и бликов
        ys, xs = np.mgrid[0:h, 0:w]
        self.x, self.y = xs + 0.5, ys + 0.5

    def _put(self, mask, color, sep=True, glow=False):
        if sep:  # тень на том, что под частью тела
            d = mask.copy()
            d[1:] |= mask[:-1]; d[:-1] |= mask[1:]; d[:, 1:] |= mask[:, :-1]; d[:, :-1] |= mask[:, 1:]
            edge = d & ~mask & self.a & ~self.glow
            self.rgb[edge] *= 0.5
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
        idx = np.digitize(v, (0.12, 0.52, 0.86))
        return np.array(mat, float)[idx]

    def _mask(self, points):
        im = Image.new('L', (self.w * 4, self.h * 4))
        ImageDraw.Draw(im).polygon([(x * 4, y * 4) for x, y in points], fill=255)
        return np.array(im.resize((self.w, self.h), Image.BOX)) > 118

    def poly(self, points, mat, sep=True, folds=(), base=1):
        """Ткань или пластина: светлый верхний край, тёмный нижний и складки."""
        m = self._mask(points)
        up = np.zeros_like(m); up[1:] = m[:-1]
        front = np.zeros_like(m); front[:, :-1] = m[:, 1:]
        down = np.zeros_like(m); down[:-1] = m[1:]
        back = np.zeros_like(m); back[:, 1:] = m[:, :-1]
        idx = np.full(m.shape, base)
        idx[m & (~down | ~back)] = max(base - 1, 0)
        idx[m & ~front] = min(base + 1, 3)
        idx[m & ~up] = min(base + 1, 3)
        for a, b, tone in folds:
            idx[self._line(a, b) & m] = tone
        self._put(m, np.array(mat, float)[idx], sep)

    def _line(self, a, b, width=1):
        im = Image.new('L', (self.w, self.h))
        ImageDraw.Draw(im).line([(a[0] - .5, a[1] - .5), (b[0] - .5, b[1] - .5)], fill=255, width=width)
        return np.array(im) > 0

    def line(self, a, b, color, width=1, sep=False, glow=False):
        self._put(self._line(a, b, width), color, sep, glow)

    def dot(self, p, color, glow=True):
        x, y = int(p[0]), int(p[1])
        if 0 <= x < self.w and 0 <= y < self.h:
            self.rgb[y, x] = color; self.a[y, x] = True; self.glow[y, x] = glow

    def finish(self, rim=(120, 140, 200), rim_power=0.45):
        """Холодный лунный контур сверху и тёмная обводка снаружи."""
        a = self.a
        up = np.zeros_like(a); up[1:] = a[:-1]
        edge = a & ~up & ~self.glow
        self.rgb[edge] = self.rgb[edge] * (1 - rim_power) + np.array(rim) * rim_power
        n = np.zeros_like(a)
        n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
        out = np.zeros((self.h, self.w, 4), np.uint8)
        out[n & ~a] = INK + (255,)
        out[a, :3] = np.clip(self.rgb[a], 0, 255); out[a, 3] = 255
        return Image.fromarray(out, 'RGBA')


def knee(hip, foot, l1, l2, bend=1):
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = min(max(math.hypot(dx, dy), abs(l1 - l2) + .1), l1 + l2 - .05)
    a = math.atan2(dy, dx)
    c = math.acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
    return hip[0] + math.cos(a - c * bend) * l1, hip[1] + math.sin(a - c * bend) * l1


def ribbon(c, start, length, n, angle, wave, phase, w0, w1, mat, droop=0.0):
    """Развевающаяся ткань: шарф, хвост волос, плащ."""
    pts = [start]; p = start
    for i in range(n):
        a = angle + math.sin(phase + i * 1.0) * wave * (i + 1) / n + droop * (i / n)
        p = ang(p, a, length / n); pts.append(p)
    for i in range(n - 1, -1, -1):
        t = i / n
        c.capsule(pts[i], pts[i + 1], mix(w0, w1, t), mix(w0, w1, (i + 1) / n), mat, sep=False, shade=-0.1 if i % 2 else 0.08)
    return pts


# Нейтральная стойка. foot — смещение ступней от центра (x, подъём).
BASE = dict(hip=0.0, lean=4.0, bob=0.0, head=0.0, back=(-5, 0), front=(5, 0),
            arm=(78, 20), off=(95, 40), blade=22.0, wind=0.0, phase=0.0, roll=0.0, skirt=0.0, shield=(8, -13, 0), two=False)


def draw(style, pose, size, foot):
    """style — внешний вид, pose — поза, foot — где на кадре стоит боец."""
    c = Canvas(*size); s = style['scale']; P = {**BASE, **pose}
    gx, gy = foot
    leg = style['leg'] * s
    hip = (gx + P['hip'] * s, gy - leg * 1.86 + P['bob'] * s)
    up = P['lean'] - 90
    chest = ang(hip, up, style['torso'] * s)
    neck = ang(chest, up, 1.5 * s)
    head = ang(neck, up + P['head'], 4.0 * s)
    w = style['width'] * s
    side = up + 90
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
        if 'kneepad' in m: c.ellipse(k, 2.2 * s, 2.2 * s, m['kneepad'], shade=shade)
    ctx['knees'] = knees

    # полы одежды от пояса, следуют за коленями
    sk = style['skirt'] * s
    if sk:
        kb, kf = knees['back'][0], knees['front'][0]
        lo = min(kb[0], kf[0], hip[0] - w * .6) - (1.4 + P['skirt'] * .5) * s; hi = max(kb[0], kf[0], hip[0] + w * .6) + 1.2 * s
        y = hip[1] + sk
        c.poly([ang(hip, side, -w * .62), ang(hip, side, w * .62), (hi, y - 1.0 * s), ((lo + hi) / 2 + 1 * s, y + .8 * s), (lo - P['skirt'] * .6 * s, y - P['skirt'] * .35 * s)], m['skirt'],
               folds=[(hip, ((lo + hi) / 2, y), 0), (ang(hip, side, w * .4), (hi - 2 * s, y), 0)])
    # торс
    c.poly([ang(chest, side, -w * .55), ang(chest, side, w * .55), ang(hip, side, w * .56), ang(hip, side, -w * .56)], m['torso'], base=2 if style.get('bright') else 1,
           folds=[(ang(chest, side, w * .15), ang(hip, side, w * .5), 3), (ang(chest, side, -w * .5), ang(hip, side, -w * .1), 0)])
    c.capsule(ang(chest, side, -w * .34), ang(chest, side, w * .34), 1.9 * s, 1.9 * s, m['torso'], sep=False)
    c.capsule(ang(hip, side, -w * .5), ang(hip, side, w * .5), 1.15 * s, 1.15 * s, m['sash'])
    for fn in style.get('body', ()): fn(ctx)
    c.capsule(chest, head, 1.6 * s, 1.6 * s, m['skin'], sep=False, shade=-.4)
    c.ellipse(head, style.get('head', 3.7) * s, 4.0 * s, m['skin'])
    for fn in style.get('face', ()): fn(ctx)

    def weapon():
        if P.get('weapon', True): style['weapon'](ctx)
    if style.get('weapon_behind_arm', True): weapon()
    limb(shoulder_f, el_f, hand_f, style['arm_w'] * 1.08, style['arm_w'] * .85, m['sleeve'], .12)
    c.ellipse(hand_f, 1.45 * s, 1.45 * s, m['skin'], sep=False)
    for fn in style.get('front', ()): fn(ctx)
    return c.finish(style.get('rim', (120, 140, 200)), style.get('rim_power', .45))


def katana(length, hi, lo, guard=(150, 120, 70), wrap=(40, 28, 44), width=1, glow=True):
    def fn(k):
        c, s, P = k['c'], k['s'], k['P']; h = k['hand_f']; a = P['blade']
        c.line(ang(h, a + 180, 4.6 * s), ang(h, a, 1.5 * s), wrap, width=max(2, round(1.5 * s)), sep=True)
        root = ang(h, a, 2 * s); tip = ang(root, a, length * s)
        n = a + 90 if math.cos(math.radians(a)) >= 0 else a - 90
        for i in range(width):
            o = ang((0, 0), n, i + 1)
            t = ang(root, a, length * s * (1 - .1 * (i + 1)))
            c.line((root[0] + o[0], root[1] + o[1]), (t[0] + o[0], t[1] + o[1]), lo, sep=False, glow=glow)
        c.line(root, tip, hi, glow=glow)
        c.line(ang(root, a + 90, 1.6 * s), ang(root, a - 90, 1.6 * s), guard, sep=False)
    return fn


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


def strike(ready, wind, hit, end, per=3):
    """Удар: замах, сам удар и возврат по per кадров.
    Первый кадр удара уже почти на полном размахе: на нём игра замирает при попадании."""
    a = [blend(ready, wind, t) for t in (.55, .92, 1.0)]
    b = [blend(wind, hit, .82), hit, blend(hit, end, .35)]
    c = [end, blend(end, ready, .35), blend(end, ready, .75)]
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
