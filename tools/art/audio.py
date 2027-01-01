"""Музыка и звуки, синтез без чужих записей. Запуск из корня: python3 tools/art/audio.py

Мелодии — в функциях title(), village(), dojo(), cave(), boss(). Ноты: 'D4', 'Eb5'.
Хвосты нот и эхо заворачиваются в начало, поэтому циклы звучат без шва."""
import math, os, subprocess, sys, wave
import numpy as np

R = 32000
MUSIC, SFX = 'assets/audio/music/', 'assets/audio/sfx/'
rng = np.random.default_rng(5)
STEP = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def hz(n):
    if not isinstance(n, str): return float(n)
    k = STEP[n[0]] + (1 if '#' in n else -1 if 'b' in n else 0)
    return 440.0 * 2 ** ((k + 12 * (int(n[-1]) + 1) - 69) / 12)


def tm(s): return np.arange(int(R * s)) / R


def band(n, lo, hi, soft=.35):
    """Шум в полосе частот."""
    f = np.fft.rfft(rng.normal(size=n)); q = np.fft.rfftfreq(n, 1 / R) + 1e-3
    g = np.exp(-(np.clip(np.log2(lo / q), 0, None) / soft) ** 2) * np.exp(-(np.clip(np.log2(q / hi), 0, None) / soft) ** 2)
    v = np.fft.irfft(f * g, n); return v / (np.std(v) + 1e-9) * .33


def ad(t, a, d): return np.minimum(t / max(a, 1e-4), 1) * np.exp(-np.maximum(t - a, 0) / d)


# --- Инструменты ---------------------------------------------------------------
def pluck(f, dur=2.6, bright=1.0, decay=1.0, pos=.17, bend=0.0):
    """Кото: струна с быстрым угасанием верхних гармоник."""
    t = tm(dur); out = np.zeros_like(t); bendv = 1 + bend * np.exp(-t * 14)
    ph = 2 * np.pi * f * np.cumsum(bendv) / R
    for n in range(1, 26):
        if f * n > R * .45: break
        a = abs(math.sin(math.pi * n * pos)) / n ** (1.35 - .35 * bright)
        out += a * np.sin(ph * n * (1 + .00012 * n * n)) * np.exp(-t * (.9 + .5 * n ** 1.25) / decay)
    k = int(.012 * R); out[:k] += band(k, 1500, 6000) * np.linspace(1, 0, k) * .35 * bright
    return out * np.minimum(t / .002, 1) * np.minimum((dur - t) / .05, 1) * .6


def shamisen(f, dur=.7): 
    t = tm(dur); s = pluck(f, dur, 1.7, .28, .1, .01); k = min(len(t), int(.03 * R)); s[:k] += band(k, 700, 3500) * np.linspace(1, 0, k) ** 2 * .7
    return np.tanh(s * 2.2) * .55


def flute(f, dur, breath=1.0, bend=-.045):
    """Сякухати: дыхание, вибрато к концу ноты и подъезд снизу."""
    t = tm(dur); e = np.minimum(t / .09, 1) * np.minimum((dur - t) / min(.22, dur * .4), 1)
    vib = 1 + .006 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - .35) / .5, 0, 1); ph = 2 * np.pi * f * np.cumsum(vib * (1 + bend * np.exp(-t * 16))) / R
    s = np.sin(ph) + .28 * np.sin(2 * ph) + .13 * np.sin(3 * ph) + .04 * np.sin(4 * ph)
    n = band(len(t), f * .9, f * 3.2) * (.16 + .6 * np.exp(-t * 11)) * breath
    return (s * (.86 + .14 * np.sin(2 * np.pi * 5.1 * t + 1) * np.clip(t - .35, 0, 1)) + n) * e * .34


def taiko(f=62, dur=1.1, hard=1.0):
    t = tm(dur); ph = 2 * np.pi * np.cumsum(f * (1 + 1.1 * np.exp(-t * 32))) / R
    s = np.sin(ph) * np.exp(-t * 4.8) + .4 * np.sin(ph * 1.59) * np.exp(-t * 10); k = int(.05 * R)
    s[:k] += band(k, 180, 2200) * np.exp(-np.arange(k) / R * 80) * 1.3 * hard
    return np.tanh(s * 1.5) * .75


def rim(dur=.12, f=880):
    t = tm(dur); return (np.sin(2 * np.pi * f * t) + .6 * np.sin(2 * np.pi * f * 1.73 * t) + band(len(t), 1200, 5000) * .8) * np.exp(-t * 55) * .4


def bell(f, dur=6.0, decay=1.6):
    t = tm(dur); return sum(a * np.sin(2 * np.pi * f * r * t + r) * np.exp(-t / (decay * d)) for r, a, d in ((1, 1, 1), (2.01, .5, .7), (2.76, .42, .55), (4.07, .22, .35), (5.4, .17, .25), (8.93, .07, .12))) * np.minimum(t / .003, 1) * .3


def pad(fs, dur, dark=1.0, attack=2.0):
    """Мягкий хор из расстроенных голосов."""
    t = tm(dur); out = np.zeros((2, len(t)))
    for f in fs:
        for c in (0, 1):
            for det in (-.0035, .0009, .004):
                lfo = .7 + .3 * np.sin(2 * np.pi * rng.uniform(.05, .13) * t + rng.uniform(0, 6.3))
                for n in range(1, 9):
                    out[c] += np.sin(2 * np.pi * f * n * (1 + det) * t + rng.uniform(0, 6.3)) * lfo / n ** (1.5 + .5 * dark)
    e = np.minimum(t / attack, 1) * np.minimum((dur - t) / attack, 1); return out * e * .045


def gong(dur=5.0, f=86):
    t = tm(dur); s = sum(rng.uniform(.4, 1) * np.sin(2 * np.pi * f * r * t + rng.uniform(0, 6)) * np.exp(-t / (1.7 / r ** .55)) for r in (1, 1.48, 1.97, 2.56, 3.1, 3.9, 4.7, 6.2, 7.7))
    return (s * .13 + band(len(t), 900, 5000) * np.minimum(t / .25, 1) * np.exp(-t * 1.7) * .16) * np.minimum(t / .006, 1)


# --- Сведение ------------------------------------------------------------------
class Track:
    def __init__(self, bpm, beats):
        self.spb = 60 / bpm; self.n = int(round(beats * self.spb * R)); self.dry = np.zeros((2, self.n)); self.wet = np.zeros((2, self.n))

    def add(self, beat, snd, gain=1.0, pan=0.0, send=.3):
        i = int(beat * self.spb * R) + int(rng.normal(0, .0025) * R)
        s = snd if snd.ndim == 2 else np.stack([snd * math.cos((pan + 1) * math.pi / 4), snd * math.sin((pan + 1) * math.pi / 4)]) * 1.2
        idx = (i + np.arange(s.shape[1])) % self.n
        for c in (0, 1): np.add.at(self.dry[c], idx, s[c] * gain); np.add.at(self.wet[c], idx, s[c] * gain * send)

    def finish(self, name, room=2.4, level=-19.0, dark=3600):
        m = min(int(room * 2.2 * R), self.n); t = np.arange(m) / R; out = self.dry.copy(); q = np.fft.rfftfreq(self.n, 1 / R)
        for c in (0, 1):  # зал: свёртка по кругу
            ir = np.zeros(self.n); ir[:m] = band(m, 160, dark) * np.exp(-t * 6.9 / room) * np.minimum(t / .015, 1); ir /= math.sqrt((ir ** 2).sum())
            out[c] += np.fft.irfft(np.fft.rfft(self.wet[c]) * np.fft.rfft(ir), self.n) * 1.15
            out[c] = np.fft.irfft(np.fft.rfft(out[c]) * (q > 28), self.n)
        out *= 10 ** (level / 20) / np.sqrt((out ** 2).mean()); out = np.tanh(out * 1.05) / 1.05
        out *= min(1, .93 / np.abs(out).max())
        os.makedirs(MUSIC, exist_ok=True); raw = (out.T * 32767).astype('<i2').tobytes()
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3', '-map_metadata', '-1', '-fflags', '+bitexact', MUSIC + name + '.ogg'], input=raw, check=True)
        return out


def line(tr, inst, start, notes, gain=1.0, pan=0.0, send=.35, hold=1.0):
    """notes: 'D4:2 Eb4:1 -:1' — нота и длительность в долях."""
    b = start
    for tok in notes.split():
        n, d = tok.split(':'); d = float(d)
        if n != '-':
            for one in n.split('+'): tr.add(b, inst(hz(one), d * tr.spb * hold), gain * rng.uniform(.9, 1.06), pan, send)
        b += d
    return b


koto = lambda f, d: pluck(f, 3.0, .9)
soft = lambda f, d: pluck(f, 3.4, .45, 1.3, .3)
shaku = lambda f, d: flute(f, max(d, .3))
sham = lambda f, d: shamisen(f)
# Тема игры: фраза, которую через два такта повторяет «эхо» — тише и другим голосом.
THEME_A = 'A4:1.5 Bb4:.5 A4:1 F4:1 D4:3 -:1'
THEME_B = 'D5:1.5 C5:.5 A4:1 Bb4:1 A4:3 -:1'
THEME_C = 'F4:1 G4:1 A4:1.5 Bb4:.5 G4:3 -:1'
THEME_D = 'Eb4:1.5 D4:.5 C4:1 Eb4:1 D4:3 -:1'


def wind(tr, gain, lo=220, hi=900):
    for c in (0, 1):
        n = band(tr.n, lo, hi); t = np.arange(tr.n) / tr.n * 2 * np.pi
        k = int(.5 * R); n[:k] = n[:k] * np.linspace(0, 1, k) + np.roll(n, k)[:k] * 0
        n[-k:] *= np.linspace(1, 0, k)
        tr.dry[c] += n * gain * (.55 + .28 * np.sin(3 * t + c) + .17 * np.sin(7 * t + 2 * c))


def title():
    tr = Track(66, 64)
    for i, ch in enumerate((('D2', 'A2', 'D3', 'F3'), ('Bb1', 'F2', 'D3', 'F3'), ('G1', 'D2', 'Bb2', 'D3'), ('A1', 'E2', 'A2', 'D3'))):
        for r in (0, 32): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.4 * tr.spb, 1, 2.2), 1.5, send=.5)
    for r, voice, g, p in ((0, shaku, .8, -.15), (32, shaku, .8, -.15)):
        for i, th in enumerate((THEME_A, THEME_B, THEME_C, THEME_D)):
            line(tr, voice, r + i * 8, th, g, p, .6); line(tr, soft, r + i * 8 + 4, th.replace(':3 ', ':2.5 '), .26, .45, .8)
    for i, ar in enumerate(('D3 A3 D4 F4', 'Bb2 F3 Bb3 D4', 'G2 D3 G3 Bb3', 'A2 E3 A3 D4') * 2):
        for k, n in enumerate(ar.split() + ['A4', ar.split()[2]]): tr.add(i * 8 + k * 1.0, koto(hz(n), 1), .42 if i < 4 else .5, -.4 + k * .16, .4)
    for b in (0, 32): tr.add(b, gong(), .55, 0, .6)
    for b in (16, 48): tr.add(b, bell(hz('D5')), .22, .3, .8)
    wind(tr, .10); return tr.finish('title', 3.2, -20)


def village():
    tr = Track(76, 96)
    for i, ch in enumerate((('D2', 'A2', 'D3'), ('D2', 'Bb2', 'F3'), ('C2', 'G2', 'Eb3'), ('A1', 'E2', 'A2'), ('Bb1', 'F2', 'D3'), ('G1', 'D2', 'Bb2'))):
        for r in (0, 48): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.6 * tr.spb, 1.3, 2.0), 1.5, send=.5)
    ost = ('D3:.5 -:.5 A3:.5 D4:.5 Eb4:1 D4:.5 A3:.5 -:1 G3:.5 A3:.5 D3:2', 'D3:.5 -:.5 Bb3:.5 D4:.5 F4:1 D4:.5 Bb3:.5 -:1 A3:.5 Bb3:.5 D3:2', 'C3:.5 -:.5 G3:.5 C4:.5 Eb4:1 D4:.5 C4:.5 -:1 G3:.5 Bb3:.5 C3:2', 'A2:.5 -:.5 E3:.5 A3:.5 Bb3:1 A3:.5 E3:.5 -:1 D3:.5 E3:.5 A2:2',
           'Bb2:.5 -:.5 F3:.5 Bb3:.5 D4:1 Bb3:.5 F3:.5 -:1 Eb3:.5 F3:.5 Bb2:2', 'G2:.5 -:.5 D3:.5 G3:.5 Bb3:1 A3:.5 G3:.5 -:1 D3:.5 Eb3:.5 G2:2')
    for r in (0, 48):
        for i, o in enumerate(ost): line(tr, koto, r + i * 8, o, .5, -.35, .4)
    for b, th in ((8, THEME_A), (24, THEME_D), (56, THEME_A), (64, THEME_B), (72, THEME_C), (88, THEME_D)):
        line(tr, shaku, b, th, .62, .2, .65); line(tr, soft, b + 4, th, .2, .55, .85)
    for b in range(0, 96, 8):
        tr.add(b, taiko(54), .55, 0, .4); tr.add(b + 3.5, taiko(66, .8, .6), .26, .1, .4)
        if b >= 48: tr.add(b + 4, taiko(60), .4, -.1, .4); tr.add(b + 6.5, rim(), .16, .4, .5); tr.add(b + 7, rim(), .22, .4, .5)
    wind(tr, .13); return tr.finish('village', 2.8, -21)


def dojo():
    tr = Track(60, 64)
    for i, ch in enumerate((('D2', 'A2', 'F3'), ('F2', 'C3', 'A3'), ('G2', 'D3', 'Bb3'), ('C2', 'G2', 'E3'))):
        for r in (0, 32): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.2 * tr.spb, 1.5, 2.2), 1.3, send=.4)
    a = ('D3:1 A3:1 D4:1 F4:1 A4:2 G4:1 F4:1', 'F3:1 C4:1 F4:1 A4:1 C5:2 A4:1 G4:1', 'G3:1 D4:1 G4:1 A4:1 Bb4:2 A4:1 G4:1', 'C3:1 G3:1 C4:1 E4:1 G4:3 -:1')
    b = ('D3+A4:1 A3:1 D4+C5:1 A4:1 F4:2 G4:1 A4:1', 'F3+C5:1 C4:1 F4+D5:1 C5:1 A4:2 G4:1 F4:1', 'G3+Bb4:1 D4:1 G4+A4:1 G4:1 D4:2 F4:1 G4:1', 'C3+E4:1 G3:1 C4+G4:1 F4:1 D4:3 -:1')
    for i, o in enumerate(a + b): line(tr, soft, i * 8, o, .8, -.2 + .4 * (i % 2), .4)
    for i, o in ((4, 'A4:4 C5:2 D5:2'), (5, 'C5:5 -:3'), (6, 'D5:3 C5:1 Bb4:2 A4:2'), (7, 'G4:5 -:3')): line(tr, shaku, i * 8, o, .3, .3, .7)
    for x in (0, 16, 32, 48): tr.add(x, bell(hz('A5'), 5, 1.2), .12, .5, .8)
    return tr.finish('dojo', 2.2, -22)


