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
	_check(not "Шаг тени" in texts and texts.count("???") == 6, "видны ненайденные: %s" % [texts])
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


# --- Удобства: сложность, свои кнопки, полный экран --------------------------

## Сложность меняет удары по Рэю и окно парирования, но не врагов.
func test_difficulty_changes_only_hits_on_rei() -> void:
	var settings := GameSettings.get_current()
	var manager := await _setup_game(true)
	var enemy := WARRIOR.instantiate() as Enemy
	enemy.position = _player.global_position + Vector2(300, 0)
	manager.current_room.get_node("Enemies").add_child(enemy)
	var enemy_health := enemy.health.maximum
	var window := _player.combat.guard.parry_ticks
	var taken: Array[int] = []
	var windows: Array[int] = []
	for level: int in Difficulty.Level.values():
		settings.difficulty = level
		_player.health.restore()
		_player.combat._take_damage(20)
		taken.append(_player.health.maximum - _player.health.current)
		_player.combat.guard.reset()
		var frame := InputFrame.new()
		frame.pressed = InputFrame.Btn.BLOCK
		_player.combat.guard.tick(frame)
		windows.append(_player.combat.guard._parry_left)
		_check(enemy.health.maximum == enemy_health, "сложность изменила здоровье врага")
	_check(str(taken) == str([10, 20, 30]), "урон по Рэю: %s" % [taken])
	_check(str(windows) == str([window + 4, window, window - 2]), "окно парирования: %s" % [windows])
	settings.difficulty = Difficulty.Level.HARD
	settings.save()
	GameSettings._current = null
	_check(GameSettings.get_current().difficulty == Difficulty.Level.HARD, "сложность не сохранилась")
	GameSettings.get_current().difficulty = Difficulty.Level.NORMAL
	GameSettings.get_current().save()


func test_new_game_asks_for_difficulty() -> void:
	var path := get_test_save()
	SaveStorage.write(path, {"shards": 3})
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	title.save_path = path
	add_child(title)
	var screen := title.get_node("DifficultyScreen") as DifficultyScreen
	var new_game := title.get_node("Menu/NewGame") as Button
	new_game.pressed.emit()
	_check(not screen.visible, "сложность спросили раньше, чем про стирание")
	new_game.pressed.emit()
	_check(screen.visible and SaveStorage.exists(path), "нет выбора, или прогресс стёрт до него")
	(screen.get_node("Panel/List/Back") as Button).pressed.emit()
	_check(not screen.visible and SaveStorage.exists(path), "«Назад» стёрло прогресс")
	screen.chosen.disconnect(title._start_anew) # саму игру тут не начинаем
	(screen.get_node("Panel/List/Easy") as Button).pressed.emit()
	_check(GameSettings.get_current().difficulty == Difficulty.Level.EASY, "выбор не записан")
	GameSettings.get_current().difficulty = Difficulty.Level.NORMAL
	GameSettings.get_current().save()
	title.free()


func test_keys_can_be_changed() -> void:
	var key := KeyBindings.Kind.KEY
	var pad := KeyBindings.Kind.PAD
	_check(_acts(KEY_SPACE) == [&"jump"] and _acts(KEY_LEFT) == [&"move_left"] and _acts(KEY_ESCAPE) == [&"map"], "обычные клавиши")
	_check(_acts(JOY_BUTTON_DPAD_LEFT, pad) == [&"move_left"], "крестовина")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	_check(stick.is_action(&"move_left"), "стик не ходит")
	# Занятая клавиша меняется местами, запасная стрелка уступает.
	KeyBindings.assign(&"jump", KEY_J, key)
	_check(_acts(KEY_J) == [&"jump"] and _acts(KEY_SPACE) == [&"light_attack"], "обмен: J %s, Пробел %s" % [_acts(KEY_J), _acts(KEY_SPACE)])
	KeyBindings.assign(&"jump", KEY_UP, key)
	_check(_acts(KEY_UP) == [&"jump"] and _acts(KEY_J).is_empty() and _acts(KEY_W) == [&"move_up"], "стрелка вверх: %s" % [_acts(KEY_UP)])
	KeyBindings.assign(&"block", KeyBindings.AXIS + JOY_AXIS_TRIGGER_RIGHT, pad)
	KeyBindings.assign(&"jump", JOY_BUTTON_X, pad)
	_check(_acts(JOY_BUTTON_X, pad) == [&"jump"] and _acts(JOY_BUTTON_A, pad) == [&"light_attack"], "кнопки геймпада")
	KeyBindings.assign(&"dodge", KEY_ESCAPE, key)
	_check(_acts(KEY_ESCAPE) == [&"map"], "Esc отдали действию")
	# Подсказки называют новые кнопки.
	InputNames.device = InputNames.Device.KEYBOARD
	_check(InputNames.fill("{jump}, {move}") == "Up, A и D", InputNames.fill("{jump}, {move}"))
	InputNames.device = InputNames.Device.GAMEPAD
	_check(InputNames.fill("{jump}, {block}") == "X, RT", InputNames.fill("{jump}, {block}"))
	InputNames.device = InputNames.Device.KEYBOARD
	_check("RT" in VersusInputSource.get_hint(VersusInputSource.Scheme.PAD_1), "подсказка боя на двоих")
	# Всё это переживает перезапуск.
	GameSettings.get_current().save()
	GameSettings._current = null
	GameSettings.get_current()
	_check(_acts(KEY_UP) == [&"jump"] and _acts(JOY_BUTTON_X, pad) == [&"jump"], "кнопки не сохранились")
	KeyBindings.reset()
	GameSettings.get_current().save()
	for action in KeyBindings.ACTIONS:
		_check(InputMap.action_get_events(action).size() == (KeyBindings._defaults[action] as Array).size(), "%s: вернулось не всё" % action)
	_check(_acts(KEY_SPACE) == [&"jump"] and VersusInputSource.get_hint(VersusInputSource.Scheme.KEYBOARD).begins_with("Ход WASD, прыжок Пробел\n"),
		VersusInputSource.get_hint(VersusInputSource.Scheme.KEYBOARD))


