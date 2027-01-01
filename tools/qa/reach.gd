extends Node2D
## Проверка проходимости: в каждой комнате перебирает прыжки, рывки и подъёмы
## по стенам и пишет, куда можно добраться от каждого входа с разными
## способностями. Показывает лишние обходы, недоступные находки и ловушки,
## из которых не выбраться. В игру не входит.
##
##   godot --headless --fixed-fps 60 --path . res://tools/qa/reach.tscn -- файл.jsonl [часть] [частей] [комната]
##
## Море проверяется на обоих уровнях прилива, нырять умеют наборы dive и step.
## Приближения: врагов, ветра и опасностей нет, лёд не ломается, подъёмник —
## лесенка платформ, Эхо не участвует.

const BODIES := 260
const MAX_NODES := 1500
const BODY := Vector2(12, 30)
const SETS: Dictionary[String, Array] = {
	"none": [false, false, false, false, false], "dash": [true, false, false, false, false],
	"cling": [true, true, false, false, false], "dive": [true, true, false, true, false], "step": [true, true, true, true, false],
	"wing": [true, true, true, true, true]}
const STATS := preload("res://resources/player/rei_movement.tres")
const J := InputFrame.Btn.JUMP
const D := InputFrame.Btn.DODGE

## Приём: направление, тик начала бега, тики прыжка [нажал, отпустил], рывок, вниз, длина.
var _macros: Array[Dictionary] = []
var _wall_macros: Array[Dictionary] = []
var _water_macros: Array[Dictionary] = []
var _bodies: Array[Dictionary] = []
var _nodes: Dictionary[String, Dictionary] = {}
var _edges: Dictionary[String, Dictionary] = {}
var _queue: Array[Array] = []
var _exits: Dictionary[String, Rect2] = {}
var _goals: Dictionary[String, Rect2] = {}
var _deep: Array[Rect2] = []
## Моря комнаты и на сколько их поверхность опущена в каждом из уровней.
var _seas: Array[Dictionary] = []
var _levels: int = 1
## Восходящий ветер: где и куда несёт крыло.
var _winds: Array[Array] = []
var _size: Vector2
var _file: FileAccess


func _ready() -> void:
	_make_macros()
	for i in BODIES:
		var body := CharacterBody2D.new()
		body.collision_layer = 0
		body.collision_mask = 3
		body.floor_snap_length = 4.0
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = BODY
		shape.shape = box
		shape.position.y = -15.0
		body.add_child(shape)
		add_child(body)
		var movement := MovementController.new()
		movement.stats = STATS
		body.add_child(movement)
		_bodies.append({"body": body, "move": movement, "task": null})
	set_physics_process(false)
	_run_all()


func _make_macros() -> void:
	for side: int in [-1, 1]:
		for length: int in [14, 60]:
			_macros.append({"x": side, "len": length})
		_macros.append({"x": side, "down": true, "from": 12, "len": 60})
		for from: int in [0, 8, 18, 26]:
			_macros.append({"x": side, "from": from, "jumps": [[2, 24]], "len": 100})
		_macros.append({"x": side, "jumps": [[2, 8]], "len": 60})
		_macros.append({"x": side, "jumps": [[12, 34]], "len": 100})
		for at: int in [14, 24, 34]:
			_macros.append({"x": side, "jumps": [[2, 24]], "dash": at, "len": 110})
		for from: int in [0, 12, 30, 44]:
			_macros.append({"x": side, "from": from, "jumps": [[2, 24], [26, 60]], "len": 140})
		_macros.append({"x": side, "jumps": [[2, 24], [40, 74]], "len": 150})
		_macros.append({"x": side, "jumps": [[2, 24], [26, 60]], "dash": 48, "len": 150})
		_macros.append({"x": side, "jumps": [[2, 24], [40, 74]], "dash": 62, "len": 150})
		_macros.append({"x": side, "jumps": [[2, 24], [46, 80]], "dash": 26, "len": 150})
		# По стене вверх: жать к ней и прыгать снова и снова.
		_macros.append({"x": side, "jumps": [[2, 22], [26, 46], [50, 70], [74, 94]], "len": 110})
	# Со стены. x: 1 — к ней, -1 — от неё.
	for jump_len: int in [8, 22]:
		_wall_macros.append({"x": 1, "jumps": [[3, 3 + jump_len]], "len": 60})
		_wall_macros.append({"x": -1, "from": 3, "jumps": [[3, 3 + jump_len]], "len": 90})
	_wall_macros.append({"x": 1, "jumps": [[3, 23], [26, 46], [49, 69], [72, 92]], "len": 110})
	_wall_macros.append({"x": 1, "jumps": [[3, 23], [22, 56]], "len": 110})
	_wall_macros.append({"x": -1, "from": 4, "len": 60})
	_wall_macros.append({"x": -1, "from": 3, "jumps": [[3, 25]], "dash": 20, "len": 110})
	_wall_macros.append({"x": -1, "from": 3, "jumps": [[3, 25], [27, 60]], "len": 130})
	_wall_macros.append({"x": -1, "from": 3, "jumps": [[3, 25], [27, 60]], "dash": 48, "len": 130})
	_wall_macros.append({"x": -1, "from": 3, "dash": 5, "len": 90})
	_wall_macros.append({"x": 1, "len": 60})
	# В воде: плыть, нырять, всплывать, выпрыгивать.
	for side: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			_water_macros.append({"x": side, "y": y, "len": 40})
		_water_macros.append({"x": side, "jumps": [[2, 26]], "len": 90})
		_water_macros.append({"x": side, "from": 12, "jumps": [[2, 26]], "len": 90})
		_water_macros.append({"x": side, "jumps": [[2, 26]], "dash": 24, "len": 90})
	# Крыло: второй прыжок держат, а с ним — в сторону, сразу или когда ветер поднимет.
	for side: int in [-1, 1]:
		for from: int in [0, 30, 60, 100, 150, 200, 260]:
			_macros.append({"x": side, "from": from, "jumps": [[2, 24], [26, 420]], "wing": true, "len": 420})
		_macros.append({"x": side, "jumps": [[2, 24], [26, 100], [104, 420]], "wing": true, "len": 420})
		_macros.append({"x": side, "len": 420, "from": 0, "jumps": [[14, 420]], "wing": true})
	_macros.append({"x": 0, "len": 90}) # ждать: прилив поднимет или отпустит