def cave():
    tr = Track(60, 72)
    for i, ch in enumerate((('D1', 'D2', 'A2'), ('D1', 'Eb2', 'Bb2'), ('C1', 'C2', 'G2'))):
        for r in (0, 36): tr.add(r + i * 12, pad([hz(x) for x in ch], 14.5 * tr.spb, .9, 3.5), 2.0, send=.7)
    for b, n, p in ((3, 'A5', -.6), (10, 'Bb5', .5), (17.5, 'D6', -.2), (26, 'Eb5', .7), (33, 'A5', -.5), (41, 'D5', .3), (49.5, 'Bb5', -.7), (57, 'G5', .4), (65, 'A5', 0)):
        tr.add(b, bell(hz(n), 5, 1.0), .17, p, 1.0); tr.add(b + 1.5, bell(hz(n), 5, .8), .07, -p, 1.0)
    for b in range(0, 72):  # капли
        if rng.random() < .42:
            f = rng.uniform(900, 2100); t = tm(.12); tr.add(b + rng.random(), np.sin(2 * np.pi * f * np.cumsum(1 + 2.4 * t) / R) * np.exp(-t * 44), rng.uniform(.05, .16), rng.uniform(-.9, .9), 1.4)
    line(tr, soft, 12, 'D4:3 Eb4:3 A3:6', .4, -.3, .9); line(tr, soft, 48, 'G4:3 Eb4:3 D4:6', .4, .3, .9)
    line(tr, shaku, 24, 'A3:4 Bb3:2 A3:5', .34, .1, 1.1); line(tr, shaku, 60, 'D4:3 C4:3 A3:5', .34, -.1, 1.1)
    for b in (0, 36): tr.add(b, taiko(44, 1.6, .3), .4, 0, .9)
    wind(tr, .08, 90, 380); return tr.finish('cave', 4.0, -22, 2600)


def boss():
    tr = Track(148, 128)
    roots = ['D2', 'D2', 'Bb1', 'C2', 'D2', 'Eb2', 'G1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); part = i // 8
        for k, g in ((0, 1.0), (1.5, .7), (2, .85), (3.5, .6)): tr.add(b + k, taiko(52 if k == 0 else 60), .7 * g, 0, .18)
        for k in (.75, 1.25, 2.75, 3, 3.25): tr.add(b + k, taiko(92, .35, 1.2), .24, .45 if k < 2 else -.45, .2)
        for k in np.arange(0, 4, .5): tr.add(b + k, rim(.09, 760 if k % 1 else 980), .13, .55, .2)
        if i % 8 == 7:
            for k in np.arange(2, 4, .25): tr.add(b + k, taiko(74, .4, 1.3), .2 + k * .1, (k % 1) - .5, .25)
        t = tm(4 * tr.spb); low = sum(np.sin(2 * np.pi * r * n * t * (1 + d)) / n for n in range(1, 9) for d in (-.003, .003)); gate = np.interp((t / tr.spb * 2) % 1, (0, .06, .6, 1), (0, 1, .5, .1))
        tr.add(b, np.tanh(low * .55) * gate, .24, 0, .1)
        pat = [1, 1, 1.5, 1, 1.06, 1, 1.5, 2] if part % 2 == 0 else [2, 1.5, 2, 1, 2.12, 2, 1.5, 1]
        for k, m in enumerate(pat): tr.add(b + k * .5, shamisen(r * 2 * m, .4), .36, -.4, .2)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4)], 8.5 * tr.spb, .4, .5), .9, send=.4)
    mel = 'A4:1.5 Bb4:.5 A4:1 F4:1 D4:4 D5:1.5 C5:.5 A4:1 Bb4:1 A4:4 F4:1 G4:1 A4:1.5 Bb4:.5 G4:4 Eb4:1.5 D4:.5 C4:1 Eb4:1 D4:4'
    up = lambda s: ' '.join(x if x[0] == '-' else x.split(':')[0][:-1] + str(int(x.split(':')[0][-1]) + 1) + ':' + x.split(':')[1] for x in s.split())
    line(tr, shaku, 32, mel, .62, .15, .5); line(tr, shaku, 96, up(mel), .5, .15, .5); line(tr, koto, 98, mel, .4, -.5, .5)
    line(tr, sham, 64, 'D4:.5 Eb4:.5 D4:.5 A3:.5 G3:.5 A3:.5 D4:1 ' * 4 + 'F4:.5 G4:.5 F4:.5 D4:.5 Eb4:.5 D4:.5 A3:1 ' * 4, .5, .3, .3)
    for b in (0, 32, 64, 96): tr.add(b, gong(4.5), .6, 0, .5)
    return tr.finish('boss', 1.5, -18, 5000)


def forest():
    """Лес: флейты перекликаются, каждая фраза возвращается с другой стороны чужим голосом."""
    tr = Track(69, 96)
    for i, ch in enumerate((('D2', 'A2', 'E3'), ('Bb1', 'F2', 'C3'), ('G1', 'D2', 'A2'), ('A1', 'E2', 'Bb2'), ('F1', 'C2', 'G2'), ('Eb2', 'Bb2', 'D3'))):
        for r in (0, 48): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.8 * tr.spb, .85, 2.6), 1.5, send=.6)
    arp = ('D3 A3 E4 F4 A4 F4', 'Bb2 F3 C4 D4 F4 D4', 'G2 D3 A3 Bb3 D4 Bb3', 'A2 E3 Bb3 D4 E4 Bb3', 'F2 C3 G3 A3 C4 A3', 'Eb3 Bb3 D4 F4 Bb4 F4')
    for r in (0, 48):
        for i, a in enumerate(arp):
            for k, n in enumerate(a.split()): tr.add(r + i * 8 + (0, 1, 1.5, 3, 4.5, 6)[k], koto(hz(n), 1), .34 + (r > 0) * .06, -.45 + k * .18, .5)
    calls = ('A4:1 D5:2 C5:.5 A4:1.5 -:3', 'F4:1 A4:1.5 G4:.5 F4:2 -:3', 'D5:.75 C5:.25 A4:2 Bb4:1 A4:1.5 -:2.5', 'E4:1 F4:1 A4:3 -:3')
    for b, c, p in ((4, 0, -.5), (20, 1, .5), (36, 2, -.4), (52, 0, .5), (68, 3, -.5), (84, 2, .4)):
        line(tr, shaku, b, calls[c], .5, p, .75); line(tr, shaku, b + 3.5, calls[c], .2, -p * 1.6, 1.3); line(tr, soft, b + 6, calls[c], .16, 0, 1.3)
    for b, n in ((12, 'A5'), (30, 'E5'), (44, 'D6'), (62, 'F5'), (78, 'A5'), (92, 'D5')): tr.add(b, bell(hz(n), 5, 1.1), .12, rng.uniform(-.7, .7), 1.1)
    for b in np.arange(48, 96, 8): tr.add(b, taiko(50, 1.3, .4), .4, 0, .6); tr.add(b + 5, taiko(66, .8, .4), .2, .2, .6)
    for b in range(96):  # бамбук постукивает на ветру
        if rng.random() < .2: tr.add(b + rng.random(), rim(.1, rng.uniform(420, 700)), rng.uniform(.05, .12), rng.uniform(-.8, .8), .9)
    wind(tr, .17, 300, 1500); return tr.finish('forest', 3.4, -21, 4200)


def master():
    """Бой со Слепым мастером: внезапные паузы, в которых слышно только дыхание."""
    tr = Track(132, 128)
    roots = ['D2', 'D2', 'F2', 'D2', 'Bb1', 'C2', 'Eb2', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); quiet = i % 8 == 7
        if quiet:  # тишина: один удар ножен о землю
            tr.add(b, bell(hz('D5'), 4, .9), .3, 0, 1.0); tr.add(b + 2, rim(.12, 640), .5, 0, .9); tr.add(b + 3.5, taiko(70, .5, 1.2), .5, 0, .3)
            continue
        for k, g in ((0, 1.0), (.75, .5), (1.5, .8), (2.5, .85), (3.25, .5)): tr.add(b + k, taiko(50 if k == 0 else 62), .66 * g, 0, .2)
        for k in np.arange(0, 4, .5): tr.add(b + k, rim(.08, 900 if k % 1 else 1200), .11 + (k == 2) * .08, .5 - k * .25, .25)
        for k, m in enumerate((1, 1, 2, 1, 1.5, 1, 2.12, 2)): tr.add(b + k * .5, shamisen(r * 2 * m, .35), .4, -.35, .25)
        if i % 8 in (2, 5): tr.add(b + 3, metal((1400, 2230, 3170), .9, 5), .06, .6, .9)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4.5)], 8.6 * tr.spb, .6, .8), .8, send=.5)
    mel = 'D5:1 -:.5 A4:.5 Bb4:1 A4:1 F4:3 -:1 Eb5:1 D5:.5 C5:.5 A4:2 Bb4:1 A4:2 -:1 F4:1 G4:.5 A4:.5 D5:2 C5:1 A4:2 -:1 Eb4:1 F4:1 Eb4:1 D4:3 -:2'
    line(tr, shaku, 16, mel, .6, -.2, .5); line(tr, shaku, 80, mel, .55, -.2, .5); line(tr, koto, 81, mel, .34, .55, .7)
    line(tr, sham, 48, 'A4:.5 Bb4:.5 A4:.5 F4:.5 D4:1 -:1 G4:.5 A4:.5 G4:.5 Eb4:.5 D4:1 -:1 ' * 2, .5, .3, .4)
    for b in (0, 64): tr.add(b, gong(4.5), .55, 0, .5)
    return tr.finish('master', 1.9, -18, 5000)


def forest_sounds():
    rng2 = np.random.default_rng(5); t = tm(.9); f = 330 * (1 + .5 * np.exp(-t * 5)) * (1 + .03 * np.sin(2 * np.pi * 6.5 * t)); ph = 2 * np.pi * np.cumsum(f) / R
    save('voice', (sum(np.sin(ph * k) * a for k, a in ((1, .5), (2, .9), (3, .5), (5, .25))) + band(len(t), 800, 3200) * .5) * np.sin(np.pi * np.minimum(t / .9, 1)) ** .7 * np.exp(-t * 1.6), .6, .9)
    t = tm(.35); save('voice_burst', pad_to((0, band(len(t), 900, 6000) * np.exp(-t * 16)), (0, np.sin(2 * np.pi * np.cumsum(900 * np.exp(-t * 7)) / R) * np.exp(-t * 11) * .6)), .55, .5)
    save('master_tap', pad_to((0, rim(.14, 520) * 1.2), (0, thud(70, .4, 1.4, .6)), (.02, bell(660, 2.4, .8) * .8)), .8, 1.4)


def city():
    """Город: праздник, который никто не остановил. Шаг барабана ровный, а мелодия спотыкается."""
    tr = Track(84, 96)
    for i, ch in enumerate((('D2', 'A2', 'D3'), ('Eb2', 'Bb2', 'G3'), ('D2', 'A2', 'F3'), ('C2', 'G2', 'Eb3'), ('Bb1', 'F2', 'D3'), ('A1', 'E2', 'Bb2'))):
        for r in (0, 48): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.4 * tr.spb, 1.2, 1.8), 1.3, send=.5)
    riff = ('D3:.5 A3:.5 D4:.25 Eb4:.25 D4:.5 A3:.5 G3:.5 -:1 D3:.5 A3:.5 Bb3:.5 A3:.5 -:2', 'Eb3:.5 Bb3:.5 D4:.25 Eb4:.25 D4:.5 Bb3:.5 G3:.5 -:1 Eb3:.5 G3:.5 Bb3:.5 G3:.5 -:2', 'D3:.5 A3:.5 F4:.25 Eb4:.25 D4:.5 A3:.5 F3:.5 -:1 D3:.5 F3:.5 A3:.5 D4:.5 -:2',
            'C3:.5 G3:.5 Eb4:.25 D4:.25 C4:.5 G3:.5 Eb3:.5 -:1 C3:.5 G3:.5 Bb3:.5 C4:.5 -:2', 'Bb2:.5 F3:.5 D4:.25 C4:.25 Bb3:.5 F3:.5 D3:.5 -:1 Bb2:.5 D3:.5 F3:.5 Bb3:.5 -:2', 'A2:.5 E3:.5 Bb3:.25 A3:.25 G3:.5 E3:.5 -:1.5 A2:.5 Bb2:.5 E3:.5 A3:.5 -:2')
    for r in (0, 48):
        for i, x in enumerate(riff): line(tr, sham, r + i * 8, x, .42 + (r > 0) * .06, -.35, .35)
    for b in range(0, 96, 4):  # далёкая процессия
        tr.add(b, taiko(56, .9, .5), .34, .3, .8); tr.add(b + 2, taiko(70, .6, .5), .2, .3, .8); tr.add(b + 2.5, taiko(70, .6, .4), .13, .3, .8); tr.add(b + 3, metal((1900, 2870, 4100), .5, 9, .2), .05, -.5, .9)
    for b, th, p in ((8, THEME_A, .2), (24, THEME_C, -.2), (56, THEME_B, .2), (72, THEME_D, -.2), (88, THEME_D, .2)): line(tr, shaku, b, th, .46, p, .75)
    for b, th in ((40, THEME_D), (64, THEME_A), (80, THEME_C)): line(tr, soft, b, th, .3, .5, .9)
    for b, n in ((6, 'D6'), (22, 'A5'), (38, 'Eb6'), (54, 'D6'), (70, 'Bb5'), (86, 'A5')): tr.add(b, bell(hz(n), 4, .8), .1, rng.uniform(-.8, .8), 1.2)
    wind(tr, .09, 160, 620); return tr.finish('city', 2.6, -21, 4000)


