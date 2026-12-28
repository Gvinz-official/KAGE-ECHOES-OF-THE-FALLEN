extends RegionSuite
## Блок 9: подсказки новому игроку и список приёмов.

const WARRIOR := preload("res://scenes/enemies/fallen_warrior.tscn")


func test_every_lesson_can_be_named() -> void:
	for device: InputNames.Device in InputNames.Device.values():
		InputNames.device = device
		for id in LessonGuide.TEXTS:
			_check_text(InputNames.fill(LessonGuide.TEXTS[id]), id)
			_check(LessonGuide.BUTTONS.has(id), "%s: не подсвечена кнопка" % id)
		for move in MovesScreen.MOVES:
			_check_text(InputNames.fill(move[1]), move[0])
			_check(move[2] == &"" or AbilityData.find(move[2]) != null, "%s: нет способности" % move[0])
	InputNames.device = InputNames.Device.KEYBOARD
	_check(InputNames.fill("{light_attack}, {jump}") == "J, Пробел", InputNames.fill("{light_attack}, {jump}"))
	InputNames.device = InputNames.Device.TOUCH
	_check(InputNames.fill("{light_attack}") == "«Удар»", "имя сенсорной кнопки")
	InputNames.device = InputNames.Device.KEYBOARD


## Новая игра: каждая подсказка ждёт своего действия и больше не возвращается.
func test_basics_come_one_by_one() -> void:
	var manager := await _setup_game()
	var guide := _guide()
	_idle()
	await _expect(guide, &"move")
	_walk(1)
	await _ticks(30)
	_idle()
	await _expect(guide, &"jump")
	_press(J)
	await _expect(guide, &"light")
	_press(L)
	await _expect(guide, &"series")
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, L if t < 40 else H, t % 6, 0, 2))
	await _expect(guide, &"dodge")
	_idle()
	await _ticks(50)
	_press(D)
	await _ticks(90)
	_check(guide.current == &"" and guide.modulate.a == 0.0, "в додзё лишняя подсказка: %s" % guide.current)
	manager.save_manager.save_if_needed()
	_clear_stage()
	await _setup_game(false, true)
	await _ticks(90)
	_check(_guide().current == &"", "подсказки вернулись после загрузки: %s" % _guide().current)


func test_echo_lessons_lead_through_the_first_call() -> void:
	var manager := await _setup_game()
	var guide := _guide()
	for id in LessonGuide.BASICS:
		guide.finish(id)
	guide.finish(&"map")
	await manager.change_room(&"village_gate", _first_exit(manager, &"village_gate"))
	_idle()
	await _expect(guide, &"record")
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 0, 1)
		_button(f, L, t, 4, 2)
		_button(f, R, t, 40, 1))
	await _expect(guide, &"call")
	_press(E)
	await _expect(guide, &"swap", 60)
	_press(E)
	await _ticks(5)
	_check(guide.is_done(&"swap"), "обмен не засчитан")


func test_guard_lesson_waits_for_an_enemy() -> void:
	var manager := await _setup_game(true)
	var guide := _guide()
	for id in LessonGuide.BASICS:
		guide.finish(id)
	_idle()
	await _ticks(60)
	_check(guide.current == &"", "подсказка без врага: %s" % guide.current)
	var enemy := WARRIOR.instantiate() as Enemy
	enemy.position = _player.global_position + Vector2(90, 0)
	manager.current_room.get_node("Enemies").add_child(enemy)
	_player.combat.grant_invulnerability(1000)
	await _expect(guide, &"guard")


## В сохранении, сделанном до подсказок, игрок уже всё умеет.
func test_old_save_has_no_lessons() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"shadow_dash")
	manager.save_manager.save_if_needed()
	_clear_stage()
	await _setup_game(false, true)
	await _ticks(90)
	_check(_guide().current == &"" and _guide().is_done(&"veteran"), "подсказка бывалому: %s" % _guide().current)


func test_moves_screen_hides_unknown_abilities() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"wall_cling")
	var map := _stage.find_child("MapScreen", true, false) as MapScreen
	map.open()
	(map.get_node("Buttons/Moves") as Button).pressed.emit()
	var screen := map.get_node("MovesScreen") as MovesScreen
	var texts := screen._grid.get_children().map(func(label: Node) -> String: return (label as Label).text)
	_check(screen.visible and "Хватка стены" in texts, "нет известного приёма")
	_check(not "Шаг тени" in texts and texts.count("???") == 4, "видны ненайденные: %s" % [texts])
	_key(KEY_ESCAPE, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_key(KEY_ESCAPE, false)
	_check(not screen.visible and map.visible, "«назад» закрывает не тот экран")
	map.close()


# --- Помощники --------------------------------------------------------------

func _guide() -> LessonGuide:
	return _stage.find_child("LessonGuide", true, false) as LessonGuide


func _expect(guide: LessonGuide, id: StringName, limit: int = 260) -> void:
	await _until(func() -> bool: return guide.current == id and guide.modulate.a == 1.0, limit)
	_check(guide.current == id, "ждали «%s», показано «%s»" % [id, guide.current])


func _check_text(text: String, id: String) -> void:
	_check(not "{" in text and not text.is_empty(), "%s: не подставлена кнопка: %s" % [id, text])


func _first_exit(manager: RoomManager, room: StringName) -> StringName:
	for link in manager.world.connections:
		if link.room_a == room:
			return link.exit_a
		if link.room_b == room:
			return link.exit_b
	return &""
