class_name TestSuite
extends Node
## Основа набора тестов: сцена-полигон, запуск игры и помощники.
## Наследник добавляет функции test_*, их находит и запускает test_runner.gd.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const J := InputFrame.Btn.JUMP
const D := InputFrame.Btn.DODGE

## Запустить только этот тест. Пусто — все.
var only: String = ""

## Ошибки движка за время теста. Ставит test_runner.gd.
var errors: ErrorCatcher

var _failures: int = 0
var _checks: int = 0
var _stage: Node2D
var _player: Player
var _input: ScriptedInputSource


## Запускает все test_* и возвращает число ошибок.
func run_all() -> int:
	for method in get_method_list():
		var test_name: String = method.name
		if not test_name.begins_with("test_") or not only.is_empty() and test_name != only:
			continue
		var before := _failures
		_checks = 0
		await call(test_name)
		_check(_checks > 0, "тест ничего не проверил")
		if errors != null:
			for error in errors.take():
				_check(false, "ошибка движка: " + error)
		print("%s  %s" % ["ok  " if _failures == before else "FAIL", test_name])
		if _stage != null:
			_stage.free()
			_stage = null
	return _failures


# --- Помощники --------------------------------------------------------------

## Пол y=0 от -200 до 200 и тонкая платформа y=-60 от -130 до -70.
## Отдельный файл: тесты никогда не трогают настоящее сохранение.
## Номер процесса в имени позволяет запускать наборы одновременно.
static func get_test_save() -> String:
	return "user://test_save_%d.json" % OS.get_process_id()


func _setup_stage() -> void:
	_stage = Node2D.new()
	add_child(_stage)
	_add_box(Rect2(-200, 0, 400, 40), 1, false)
	_add_box(Rect2(-130, -60, 60, 6), 2, true)
	_player = PLAYER_SCENE.instantiate()
	_input = ScriptedInputSource.new()
	_player.add_child(_input)
	_player.input_source = _input
	_stage.add_child(_player)
	_player.place_at(Vector2.ZERO, 1)
	await _ticks(5)


## Игра целиком. Без врагов — для проверок геометрии комнат.
func _setup_game(with_enemies: bool = false, keep_save: bool = false) -> RoomManager:
	if not keep_save:
		SaveStorage.delete(get_test_save())
	_stage = Node2D.new()
	add_child(_stage)
	var main := MAIN_SCENE.instantiate()
	(main.get_node("SaveManager") as SaveManager).save_path = get_test_save()
	_stage.add_child(main)
	_player = main.get_node("Player")
	_input = ScriptedInputSource.new()
	_player.add_child(_input)
	_player.input_source = _input
	var manager: RoomManager = main.get_node("RoomManager")
	if not with_enemies:
		_remove_enemies(manager)
		manager.room_entered.connect(func(_data: RoomData) -> void: _remove_enemies(manager))
	# Последние слова боссов звучат сами и ставят игру на паузу: проверяет их test_ink.
	for boss: String in ["master", "widow", "monk", "ronin", "emperor"]:
		manager.state.set_flag(StringName("words/" + boss))
	await _ticks(10)
	return manager


func _remove_enemies(manager: RoomManager) -> void:
	var enemies := manager.current_room.get_node_or_null("Enemies")
	if enemies != null:
		enemies.free()


func _add_box(rect: Rect2, layer: int, one_way: bool) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.one_way_collision = one_way
	body.position = rect.get_center()
	body.add_child(shape)
	_stage.add_child(body)


func _measure_jump(fn: Callable) -> float:
	var start := _player.global_position.y
	var top := start
	_input.play(fn)
	for i in 60:
		await get_tree().physics_frame
		top = minf(top, _player.global_position.y)
	return start - top


func _jump_after_leaving_ledge(delay: int) -> bool:
	_player.place_at(Vector2(150, 0), 1)
	_input.play(Callable())
	await _ticks(5)
	var state := {"air": 0, "jumped": false}
	var on_jump := func() -> void: state.jumped = true
	_player.movement.jumped.connect(on_jump)
	_input.play(func(_t: int, f: InputFrame) -> void:
		f.move_x = 1
		if not _player.is_on_floor():
			state.air += 1
		if state.air == delay:
			f.pressed = J
			f.held = J)
	await _ticks(50)
	_player.movement.jumped.disconnect(on_jump)
	return state.jumped


func _button(frame: InputFrame, button: InputFrame.Btn, t: int, start: int, length: int) -> void:
	if t == start:
		frame.pressed |= button
	if t >= start and t < start + length:
		frame.held |= button


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _touch(index: int, point: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	return event


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("    ✗ ", message)