def widow():
    """Бой с Красной вдовой: свадебный вальс, в котором барабаны бьют не в такт."""
    tr = Track(152, 144)  # такт из трёх долей
    roots = ['D2', 'D2', 'Bb1', 'A1', 'G1', 'G1', 'Eb2', 'A1']
    for i in range(48):
        b = i * 3; r = hz(roots[(i // 2) % 8]); heavy = i // 8 % 3 == 2
        tr.add(b, taiko(50), .72, 0, .2); tr.add(b + 1, taiko(74, .5, .8), .3, .3, .25); tr.add(b + 2, taiko(74, .5, .8), .34, -.3, .25)
        if heavy or i % 4 == 3: [tr.add(b + k, taiko(64, .5, 1.1), .3, k - 1, .2) for k in (.5, 1.5, 2.5)]
        for k in np.arange(0, 3, .5): tr.add(b + k, rim(.07, 1050 if k % 1 else 820), .1, .55, .25)
        for k, m in enumerate((1, 1.5, 2, 1.5, 2.12, 2) if i % 2 else (1, 1.5, 2, 2.4, 2, 1.5)): tr.add(b + k * .5, shamisen(r * 2 * m, .4), .36, -.4, .25)
    for i in range(24): tr.add(i * 6, pad([hz(roots[i % 8]) * k for k in (2, 3, 4.76)], 6.6 * tr.spb, .5, .6), .85, send=.45)
    mel = 'D5:2 Eb5:1 D5:1 Bb4:1 A4:1 A4:3 -:3 G4:2 A4:1 Bb4:1 A4:1 G4:1 F4:3 -:3 D5:2 F5:1 Eb5:1 D5:1 C5:1 Bb4:3 A4:3 G4:1 A4:1 Bb4:1 A4:2 Eb4:1 D4:3 -:3'
    line(tr, lambda f, d: bell(f * 2, 2.2, .45) * .9, 0, mel, .34, .25, .8)  # музыкальная шкатулка
    line(tr, shaku, 48, mel, .6, -.15, .5); line(tr, koto, 48, mel, .34, .5, .5); line(tr, shaku, 96, mel, .56, -.15, .5); line(tr, lambda f, d: bell(f * 2, 2.2, .45) * .9, 97, mel, .2, .5, .9)
    for b in (0, 48, 96): tr.add(b, gong(4.0), .5, 0, .5)
    return tr.finish('widow', 1.8, -18, 5000)


def quarter():
    """Квартал красных фонарей: тёплый праздник, где мелодия всё время начинается сначала."""
    tr = Track(92, 96)
    for i, ch in enumerate((('D2', 'A2', 'F3'), ('G2', 'D3', 'Bb3'), ('C2', 'G2', 'E3'), ('F2', 'C3', 'A3'), ('Bb1', 'F2', 'D3'), ('A1', 'E2', 'C#3'))):
        for r in (0, 48): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.0 * tr.spb, 1.0, 1.4), 1.15, send=.5)
    riff = ('D4:.5 F4:.5 A4:.5 F4:.5 D4:1 A3:1 D4:.5 F4:.5 A4:1 -:2', 'G3:.5 Bb3:.5 D4:.5 Bb3:.5 G4:1 D4:1 F4:.5 D4:.5 Bb3:1 -:2', 'C4:.5 E4:.5 G4:.5 E4:.5 C4:1 G3:1 C4:.5 D4:.5 E4:1 -:2',
            'F3:.5 A3:.5 C4:.5 F4:.5 A4:1 F4:1 E4:.5 D4:.5 C4:1 -:2', 'Bb3:.5 D4:.5 F4:.5 D4:.5 Bb3:1 F3:1 Bb3:.5 C4:.5 D4:1 -:2', 'A3:.5 C#4:.5 E4:.5 C#4:.5 A3:1 E3:1 A3:.5 Bb3:.5 C#4:1 -:2')
    for r in (0, 48):
        for i, x in enumerate(riff): line(tr, sham, r + i * 8, x, .4, -.35, .35)
    for b in range(0, 96, 4):
        tr.add(b, taiko(64, .8, .5), .3, .2, .5); tr.add(b + 1.5, taiko(88, .4, .5), .14, -.3, .5); tr.add(b + 2, taiko(72, .6, .5), .22, .2, .5)
        for k in (1, 3): tr.add(b + k, rim(.06, 1500), .07, .5, .4)
    mel = 'A4:1.5 Bb4:.5 A4:1 F4:1 G4:2 A4:2 D5:1.5 C5:.5 Bb4:1 G4:1 A4:4 G4:1.5 A4:.5 G4:1 E4:1 F4:2 G4:2 A4:1.5 G4:.5 F4:1 D4:1 F4:4 D5:1.5 C5:.5 Bb4:1 A4:1 Bb4:2 F4:2 E4:1.5 F4:.5 G4:1 E4:1 C#4:4'
    line(tr, shaku, 0, mel, .5, .2, .6); line(tr, koto, 48, mel, .36, .45, .5); line(tr, soft, 48, mel, .2, -.5, .8)
    wind(tr, .04, 200, 700); return tr.finish('quarter', 2.0, -21, 4400)


def festival():
    """Бой с Распорядителем: тот же праздник, но барабан не даёт остановиться."""
    tr = Track(144, 128); roots = ['D2', 'D2', 'G1', 'A1', 'Bb1', 'Bb1', 'G1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i >= 16
        for k, g in ((0, .75), (1.5, .4), (2, .6), (3, .35), (3.5, .45)): tr.add(b + k, taiko(52 if k in (0, 2) else 74, .6, 1.0), g, (k - 2) * .15, .2)
        if hot or i % 4 == 3: [tr.add(b + k, taiko(92, .35, 1.1), .24, .4, .2) for k in (.5, 1, 2.5, 2.75, 3.25)]
        for k in np.arange(0, 4, .5): tr.add(b + k, rim(.06, 1300 if k % 1 else 900), .1, -.5, .2)
        for k, m in enumerate((1, 1.5, 2, 1.5, 2.4, 2, 1.5, 1.2)): tr.add(b + k * .5, shamisen(r * 2 * m, .35), .34, -.35, .2)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4.76)], 8.6 * tr.spb, .5, .5), .75, send=.4)
    mel = 'D5:.5 F5:.5 A5:1 F5:.5 D5:.5 A4:1 D5:.5 F5:.5 G5:1 F5:1 -:1 G4:.5 Bb4:.5 D5:1 G5:.5 F5:.5 D5:1 C#5:.5 E5:.5 G5:1 E5:1 -:1 Bb4:.5 D5:.5 F5:1 Bb5:.5 A5:.5 F5:1 D5:.5 F5:.5 A5:1 F5:1 -:1 G5:1 F5:.5 E5:.5 D5:1 Bb4:1 A4:1 C#5:1 E5:1 A5:1'
    line(tr, shaku, 0, mel, .62, .1, .4); line(tr, sham, 32, mel, .5, .3, .3); line(tr, shaku, 64, mel, .6, .1, .4); line(tr, koto, 64, mel, .34, .5, .4); line(tr, shaku, 96, mel, .62, -.1, .4); line(tr, lambda f, d: bell(f * 2, 1.8, .4) * .8, 96, mel, .18, .5, .7)
    for b in (0, 64): tr.add(b, gong(4.0), .5, 0, .5)
    return tr.finish('festival', 1.6, -18, 5400)


def vein():
    """Погоня и бой с Жилой: стук колёс, цепи и то, что ползёт следом."""
    tr = Track(156, 128); roots = ['E2', 'E2', 'F2', 'E2', 'C2', 'C2', 'D2', 'B1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i % 16 >= 8
        for k in np.arange(0, 4, .5): tr.add(b + k, taiko(58 if k % 2 == 0 else 80, .4, 1.1), .62 if k % 2 == 0 else .26, (k % 1) - .25, .15)
        for k in (0, .25, 2, 2.25): tr.add(b + k, rim(.07, 520), .22, .4, .2)  # стык рельсов
        if hot: [tr.add(b + k, metal((980, 1710, 2630), .25, 14, .5), .14, -.5, .3) for k in (1, 3, 3.5)]
        for k, m in enumerate((1, 1, 2, 1, 1.06, 1, 1.5, 1.41)): tr.add(b + k * .5, shamisen(r * 2 * m, .3), .36, -.3, .15)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 2, 2.83)], 8.6 * tr.spb, .4, .3), 1.0, send=.35)
    mel = 'E4:2 F4:1 E4:1 B4:3 A4:1 G4:2 F4:2 E4:4 C5:2 B4:1 A4:1 F4:3 E4:1 D4:2 F4:2 B3:4'
    for b, g in ((0, .5), (32, .6), (64, .6), (96, .66)): line(tr, shaku, b, mel, g, .15, .45)
    line(tr, sham, 64, mel, .4, .45, .3); line(tr, sham, 96, mel, .46, .45, .3)
    for b in (0, 32, 64, 96): tr.add(b, gong(3.4, 74), .5, 0, .4)
    return tr.finish('vein', 1.4, -18, 4800)


def quarter_sounds():
    save('drum', pad_to((0, thud(84, .5, 1.4, .9, 120, 1800, 9)), (0, rim(.05, 620) * .5)), .9, .5)
    n = int(1.1 * R); t = tm(1.1)[:n]; save('rumble', np.tanh(band(n, 30, 240) * np.sin(np.pi * np.minimum(t / 1.1, 1)) * (1 + .5 * np.sin(t * 60)) * 2), .8, .3)
    save('cart', pad_to((0, rim(.1, 260)), (.02, metal((420, 910, 1500), .5, 9, .6) * .6), (.12, rim(.08, 320)), (.3, rim(.08, 300) * .8), (.42, rim(.08, 340) * .8)), .6, .3)
    save('cart_stop', pad_to((0, metal((2200, 3100, 4300), .5, 6, .3) * .5), (.3, thud(90, .3, 1.2, .9)), (.32, metal((420, 910), .4, 9, .6) * .5)), .6, .3)
    save('wood_break', pad_to((0, rim(.1, 420)), (.01, thud(130, .2, .8, 1.2, 300, 3400, 18)), (.05, rim(.08, 700) * .7), (.09, rim(.06, 540) * .5)), .7, .25)


def fields():
    """Рисовые поля: песня жнецов на закате. Она никогда не заканчивается."""
    tr = Track(72, 96)
    for i, ch in enumerate((('D2', 'A2', 'F#3'), ('B1', 'F#2', 'D3'), ('G1', 'D2', 'B2'), ('A1', 'E2', 'C#3'), ('G1', 'D2', 'B2'), ('D2', 'A2', 'E3'))):
        for r in (0, 48): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.2 * tr.spb, 1.1, 1.8), 1.3, send=.5)
    song = 'F#4:1.5 A4:.5 B4:2 A4:1 F#4:1 E4:2 D4:1.5 E4:.5 F#4:2 E4:3 -:1 B3:1.5 D4:.5 E4:2 F#4:1 E4:1 D4:2 E4:1.5 F#4:.5 A4:2 F#4:3 -:1 D5:1.5 B4:.5 A4:2 B4:1 A4:1 F#4:2 E4:1.5 F#4:.5 E4:2 D4:3 -:1'
    line(tr, shaku, 0, song, .62, -.1, .65); line(tr, soft, 48, song, .34, .35, .6); line(tr, shaku, 49, song, .2, -.6, .9)
    for i, ar in enumerate(('D3 A3 E4 F#4', 'B2 F#3 D4 E4', 'G2 D3 B3 D4', 'A2 E3 C#4 E4', 'G2 D3 A3 B3', 'D3 A3 D4 E4') * 2):
        for k, n in enumerate(ar.split()): tr.add(i * 8 + k * 1.5, koto(hz(n), 1), .34, -.4 + k * .22, .4)
    for b in range(0, 96, 4):  # взмах серпов
        n = int(.35 * R); tr.add(b + 2, band(n, 1800, 6000) * np.sin(np.pi * np.arange(n) / n) ** 3, .10, -.4 if b % 8 else .4, .4); tr.add(b, taiko(58, .9, .4), .2, 0, .5)
    wind(tr, .08, 300, 1200); return tr.finish('fields', 2.8, -21, 4200)


def mother():
    """Мать урожая: колыбельная, которую поют сотни голосов под удары по пустым мешкам."""
    tr = Track(132, 128); roots = ['D2', 'D2', 'Bb1', 'C2', 'D2', 'D2', 'G1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i % 16 >= 8
        for k, g in ((0, .8), (1, .3), (2, .66), (2.75, .34), (3, .3)): tr.add(b + k, taiko(50 if k in (0, 2) else 76, .7, 1.0), g, (k - 2) * .15, .25)
        for k in np.arange(.5, 4, 1): n = int(.12 * R); tr.add(b + k, band(n, 900, 5200) * np.exp(-np.arange(n) / R * 34), .2, .4, .2)
        if hot: [tr.add(b + k * .5, shamisen(r * 2 * m, .35), .32, -.35, .2) for k, m in enumerate((1, 1, 1.5, 1, 1.2, 1, 1.5, 1.33))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 2, 3, 4.76)], 8.8 * tr.spb, .6, .5), 1.1, send=.45)
    lull = 'F4:1.5 A4:.5 Bb4:2 A4:1 F4:1 E4:2 D4:1.5 E4:.5 F4:2 E4:4 Bb3:1.5 D4:.5 E4:2 F4:1 E4:1 D4:2 E4:1.5 F4:.5 C#4:2 D4:4'
    for b, g in ((0, .5), (32, .6), (64, .62), (96, .66)):
        line(tr, shaku, b, lull, g, .1, .5)
        for d, pn in ((.12, -.6), (.3, .6)): line(tr, shaku, b + d, lull, g * .4, pn, .8)
    line(tr, koto, 64, lull, .4, .4, .4); line(tr, koto, 96, lull, .44, -.4, .4)
    for b in (0, 32, 64, 96): tr.add(b, gong(4.0, 80), .5, 0, .5)
    return tr.finish('mother', 1.8, -18, 5000)


def mask():
    """Дуэль с Маской: тема Рэя, сыгранная чужими руками, быстрее и злее."""
    tr = Track(150, 128); roots = ['D2', 'D2', 'F2', 'E2', 'Bb1', 'Bb1', 'C2', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i >= 8
        for k in np.arange(0, 4, .5): tr.add(b + k, rim(.05, 1700 if k % 1 else 1100), .12, .5 - k * .2, .2)
        for k, g in ((0, .66), (1.5, .4), (2.5, .5), (3.5, .3)): tr.add(b + k, taiko(60 if k in (0, 2.5) else 84, .5, 1.1), g, (k - 2) * .15, .2)
        if hot: [tr.add(b + k * .5, shamisen(r * 2 * m, .3), .36, -.35, .15) for k, m in enumerate((1, 1.5, 2, 1.5, 2.38, 2, 1.5, 2))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3)], 8.6 * tr.spb, .4, .4), .9, send=.4)
    for i, th in enumerate((THEME_A, THEME_B, THEME_C, THEME_D) * 4): line(tr, sham if i < 8 else shaku, i * 8, th, .56, .15, .35); line(tr, shaku if i < 8 else koto, i * 8 + 2, th.replace(':3 ', ':2.5 '), .3, -.45, .6)
    for b in (0, 64): tr.add(b, bell(hz('D5')), .3, .3, .7); tr.add(b, gong(3.6), .45, 0, .5)
    return tr.finish('mask', 1.6, -18, 5600)


def field_sounds():
    n = int(.5 * R); t = np.arange(n) / R
    save('straw', pad_to((0, band(n, 1600, 7000) * np.exp(-t * 11) * (1 + .7 * np.sin(t * 210))), (.09, band(n, 900, 4200) * np.exp(-t * 18) * .6)), .6, .2)
    n = int(.6 * R); t = np.arange(n) / R; save('splash', band(n, 500, 5200) * np.minimum(t / .015, 1) * np.exp(-t * 9) + .5 * np.sin(2 * np.pi * (420 - 380 * t) * t) * np.exp(-t * 16), .65, .3)
    n = int(1.3 * R); t = np.arange(n) / R; save('lullaby', sum(flute(hz(f), 1.2)[:n] if len(flute(hz(f), 1.2)) >= n else np.pad(flute(hz(f), 1.2), (0, n - len(flute(hz(f), 1.2)))) for f in ('D4', 'F4', 'A4')) * np.minimum(t / .2, 1), .6, 1.0)
    save('blade_break', pad_to((0, metal((1900, 2830, 4100), .7, 7, .8)), (.02, metal((3100, 4700), .5, 10, .5) * .6), (.16, metal((2500, 3700), .3, 14, .3) * .4)), .75, .5)
    save('water_wheel', pad_to((0, rim(.1, 240)), (.05, band(int(.5 * R), 300, 2600) * np.exp(-np.arange(int(.5 * R)) / R * 7) * .5)), .5, .3)


def harbor():
    """Гавань: прилив дышит, а в тумане кто-то всё ещё поёт отплытие."""
    tr = Track(63, 96)
    for i, ch in enumerate((('E2', 'B2', 'F#3'), ('C2', 'G2', 'E3'), ('G1', 'D2', 'B2'), ('D2', 'A2', 'F#3'), ('A1', 'E2', 'C3'), ('B1', 'F#2', 'D3'))):
        for r in (0, 48): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.4 * tr.spb, 1.6, 2.2), 1.3, send=.6)
    song = 'B3:3 G4:1 F#4:2 E4:2 D4:3 E4:1 B3:4 E4:2 G4:2 A4:2 B4:2 F#4:6 -:2 B4:3 A4:1 G4:2 F#4:2 E4:3 D4:1 E4:4 C4:2 D4:2 E4:2 F#4:2 B3:6 -:2'
    line(tr, shaku, 0, song, .6, -.15, .75); line(tr, soft, 48, song, .3, .3, .7); line(tr, shaku, 49.5, song, .2, .6, .95)
    for i, ar in enumerate(('E3 B3 F#4 G4', 'C3 G3 D4 E4', 'G2 D3 A3 B3', 'D3 A3 E4 F#4', 'A2 E3 B3 C4', 'B2 F#3 C#4 D4') * 2):
        for k, n in enumerate(ar.split()): tr.add(i * 8 + k * 2 + .5, koto(hz(n), 1), .28, -.4 + k * .25, .5)
    for b in range(0, 96, 12):  # волна накатывает и уходит
        n = int(6.0 * R); t = np.arange(n) / n; tr.add(b, band(n, 160, 1500) * np.sin(np.pi * t) ** 2.2, .34, -.3 if b % 24 else .3, .4)
    for b in (6, 38, 70): tr.add(b, bell(hz('B4')), .22, .5, .9)
    wind(tr, .05, 220, 900); return tr.finish('harbor', 3.0, -21, 3800)