func test_broken_keys_give_defaults() -> void:
	var file := FileAccess.open(GameSettings.path, FileAccess.WRITE)
	file.store_string("[game]\ndifficulty=77\n[keys]\njump=74\nwrong=5\nmap=\"x\"\n[pads]\njump=999\nmove_left=2\n")
	file.close()
	GameSettings._current = null
	_check(GameSettings.get_current().difficulty == Difficulty.Level.HARD, "номер сложности не ограничен")
	_check(_acts(KEY_J) == [&"jump"] and _acts(KEY_SPACE) == [&"light_attack"], "удар остался без клавиши")
	_check(_acts(JOY_BUTTON_A, KeyBindings.Kind.PAD) == [&"jump"] and GameSettings.get_current().pads.is_empty(), "принята чужая кнопка")
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings._current = null
	GameSettings.get_current()


## Настройки из версии без журнала: Q и Start уже заняты игроком.
func test_new_action_finds_a_free_key() -> void:
	var file := FileAccess.open(GameSettings.path, FileAccess.WRITE)
	file.store_string("[keys]\ndodge=81\nblock=70\n[pads]\nmap=6\n")
	file.close()
	GameSettings._current = null
	GameSettings.get_current()
	_check(_acts(KEY_Q) == [&"dodge"] and _acts(KEY_F) == [&"block"], "выбор игрока потерян")
	_check(_acts(JOY_BUTTON_START, KeyBindings.Kind.PAD) == [&"map"], "кнопка карты потеряна")
	for kind: KeyBindings.Kind in KeyBindings.Kind.values():
		var codes: Array[int] = []
		for action in KeyBindings.ACTIONS:
			if KeyBindings.can_change(action, kind):
				var code := KeyBindings.get_current(action, kind)
				_check(KeyBindings.is_allowed(code, kind) and not code in codes, "%s: нет своей кнопки" % action)
				codes.append(code)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings._current = null
	GameSettings.get_current()


func test_keys_screen_listens() -> void:
	var settings_screen := (load("res://scenes/ui/settings_screen.tscn") as PackedScene).instantiate() as SettingsScreen
	add_child(settings_screen)
	settings_screen.open()
	(settings_screen.get_node("Panel/List/Buttons/Keys") as Button).pressed.emit()
	var screen := settings_screen.get_node("KeysScreen") as KeysScreen
	_check(screen.visible, "окно клавиш не открылось")
	var button := screen.get_button(&"jump", KeyBindings.Kind.KEY)
	button.pressed.emit()
	_check(screen.is_waiting() and button.text == "...", "окно не ждёт клавишу")
	_send_key(KEY_TAB) # клавиша карты: настройки при этом не закрываются
	await _ticks(2)
	_check(screen.visible and settings_screen.visible and button.text == "Tab" and _acts(KEY_TAB) == [&"jump"], "Tab не назначился: %s" % button.text)
	button.pressed.emit()
	_send_key(KEY_ESCAPE)
	await _ticks(2)
	_check(screen.visible and not screen.is_waiting() and button.text == "Tab", "Esc не отменил выбор")
	_send_key(KEY_ESCAPE)
	await _ticks(2)
	_check(not screen.visible and settings_screen.visible, "Esc закрыл не то окно")
	# Курок геймпада — ось: слабое касание не считается.
	screen.open()
	button = screen.get_button(&"block", KeyBindings.Kind.PAD)
	button.pressed.emit()
	for pull: float in [0.2, 0.9]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_TRIGGER_RIGHT
		event.axis_value = pull
		get_viewport().push_input(event)
		_check(screen.is_waiting() == (pull < 0.5), "курок нажат на %.1f" % pull)
	_check(button.text == "RT", "курок не назначился: %s" % button.text)
	KeyBindings.reset()
	GameSettings.get_current().save()
	settings_screen.free()


func _send_key(code: Key) -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = is_pressed
		get_viewport().push_input(event)


## Какие действия игры запускает клавиша или кнопка.
func _acts(code: int, kind: KeyBindings.Kind = KeyBindings.Kind.KEY) -> Array[StringName]:
	var event := KeyBindings._make_event(code, kind)
	event.device = InputEvent.DEVICE_ID_KEYBOARD if kind == KeyBindings.Kind.KEY else 0 # как у настоящих
	var found: Array[StringName] = []
	for action in KeyBindings.ACTIONS:
		if event.is_action(action):
			found.append(action)
	return found
