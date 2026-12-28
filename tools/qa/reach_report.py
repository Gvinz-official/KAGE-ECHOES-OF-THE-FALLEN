"""Сводка по файлам reach.gd: python3 tools/qa/reach_report.py r_0.jsonl r_1.jsonl ...

Проходит мир, как игрок: рычаги и боссы ставят флаги, флаги открывают проходы.
Для каждого уровня Рэй будто не берёт следующих способностей — видно, что
доступно раньше времени. Преграды внутри комнаты считаются открытыми.
Порядок способностей: рывок, хватка, шаг тени."""
import glob, json, re, sys

rows = {}
for name in sys.argv[1:]:
    for line in open(name):
        r = json.loads(line)
        rows[r['room'], r['set'], r['closed']] = r

text = open('resources/world/world_graph.tres').read()
links = {}
need = {}
boss = {}
for block in text.split('[sub_resource')[1:]:
    f = dict(re.findall(r'^(\w+) = &"([^"]*)"', block, re.M))
    if 'boss_flag' in f: boss[f['id']] = f['boss_flag']
    if 'room_a' in f:
        for end in 'ab': need[f['room_' + end], f['exit_' + end]] = f.get('required_flag')
        links[f['room_a'], f['exit_a']] = (f['room_b'], f['exit_b'])
        links[f['room_b'], f['exit_b']] = (f['room_a'], f['exit_a'])

# узел рычага -> его флаг
levers = {}
for path in glob.glob('scenes/rooms/*/*.tscn'):
    room = path.split('/')[-1][:-5]
    for name, body in re.findall(r'\[node name="(\w+)"[^\]]*flag_lever"\)\]\n((?:\w.*\n)*)', open(path).read()):
        flag = re.search(r'flag = &"([^"]+)"', body)
        if flag: levers[f'{room}/{name}'] = flag[1]

def get(room, level):
    return rows.get((room, level, False)) or (rows.get((room, 'dash', False)) if level == 'none' else None)

def explore(level):
    """Обходить мир, пока появляются новые флаги."""
    flags = set()
    while True:
        seen, stack, goals = set(), [('dojo_hall', None)], set()
        while stack:
            room, entry = stack.pop()
            if (room, entry) in seen: continue
            seen.add((room, entry))
            if room in boss: goals.add(boss[room])
            if room == 'heart_of_blades': stack.append(('last_heart', 'west'))  # третий клинок
            r = get(room, level)
            if r is None: continue
            found = r['from'].get(entry) if entry else sum(r['from'].values(), [])
            for x in found or []:
                kind, name = x.split(':')
                if kind == 'goal': goals.add(f'{room}/{name}')
                elif (room, name) in links and (not need[room, name] or need[room, name] in flags
                                                or need[room, name].startswith(('wall_', 'light_', 'seal_'))):
                    stack.append(links[room, name])
        new = goals | {levers[g] for g in goals if g in levers}
        if {'whisper_hall/PlateLow', 'whisper_hall/PlateHigh'} <= goals: new.add('whisper_door')
        if new <= flags: return {a for a, _ in seen}, goals
        flags |= new

rooms = {k[0] for k in rows}
every = {f"{k[0]}/{g}" for k, r in rows.items() for g in r['goals']}
before = (set(), set())
for level in ('none', 'dash', 'cling', 'step'):
    now = explore(level)
    print(f'\n=== {level}: комнат {len(now[0])}, находок {len(now[1] & every)} из {len(every)}')
    print('  новые комнаты:', ', '.join(sorted(now[0] - before[0])))
    print('  новые находки:', ', '.join(sorted(now[1] - before[1])))
    before = now
print('\nне проверены:', sorted({a for a, _ in links} - rooms))
print('недоступны никогда:', sorted(every - before[1]), sorted(rooms - before[0]))
print('\nЛовушки (не выбраться ни к одному выходу):')
for (room, level, closed), r in sorted(rows.items()):
    if r['traps']: print(f'  {room} {level}{" закрыто" if closed else ""}: {r["traps"][:12]}')