def captain():
    """Капитан Без Берега: гребцы бьют в такт, а колокол зовёт море."""
    tr = Track(116, 128); roots = ['E2', 'E2', 'C2', 'D2', 'E2', 'G2', 'A1', 'B1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i % 16 >= 6
        for k, g in ((0, .9), (1.5, .4), (2, .7), (3.5, .45)): tr.add(b + k, taiko(46 if k in (0, 2) else 70, .9, 1.0), g, (k - 2) * .15, .3)
        n = int(.5 * R); tr.add(b + 1, band(n, 400, 2600) * np.sin(np.pi * np.arange(n) / n) ** 2, .16, -.5, .3); tr.add(b + 3, band(n, 400, 2600) * np.sin(np.pi * np.arange(n) / n) ** 2, .16, .5, .3)
        if hot: [tr.add(b + k * .5, shamisen(r * 2 * m, .4), .34, -.3, .2) for k, m in enumerate((1, 1.5, 1, 2, 1.5, 1, 1.78, 1.5))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 2, 3)], 8.8 * tr.spb, .5, .6), 1.2, send=.45)
    song = 'B3:1.5 E4:.5 G4:2 F#4:1 E4:1 D4:2 E4:3 B3:1 C4:2 D4:2 E4:1.5 G4:.5 A4:2 B4:3 A4:1 G4:2 F#4:2 E4:3 D4:1 E4:4'
    for b, g in ((0, .5), (32, .62), (64, .62), (96, .68)): line(tr, shaku, b, song, g, .1, .45); line(tr, sham, b + 32 if b < 96 else b, song, .4, -.3, .3)
    for b in range(0, 128, 16): tr.add(b, bell(hz('E4')), .4, .3, .7)
    for b in (0, 32, 64, 96): tr.add(b, gong(4.4, 66), .5, 0, .5)
    return tr.finish('captain', 1.8, -18, 5200)


def harbor_sounds():
    n = int(2.4 * R); t = np.arange(n) / R; save('tide', band(n, 90, 1500) * np.sin(np.pi * np.minimum(t / 2.4, 1)) ** 1.6 + .4 * np.sin(2 * np.pi * 48 * t) * np.sin(np.pi * t / 2.4), .7, .6)
    save('ship_bell', pad_to((0, metal((392, 791, 1180, 1640, 2210), 2.0, 2.2, .8)), (.34, metal((392, 791, 1180, 1640), 1.6, 2.6, .6) * .6)), .75, 1.0)
    n = int(.7 * R); t = np.arange(n) / R; save('spout', band(n, 260, 3600) * np.minimum(t / .03, 1) * np.exp(-t * 5) + .5 * np.sin(2 * np.pi * (70 + 260 * t) * t) * np.exp(-t * 7), .7, .3)
    save('roof_crack', pad_to((0, rim(.1, 320)), (.16, rim(.08, 260) * .8), (.3, rim(.12, 210)), (.52, rim(.1, 300) * .9)), .6, .3)
    n = int(1.2 * R); t = np.arange(n) / R; save('roof_break', pad_to((0, taiko(52, 1.0, 1.1)), (0, band(n, 200, 4200) * np.exp(-t * 4.5) * (1 + .6 * np.sin(t * 90)))), .85, .5)
    save('grab', pad_to((0, rim(.05, 900) * .5), (.01, taiko(120, .2, .5))), .6, .2)
    save('swing_claws', pad_to((0, metal((3300, 5200), .16, 26, .3) * .4), (.0, band(int(.16 * R), 2600, 9000) * np.exp(-np.arange(int(.16 * R)) / R * 26))), .5, .1)


def inkhound():
    """Чернильный пёс: додзё стирают, но кто-то выбивает люк снизу."""
    tr = Track(138, 128); roots = ['D2', 'D2', 'F2', 'E2', 'D2', 'Bb1', 'G1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i >= 16
        for k, g in ((0, .95), (.75, .5), (1.5, .7), (2.5, .85), (3.25, .5)): tr.add(b + k, taiko(48 if k in (0, 2.5) else 82, .7, 1.1), g, (k - 1.6) * .18, .22)
        for k in range(8): tr.add(b + k * .5, rim(.07, 1300 if k % 2 else 900), .2 + .1 * (k % 4 == 2), .4 if k % 2 else -.4, .1)
        [tr.add(b + k * .5, shamisen(r * 2 * m, .35), .36, .25, .15) for k, m in enumerate((1, 1, 1.06, 1, 1.5, 1.41, 1.19, 1.06))]
        if hot: [tr.add(b + 2 + k * .25, shamisen(r * 4 * m, .22), .2, -.35, .25) for k, m in enumerate((2, 1.5, 1.41, 1.19, 1.06, 1, 1.06, 1.19))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 3)], 8.6 * tr.spb, .3, .6), 1.15, send=.4)
    cry = 'A4:3 Bb4:1 A4:2 F4:2 E4:3 D4:1 E4:4 F4:2 G4:1 F4:1 E4:2 C#4:2 D4:6 -:2'
    for b, g in ((0, .4), (32, .55)): line(tr, shaku, b, cry, g, -.1, .45)
    hope = 'D4:2 F4:1 G4:1 A4:3 D5:1 C5:2 Bb4:1 A4:1 G4:4 F4:2 G4:1 A4:1 Bb4:2 A4:2 A4:2 G4:2 F4:1 E4:1 D4:4'  # вторая половина: рядом Маска
    line(tr, shaku, 64, hope, .7, -.15, .5); line(tr, sham, 64, hope, .42, .35, .3); line(tr, shaku, 96, hope, .75, -.15, .5); line(tr, soft, 96.5, hope, .3, .5, .6)
    for b in (0, 32, 64, 96): tr.add(b, gong(4.0, 70), .5, 0, .5)
    return tr.finish('inkhound', 1.6, -18, 5600)


def part_one_sounds():
    save('swing_fan', pad_to((0, whoosh(.17, 1400, 6200)), (.05, whoosh(.12, 2600, 8000) * .7), (0, metal((4100, 6100), .12, 30, .2) * .2)), .5, .1)
    save('swing_fan_heavy', pad_to((0, whoosh(.32, 420, 3600, 1.2)), (.1, whoosh(.24, 1200, 6000) * .6)), .62, .25)
    n = int(.4 * R); t = np.arange(n) / R; save('bow_shot', pad_to((0, np.sin(2 * np.pi * (190 - 120 * t) * t) * np.exp(-t * 16)), (0, metal((640, 1290), .3, 14, .3) * .4), (.02, whoosh(.26, 1500, 7000) * .8)), .62, .15)
    save('arrow_stuck', pad_to((0, rim(.09, 420)), (0, taiko(150, .16, .6) * .6), (.02, metal((520, 900), .2, 20, .1) * .3)), .55, .15)
    n = int(.6 * R); t = np.arange(n) / R; save('ink', band(n, 120, 900) * np.minimum(t / .05, 1) * np.exp(-t * 6) * (1 + .7 * np.sin(2 * np.pi * (14 + 30 * t) * t)) + .3 * np.sin(2 * np.pi * (60 + 120 * t) * t) * np.exp(-t * 6), .65, .3)
    n = int(.55 * R); t = np.arange(n) / R; f = 96 + 60 * np.sin(np.pi * t / .55); ph = 2 * np.pi * np.cumsum(f) / R; save('hound', np.tanh((np.sin(ph) + .7 * np.sin(ph * 2.02) + .5 * np.sin(ph * 3.01) + band(n, 300, 2400)) * 1.6 * (1 + .5 * np.sin(2 * np.pi * 34 * t))) * np.sin(np.pi * t / .55) ** .6, .7, .3)
    n = int(1.9 * R); t = np.arange(n) / R; f = 210 + 190 * np.minimum(t / .5, 1) - 120 * np.clip((t - 1.2) / .7, 0, 1) + 5 * np.sin(2 * np.pi * 5.5 * t); ph = 2 * np.pi * np.cumsum(f) / R; save('howl', (np.sin(ph) + .45 * np.sin(ph * 2) + .25 * np.sin(ph * 3) + .25 * band(n, 400, 2600)) * np.sin(np.pi * np.minimum(t / 1.9, 1)) ** .7, .7, .9)


def sea():
    """Море без берега: ветер, скрип и песня, которую гребцы не допели."""
    tr = Track(74, 96); roots = (('D2', 'A2', 'F3'), ('Bb1', 'F2', 'D3'), ('G1', 'D2', 'Bb2'), ('A1', 'E2', 'C#3'))
    for i in range(12): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9.0 * tr.spb, 1.0, 1.6), 1.25, send=.5)
    for i in range(24):
        b = i * 4; r = hz(roots[(i // 2) % 4][0])
        for k, g in ((0, .62), (2.5, .3), (3, .42)): tr.add(b + k, taiko(44 if k < 1 else 64, 1.0, .9), g, (k - 1.5) * .2, .4)
        if i % 8 > 1: [tr.add(b + k * .5, shamisen(r * 2 * m, .4), .2, -.3, .3) for k, m in enumerate((1, 1.5, 2, 1.5, 1, 1.5, 2.4, 2))]
    song = 'D4:3 F4:1 E4:2 D4:2 C4:3 D4:1 A3:4 Bb3:2 D4:2 F4:3 E4:1 E4:4 C#4:4 D4:3 F4:1 G4:2 A4:2 Bb4:3 A4:1 F4:4 G4:2 F4:2 E4:2 C#4:2 D4:8'
    line(tr, shaku, 0, song, .5, -.1, .6); line(tr, soft, 32, song, .3, .3, .7); line(tr, shaku, 33, song, .2, .5, .9)
    for b in range(0, 96, 8): n = int(5.0 * R); t = np.arange(n) / n; tr.add(b, band(n, 120, 1700) * np.sin(np.pi * t) ** 1.8, .42, -.4 if b % 16 else .4, .4)
    wind(tr, .1, 200, 1300); return tr.finish('sea', 2.6, -20, 4200)


def umibozu():
    """Умибодзу: море дышит, барабаны гребцов, а сверху — колыбельная тех, кого не дождались."""
    tr = Track(128, 128); roots = ['D2', 'D2', 'Bb1', 'C2', 'G1', 'G1', 'A1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i % 16 >= 4
        for k, g in ((0, 1.0), (.75, .4), (1.5, .55), (2.5, .7), (3.25, .4), (3.5, .5)): tr.add(b + k, taiko(42 if k in (0, 2.5) else 68, .9, 1.1), g * .9, (k - 2) * .18, .3)
        if hot: [tr.add(b + k * .5, shamisen(r * 2 * m, .3), .34, -.3, .2) for k, m in enumerate((1, 1, 1.5, 1, 1.78, 1.5, 1.2, 1))]
        n = int(1.8 * R); tr.add(b + 2, band(n, 200, 2600) * np.sin(np.pi * np.arange(n) / n) ** 2, .16, -.5 if i % 2 else .5, .3)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 2, 3, 4.76)], 8.8 * tr.spb, .4, .6), 1.15, send=.45)
    song = 'A4:4 F4:2 G4:2 A4:3 Bb4:1 A4:4 G4:2 F4:2 D4:4 E4:2 F4:2 E4:4 D4:4 F4:2 A4:2 D5:3 C5:1 Bb4:4 A4:2 G4:2 F4:2 E4:2 D4:8'
    for b, g in ((0, .46), (64, .56)): line(tr, shaku, b, song, g, .1, .5); line(tr, soft, b, song, .3, -.3, .8)
    for b in range(0, 128, 32): tr.add(b, gong(4.6, 58), .55, 0, .5); tr.add(b + 16, bell(hz('D4')), .4, .4, .8)
    return tr.finish('umibozu', 1.8, -18, 5200)


def dawn():
    """Рассвет: впервые в мажоре."""
    tr = Track(66, 64)
    for i, ch in enumerate((('D2', 'A2', 'F#3'), ('G2', 'D3', 'B3'), ('B1', 'F#2', 'D3'), ('A1', 'E2', 'C#3')) * 2): tr.add(i * 8, pad([hz(x) for x in ch], 9.4 * tr.spb, 1.6, 2.0), 1.3, send=.6)
    for i, ar in enumerate(('D3 A3 D4 F#4 A4 F#4', 'G3 B3 D4 G4 B4 G4', 'B2 F#3 B3 D4 F#4 D4', 'A2 E3 A3 C#4 E4 C#4') * 2): [tr.add(i * 8 + k + .5, koto(hz(n), 1), .32, -.4 + k * .16, .5) for k, n in enumerate(ar.split())]
    song = 'F#4:3 A4:1 B4:2 A4:2 G4:3 F#4:1 D4:4 E4:2 F#4:2 B3:4 C#4:2 E4:2 E4:4 F#4:3 A4:1 D5:4 B4:3 A4:1 G4:4 F#4:2 D4:2 E4:4 D4:8'
    line(tr, shaku, 0, song, .5, -.1, .7); line(tr, soft, 0, song, .24, .3, .8)
    for b in range(0, 64, 16): n = int(6 * R); t = np.arange(n) / n; tr.add(b, band(n, 160, 1100) * np.sin(np.pi * t) ** 2, .2, .3, .4)
    return tr.finish('dawn', 3.0, -21, 4600)


