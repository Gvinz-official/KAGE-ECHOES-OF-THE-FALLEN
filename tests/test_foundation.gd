extends TestSuite
## Блок 1: движение, ввод, комнаты.

const WORLD: WorldGraph = preload("res://resources/world/world_graph.tres")


# --- Движение ---------------------------------------------------------------

func test_full_jump_height() -> void:
	await _setup_stage()
	var height := await _measure_jump(func(t: int, f: InputFrame) -> void: _button(f, J, t, 0, 60))
	_check(absf(height - 68.0) < 6.0, "высота прыжка %.1f вместо ~68" % height)
	_check(height > 64.0, "прыжок обязан брать 4 тайла, а взял %.1f px" % height)


func test_short_jump_is_lower() -> void:
	await _setup_stage()
	var height := await _measure_jump(func(t: int, f: InputFrame) -> void: _button(f, J, t, 0, 4))
	_check(height > 10.0 and height < 45.0, "короткий прыжок %.1f" % height)


func test_coyote_time() -> void:
	await _setup_stage()
	# Край пола — x = 200. Прыжок через 4 тика после схода должен сработать, через 12 — нет.
	_check(await _jump_after_leaving_ledge(4), "прыжок через 4 тика после края не сработал")
	_check(not await _jump_after_leaving_ledge(12), "прыжок через 12 тиков после края сработал")


func test_jump_buffer() -> void:
	await _setup_stage()
	_player.place_at(Vector2(0, -40), 1)
	var state := {"pressed": false, "jumps": 0}
	_player.movement.jumped.connect(func() -> void: state.jumps += 1)
	_input.play(func(_t: int, f: InputFrame) -> void:
		# Нажимаем в воздухе, когда до земли остаётся совсем немного.
		if not state.pressed and _player.global_position.y > -12.0:
			state.pressed = true
			f.pressed = J
		f.held = J if state.pressed else 0)
	await _ticks(60)
	_check(state.jumps == 1, "буфер прыжка: прыжков %d вместо 1" % state.jumps)


func test_dodge_distance_and_cooldown() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-150, 0), 1)
	await _ticks(5)
	var count := [0]
	_player.movement.dodge_started.connect(func() -> void: count[0] += 1)
	var from := _player.global_position.x
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, D, t % 10, 0, 1))
	await _ticks(38)
	var distance := _player.global_position.x - from
	_check(count[0] == 1, "перезарядка не сработала, уклонений: %d" % count[0])
	_check(distance > 80.0 and distance < 130.0, "длина уклонения %.1f" % distance)


func test_dodge_does_not_cross_gaps() -> void:
	await _setup_stage()
	_player.place_at(Vector2(180, 0), 1)
	await _ticks(5)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, D, t, 0, 1))
	await _ticks(16)
	_check(not _player.movement.is_dodging(), "уклонение продолжается в воздухе")
	_check(_player.velocity.x <= _player.movement.stats.run_speed, "скорость уклонения осталась в воздухе")


func test_drop_through_platform_only() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-100, -61), 1)
	await _ticks(10)
	_check(absf(_player.global_position.y + 60.0) < 1.0, "не стоит на платформе: %.1f" % _player.global_position.y)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_y = 1
		_button(f, J, t, 0, 3))
	await _ticks(40)
	_check(absf(_player.global_position.y) < 1.0, "не спрыгнул: %.1f" % _player.global_position.y)
	# На сплошном полу «вниз + прыжок» — обычный прыжок, сквозь пол не падаем.
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_y = 1
		_button(f, J, t, 0, 60))
	await _ticks(8)
	_check(_player.global_position.y < -10.0, "на сплошном полу не прыгнул")


## Главный тест для будущего Эхо: одинаковые команды -> одинаковый путь.
func test_same_input_gives_same_path() -> void:
	await _setup_stage()
	var paths: Array[PackedVector2Array] = []
	for run in 2:
		_player.place_at(Vector2(-180, 0), 1)
		_input.play(Callable())
		await _ticks(40)
		_player.place_at(Vector2(-180, 0), 1)
		_input.play(func(t: int, f: InputFrame) -> void:
			f.move_x = 1 if t % 90 < 60 else -1
			_button(f, J, t % 50, 5, 18)
			_button(f, D, t % 70, 40, 1))
		var path := PackedVector2Array()
		for i in 240:
			await get_tree().physics_frame
			path.append(_player.global_position)
		paths.append(path)
	_check(paths[0] == paths[1], "два прогона одной записи разошлись")
	_check(paths[0][0] != paths[0][200], "персонаж не двигался")


# --- Ввод -------------------------------------------------------------------

func test_keyboard_reaches_input_frame() -> void:
	var source := LiveInputSource.new()
	add_child(source)
	_key(KEY_D, true)
	_key(KEY_SPACE, true)
	await get_tree().physics_frame
	var frame := source.next_frame()
	_check(frame.move_x == 1, "D не даёт движение вправо")
	_check(frame.is_pressed(J) and frame.is_held(J), "пробел не даёт прыжок")
	_key(KEY_D, false)
	_key(KEY_SPACE, false)
	await _ticks(2)
	frame = source.next_frame()
	_check(frame.move_x == 0 and frame.held == 0, "клавиши залипли")
	source.free()


