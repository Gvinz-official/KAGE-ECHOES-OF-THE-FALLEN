extends Node
## Обезьянка: настоящая игра, настоящие кнопки, случайные нажатия во всех комнатах.
## Ищет ошибки скриптов, вылеты за стены и окна, из которых не выйти.
##
## godot --headless --fixed-fps 60 --path . res://tools/qa/monkey.tscn -- <этап> <часть> <частей> [комната] [зерно]
## Этапы: new — ничего не сделано, late — вся история до прилива, done — сделано всё.
## Плюс после этапа (late+) — бот неуязвим и сам добивает врагов: видны фазы боссов и сцены после боя.
## Ошибки движка ищут в выводе: перед каждой комнатой печатается строка ROOM.

const TICKS := 900
const STRONG_TICKS := 2400
const BOSS_TICKS := 9000
const BLOW := preload("res://resources/attacks/katana/heavy.tres")
const ACTIONS: Array[StringName] = [&"jump", &"dodge", &"light_attack", &"heavy_attack", &"block", &"echo",
	&"echo_record", &"move_up", &"move_down", &"light_attack", &"jump", &"map"]
const LATE_SKIP := ["tide/", "dawn", "heart/", "nameless", "last_heart", "bye_", "ending"]

var _random := RandomNumberGenerator.new()
var _game: Node
var _rooms: RoomManager
var _player: Player
var _left: Dictionary[StringName, int] = {}
var _walk_left: int = 0
var _stage: String
var _is_strong: bool


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -2000
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_is_strong = args[0].ends_with("+")
	_stage = args[0].trim_suffix("+")
	var part := int(args[1])
	var parts := int(args[2])
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var saves := _game.get_node(^"SaveManager") as SaveManager
	saves.save_path = "user://monkey_%d.json" % OS.get_process_id()
	get_tree().root.add_child(_game)
	await _wait(5)
	_rooms = _game.get_node(^"RoomManager")
	_player = _game.get_node(^"Player")
	_prepare()
	var index := 0
	for data in _rooms.world.rooms:
		index += 1
		if index % parts != part or (args.size() > 3 and args[3] != "" and data.id != args[3]):
			continue
		_random.seed = hash(data.id) + (int(args[4]) if args.size() > 4 else 0)
		await _play(data)
	var path := saves.save_path
	_game.free()
	SaveStorage.delete(path)
	print("DONE")
	get_tree().quit()


## Всё, что Рэй мог получить к этому этапу.
func _prepare() -> void:
	var state := _rooms.state
	if _stage == "new":
		return
	for id: StringName in [&"shadow_dash", &"wall_cling", &"shadow_step", &"deep_breath", &"paper_wing", &"soul_break", &"phantom_guard", &"name_aloud"]:
		state.unlock_ability(id)
	for id in WeaponArsenal.ORDER:
		state.unlock_weapon(id)
	for id in RelicKeeper.ORDER:
		state.unlock_relic(id)
	for flag in _collect_flags():
		if _is_strong and _rooms.world.rooms.any(func(data: RoomData) -> bool: return String(data.boss_flag) == flag):
			continue
		if _stage == "done" or not LATE_SKIP.any(func(word: String) -> bool: return flag.contains(word)):
			state.set_flag(flag)
	state.add_shards(3000)


## Флаги берутся из ресурсов и сцен: их список нигде отдельно не хранится.
func _collect_flags() -> Array[String]:
	var found: Dictionary[String, bool] = {}
	var pattern := RegEx.create_from_string("&\"([a-z_0-9]+/[A-Za-z_0-9]+)\"")
	var folders: Array[String] = ["res://scenes", "res://resources"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for child in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(child))
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() in ["tscn", "tres"]:
				for hit in pattern.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
					found[hit.get_string(1)] = true
	return found.keys()