def asagiri():
    """Асагири: рынок просыпается. Здесь никто никого не хоронит."""
    tr = Track(96, 96); roots = ('G2', 'E2', 'C2', 'D2')
    for i in range(24):
        b = i * 4; r = hz(roots[(i // 2) % 4]); tr.add(b, taiko(76, .5, .6), .3, 0, .2); tr.add(b + 2, rim(.05, 700), .16, .4, .2); tr.add(b + 3.5, rim(.05, 900), .1, -.4, .2)
        for k, m in enumerate((1, 1.5, 2, 1.5, 2.5, 2, 1.5, 2)): tr.add(b + k * .5, shamisen(r * 2 * m, .35), .2, -.35, .25)
    for i in range(12): tr.add(i * 8, pad([hz(roots[i % 4]) * k for k in (1, 2, 3)], 8.6 * tr.spb, .8, 1.0), .8, send=.5)
    song = 'D4:1 E4:1 G4:2 A4:1 G4:1 E4:2 G4:1 A4:1 B4:2 A4:4 B4:1 D5:1 B4:2 A4:1 G4:1 E4:2 D4:2 E4:1 D4:1 D4:4 E4:1 G4:1 A4:2 B4:2 A4:2 G4:1 E4:1 D4:2 E4:4 G4:2 A4:1 B4:1 A4:2 E4:2 G4:8'
    line(tr, shaku, 0, song, .42, .1, .45); line(tr, sham, 48, song, .34, -.2, .35); line(tr, shaku, 48, song, .24, .3, .6)
    for i in range(24): tr.add(i * 4 + 1, koto(hz(('B3', 'G3', 'E4', 'F#4')[(i // 2) % 4]), 1), .26, .4, .5); tr.add(i * 4 + 2.5, koto(hz(('D4', 'B3', 'G4', 'A4')[(i // 2) % 4]), 1), .22, .5, .5)
    return tr.finish('asagiri', 2.2, -20, 6000)


def hayao():
    """Хаяо: он живой, поэтому сердце слышно громче барабанов."""
    tr = Track(138, 128); roots = ['E2', 'E2', 'G2', 'A2', 'E2', 'D2', 'C2', 'B1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i % 16 >= 4
        for k, g in ((0, .9), (.5, .5), (2, .8), (2.5, .45)): tr.add(b + k, taiko(48, .6, 1.0), g, 0, .2)
        if hot:
            for k in (1, 3): tr.add(b + k, rim(.06, 600), .4, .3, .2)
            [tr.add(b + k * .5, shamisen(r * 2 * m, .28), .4, -.3 + (k % 2) * .2, .2) for k, m in enumerate((1, 1.5, 2, 1, 1.78, 1.5, 2.4, 2))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2)], 8.6 * tr.spb, .3, .5), .95, send=.35)
    song = 'E4:1.5 G4:.5 A4:2 B4:1 A4:1 G4:2 A4:1.5 B4:.5 D5:2 B4:4 A4:1 G4:1 E4:2 D4:1.5 E4:.5 G4:2 E4:2 D4:1 B3:1 C4:2 B3:2 E4:4 G4:1 A4:1 B4:2 E5:3 D5:1 B4:2 A4:2 G4:1 F#4:1 E4:2 F#4:2 D#4:2 E4:8'
    for b, g in ((0, .4), (64, .5)): line(tr, sham, b, song, g, .2, .3); line(tr, shaku, b, song, g, -.1, .35)
    for b in (0, 32, 64, 96): tr.add(b, gong(3.4, 82), .35, 0, .4)
    return tr.finish('hayao', 1.4, -18, 6000)


def sea_sounds():
    n = int(2.6 * R); t = np.arange(n) / R; e = np.sin(np.pi * np.minimum(t / 2.6, 1)) ** .8; save('sea_roar', (band(n, 60, 900) + .9 * np.sin(2 * np.pi * (52 + 9 * np.sin(t * 5)) * t) + .5 * np.sin(2 * np.pi * (79 + 12 * np.sin(t * 3.4)) * t)) * e, .9, .8)
    n = int(2.2 * R); t = np.arange(n) / R; save('sea_sigh', band(n, 300, 1900) * np.sin(np.pi * t / 2.2) ** 2 + .35 * np.sin(2 * np.pi * (440 - 60 * t) * t) * np.sin(np.pi * t / 2.2) ** 2, .6, 1.0)
    save('name_bell', pad_to((0, metal((587, 1174, 1762, 2640), 2.6, 1.6, .9)), (.5, metal((880, 1760, 2637), 2.4, 1.8, .6) * .6), (1.0, metal((1174, 2349), 2.2, 2.0, .5) * .5)), .7, 1.4)
    save('disarm', pad_to((0, metal((1240, 2710, 4100, 6200), 1.0, 5, .9)), (.02, rim(.05, 800)), (.55, metal((1800, 3900, 5600), .5, 12, .5) * .45), (.72, metal((1700, 3700), .4, 14, .4) * .3)), .8, .5)
    save('swing_kanabo', band(int(.42 * R), 120, 1500) * np.sin(np.pi * np.arange(int(.42 * R)) / (.42 * R)) ** 2 + .5 * np.sin(2 * np.pi * 62 * np.arange(int(.42 * R)) / R) * np.sin(np.pi * np.arange(int(.42 * R)) / (.42 * R)), .7, .1)
    save('tea', pad_to((0, metal((1560, 3120), .5, 9, .4) * .5), (.16, bell(hz('G5')) * .4), (.34, bell(hz('B5')) * .35), (.52, bell(hz('D6')) * .3)), .6, .8)
    n = int(.9 * R); t = np.arange(n) / R; save('mast_crack', pad_to((0, rim(.12, 240)), (.1, band(n, 160, 3000) * np.exp(-t * 6) * (1 + .7 * np.sin(t * 70))), (.55, taiko(50, .9, 1.0))), .85, .5)


def hills():
    """Чайные холмы: полдень, ветер и песня сборщиц. Слишком светлая, чтобы ей верить."""
    tr = Track(84, 96); roots = (('G2', 'D3', 'B3'), ('E2', 'B2', 'G3'), ('C2', 'G2', 'E3'), ('D2', 'A2', 'F#3'))
    for i in range(12): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9.0 * tr.spb, 1.2, 1.6), 1.1, send=.5)
    ar = ('G3 B3 D4 G4 B4 G4 D4 B3', 'E3 G3 B3 E4 G4 E4 B3 G3', 'C3 E3 G3 C4 E4 C4 G3 E3', 'D3 F#3 A3 D4 F#4 D4 A3 F#3')
    for i in range(12): [tr.add(i * 8 + k, koto(hz(n), 1), .26, -.4 + k * .1, .4) for k, n in enumerate(ar[i % 4].split())]
    for i in range(24): tr.add(i * 4 + 2, rim(.05, 640), .1, .4, .3); (tr.add(i * 4, taiko(72, .6, .6), .22, 0, .3) if i % 2 == 0 else None)
    song = 'B4:3 A4:1 G4:2 D4:2 E4:3 G4:1 E4:4 G4:3 A4:1 C5:2 B4:2 A4:6 F#4:2 B4:3 D5:1 B4:2 G4:2 B4:2 A4:1 G4:1 E4:4 C5:2 B4:2 A4:2 G4:2 A4:2 D4:2 G4:4 E4:2 G4:2 A4:4 B4:2 A4:2 G4:4 E4:2 D4:2 E4:4 D4:8'
    line(tr, shaku, 0, song, .46, -.1, .55); line(tr, soft, 0, song, .2, .3, .7); wind(tr, .07, 260, 1500)
    for b in (31, 63, 95): tr.add(b, bell(hz('E5')), .16, .5, .8)
    return tr.finish('hills', 2.6, -20, 5200)


def osei():
    """О-Сэй: молитва, которая всё быстрее. Деревянная рыба отбивает счёт."""
    tr = Track(126, 128); roots = ['E2', 'E2', 'C2', 'D2', 'A1', 'A1', 'B1', 'B1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i % 16 >= 4
        for k in range(8): tr.add(b + k * .5, rim(.07, 420 if k % 2 else 540), .34 if k % 2 == 0 else .18, .3, .25)
        for k, g in ((0, .9), (1.5, .45), (2, .7), (3.5, .5)): tr.add(b + k, taiko(46 if k in (0, 2) else 66, .8, 1.0), g * .85, (k - 2) * .16, .25)
        if hot: [tr.add(b + k * .5, shamisen(r * 2 * m, .3), .34, -.3, .2) for k, m in enumerate((1, 1.2, 1.5, 1.2, 1.78, 1.5, 1.2, 1))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 3)], 8.8 * tr.spb, .4, .6), 1.0, send=.4)
    song = 'E4:2 F4:1 E4:1 B4:4 A4:2 G4:1 F4:1 E4:4 C5:3 B4:1 A4:2 B4:2 E4:4 F4:2 G4:2 A4:2 B4:2 C5:4 B4:1 A4:1 G4:2 F4:4 E4:2 F4:1 G4:1 A4:2 F4:2 E4:8'
    for b, g in ((0, .4), (64, .5)): line(tr, shaku, b, song, g, .1, .45); line(tr, sham if b else soft, b, song, .3, -.25, .4)
    for b in range(0, 128, 16): tr.add(b, bell(hz('E4')), .34, .4, .7); (tr.add(b, gong(3.8, 70), .4, 0, .4) if b % 32 == 0 else None)
    return tr.finish('osei', 1.6, -18, 5600)


def burning():
    """Третья дуэль: тема Маски, а под ней — колыбельная у колодца, которую Рэй почти узнаёт."""
    tr = Track(152, 160); roots = ['D2', 'D2', 'F2', 'C2', 'Bb1', 'Bb1', 'G1', 'A1']
    for i in range(40):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i >= 4; quiet = 24 <= i < 28
        for k, g in ((0, 1.0), (.75, .45), (1.5, .6), (2, .8), (2.75, .45), (3.25, .5), (3.5, .6)): tr.add(b + k, taiko(44 if k in (0, 2) else 70, .6, 1.1), g * (.3 if quiet else .9), (k - 2) * .18, .2)
        if hot and not quiet:
            for k in (1, 3): tr.add(b + k, rim(.06, 760), .44, .3, .2)
            [tr.add(b + k * .5, shamisen(r * 2 * m, .26), .42, -.3 + (k % 2) * .2, .15) for k, m in enumerate((1, 2, 1.5, 2, 1.2, 2, 1.78, 1.5))]
    for i in range(20): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 3)], 8.6 * tr.spb, .3, .5), 1.0, send=.35)
    song = 'D5:1.5 C5:.5 A4:2 F4:1 G4:1 A4:2 C5:1.5 A4:.5 G4:2 F4:2 D4:2 F4:1 G4:1 A4:2 D5:2 F5:2 E5:1 D5:1 C5:2 A4:4 Bb4:1.5 A4:.5 G4:2 Bb4:2 D5:2 C5:1 Bb4:1 A4:2 G4:2 E4:2 F4:1 G4:1 A4:2 C#5:2 E5:2 D5:8'
    for b, g in ((16, .42), (112 - 32 + 32, .5)): line(tr, sham, b, song[:song.index(' D5:8')] if b > 16 else song, g, .2, .25); line(tr, shaku, b, song[:song.index(' D5:8')] if b > 16 else song, g, -.1, .3)
    lull = 'D5:2 A4:2 F4:2 A4:2 G4:3 F4:1 E4:4'
    line(tr, soft, 96, lull, .55, 0, .8); [tr.add(96 + k * 2, bell(hz(n)), .3, .3, .8) for k, n in enumerate('D5 A4 F4 A4 G4 E4 D4 A3'.split())]
    for b in (0, 16, 48, 80, 112, 136): tr.add(b, gong(3.6, 76), .45, 0, .35)
    return tr.finish('burning', 1.4, -18, 6200)


def hill_sounds():
    n = int(.5 * R); t = np.arange(n) / R; save('paper_rise', band(n, 900, 6000) * np.minimum(t * 5, 1) * np.exp(-t * 5) * (1 + .8 * np.sin(t * 140)), .5, .3)
    n = int(.22 * R); t = np.arange(n) / R; save('paper_hit', band(n, 1200, 7000) * np.exp(-t * 20), .5, .15)
    n = int(.34 * R); t = np.arange(n) / R; save('wing_open', band(n, 500, 3600) * np.sin(np.pi * t / .34) ** 1.2 * (1 + .5 * np.sin(t * 180)), .42, .2)
    n = int(.9 * R); t = np.arange(n) / R; f0 = 620 + 220 * np.sin(np.pi * t / .9); save('osei_cry', (np.sin(2 * np.pi * np.cumsum(f0) / R) * .5 + np.sin(4 * np.pi * np.cumsum(f0) / R) * .2 + band(n, 600, 2800) * .35) * np.sin(np.pi * t / .9) ** .8, .5, .6)
    save('osei_open', pad_to((0, rim(.1, 300)), (.02, taiko(56, .9, 1.0)), (.05, bell(hz('E4')) * .5)), .7, .7)
    save('refusal', pad_to((0, metal((980, 1960, 2950), 2.6, 1.4, .8)), (.02, taiko(40, 1.4, 1.0) * .8), (.9, bell(hz('D5')) * .4), (1.5, bell(hz('A4')) * .35)), .8, 1.6)


def paper():
    """Бумажный город: шелест, редкие капли туши, кото, которое всё время начинает заново."""
    tr = Track(76, 96); roots = (('D2', 'A2', 'F3'), ('Bb1', 'F2', 'D3'), ('G1', 'D2', 'Bb2'), ('A1', 'E2', 'C#3'))
    for i in range(12): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9.2 * tr.spb, 1.6, 1.8), 1.0, send=.55)
    frag = ('D4 F4 A4 D5', 'D4 F4 Bb4', 'G4 D4 Bb3 D4 G4', 'A4 C#5 E5')  # обрывки: строку не дописали
    for i in range(12): [tr.add(i * 8 + k * (.75 if i % 2 else 1), koto(hz(n), 1.4), .34, -.35 + k * .15, .5) for k, n in enumerate(frag[i % 4].split())]
    for i in range(24): tr.add(i * 4 + 3, rim(.05, 900), .09, .5, .4)
    for b in (6, 13, 27, 38, 45, 59, 70, 77, 91): tr.add(b, bell(hz('A5')), .07, -.5, .9)
    song = 'A4:4 F4:2 G4:2 A4:3 D5:1 C5:4 Bb4:4 A4:2 G4:2 F4:3 G4:1 A4:4 D5:4 C5:2 A4:2 Bb4:3 A4:1 G4:4 E4:2 F4:2 G4:2 Bb4:2 A4:8 F4:4 E4:4 D4:8'
    line(tr, shaku, 8, song, .4, .1, .6); wind(tr, .05, 900, 5200)
    return tr.finish('paper', 2.8, -21, 5200)


def crumple():
    """Город сминается: барабаны без остановки, сямисэн бежит."""
    tr = Track(168, 128); roots = ['D2', 'D2', 'F2', 'G2', 'Bb1', 'Bb1', 'C2', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8])
        for k, g in ((0, 1.0), (.5, .4), (1, .7), (1.75, .45), (2, .9), (2.5, .45), (3, .7), (3.5, .6)): tr.add(b + k, taiko(44 if k in (0, 2) else 72, .5, 1.1), g * .8, (k - 2) * .18, .2)
        for k in range(8): tr.add(b + k * .5, rim(.04, 1100 if k % 2 else 820), .22, .4, .2)
        [tr.add(b + k * .5, shamisen(r * 2 * m, .24), .42, -.25 + (k % 2) * .25, .15) for k, m in enumerate((1, 1.5, 2, 1.5, 1.2, 1.5, 2, 2.4))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 3)], 8.6 * tr.spb, .3, .5), .9, send=.35)
    song = 'D5:3 C5:1 A4:4 F4:2 G4:2 A4:4 G4:3 F4:1 D4:4 F4:2 G4:2 Bb4:4 A4:2 D5:2 F5:4 E5:2 C5:2 A4:4 C#5:4 E5:4 D5:8'
    for b in (0, 64): line(tr, sham, b, song, .42, .2, .25); line(tr, shaku, b, song, .34, -.2, .35)
    return tr.finish('crumple', 1.2, -18, 6200)


def blank():
    """Чистый лист: мелодии друзей, у которых отняли последнюю ноту."""
    tr = Track(138, 160); roots = ['E2', 'E2', 'G2', 'D2', 'C2', 'C2', 'A1', 'B1']
    for i in range(40):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i >= 2; quiet = 20 <= i < 24
        for k, g in ((0, 1.0), (1, .45), (1.5, .6), (2.5, .8), (3, .45), (3.5, .6)): tr.add(b + k, taiko(44 if k in (0, 2.5) else 68, .6, 1.1), g * (.25 if quiet else .9), (k - 2) * .18, .2)
        if hot and not quiet: tr.add(b + 2, rim(.06, 700), .46, .3, .2); [tr.add(b + k * .5, shamisen(r * 2 * m, .26), .38, -.3, .15) for k, m in enumerate((1, 1.5, 1.2, 1.5, 2, 1.5, 1.2, 1.78)) if k != 7]
    for i in range(20): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 3)], 8.6 * tr.spb, .3, .5), 1.0, send=.4)
    a = 'E4:2 G4:2 B4:3 A4:1 G4:2 E4:2 D4:4 G4:2 A4:2 B4:4 D5:2 B4:2 A4:4 C5:3 B4:1 A4:2 G4:2 E4:4 G4:2 A4:2 C5:2 B4:2 A4:2 G4:2 F#4:4 D#4:4 E4:8'
    for b, g in ((8, .42), (96, .48)): line(tr, sham, b, a if b < 90 else a[:a.index(' A4:2 G4:2 F#4')], g, .2, .25); line(tr, shaku, b, a if b < 90 else a[:a.index(' A4:2 G4:2 F#4')], g, -.1, .35)
    [tr.add(80 + k * 2, bell(hz(n)), .3, .2, .8) for k, n in enumerate('E5 B4 G4 B4 A4 F#4 D4'.split())]
    for b in range(0, 160, 32): tr.add(b, gong(3.4, 74), .42, 0, .35)
    return tr.finish('blank', 1.4, -18, 6000)


