"""Собирает анимации Godot (SpriteFrames) из картинок и frames.json.
Запуск из корня проекта после characters.py: python3 tools/art/frames.py [имя ...]
Скорость анимаций, которую вы поменяли в редакторе, сохраняется;
если кадров стало больше, она растёт так, чтобы анимация длилась столько же."""
import json, os, re, sys

LOOP = {'hurt', 'idle_smith', 'idle_o_rin', 'idle_bard', 'idle_yukari', 'walk_smith', 'walk_o_rin', 'walk_bard', 'walk_yukari', 'save', 'bare', 'idle_short', 'walk_short', 'kneel', 'raise', 'drop', 'wag', 'idle', 'run', 'walk', 'fall', 'roar', 'stagger', 'cling', 'rest', 'guard', 'glide', 'swim', 'reach'}
SPEED = {'idle_smith': 7, 'idle_o_rin': 7, 'idle_bard': 7, 'idle_yukari': 7, 'hurt': 6, 'idle_short': 7, 'walk_short': 13, 'kneel': 5, 'raise': 12, 'save': 14, 'bare': 6, 'hush': 7, 'kneel_down': 14, 'unmask': 9, 'stop': 14, 'drop': 5, 'wag': 10, 'idle': 7, 'walk': 10, 'run': 14, 'cling': 6, 'swim': 9, 'reach': 5, 'rest': 5, 'stagger': 8, 'roar': 10, 'death': 11}


def old_values(path):
    if not os.path.exists(path): return {}
    text = open(path).read()
    counts = {n: len(re.findall('"duration"', body)) for body, n in re.findall(r'"frames": \[(.*?)\],\s*"loop": \w+,\s*"name": &"([^"]+)"', text, re.S)}
    return {n: (l in ('1', 'true'), v, counts.get(n, 0)) for l, n, v in re.findall(r'"loop": (\d+|true|false),\s*"name": &"([^"]+)",\s*"speed": ([\d.]+)', text)}


def build(name, meta):
    path = f'resources/{"player" if name.startswith("rei") else "enemies"}/{name}_frames.tres'
    keep = old_values(path); w, h = meta['w'], meta['h']; subs, anims, k = [], [], 0
    for anim, (row, count) in sorted(meta['rows'].items()):
        frames = []
        for i in range(count):
            subs.append(f'[sub_resource type="AtlasTexture" id="f{k}"]\natlas = ExtResource("1")\nregion = Rect2({i * w}, {row * h}, {w}, {h})\n')
            frames.append('{\n"duration": 1.0,\n"texture": SubResource("f%d")\n}' % k); k += 1
        base = re.sub(r'_(2|anger|sorrow|empty)$', '', anim)
        loop, speed, was = keep.get(anim, (base in LOOP, f'{SPEED.get(base, 10)}.0', count))
        if was and was != count: speed = str(round(float(speed) * count / was, 1))  # кадров больше — длится столько же
        anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}' % (', '.join(frames), int(loop), anim, speed))
    open(path, 'w').write(f'[gd_resource type="SpriteFrames" format=3]\n\n[ext_resource type="Texture2D" path="res://assets/characters/{name}.png" id="1"]\n\n' + '\n'.join(subs) + '\n[resource]\nanimations = [' + ', '.join(anims) + ']\n')
    print(path, len(anims), 'анимаций')


if __name__ == '__main__':
    meta = json.load(open('tools/art/frames.json'))
    for name in sys.argv[1:] or meta: build(name, meta[name])