func _run_all() -> void:
	var args := OS.get_cmdline_user_args()
	_file = FileAccess.open(args[0], FileAccess.WRITE)
	var part := int(args[1]) if args.size() > 1 else 0
	var parts := int(args[2]) if args.size() > 2 else 1
	var world := load("res://resources/world/world_graph.tres") as WorldGraph
	var index := 0
	for data in world.rooms:
		index += 1
		if index % parts != part or (args.size() > 3 and data.id != args[3]):
			continue
		for set_name in SETS:
			if args.size() > 4 and set_name != args[4]:
				continue
			# Без рывка дальше деревни не уйти, закрытые двери важны для сильного Рэя.
			if set_name == "none" and not data.region_id in [&"dojo", &"ash_village"]:
				continue
			for closed: bool in ([false, true] if set_name in ["dash", "step"] else [false]):
				await _run_room(data, set_name, closed)
	_file.close()
	get_tree().quit()


func _run_room(data: RoomData, set_name: String, closed: bool) -> void:
	var room := (load(data.scene_path) as PackedScene).instantiate() as Room
	room.room_id = data.id
	var has_barriers := _prepare(room, closed)
	if closed and not has_barriers:
		room.free()
		return
	add_child(room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_size = room.size
	_nodes.clear()
	_edges.clear()
	_queue.clear()
	_exits.clear()
	for room_exit in room.get_exits():
		var shapes := room_exit.find_children("*", "CollisionShape2D", true, false)
		if shapes.is_empty():
			continue # сюжетный выход: в него не входят ногами
		var shape := shapes[0] as CollisionShape2D
		var box := shape.shape.get_rect()
		_exits[String(room_exit.exit_id)] = Rect2(shape.global_position + box.position, box.size)
	for slot in _bodies:
		var movement := slot.move as MovementController
		movement.can_air_dodge = SETS[set_name][0]
		movement.can_wall_cling = SETS[set_name][1]
		movement.can_air_jump = SETS[set_name][2]
		movement.can_dive = SETS[set_name][3]
		movement.can_glide = SETS[set_name][4]
	var starts := {}
	for room_exit in room.get_exits():
		starts[String(room_exit.exit_id)] = _add_node("f", room_exit.arrival.global_position)
	set_physics_process(true)
	while not _queue.is_empty() or _bodies.any(func(slot: Dictionary) -> bool: return slot.task != null):
		await get_tree().physics_frame
	set_physics_process(false)
	_report(data.id, set_name, closed, starts)
	remove_child(room)
	room.free()


## Убрать всё подвижное и опасное. true — в комнате есть преграды.
func _prepare(room: Room, closed: bool) -> bool:
	var has_barriers := false
	_goals.clear()
	_deep.clear()
	_seas.clear()
	_winds.clear()
	_levels = 1
	for id: String in ["Enemies", "Decor"]:
		if room.has_node(id):
			room.get_node(id).free()
	if not room.has_node("Objects"):
		return false
	for node in room.get_node("Objects").get_children():
		if node is FlagDoor or node is CrackedWall or node is LightWall or node is SpiritVeil \
				or (node is Gate and not node is ArenaGate):
			has_barriers = true
			if not closed:
				node.free()
			continue
		if node is Lift:
			var lift := node as Lift
			var count := ceili(lift.travel.length() / 40.0)
			for i in count + 1:
				_add_platform(room, lift.position + lift.travel * (float(i) / count))
			node.free()
		elif node is PaperPiece:
			_add_platform(room, node.position + Vector2((node as PaperPiece).width * 0.5, 0.0), (node as PaperPiece).width)
			node.free()
		elif node is WaterWheel:
			var wheel := node as WaterWheel
			for i in 12:
				_add_platform(room, wheel.position + Vector2.from_angle(TAU * i / 12.0) * wheel.radius)
			node.free()
		elif node is WaterZone:
			var water := node as WaterZone
			if water.is_deep: # глубина возвращает туда, откуда прыгнули
				_deep.append(Rect2(water.position + Vector2(0.0, WaterZone.DROWN_DEPTH), water.size))
			node.free()
		elif node is SeaWater:
			var sea := node as SeaWater
			if sea.mode != SeaWater.Mode.CALLED:
				_seas.append({"area": Rect2(sea.position, sea.size), "drop": sea.drop})
				_levels = maxi(_levels, 1 if sea.drop == 0.0 else 2)
			node.free()
		elif node is WindLift:
			_winds.append([Rect2(node.position, (node as WindLift).size), (node as WindLift).flow])
			node.free()
		elif node is IceLedge:
			node.set_script(null)
		elif node is ShardCluster or node is AbilityShrine or node is FlagLever or node is Checkpoint \
				or node is MemoryShard or node is PressurePlate or node is EndingAltar or node is UpgradeAltar \
				or node is WeaponStand or node is RelicStand or node is FlagItem:
			var point := (node as Node2D).position
			_goals[String(node.name)] = Rect2(point - Vector2(14.0, 34.0), Vector2(28.0, 36.0))
			node.free()
		else:
			node.free()
	return has_barriers


func _add_platform(room: Room, point: Vector2, width: float = 64.0) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 2
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(width, 6)
	shape.shape = box
	shape.one_way_collision = true
	shape.position = Vector2(0, 3)
	body.position = point
	body.add_child(shape)
	room.add_child(body)


# --- Поиск ------------------------------------------------------------------

func _add_node(kind: String, point: Vector2) -> String:
	var key := "w:%d:%d" % [floori(point.x / 40.0), floori(point.y / 32.0)] if kind == "w" else "%s:%d:%d" % [kind, floori(point.x / (16.0 if kind == "f" else 8.0)), roundi(point.y / (8.0 if kind == "f" else 20.0))]
	if not _nodes.has(key):
		if _nodes.size() >= MAX_NODES:
			return key
		_nodes[key] = {"kind": kind, "at": point}
		_edges[key] = {}
		for macro in (_macros if kind == "f" else _water_macros if kind == "w" else _wall_macros):
			for level in _levels:
				_queue.append([key, macro, level])
	return key


func _physics_process(delta: float) -> void:
	for slot in _bodies:
		if slot.task == null:
			if _queue.is_empty():
				continue
			_start(slot, _queue.pop_back())
		_tick(slot, delta)


func _start(slot: Dictionary, task: Array) -> void:
	var movement := slot.move as MovementController
	# Приёмы без нужной способности не запускаем: они повторили бы более простые.
	var macro: Dictionary = task[1]
	var node: Dictionary = _nodes[task[0]]
	var body := slot.body as CharacterBody2D
	body.global_position = node.at
	movement.reset(body)
	slot.task = task
	slot.tick = 0
	slot.last = task[0]
	slot.wall = 0 if node.kind in ["f", "w"] else (1 if node.kind == "r" else -1)
	slot.skip = (macro.has("wing") and not movement.can_glide) or (macro.has("dash") and not movement.can_air_dodge) \
		or (macro.get("jumps", []).size() == 2 and not movement.can_air_jump) \
		or (macro.get("jumps", []).size() == 4 and not movement.can_wall_cling)


func _tick(slot: Dictionary, delta: float) -> void:
	if slot.skip:
		slot.task = null
		return
	var macro: Dictionary = slot.task[1]
	var body := slot.body as CharacterBody2D
	var movement := slot.move as MovementController
	var t: int = slot.tick
	slot.tick = t + 1
	var frame := InputFrame.new()
	var side: int = macro.x * (slot.wall if slot.wall != 0 else 1)
	if t >= macro.get("from", 0) and t < macro.len:
		frame.move_x = side
	elif slot.wall != 0 and t < macro.get("from", 0):
		frame.move_x = slot.wall
	for jump: Array in macro.get("jumps", []):
		if t == jump[0]:
			frame.pressed |= J
		if t >= jump[0] and t < jump[1]:
			frame.held |= J
	if macro.get("dash", -1) == t:
		frame.pressed |= D
	if macro.has("y") and t < macro.len:
		frame.move_y = macro.y
	movement.water_depth = _get_depth(body.global_position, slot.task[2])
	for wind in _winds:
		if movement.can_glide and (wind[0] as Rect2).has_point(body.global_position + Vector2(0.0, -16.0)):
			WindLift.blow(movement, wind[1])
	if macro.has("down") and t < 6:
		frame.move_y = 1
		if t == 2:
			frame.pressed |= J
	movement.read_direction(frame)
	movement.tick(body, frame, delta)
	var point := body.global_position
	var rect := Rect2(point - Vector2(6.0, 30.0), BODY)
	for id in _goals:
		if _goals[id].intersects(rect):
			_edges[slot.last]["goal:" + id] = true
	for id in _exits:
		if _exits[id].intersects(rect):
			_edges[slot.last]["exit:" + id] = true
			slot.task = null
			return
	if point.y > _size.y + 60.0 or _deep.any(func(area: Rect2) -> bool: return area.has_point(point)):
		slot.task = null
		return
	if t > 3 and (body.is_on_floor() or movement.is_clinging()):
		var kind := "f" if body.is_on_floor() else ("r" if movement._wall_side > 0 else "l")
		if kind == "f" or t > 8:
			var key := _add_node(kind, point)
			if key != slot.last:
				_edges[slot.last][key] = true
				if not _nodes.has(key):
					slot.task = null
					return
				slot.last = key
	if t > 3 and movement.is_swimming() and not body.is_on_floor():
		var key := _add_node("w", point)
		if key != slot.last:
			_edges[slot.last][key] = true
			if not _nodes.has(key):
				slot.task = null
				return
			slot.last = key
		if t >= macro.len:
			slot.task = null
			return
	if t >= macro.len and (body.is_on_floor() or t > macro.len + 200):
		slot.task = null


func _get_depth(point: Vector2, level: int) -> float:
	var depth := 0.0
	for sea in _seas:
		var area: Rect2 = sea.area
		var top: float = area.position.y + (sea.drop if level == 1 else 0.0)
		if point.x >= area.position.x and point.x <= area.end.x and point.y <= area.end.y + 4.0:
			depth = maxf(depth, point.y - top)
	return depth


# --- Отчёт ------------------------------------------------------------------

func _report(room_id: StringName, set_name: String, closed: bool, starts: Dictionary) -> void:
	var from := {}
	var all := {}
	for id: String in starts:
		var seen := {starts[id]: true}
		var stack := [starts[id]]
		while not stack.is_empty():
			var key: String = stack.pop_back()
			for next: String in _edges.get(key, {}):
				if not seen.has(next):
					seen[next] = true
					stack.append(next)
		all.merge(seen)
		from[id] = seen.keys().filter(func(key: String) -> bool: return key.begins_with("exit:") or key.begins_with("goal:"))
	# Ловушки: сюда попасть можно, а до какого-нибудь выхода уже нет.
	var back := {}
	for key in _edges:
		for next: String in _edges[key]:
			if not back.has(next):
				back[next] = []
			back[next].append(key)
	var safe := {}
	var stack: Array = []
	for id: String in _exits:
		stack.append("exit:" + id)
	while not stack.is_empty():
		var key: String = stack.pop_back()
		if safe.has(key):
			continue
		safe[key] = true
		stack.append_array(back.get(key, []))
	var traps: Array = []
	for key: String in all:
		if _nodes.has(key) and not safe.has(key) and _nodes[key].kind == "f":
			traps.append([roundi(_nodes[key].at.x / 16.0), roundi(_nodes[key].at.y / 16.0)])
	_file.store_line(JSON.stringify({"room": room_id, "set": set_name, "closed": closed, "from": from,
		"goals": _goals.keys(), "exits": _exits.keys(), "traps": traps, "nodes": _nodes.size()}))
	_file.flush()