def paper_sounds():
    n = int(.4 * R); t = np.arange(n) / R; f = 900 * np.exp(-t * 9) + 160; save('ink_drop', np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t * 14) * .7 + band(n, 400, 2400) * np.exp(-t * 22) * .5, .5, .2)
    n = int(.7 * R); t = np.arange(n) / R; brush = band(n, 1200, 5200) * (np.sin(t * 2 * np.pi * 5.5) ** 2) * np.sin(np.pi * t / .7); save('write_name', pad_to((0, brush), (.42, bell(hz('D5')) * .35), (.52, bell(hz('A5')) * .25)), .55, .7)
    n = int(1.1 * R); t = np.arange(n) / R; cr = band(n, 500, 7000) * (np.random.rand(n // 400 + 1).repeat(400)[:n] ** 3) * np.sin(np.pi * t / 1.1) ** .6; save('crumple_roar', pad_to((0, cr), (0, thud(50, .9, 2, 1.0, 80, 600, 4) * .6)), .85, .4)
    save('bond_cut', pad_to((0, pluck(hz('D4'), .4, 1.0, .5) * .8), (0, whoosh(.12, 1500, 6000) * .6)), .6, .3)
    save('biwa', pad_to((0, shamisen(hz('D3'), .9)), (.05, shamisen(hz('A3'), .8)), (.1, shamisen(hz('D4'), .9) * .9)), .8, .5)
    save('face_change', pad_to((0, band(int(.5 * R), 900, 6500) * np.sin(np.pi * tm(.5) / .5) ** 2), (.2, bell(hz('E4')) * .3)), .55, .5)


def well():
    """Колодец имён: низкий гул, капли, хор на одном дыхании, имена перекликаются."""
    tr = Track(60, 80); roots = (('C2', 'G2', 'Eb3'), ('Ab1', 'Eb2', 'C3'), ('F1', 'C2', 'Ab2'), ('G1', 'D2', 'B2'))
    for i in range(10): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9.4 * tr.spb, 2.0, 2.2), 1.1, send=.6)
    for i, n in enumerate('G4 Eb4 C5 Bb4 Ab4 G4 F4 D5 C5 B4 G4 Eb5 D5 C5 G4'.split()): tr.add(3 + i * 5, bell(hz(n)), .13, (-1) ** i * .55, .95); tr.add(5 + i * 5, bell(hz(n) / 2), .05, (-1) ** i * -.6, 1.0)
    for i in range(20): tr.add(i * 4, taiko(40, 1.2, .8), .32 if i % 2 == 0 else .16, 0, .5)
    line(tr, shaku, 8, 'C5:6 Bb4:2 Ab4:4 G4:8 Eb4:4 F4:4 G4:8 C5:4 D5:4 Eb5:6 D5:2 C5:4 B4:8', .34, .1, .7); wind(tr, .07, 160, 900)
    return tr.finish('well', 3.0, -21, 4200)


def collapse():
    """Ярусы рушатся: барабаны догоняют, сямисэн скатывается вниз."""
    tr = Track(172, 128); roots = ['C2', 'C2', 'Eb2', 'F2', 'Ab1', 'Ab1', 'G1', 'G1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8])
        for k, g in ((0, 1.1), (.5, .5), (1, .5), (1.5, .8), (2, 1.0), (2.75, .5), (3, .8), (3.5, .7)): tr.add(b + k, taiko(40 if k in (0, 2) else 66, .5, 1.1), g * .8, (k - 2) * .18, .2)
        for k in range(8): tr.add(b + k * .5, rim(.04, 980 if k % 2 else 740), .2, .4, .2)
        [tr.add(b + k * .5, shamisen(r * 2 * m, .24), .42, -.25 + (k % 2) * .25, .15) for k, m in enumerate((3, 2.4, 2, 1.78, 1.5, 1.2, 1.12, 1))]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 2.4)], 8.6 * tr.spb, .3, .5), .9, send=.35)
    song = 'G5:2 F5:2 Eb5:3 D5:1 C5:4 Ab4:2 Bb4:2 C5:4 D5:3 Eb5:1 D5:2 B4:2 G4:8 C5:3 D5:1 Eb5:4 F5:2 Eb5:2 D5:4 C5:4 B4:4 C5:8'
    for b in (0, 64): line(tr, sham, b, song, .42, .2, .25); line(tr, shaku, b, song, .34, -.2, .35)
    return tr.finish('collapse', 1.2, -18, 6200)


def evening():
    """Последний вечер: флейта, кото и бубен издалека. Самая тёплая музыка игры."""
    tr = Track(84, 96); roots = (('D2', 'A2', 'F#3'), ('G2', 'D3', 'B3'), ('B1', 'F#2', 'D3'), ('A1', 'E2', 'C#3'))
    for i in range(12): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9 * tr.spb, 1.2, 1.5), .8, send=.5)
    arp = ('D4 F#4 A4 D5 A4 F#4', 'G4 B4 D5 G5 D5 B4', 'B3 D4 F#4 B4 F#4 D4', 'A3 C#4 E4 A4 E4 C#4')
    for i in range(12): [tr.add(i * 8 + k * 1.33, koto(hz(n), 1.3), .32, -.3 + k * .12, .45) for k, n in enumerate(arp[i % 4].split())]
    for i in range(48): tr.add(i * 2 + 1, rim(.05, 1300), .06, .5, .4); tr.add(i * 2, taiko(74, .4, .6), .1, -.4, .5) if i % 4 == 0 else None
    song = 'A4:3 B4:1 D5:4 B4:2 A4:2 F#4:4 G4:2 A4:2 B4:4 A4:8 D5:3 E5:1 F#5:4 E5:2 D5:2 B4:4 A4:2 F#4:2 E4:4 D4:8'
    for b in (0, 48): line(tr, shaku, b, song, .42, .1, .55)
    return tr.finish('evening', 2.4, -20, 5600)


def scribe_song():
    """Писарь: спокойный счёт, который всё ускоряется. Каждая фраза короче прошлой."""
    tr = Track(126, 160); roots = ['D2', 'D2', 'Bb1', 'C2', 'G1', 'G1', 'A1', 'A1']
    for i in range(40):
        b = i * 4; r = hz(roots[(i // 2) % 8]); hot = i >= 8
        for k, g in ((0, 1.0), (1, .4), (2, .7), (3, .45)) if not hot else ((0, 1.0), (.75, .45), (1.5, .7), (2, .8), (2.75, .45), (3.5, .7)): tr.add(b + k, taiko(46 if k in (0, 2) else 70, .6, 1.1), g * .9, (k - 2) * .18, .2)
        for k in range(4): tr.add(b + k, rim(.05, 1500), .2, .45, .25)  # счёты
        if hot: [tr.add(b + k * .5, koto(r * 2 * m, .5), .34, -.3, .2) for k, m in enumerate((1, 1.5, 2, 2.4, 2, 1.5, 1.2, 1.5))]
    for i in range(20): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 2.4)], 8.6 * tr.spb, .4, .6), 1.0, send=.4)
    a = 'D5:4 C5:2 A4:2 Bb4:4 A4:4 G4:2 A4:2 Bb4:2 C5:2 A4:8 D5:3 E5:1 F5:4 E5:2 D5:2 C5:4 Bb4:2 G4:2 A4:4 C#5:4 D5:8'
    for b, g in ((16, .44), (96, .5)): line(tr, sham, b, a, g, .2, .25); line(tr, shaku, b, a, g * .9, -.1, .4)
    [tr.add(80 + k * 2, bell(hz(n)), .3, .2, .8) for k, n in enumerate('D5 A4 F4 A4 G4 E4 C#4'.split())]
    return tr.finish('scribe_song', 1.6, -18, 6000)


def thousand():
    """Тысяча: хор, большие барабаны и мелодия вечера, сыгранная во весь голос."""
    tr = Track(148, 192); roots = ['D2', 'D2', 'F2', 'C2', 'Bb1', 'Bb1', 'G1', 'A1']
    for i in range(48):
        b = i * 4; r = hz(roots[(i // 2) % 8])
        for k, g in ((0, 1.2), (.5, .5), (1.5, .8), (2, .9), (2.5, .5), (3, .8), (3.5, .6)): tr.add(b + k, taiko(38 if k in (0, 2) else 62, .7, 1.2), g * .85, (k - 2) * .2, .25)
        [tr.add(b + k * .5, shamisen(r * 2 * m, .26), .36, -.3, .15) for k, m in enumerate((1, 2, 1.5, 2, 1.2, 2, 1.5, 2.4))]
        tr.add(b + 2, rim(.06, 700), .4, .3, .2)
    for i in range(24): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 2.4, 3)], 8.8 * tr.spb, .3, .6), 1.25, send=.5)
    a = 'A4:3 B4:1 D5:4 C5:2 A4:2 F4:4 G4:2 A4:2 Bb4:4 A4:8 D5:3 E5:1 F5:4 E5:2 D5:2 Bb4:4 A4:2 G4:2 E4:4 D4:8'
    for b, g in ((16, .46), (80, .5), (128, .54)): line(tr, sham, b, a, g, .2, .25); line(tr, shaku, b, a, g, -.1, .4)
    for b in range(0, 192, 32): tr.add(b, gong(3.6, 66), .5, 0, .4)
    return tr.finish('thousand', 1.6, -17, 6200)


def well_sounds():
    save('call_name', pad_to((0, bell(hz('G4')) * .6), (.07, bell(hz('D5')) * .5), (.16, bell(hz('G5')) * .35)), .6, .9)
    n = int(1.4 * R); t = np.arange(n) / R; cr = band(n, 60, 1400) * (np.random.rand(n // 900 + 1).repeat(900)[:n] ** 2) * np.exp(-t * 2.2); save('tower_fall', pad_to((0, cr), (0, thud(40, 1.1, 2, 1.0, 60, 500, 4) * .8), (.35, thud(52, .8, 2, 1.0, 60, 500, 4) * .5)), .9, .5)
    n = int(.6 * R); t = np.arange(n) / R; w = band(n, 700, 4200) * np.sin(np.pi * np.clip(t / .5, 0, 1)) ** 1.5; save('strike_out', pad_to((0, w), (.3, thud(70, .4, 2, .7, 80, 600, 5) * .6)), .7, .4)
    n = int(1.8 * R); t = np.arange(n) / R; f = 74 + 46 * np.sin(np.pi * np.clip(t / 1.5, 0, 1)) + 5 * np.sin(t * 40); g = np.sin(2 * np.pi * np.cumsum(f) / R); g = np.tanh(g * 3) + .5 * np.tanh(np.sin(2 * np.pi * np.cumsum(f * 1.51) / R) * 2); save('dragon_roar', (g * .5 + band(n, 300, 5200) * .7) * np.sin(np.pi * t / 1.8) ** .7, .9, .7)
    save('knock', pad_to((0, rim(.09, 420)), (.28, rim(.09, 400))), .7, .4)


def ink_tide():
    """Чернильный прилив: низкие барабаны тянут вниз, сямисэн не сдаётся."""
    tr = Track(138, 128); roots = ['D2', 'D2', 'F2', 'E2', 'Bb1', 'C2', 'A1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8])
        for k, g in ((0, 1.2), (.75, .5), (1.5, .85), (2, .9), (3, .8), (3.5, .6)): tr.add(b + k, taiko(40 if k in (0, 2) else 64, .7, 1.1), g * .85, (k - 2) * .2, .25)
        [tr.add(b + k * .5, shamisen(r * 2 * m, .26), .36, -.3, .15) for k, m in enumerate((1, 1, 1.5, 1, 1.8, 1.5, 1.2, 1.12))]
        if i % 2: tr.add(b + 2, rim(.06, 800), .35, .35, .2)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (1, 1.5, 2, 2.4)], 8.6 * tr.spb, .4, .6), 1.1, send=.45)
    a = 'D5:3 E5:1 F5:4 E5:2 C5:2 A4:4 Bb4:3 C5:1 D5:4 C5:8 A4:3 C5:1 D5:4 F5:2 E5:2 D5:4 Bb4:4 C#5:4 D5:8'
    for b, g in ((0, .44), (64, .5)): line(tr, sham, b, a, g, .2, .25); line(tr, shaku, b, a, g * .9, -.1, .4)
    return tr.finish('ink_tide', 1.4, -18, 6000)


def first_morning():
    """Первое утро: регион отбит. Птица, кото и очень мало нот."""
    tr = Track(66, 96); roots = (('G2', 'D3', 'B3'), ('C3', 'G3', 'E4'), ('E2', 'B2', 'G3'), ('D2', 'A2', 'F#3'))
    for i in range(12): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9.2 * tr.spb, 1.8, 2.0), .8, send=.55)
    arp = ('G4 B4 D5 G5', 'E4 G4 C5 E5', 'E4 G4 B4 E5', 'D4 F#4 A4 D5')
    for i in range(12): [tr.add(i * 8 + k * 2, koto(hz(n), 1.6), .3, -.3 + k * .2, .5) for k, n in enumerate(arp[i % 4].split())]
    for i in range(14):  # птица отвечает сама себе
        for k, n in enumerate(('B6', 'D7', 'B6') if i % 2 else ('A6', 'B6')): tr.add(3 + i * 6.7 + k * .28, bell(hz(n)) * .5, .05, (-1) ** i * .7, .7)
    line(tr, shaku, 8, 'D5:6 B4:2 A4:4 G4:8 A4:3 B4:1 D5:4 E5:4 D5:8 G5:6 E5:2 D5:4 B4:4 A4:4 G4:12', .36, .1, .6); wind(tr, .03, 400, 2200)
    return tr.finish('first_morning', 2.8, -21, 5600)