func test_touch_reaches_input_frame() -> void:
	var source := LiveInputSource.new()
	add_child(source)
	var touch := TouchControls.new()
	add_child(touch)
	touch.size = Vector2(800, 360)
	# Два пальца одновременно: джойстик вправо и прыжок.
	touch._input(_touch(0, Vector2(100, 280), true))
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(140, 285)
	touch._input(drag)
	touch._input(_touch(1, touch.get_button_center(&"jump"), true))
	await get_tree().physics_frame
	var frame := source.next_frame()
	_check(frame.move_x == 1 and frame.move_y == 0, "джойстик не даёт движение вправо")
	_check(frame.is_held(J), "сенсорная кнопка не даёт прыжок")
	touch.release_all()
	await _ticks(2)
	frame = source.next_frame()
	_check(frame.move_x == 0 and frame.held == 0, "после отпускания ввод залип")
	touch.free()
	source.free()


# --- Мир --------------------------------------------------------------------

func test_world_graph_is_consistent() -> void:
	var linked: Dictionary[String, int] = {}
	for link in WORLD.connections:
		for key: String in ["%s/%s" % [link.room_a, link.exit_a], "%s/%s" % [link.room_b, link.exit_b]]:
			linked[key] = linked.get(key, 0) + 1
	for data in WORLD.rooms:
		var room := (load(data.scene_path) as PackedScene).instantiate() as Room
		add_child(room)
		for room_exit in room.get_exits():
			var key := "%s/%s" % [data.id, room_exit.exit_id]
			_check(linked.get(key, 0) == 1, "выход %s связан %d раз" % [key, linked.get(key, 0)])
			linked.erase(key)
		room.free()
	_check(linked.is_empty(), "связи ведут в несуществующие выходы: %s" % [linked.keys()])

	var reached: Array[StringName] = [WORLD.start_room]
	for id in reached: # массив растёт во время обхода
		for link in WORLD.connections:
			for pair: Array in [[link.room_a, link.room_b], [link.room_b, link.room_a]]:
				if pair[0] == id and not pair[1] in reached:
					reached.append(pair[1])
	_check(reached.size() == WORLD.rooms.size(), "достижимы не все комнаты: %s" % [reached])


## Через каждый выход в обе стороны: игрок встаёт на пол и не улетает обратно.
func test_every_transition_lands_safely() -> void:
	var manager := await _setup_game()
	for link in WORLD.connections:
		for end: Array in [[link.room_a, link.exit_a], [link.room_b, link.exit_b]]:
			_input.play(Callable())
			await manager.change_room(end[0], end[1])
			await _ticks(60)
			var where := "%s/%s" % [end[0], end[1]]
			_check(manager.current_data.id == end[0], "%s: игрока выбросило из комнаты" % where)
			_check(_player.is_on_floor() or _player.movement.is_swimming(), "%s: игрок не стоит на полу" % where)
			_check(manager.room_container.get_child_count() == 1, "%s: старая комната не удалена" % where)


func test_fall_out_of_room_respawns() -> void:
	var manager := await _setup_game()
	_player.global_position = Vector2(400, manager.current_room.size.y + 500)
	await _ticks(60)
	_check(_player.is_on_floor(), "после падения за край игрок не вернулся")


## Полная петля мира только игровым вводом, как прошёл бы человек.
func test_bot_walks_the_whole_loop() -> void:
	var manager := await _setup_game()
	var route: Array[StringName] = [&"village_gate", &"market_street", &"old_well", &"buried_passage", &"dojo_hall"]
	for expected in route:
		var from := manager.current_data.id
		_input.play(_bot_for(from, manager.state))
		var guard := 0
		while manager.current_data.id == from and guard < 3000:
			await get_tree().physics_frame
			guard += 1
		_check(manager.current_data.id == expected,
			"%s -> %s: бот застрял в %s" % [from, manager.current_data.id, _player.global_position])
		if manager.current_data.id != expected:
			return
		while manager.is_changing():
			await get_tree().physics_frame


## И обратный путь: колодец нужно суметь подняться.
func test_bot_climbs_the_well() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"old_well", &"west")
	_input.play(_climb_bot(29 * 16))
	var guard := 0
	while manager.current_data.id == &"old_well" and guard < 3000:
		await get_tree().physics_frame
		guard += 1
	_check(manager.current_data.id == &"market_street", "не поднялся, стоит в %s" % _player.global_position)


# --- Боты ------------------------------------------------------------------

func _bot_for(room: StringName, state: WorldState) -> Callable:
	match room:
		&"old_well":
			# Вниз сквозь платформы, а на дне — налево.
			return func(t: int, f: InputFrame) -> void:
				if _player.global_position.y > 56 * 16:
					f.move_x = -1
				else:
					f.move_y = 1
					_button(f, J, t % 20, 0, 2)
		&"buried_passage":
			# Ударить рычаг, который открывает люк, и подняться в додзё.
			var climb := _climb_bot(14 * 16)
			return func(t: int, f: InputFrame) -> void:
				if state.has_flag(&"dojo_hatch"):
					climb.call(t, f)
				elif _player.global_position.x > 218.0:
					f.move_x = -1
					_button(f, J, t % 45, 0, 30)
				elif _player.global_position.x < 180.0:
					f.move_x = 1
				else:
					_button(f, InputFrame.Btn.LIGHT, t % 40, 0, 2)
	# Бежать вправо, перепрыгивая препятствия, но в колодец упасть, а не перелететь.
	return func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		if room != &"dojo_hall" and (room != &"market_street" or _player.global_position.x < 80 * 16):
			_button(f, J, t % 45, 0, 30)


## Дойти до столба платформ с центром x и прыгать вверх.
func _climb_bot(x: float) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		var offset := x - _player.global_position.x
		if absf(offset) > 5.0:
			f.move_x = 1 if offset > 0.0 else -1
		_button(f, J, t % 45, 0, 30)