func _play(data: RoomData) -> void:
	var exits: Array[StringName] = []
	if data.has_checkpoint:
		exits.append(&"")
	for link in _rooms.world.get_links(data.id):
		exits.append(link.exit_a if link.room_a == data.id else link.exit_b)
	var exit_id := exits[_random.randi() % exits.size()]
	await _leave_screens()
	while _rooms.is_changing():
		await _wait(1)
	print("ROOM ", data.id, " ", exit_id)
	_rooms.state.set_checkpoint(data.id if exit_id.is_empty() else &"dojo_hall")
	await _rooms.change_room(data.id, exit_id)
	var outside := 0
	var ticks := TICKS
	if _is_strong:
		ticks = BOSS_TICKS if not data.boss_flag.is_empty() else STRONG_TICKS
	for i in ticks:
		_mash()
		if _is_strong and not get_tree().paused:
			_smite(i)
			if i % 90 == 0 and not data.boss_flag.is_empty():
				await _seek_boss(data, exit_id)
		await get_tree().physics_frame
		if _rooms.is_changing() or get_tree().paused:
			continue
		var box := Rect2(Vector2.ZERO, _rooms.current_room.size).grow(60.0)
		outside = outside + 1 if not box.has_point(_player.global_position) else 0
		if outside == 180:
			print("BAD outside ", _rooms.current_data.id, " ", _player.global_position)
		if not _player.global_position.is_finite():
			print("BAD nan ", _rooms.current_data.id)
	if not data.boss_flag.is_empty():
		print("BOSS ", data.id, " побеждён: ", _rooms.state.has_flag(data.boss_flag))
	_release()
	await _wait(2)


## Бот бродит куда попало: пока босс не побеждён, возвращаем его на арену.
func _seek_boss(data: RoomData, exit_id: StringName) -> void:
	if _rooms.is_changing() or _rooms.state.has_flag(data.boss_flag):
		return
	if _rooms.current_data.id != data.id:
		await _rooms.change_room(data.id, exit_id)
	for enemy in _rooms.current_room.get_enemies():
		var boss := enemy as Boss
		if boss != null and (not boss.is_awake or absf(boss.global_position.x - _player.global_position.x) > 300.0):
			for node in _rooms.current_room.find_children("*", "Area2D", true, false):
				if node is BossArena and (node as BossArena).boss == boss:
					var zone := node.find_children("*", "CollisionShape2D", true, false)[0] as CollisionShape2D
					_player.place_at(Vector2(zone.global_position.x - 60.0, boss.global_position.y - 20.0), 1)


func _smite(at: int) -> void:
	_player.combat.grant_invulnerability(10)
	if at % 12 != 0 or _rooms.is_changing():
		return
	for enemy in _rooms.current_room.get_enemies():
		if absf(enemy.global_position.x - _player.global_position.x) < 400.0 and enemy.state != Enemy.State.DEAD:
			var hit := HitInfo.new()
			hit.attack = BLOW
			hit.damage = BLOW.damage
			hit.attacker = _player
			hit.facing = 1 if enemy.global_position.x > _player.global_position.x else -1
			enemy.hurtbox.receive(hit)


func _mash() -> void:
	for action: StringName in _left.keys():
		_left[action] -= 1
		if _left[action] <= 0:
			_left.erase(action)
			_send(action, false)
	_walk_left -= 1
	if _walk_left <= 0:
		_walk_left = _random.randi_range(8, 90)
		_send(&"move_left", false)
		_send(&"move_right", false)
		var way := _random.randi() % 5
		if way < 4:
			_send(&"move_left" if way == 0 else &"move_right" if way < 3 else &"move_left", true)
	if _random.randf() < 0.16:
		var action := ACTIONS[_random.randi() % ACTIONS.size()]
		if not (action == &"map" and _random.randf() < 0.8) and not _left.has(action):
			_left[action] = _random.randi_range(1, 40)
			_send(action, true)


func _send(action: StringName, on: bool) -> void:
	if Input.is_action_pressed(action) == on:
		return
	var event := InputEventAction.new()
	event.action = action
	event.pressed = on
	Input.parse_input_event(event)


func _release() -> void:
	for action in ACTIONS + [&"move_left", &"move_right"]:
		_send(action, false)
	_left.clear()


## Любое окно обязано закрыться: «Назад» и удар закрывают всё, кроме выбора.
func _leave_screens() -> void:
	for i in 3600:
		if not get_tree().paused:
			return
		_tap(&"ui_cancel" if i % 40 == 0 else &"light_attack" if i % 40 == 20 else &"", i)
		await get_tree().physics_frame
	var open: Array[String] = []
	for screen in _game.get_node(^"UI").get_children():
		if screen is Control and (screen as Control).visible:
			open.append(screen.name)
	print("BAD stuck ", _rooms.current_data.id, " ", open)
	get_tree().paused = false


func _tap(action: StringName, _i: int) -> void:
	for other: StringName in [&"ui_cancel", &"light_attack"]:
		_send(other, other == action)


func _wait(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