def five_cups():
    """Последнее чаепитие: мелодия вечера, сыгранная тихо, с музыкантшей за столом."""
    tr = Track(72, 96); roots = (('D2', 'A2', 'F#3'), ('B1', 'F#2', 'D3'), ('G2', 'D3', 'B3'), ('A1', 'E2', 'C#3'))
    for i in range(12): tr.add(i * 8, pad([hz(x) for x in roots[i % 4]], 9 * tr.spb, 1.5, 1.8), .8, send=.5)
    for i in range(48): n = roots[(i // 4) % 4]; tr.add(i * 2, shamisen(hz(n[i % 3]) * 2, .7), .3, -.2, .4)
    song = 'A4:3 B4:1 D5:4 B4:2 A4:2 F#4:4 G4:2 A4:2 B4:4 A4:8 D5:3 E5:1 F#5:4 E5:2 D5:2 B4:4 A4:2 F#4:2 E4:4 D4:8'
    line(tr, sham, 0, song, .36, .15, .4); line(tr, shaku, 48, song, .38, -.1, .55)
    [tr.add(48 + i * 8, bell(hz(n)), .08, .5, .9) for i, n in enumerate('D6 B5 G5 A5 F#5 D5'.split())]
    return tr.finish('five_cups', 2.6, -20, 5200)


def dawn_sounds():
    n = int(2.2 * R); t = np.arange(n) / R; w = band(n, 120, 1800) * np.exp(-t * 1.5) * np.clip(t / .25, 0, 1)
    save('tide_out', pad_to((0, w), (.5, bell(hz('D5')) * .4), (.8, bell(hz('A5')) * .35), (1.1, bell(hz('D6')) * .3)), .8, .9)


def city_sounds():
    t = tm(.6); save('fire', pad_to((0, whoosh(.34, 240, 1900) * 1.2), (.05, band(len(t), 500, 5200) * np.exp(-t * 7) * (.5 + .5 * (rng.random(len(t)) > .6)))), .6, .3)
    save('thread', pad_to((0, pluck(hz('A5'), .5, 1.8, .25, .1, .05)), (.03, metal((2600, 3900, 5300), .4, 12, .3) * .5)), .5, .5)
    save('thread_snap', pad_to((0, rim(.08, 1500)), (.01, pluck(hz('D4'), .8, 1.8, .4, .1, .12)), (.02, whoosh(.2, 900, 5200) * .5)), .7, .4)
    save('wall_crack', pad_to((0, rim(.1, 300)), (.02, thud(120, .2, .6, 1.2, 400, 3200, 20)), (.05, bell(hz('D5'), .9, .3) * .35)), .6, .3)
    save('soul_break', np.tanh(pad_to((0, whoosh(.14, 500, 4200)), (.06, thud(52, 1.0, 2.4, 1.0, 90, 1400, 5)), (.07, metal((740, 1110, 1660, 2490), 1.2, 4, .9)), (.1, band(int(.7 * R), 300, 4200) * np.exp(-tm(.7) * 6) * .5)) * 1.5), .9, .9)


def mines():
    """Шахты: далёкие кирки держат ритм, в породе поёт стекло."""
    tr = Track(72, 96)
    for i, ch in enumerate((('D1', 'A1', 'F2'), ('Bb0', 'F1', 'D2'), ('C1', 'G1', 'Eb2'), ('D1', 'A1', 'E2'))):
        for r in (0, 48): tr.add(r + i * 12, pad([hz(x) * 2 for x in ch], 14 * tr.spb, .8, 2.6), 1.5, send=.6)
    for b in range(0, 96, 4):  # кирки: одна уверенная, вторая отстаёт
        tr.add(b, metal((1240, 1960, 2870), .35, 16, .4), .1, -.55, 1.1); tr.add(b + 1.5, metal((980, 1610, 2350), .35, 16, .4), .07, .6, 1.2)
        if b % 8 == 4: tr.add(b + 2.75, metal((1240, 1960, 2870), .3, 18, .4), .05, -.2, 1.3)
        tr.add(b, taiko(46, 1.2, .3), .34, 0, .6); tr.add(b + 2.5, taiko(58, .8, .3), .16, .2, .7)
    glass = lambda f, d: bell(f * 2, 3.4, .9)
    for b, th, p in ((6, 'D5:2 F5:2 A5:4', -.5), (18, 'Bb4:2 D5:2 F5:4', .5), (30, 'C5:2 Eb5:2 G5:4', -.4), (42, 'A4:2 E5:2 D5:4', .4), (54, 'D5:1 E5:1 F5:2 A5:4', -.5), (66, 'F5:2 D5:2 Bb4:4', .5), (78, 'G5:2 Eb5:2 C5:4', -.4), (90, 'E5:2 D5:4', .3)): line(tr, glass, b, th, .2, p, 1.0)
    for b, th in ((12, THEME_C), (36, THEME_A), (60, THEME_B), (84, THEME_D)): line(tr, shaku, b, th, .4, .1, .9)
    line(tr, soft, 48, 'D3:4 F3:4 G3:4 A3:8', .4, .3, .8)
    wind(tr, .07, 80, 420); return tr.finish('mines', 3.2, -21, 3600)


def monk():
    """Бой с Железным монахом: наковальня вместо барабана, под ней молитва."""
    tr = Track(132, 128)
    roots = ['D2', 'D2', 'F2', 'E2', 'D2', 'Bb1', 'C2', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); full = i // 8 % 2 == 1
        for k, g in ((0, 1.0), (2, .8), (2.75, .5)): tr.add(b + k, taiko(48 if k == 0 else 58), .72 * g, 0, .2)
        for k in ((1, 3) if not full else (1, 1.75, 3, 3.5)): tr.add(b + k, metal((620, 1270, 2140, 3380), .5, 9, .8), .26, .35 if k > 2 else -.35, .5)
        for k in np.arange(0, 4, .5): tr.add(b + k, rim(.07, 700 if k % 1 else 900), .1, .5, .2)
        t = tm(4 * tr.spb); chant = sum(np.sin(2 * np.pi * r * n * t * (1 + .002 * np.sin(2 * np.pi * 5 * t))) * a for n, a in ((1, 1), (2, .8), (3, .7), (4, .3), (5, .5), (7, .2)))
        tr.add(b, np.tanh(chant * .6) * np.minimum(t / .08, 1) * np.minimum((t[-1] - t) / .2, 1), .2, 0, .5)
        for k, m in enumerate((1, 1, 1.5, 1, 2, 1.5, 1.2, 1)): tr.add(b + k * .5, shamisen(r * 2 * m, .4), .3, -.45, .2)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4)], 8.6 * tr.spb, .5, .6), .9, send=.4)
    mel = 'D4:3 F4:1 E4:2 D4:2 A3:4 C4:2 D4:2 F4:3 G4:1 A4:2 G4:2 F4:4 E4:4'
    line(tr, shaku, 32, mel, .62, .1, .5); line(tr, shaku, 96, mel, .62, .1, .5); line(tr, lambda f, d: metal((f * 2, f * 4.1, f * 6.3), 1.0, 4, .3), 64, mel, .26, -.3, .8); line(tr, koto, 96, mel, .36, .5, .4)
    for b in (0, 32, 64, 96): tr.add(b, gong(4.8, 74), .6, 0, .6)
    return tr.finish('monk', 1.7, -18, 5000)


def mines_sounds():
    t = tm(.5); save('shield', pad_to((0, bell(hz('A5'), .9, .35) * .7), (0, np.sin(2 * np.pi * np.cumsum(420 + 260 * t) / R) * np.sin(np.pi * t / .5) * .5)), .5, .5)
    t = tm(.45); save('beam', np.tanh((np.sin(2 * np.pi * np.cumsum(1500 * np.exp(-t * 2.4)) / R) + band(len(t), 1800, 7000) * .6) * np.exp(-t * 7) * 1.4), .6, .4)
    save('light_off', pad_to((0, metal((1760, 2640, 3960, 5280), .9, 6, .6)), (.05, band(int(.5 * R), 2400, 8000) * np.exp(-tm(.5) * 9) * .7), (.1, thud(90, .4, 1.2, .6))), .75, .7)
    save('crystal_fall', pad_to((0, thud(110, .25, .9, .8, 300, 2600, 16)), (.01, metal((2350, 3520, 4700), .6, 10, .7) * .8), (.04, band(int(.3 * R), 3000, 9000) * np.exp(-tm(.3) * 14) * .6)), .7, .4)
    save('iron_crack', np.tanh(pad_to((0, metal((410, 870, 1390, 2230, 3170), 1.4, 4.5, 1.0)), (0, thud(58, .8, 2, 1.0, 90, 1800, 6)), (.06, metal((1190, 1840), .5, 11, 1.0) * .6)) * 1.5), .9, .7)
    save('toll', pad_to((0, gong(3.2, 92)), (0, thud(60, .5, 1.6, .7)), (.01, metal((520, 1090, 1650), 1.6, 3, .4) * .6)), .85, 1.0)


def snow():
    """Гора: почти пусто. Колокол монастыря, ветер и голос, который не согревает."""
    tr = Track(58, 80)
    for i, ch in enumerate((('D2', 'A2', 'E3'), ('Bb1', 'F2', 'D3'), ('F1', 'C2', 'A2'), ('G1', 'D2', 'Bb2'), ('A1', 'E2', 'D3'))): tr.add(i * 16, pad([hz(x) for x in ch], 19 * tr.spb, .9, 3.6), 1.6, send=.7)
    for b in range(0, 80, 16): tr.add(b, bell(hz('D3'), 8, 2.6), .5, 0, .9); tr.add(b + 8, bell(hz('A3'), 7, 2.0), .22, .4, 1.0)
    for b, th, p in ((6, THEME_A, -.2), (22, THEME_D, .2), (38, THEME_C, -.2), (54, THEME_B, .2), (70, THEME_D, 0)): line(tr, shaku, b, th, .46, p, .95); line(tr, lambda f, d: bell(f * 2, 3.2, .8), b + 4, th, .1, -p * 3, 1.1)
    for i, ar in enumerate(('D4 A4 E5', 'Bb3 F4 D5', 'F4 C5 A5', 'G4 D5 Bb5', 'A4 E5 D5') * 2):
        for k, n in enumerate(ar.split()): tr.add(i * 8 + 2 + k * 1.5, soft(hz(n), 1), .26, -.5 + k * .5, .8)
    wind(tr, .2, 200, 1100); return tr.finish('snow', 4.0, -21, 4200)


def mirror():
    """Бой с Зеркальным ронином: тема Рэя, на которую отвечает она же, вывернутая."""
    tr = Track(144, 128); roots = ['D2', 'D2', 'C2', 'Bb1', 'D2', 'F2', 'G1', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8])
        for k, g in ((0, 1.0), (1.5, .6), (3, .75)): tr.add(b + k, taiko(54 if k == 0 else 66), .66 * g, 0, .22)
        for k in np.arange(0, 4, .5): tr.add(b + k, rim(.06, 1150 if k % 1 else 880), .12, .5 if i % 2 else -.5, .3)
        for k, m in enumerate((1, 2, 1.5, 2, 1, 2, 1.8, 1.5)): tr.add(b + k * .5, shamisen(r * 2 * m, .35), .32, -.4, .25); tr.add(b + k * .5 + .25, shamisen(r * 4 / m, .3), .16, .5, .5)
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4)], 8.6 * tr.spb, .4, .5), .85, send=.5)
    a = 'A4:1.5 Bb4:.5 A4:1 F4:1 D4:4 D5:1.5 C5:.5 A4:1 Bb4:1 A4:4'; c = 'D4:1.5 C4:.5 D4:1 F4:1 A4:4 A3:1.5 Bb3:.5 D4:1 C4:1 D4:4'
    for r in (32, 96): line(tr, shaku, r, a, .6, -.35, .5); line(tr, shaku, r + 16, c, .56, .35, .5); line(tr, koto, r + 1, a, .3, .5, .7); line(tr, koto, r + 17, c, .3, -.5, .7)
    line(tr, lambda f, d: bell(f * 2, 2.4, .6), 64, a, .2, -.4, .8); line(tr, lambda f, d: bell(f * 2, 2.4, .6), 80, c, .2, .4, .8)
    for b in (0, 32, 64, 96): tr.add(b, gong(4.5, 96), .5, 0, .5)
    return tr.finish('mirror', 1.8, -18, 5200)


def empire():
    """Дворец: придворная музыка, в которой не осталось придворных."""
    tr = Track(54, 64)
    for i, ch in enumerate((('D2', 'A2', 'Eb3', 'F3'), ('Bb1', 'F2', 'D3', 'E3'), ('G1', 'D2', 'Ab2', 'Bb2'), ('A1', 'E2', 'Bb2', 'D3'))):
        for r in (0, 32): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.8 * tr.spb, .7, 2.0), 1.6, send=.6)
        for r in (0, 32): tr.add(r + i * 8, pad([hz(x) * 2 for x in ch[1:]], 9.0 * tr.spb, .2, 2.6), .28, send=.8)  # сё — ротовой орган
    for b in range(0, 64, 8): tr.add(b, gong(5, 70), .3, 0, .8); tr.add(b, taiko(42, 1.8, .4), .6, 0, .7); tr.add(b + 5, taiko(42, 1.4, .3), .28, 0, .8); tr.add(b + 7.5, rim(.14, 640), .14, .5, .9)
    for b, th in ((4, THEME_A), (20, THEME_C), (36, THEME_A), (44, THEME_B), (52, THEME_D)): line(tr, shaku, b, th, .5, -.15, .9); line(tr, koto, b + 2, th, .2, .5, .9)
    line(tr, sham, 28, 'D4:.75 Eb4:.25 D4:1 A3:2 -:1', .3, -.5, .8); line(tr, sham, 60, 'A3:.75 Bb3:.25 A3:1 D3:2', .3, .5, .8)
    wind(tr, .07, 70, 360); return tr.finish('empire', 3.6, -20, 3400)


def emperor():
    """Последний бой: все барабаны, хор и главная тема целиком."""
    tr = Track(152, 160); roots = ['D2', 'Bb1', 'G1', 'A1', 'D2', 'F2', 'Eb2', 'A1']
    for i in range(40):
        b = i * 4; r = hz(roots[(i // 2) % 8]); part = i // 8
        for k, g in ((0, 1.0), (.75, .5), (1.5, .75), (2.5, .85), (3.25, .6)): tr.add(b + k, taiko(46 if k == 0 else 56), .72 * g, 0, .22)
        for k in np.arange(0, 4, .25 if part in (2, 4) else .5): tr.add(b + k, taiko(96, .25, 1.4), .13 if k % 1 else .2, (k % 2 - 1) * .5, .2)
        if i % 4 == 3: [tr.add(b + 2 + k * .25, taiko(70 + k * 4, .4, 1.3), .2 + k * .04, .4 - k * .1, .25) for k in range(8)]
        t = tm(4 * tr.spb); low = sum(np.sin(2 * np.pi * r * n * t * (1 + d)) / n for n in range(1, 8) for d in (-.004, .004)); gate = np.interp((t / tr.spb * 2) % 1, (0, .05, .6, 1), (0, 1, .5, .1)); tr.add(b, np.tanh(low * .6) * gate, .26, 0, .12)
        for k, m in enumerate((1, 1.5, 2, 1.5, 1, 2, 1.5, 1)): tr.add(b + k * .5, shamisen(r * 2 * m, .4), .3, -.45, .2)
    for i in range(20): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4, 6)], 8.8 * tr.spb, .2, .4), 1.25, send=.5)
    mel = 'A4:1.5 Bb4:.5 A4:1 F4:1 D4:4 D5:1.5 C5:.5 A4:1 Bb4:1 A4:4 F4:1 G4:1 A4:1.5 Bb4:.5 G4:4 Eb4:1.5 D4:.5 C4:1 Eb4:1 D4:4'
    for r, g in ((32, .6), (96, .6), (128, .7)): line(tr, shaku, r, mel, g, .1, .5); line(tr, koto, r, mel, .36, -.5, .5)
    line(tr, lambda f, d: pad([f, f * 2], max(d * tr.spb * 1.2, .5), .2, .12), 128, mel, .8, 0, .6); line(tr, sham, 64, 'D4:.5 Eb4:.5 D4:.5 A3:.5 Bb3:.5 A3:.5 D4:1 ' * 4 + 'F4:.5 G4:.5 A4:.5 F4:.5 Eb4:.5 D4:.5 A3:1 ' * 4, .5, .35, .3)
    for b in (0, 32, 64, 96, 128): tr.add(b, gong(5, 72), .7, 0, .5)
    return tr.finish('emperor', 1.7, -17.5, 5200)


