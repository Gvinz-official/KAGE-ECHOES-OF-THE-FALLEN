"""Знак в углу экрана, земля начального экрана и иконка. Запуск: python3 tools/art/interface.py"""
import os, random
from PIL import Image, ImageDraw
from rig import Canvas, ramp, draw
from characters import REI
from world import tree, BAYER

os.makedirs('assets/ui', exist_ok=True)
GOLD, STEEL = ramp((84, 58, 44), (176, 132, 82), (242, 210, 144)), ramp((22, 22, 40), (54, 56, 86), (96, 104, 146))

c = Canvas(24, 24)  # гарда катаны с маской Рэя
c.ellipse((12, 12), 10.5, 10.5, GOLD); c.ellipse((12, 12), 8, 8, STEEL)
c.ellipse((12, 10), 5, 4.6, ramp((20, 20, 36), (44, 46, 72))); c.poly([(8, 10), (17, 10), (16, 16), (12, 18), (9, 16)], ramp((150, 152, 180), (228, 230, 242)))
for x in (10, 14): c.line((x, 12), (x + 1, 12), (90, 190, 255), glow=True)
c.poly([(7, 17), (17, 17), (15, 20), (9, 20)], ramp((96, 20, 34), (186, 44, 54)))
c.finish((255, 230, 180), .3).save('assets/ui/emblem.png')

random.seed(12)
im = Image.new('RGBA', (1280, 128)); d = ImageDraw.Draw(im); B, R = (13, 11, 24), (40, 34, 62)
for x in range(1280):
    y = 64 + 5 * abs(((x % 640) / 320) - 1) ** 2 * -1 + random.choice([0, 0, 1]); d.line([x, y, x, 127], fill=B); im.putpixel((x, int(y)), R)
    if random.random() < .5: h = random.randint(2, 9); d.line([x, y, x + random.randint(-2, 2), y - h], fill=B)
im.save('assets/backgrounds/title_ground.png')


def icon_layers(n=72):
    random.seed(4); bg = Image.new('RGBA', (n, n)); c = n // 2
    for y in range(n):
        for x in range(n):
            r = ((x - c) ** 2 + (y - c + 3) ** 2) ** .5; t = y / n + BAYER[y % 4, x % 4] * .12; k = max(0, 1 - r / 34)
            bg.putpixel((x, y), (int(13 + 26 * t + 30 * k), int(13 + 14 * t + 28 * k), int(32 + 34 * t + 48 * k), 255))
    for _ in range(26): bg.putpixel((random.randrange(n), random.randrange(n * 2 // 3)), (150, 155, 200, 255))
    fg = Image.new('RGBA', (n, n)); d = ImageDraw.Draw(fg); r = 21
    d.ellipse([c - r, c - r - 3, c + r, c + r - 3], fill=(218, 218, 234, 255)); d.ellipse([c - r, c - r - 3, c + r - 5, c + r - 5], fill=(200, 200, 222, 255))
    rei = Image.open('assets/characters/rei.png').crop((0, 0, 96, 64))
    fg.alpha_composite(rei.crop(rei.getbbox()), (c - 24, c - 17)); return bg, fg


bg, fg = icon_layers(); os.makedirs('assets/icon', exist_ok=True)
for layer, name in ((bg, 'background'), (fg, 'foreground')): layer.resize((432, 432), 0).save(f'assets/icon/{name}.png')
mono = Image.new('RGBA', (72, 72), (255, 255, 255, 0)); mono.putalpha(fg.split()[3]); mono.resize((432, 432), 0).save('assets/icon/monochrome.png')
bg.alpha_composite(fg); bg.crop((12, 12, 60, 60)).resize((192, 192), 0).save('assets/icon/icon.png')