def executioner():
    """Бой с Палачом: тема Рэя с начального экрана, но на барабанах и вдвое быстрее. Между ударами — тишина."""
    tr = Track(138, 128); roots = ['D2', 'D2', 'Bb1', 'A1', 'G1', 'D2', 'Eb2', 'A1']
    for i in range(32):
        b = i * 4; r = hz(roots[(i // 2) % 8]); part = i // 8
        for k, g in ((0, 1.0), (.5, .45), (2.5, .8)) if part != 2 else ((0, .9),): tr.add(b + k, taiko(44 if k == 0 else 58), .74 * g, 0, .25)
        if part in (1, 3):
            for k in np.arange(0, 4, .5): tr.add(b + k, taiko(92, .25, 1.5), .15 if k % 1 else .22, (k % 2 - 1) * .5, .2)
        if part != 2:
            for k, m in enumerate((1, 1, 2, 1, 1.5, 1, 2, 1.5)): tr.add(b + k * .5, shamisen(r * 2 * m, .35), .3, -.4, .2)
        if i % 8 == 7: [tr.add(b + 2 + k * .25, taiko(68 + k * 4, .4, 1.3), .2 + k * .05, .4 - k * .1, .25) for k in range(8)]
    for i in range(16): tr.add(i * 8, pad([hz(roots[i % 8]) * k for k in (2, 3, 4)], 8.8 * tr.spb, .2, .8), 1.05, send=.5)
    for r, voice, g in ((32, shaku, .62), (64, shaku, .7), (96, shaku, .7), (96, koto, .4)):
        for i, th in enumerate((THEME_A, THEME_B, THEME_C, THEME_D)): line(tr, voice, r + i * 8, th, g, -.1 if voice is shaku else .5, .6)
    for i in range(8): tr.add(64 + i * 4, bell(hz('D4' if i % 2 else 'A4'), 4, 1.2), .2, .3, .8)
    for b in (0, 32, 64, 96): tr.add(b, gong(5, 66), .65, 0, .5)
    return tr.finish('executioner', 1.8, -17.5, 5200)


def ending():
    tr = Track(56, 64)
    for i, ch in enumerate((('D2', 'A2', 'F3', 'A3'), ('Bb1', 'F2', 'D3', 'A3'), ('F2', 'C3', 'A3', 'C4'), ('C2', 'G2', 'E3', 'G3'))):
        for r in (0, 32): tr.add(r + i * 8, pad([hz(x) for x in ch], 9.6 * tr.spb, 1.2, 2.4), 1.5, send=.5)
    for i, ar in enumerate(('D3 A3 F4 A4 F4 A3', 'Bb2 F3 D4 A4 F4 D4', 'F3 C4 A4 C5 A4 C4', 'C3 G3 E4 G4 E4 G3') * 2):
        for k, n in enumerate(ar.split()): tr.add(i * 8 + k * 1.25, soft(hz(n), 1), .5, -.4 + k * .15, .5)
    line(tr, shaku, 0, 'A4:3 Bb4:1 A4:2 F4:2 D4:6 -:2 C5:3 A4:1 G4:2 F4:2 E4:6 -:2', .55, -.1, .8); line(tr, shaku, 32, 'A4:3 Bb4:1 A4:2 F4:2 D5:6 -:2 C5:3 A4:1 F4:2 G4:2 A4:6 -:2', .6, .1, .8)
    for b in (0, 16, 32, 48): tr.add(b, bell(hz('A5'), 6, 1.4), .12, .4, .9)
    return tr.finish('ending', 3.2, -20, 4200)


def finale_sounds():
    t = tm(.4); save('air_jump', pad_to((0, band(len(t), 700, 5200) * np.sin(np.pi * t / .4) ** 2 * .6), (0, bell(hz('E6'), .5, .16) * .6)), .5, .4)
    t = tm(1.6); save('gust', band(len(t), 260, 1500) * np.sin(np.pi * np.clip(t / 1.6, 0, 1)) ** 1.5, .6, .3)
    save('ice_break', pad_to((0, band(int(.3 * R), 2600, 9000) * np.exp(-tm(.3) * 14)), (.02, metal((2900, 4100, 5300), .5, 11, .7) * .7), (.07, band(int(.25 * R), 1800, 7000) * np.exp(-tm(.25) * 18) * .8)), .7, .3)
    t = tm(.42); save('raven', np.tanh(np.sin(2 * np.pi * np.cumsum(760 + 260 * np.sin(t * 34) - 500 * t) / R + 2.4 * np.sin(2 * np.pi * 96 * t)) * 2) * np.minimum(t / .02, 1) * np.exp(-t * 6), .5, .4)
    save('mirror_learn', pad_to((0, metal((1320, 1980, 2640, 3960), 1.0, 3.6, .3)), (.12, bell(hz('D6') * 1.06, 1.2, .5))), .6, .7)
    t = tm(.5); save('vanish', pad_to((0, band(len(t), 180, 2200) * np.linspace(0, 1, len(t)) ** 2 * np.minimum((.5 - t) / .06, 1)), (.0, np.sin(2 * np.pi * np.cumsum(300 - 420 * t) / R) * np.exp(-t * 6) * .6)), .55, .5)
    t = tm(.25); save('arrow', pad_to((0, np.sin(2 * np.pi * np.cumsum(420 * np.exp(-t * 9)) / R) * np.exp(-t * 22)), (.01, whoosh(.22, 1500, 5000) * .7)), .55, .2)
    t = tm(1.2); save('moon_burn', pad_to((0, band(len(t), 120, 1600) * np.minimum(t / .1, 1) * np.exp(-t * 2.6)), (0, np.sin(2 * np.pi * 73 * t + 2 * np.sin(2 * np.pi * 110 * t)) * np.exp(-t * 3) * .7)), .6, .5)
    save('choice', pad_to((0, gong(3.6, 110) * .8), (.05, bell(hz('D5'), 3.4, 1.4)), (.3, bell(hz('A5'), 3.0, 1.2) * .6)), .7, .9)


# --- Звуки ---------------------------------------------------------------------
def memory_sound():
    """Воспоминание: звук, пущенный назад, и далёкий колокольчик."""
    rev = pad_to(*[(k * .05, bell(hz(n), 1.5, .5) * .4) for k, n in enumerate(('D4', 'A4', 'E5'))])[::-1]
    save('memory', pad_to((0, rev), (1.35, bell(hz('A5'), 3.2, 1.0) * .8), (1.7, bell(hz('E6'), 2.6, .8) * .4)), .7, 1.6)


def save(name, x, peak=.85, room=0.0):
    if room:
        m = int(room * R); x = np.concatenate([x, np.zeros(m)]); ir = band(m, 300, 4200) * np.exp(-np.arange(m) / R * 7 / room); ir /= math.sqrt((ir ** 2).sum())
        n = len(x) + m; x = x + np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:len(x)] * .35
    k = min(len(x), int(.006 * R)); x = x.copy(); x[-k:] *= np.linspace(1, 0, k); x = x / np.abs(x).max() * peak
    os.makedirs(SFX, exist_ok=True)
    with wave.open(SFX + name + '.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())


def whoosh(d, lo, hi, bend=1.0):
    t = tm(d); out = np.zeros_like(t); e = np.sin(np.pi * (t / d) ** .55) ** 2
    for i in range(6):  # полоса шума едет вверх и обратно
        f = lo * (hi / lo) ** (i / 5); c = math.sin(math.pi * (i + .5) / 6); out += band(len(t), f * .8, f * 1.25) * np.exp(-((t / d - (.18 + i * .09)) / .2) ** 2) * (.6 + c) * bend
    return out * e


def metal(fs, d, decay, bite=.6):
    t = tm(d); s = sum(np.sin(2 * np.pi * f * t + i) * np.exp(-t * decay * (1 + i * .35)) / (1 + i * .45) for i, f in enumerate(fs)); return s * .5 + band(len(t), 2500, 9000) * np.exp(-t * 90) * bite


def thud(f, d, drop=1.2, noise=.6, lo=150, hi=1800, dec=14):
    t = tm(d); return np.sin(2 * np.pi * np.cumsum(f * (1 + drop * np.exp(-t * 40))) / R) * np.exp(-t * dec) + band(len(t), lo, hi) * np.exp(-t * dec * 2.6) * noise * 2


def pad_to(*parts):
    n = max(int(o * R) + len(x) for o, x in parts); out = np.zeros(n)
    for o, x in parts: out[int(o * R):int(o * R) + len(x)] += x
    return out


def sounds():
    save('swing_light', whoosh(.17, 900, 3800)); save('swing_heavy', whoosh(.32, 340, 2100)); save('swing_enemy', whoosh(.28, 260, 1500))
    save('hit_light', pad_to((0, thud(150, .16, 1.4, .9, 400, 4200, 26)), (0, whoosh(.09, 1500, 5000) * .6))); save('hit_heavy', np.tanh(pad_to((0, thud(82, .45, 1.8, 1.0, 180, 3000, 9)), (.012, thud(140, .2, 1, .8, 800, 5000, 24) * .6)) * 1.6))
    save('block', pad_to((0, metal((540, 1130, 1710, 2480), .28, 20)), (0, thud(120, .15, 1, .5) * .6))); save('parry', pad_to((0, metal((1480, 2230, 3390, 4710, 6120), 1.0, 5.5, 1.0)), (.03, metal((2960, 4460), .8, 7, 0) * .4), (0, thud(170, .12) * .5)), room=.6)
    save('hurt', pad_to((0, thud(110, .3, 1.4, 1.0, 200, 2400, 13)), (.02, whoosh(.18, 300, 1100) * .7))); save('death', pad_to((0, thud(64, .9, 1.5, .7, 90, 900, 5)), (.12, bell(hz('D4'), 2.2, .7) * .7), (.45, thud(84, .3, .6, .7) * .5)), room=1.0)
    save('jump', whoosh(.16, 420, 1300) * .7 + np.pad(thud(170, .06, .3, .5), (0, len(tm(.16)) - len(tm(.06)))) * .3, .5); save('land', thud(92, .16, .7, .9, 160, 1200, 24), .6); save('dodge', whoosh(.26, 600, 2600), .7)
    for i in range(3):
        save(f'step_stone_{i}', thud(rng.uniform(150, 200), .08, .5, 1.3, 700, 3600, 50), .45); save(f'step_wood_{i}', pad_to((0, thud(rng.uniform(190, 250), .11, .3, .5, 300, 1500, 34)), (0, rim(.06, rng.uniform(380, 460)) * .5)), .5)
    t = tm(.24); save('echo_record', (np.sin(2 * np.pi * 740 * t) + .5 * np.sin(2 * np.pi * 1110 * t)) * ad(t, .01, .07), .5, .4)
    t = tm(.8); g = np.sin(2 * np.pi * np.cumsum(300 + 620 * (t / .8) ** 1.6) / R) * np.sin(np.pi * t / .8) ** 1.5; save('echo_appear', g * .6 + band(len(t), 1500, 6000) * np.sin(np.pi * t / .8) ** 2 * .7 + np.pad(bell(hz('A5'), .5, .3), (len(t) - len(tm(.5)), 0)) * .9, .6, .7)
    save('echo_vanish', (g * .5 + band(len(t), 1200, 5000) * np.sin(np.pi * t / .8) * .6)[::-1], .45, .5)
    save('echo_swap', pad_to((0, whoosh(.16, 700, 5000)), (.07, whoosh(.2, 400, 3000)[::-1]), (.12, bell(hz('D6'), .6, .25))), .7, .5)
    save('pickup', pad_to(*[(i * .055, pluck(hz(n), .7, 1.3, .6)) for i, n in enumerate(('D5', 'A5', 'D6'))]), .55, .4); save('ability', pad_to(*[(i * .13, bell(hz(n), 2.6, .9)) for i, n in enumerate(('D4', 'A4', 'Bb4', 'D5', 'A5'))], (0, whoosh(.9, 300, 3000) * .4)), .7, 1.2)
    save('checkpoint', pad_to((0, bell(hz('D5'), 3.0, 1.2)), (.02, bell(hz('A5'), 2.4, .8) * .5), (.16, pluck(hz('D4'), 1.6) * .8)), .6, 1.0); save('upgrade', pad_to((0, metal((980, 1470, 2210, 3080), .7, 7)), (.28, metal((980, 1470, 2210, 3080), .9, 5)), (.3, pluck(hz('D5'), 1.2) * .7)), .65, .6)
    save('lever', pad_to((0, rim(.1, 420)), (.07, thud(130, .2, .5, .8, 300, 1800, 20)), (.1, metal((410, 890), .2, 24) * .4)), .7)
    t = tm(.7); save('gate', band(len(t), 220, 1300) * (.4 + .6 * (np.sin(2 * np.pi * 17 * t) > 0)) * np.sin(np.pi * t / .7) ** .5 * .5 + np.pad(thud(90, .3, .6, .9, 200, 1600, 14), (len(t) - len(tm(.3)), 0)), .7, .4)
    save('plate', pad_to((0, thud(140, .12, .3, .8, 400, 2000, 30)), (.05, bell(hz('A5'), .5, .16) * .5)), .5)
    t = tm(.22); save('warning', (np.sin(2 * np.pi * 1180 * t) + .7 * np.sin(2 * np.pi * 1770 * t) + .3 * np.sin(2 * np.pi * 2655 * t)) * ad(t, .012, .06), .45, .25)
    t = tm(.7); save('enemy_death', band(len(t), 180, 1300) * np.exp(-t * 5) * .8 + np.sin(2 * np.pi * np.cumsum(210 * np.exp(-t * 2.2)) / R) * np.exp(-t * 5) * .5 + band(len(t), 2500, 7000) * np.sin(np.pi * t / .7) ** 3 * .22, .6, .6)
    t = tm(1.7); f = 74 * (1 + .35 * np.sin(np.pi * t / 1.7)) * (1 + .03 * np.sin(2 * np.pi * 27 * t)); ph = 2 * np.pi * np.cumsum(f) / R
    save('boss_roar', np.tanh(sum(np.sin(ph * n + n) / n ** .8 for n in range(1, 16)) * (.8 + .4 * band(len(t), 20, 60)) + band(len(t), 250, 1600) * .9) * np.minimum(t / .12, 1) * np.minimum((1.7 - t) / .6, 1), .85, 1.0)
    save('boss_slam', np.tanh(pad_to((0, thud(46, 1.0, 2.2, 1.0, 60, 900, 4.6)), (0, thud(90, .4, 1, 1.0, 300, 3500, 12) * .7), (.09, band(int(.6 * R), 300, 2600) * np.exp(-tm(.6) * 7) * .5)) * 1.7), .95, .6)
    t = tm(.5); save('wave', band(len(t), 140, 900) * np.sin(np.pi * t / .5) ** 1.2, .55)
    save('ui_move', rim(.05, 1250), .3); save('ui_confirm', pad_to((0, pluck(hz('A4'), .5, 1.0, .5)), (.05, pluck(hz('D5'), .6, 1.0, .5))), .45)


def weapon_sounds():
    save('swing_twin', pad_to((0, whoosh(.13, 1500, 6000) * .9), (.045, whoosh(.12, 1900, 7500) * .7)), .5)
    save('swing_nodachi', pad_to((0, whoosh(.42, 150, 1500, 1.3)), (.05, whoosh(.32, 90, 520) * .8), (.12, metal((620, 930), .4, 9, 0) * .12)), .7, .2)
    t = tm(.36); links = np.zeros(len(t))
    for i in range(8):
        ping = metal((3100 + 260 * (i % 3), 4700 + 190 * (i % 4)), .09, 42, .25); a = int(i * .032 * R); links[a:a + len(ping)] += ping[:len(t) - a] * (.5 + .5 * (i % 2))
    save('swing_chain', pad_to((0, links * .55), (.02, whoosh(.3, 500, 3200) * .8)), .6, .2)


def report():
    import glob
    for p in sorted(glob.glob(MUSIC + '*.ogg')):
        x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-f', 's16le', '-'], capture_output=True).stdout, '<i2').reshape(-1, 2) / 32768
        seam = np.abs(x[0] - x[-1]).max(); step = np.percentile(np.abs(np.diff(x, axis=0)), 99.9)
        print(f'{os.path.basename(p):13s} {len(x) / R:5.1f} с  {os.path.getsize(p) // 1024:4d} КБ  громкость {20 * np.log10(x.std()):.1f} дБ  пик {np.abs(x).max():.2f}  шов {seam:.4f} (обычный шаг до {step:.4f})')


if __name__ == '__main__':
    todo = sys.argv[1:] or ['title', 'village', 'dojo', 'cave', 'boss', 'forest', 'master', 'sounds', 'forest_sounds', 'memory_sound', 'city', 'widow', 'city_sounds', 'quarter', 'festival', 'vein', 'quarter_sounds', 'fields', 'mother', 'mask', 'field_sounds', 'harbor', 'captain', 'harbor_sounds', 'sea', 'umibozu', 'dawn', 'asagiri', 'hayao', 'sea_sounds', 'hills', 'osei', 'burning', 'hill_sounds', 'paper', 'crumple', 'blank', 'paper_sounds', 'well', 'collapse', 'evening', 'scribe_song', 'thousand', 'well_sounds', 'ink_tide', 'first_morning', 'five_cups', 'dawn_sounds', 'inkhound', 'part_one_sounds', 'mines', 'monk', 'mines_sounds', 'snow', 'mirror', 'empire', 'emperor', 'executioner', 'ending', 'finale_sounds', 'weapon_sounds', 'report']
    for n in todo: globals()[n]()
