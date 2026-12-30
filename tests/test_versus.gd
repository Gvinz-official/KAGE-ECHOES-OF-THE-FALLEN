extends TestSuite
## Бой двух игроков: ввод, команды, правила честного боя, раунды, арены.

const GAME := preload("res://scenes/versus/versus.tscn")
const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const R := InputFrame.Btn.RECORD
const E := InputFrame.Btn.ECHO
const FLOOR := 368.0

var _game: VersusGame
var _match: VersusMatch
var _one: Player
var _two: Player
var _inputs: Array[ScriptedInputSource] = []


## Матч уже идёт, вступление пропущено, бойцы стоят рядом.
func _setup_fight(weapon: StringName = &"katana", other: StringName = &"katana", arena: int = 0) -> void:
	if _stage != null:
		_stage.free()
	_stage = Node2D.new()
	add_child(_stage)
	_game = GAME.instantiate()
	_stage.add_child(_game)
	_match = _game.get_node(^"Match")
	_one = _match.players[0]
	_two = _match.players[1]
	_inputs.clear()
	for player in _match.players:
		var source := ScriptedInputSource.new()
		player.add_child(source)
		player.input_source = source
		_inputs.append(source)
	var config := VersusConfig.new()
	config.schemes = VersusConfig.get_default_schemes(0, false)
	config.weapons = [weapon, other]
	config.arena = arena
	_game.start(config)
	await _skip_intro()
	await _face_off()


func _skip_intro() -> void:
	_match.ticks_left = 1
	await _ticks(2)


func _face_off(distance: float = 34.0) -> void:
	for source in _inputs:
		source.play(Callable())
	_one.place_at(Vector2(512.0 - distance * 0.5, FLOOR), 1)
	_two.place_at(Vector2(512.0 + distance * 0.5, FLOOR), -1)
	for player in _match.players:
		player.health.restore()
	await _ticks(6)


## Жмёт кнопки по очереди, каждую — как только можно продолжить серию.
func _mash(buttons: Array) -> Callable:
	var state := {"index": 0}
	return func(_t: int, f: InputFrame) -> void:
		var combat := _one.combat
		var can := combat.state == PlayerCombat.State.FREE \
			or (combat.state == PlayerCombat.State.ATTACK and combat.runner.can_chain())
		if state.index < buttons.size() and can and not combat.combo.wants_attack():
			f.pressed = buttons[state.index]
			state.index += 1


func test_menu_opens_from_title() -> void:
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	add_child(title)
	_check(title.get_node_or_null(^"Menu/Multiplayer") is Button, "на начальном экране нет мультиплеера")
	title.free()
	await _setup_fight()
	_game.open_menu()
	var menu := _game.get_node(^"UI/Menu") as VersusMenu
	_check(menu.visible and _match.phase == VersusMatch.Phase.IDLE, "меню не открылось")
	var before := menu.config.weapons[1]
	(menu.get_node(^"Sides/Two/Weapon") as Button).pressed.emit()
	_check(menu.config.weapons[1] != before, "оружие не сменилось")
	for i in 6:
		(menu.get_node(^"Sides/One/Scheme") as Button).pressed.emit()
		_check(menu.config.is_ready(), "два игрока получили одно устройство")
	VersusConfig.last = null


func test_each_player_has_own_keys() -> void:
	for action in VersusInputSource.LEFT_KEYS:
		_check(not VersusInputSource.LEFT_KEYS[action] in VersusInputSource.RIGHT_KEYS.values(), "общая клавиша: %s" % action)
	var left := VersusInputSource.new()
	var right := VersusInputSource.new()
	add_child(left)
	add_child(right)
	left.scheme = VersusInputSource.Scheme.KEYS_LEFT
	right.scheme = VersusInputSource.Scheme.KEYS_RIGHT
	_key(KEY_F, true)
	_key(KEY_LEFT, true)
	var one := left.next_frame()
	var two := right.next_frame()
	_check(one.is_pressed(L) and one.move_x == 0, "левый игрок: удар не прошёл")
	_check(two.pressed == 0 and two.move_x == -1, "правый игрок: ход не прошёл")
	_check(left.next_frame().pressed == 0, "удержание стало вторым нажатием")
	_key(KEY_F, false)
	_key(KEY_LEFT, false)
	left.next_frame()
	_key(KEY_F, true)
	_key(KEY_F, false)
	_check(left.next_frame().is_pressed(L), "короткое нажатие потерялось")
	left.free()
	right.free()


func test_pads_do_not_mix() -> void:
	var one := VersusInputSource.new()
	var two := VersusInputSource.new()
	add_child(one)
	add_child(two)
	one.scheme = VersusInputSource.Scheme.PAD_1
	two.scheme = VersusInputSource.Scheme.PAD_2
	_pad_button(1, true)
	_check(one.next_frame().pressed == 0, "первый услышал чужой геймпад")
	_check(two.next_frame().is_pressed(L), "второй не слышит свой геймпад")
	_pad_button(1, false)
	one.free()
	two.free()


func _pad_button(device: int, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = JOY_BUTTON_X
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_default_devices() -> void:
	for pads in 3:
		for phone: bool in [false, true]:
			var schemes := VersusConfig.get_default_schemes(pads, phone)
			_check(not VersusInputSource.is_conflict(schemes[0], schemes[1]), "конфликт: %d %s" % [pads, phone])
	_check(VersusInputSource.is_conflict(VersusInputSource.Scheme.KEYBOARD, VersusInputSource.Scheme.KEYS_LEFT),
		"вся клавиатура и её половина не конфликтуют")


func test_series_connects_with_every_weapon() -> void:
	for weapon in WeaponArsenal.ORDER:
		await _setup_fight(weapon)
		var hits: Array[int] = []
		var last := {"health": _two.health.current}
		_two.health.changed.connect(func(current: int, _maximum: int) -> void:
			hits.append(last.health - current)
			last.health = current)
		_inputs[0].play(_mash([L, L, H]))
		await _ticks(110)
		_check(hits.size() == 3, "%s: из серии попало %d" % [weapon, hits.size()])
		_check(_two.health.current > VersusSide.HEALTH * 0.4, "%s: серия снимает слишком много" % weapon)


func test_no_endless_series() -> void:
	for weapon in WeaponArsenal.ORDER:
		for button: int in [L, H]:
			await _setup_fight(weapon)
			var spam: Array = []
			spam.resize(60)
			spam.fill(button)
			_inputs[0].play(_mash(spam))
			var worst := 0
			var was_safe := false
			for i in 240:
				await _ticks(1)
				worst = maxi(worst, _two.combat.duel.hits)
				was_safe = was_safe or _two.combat.is_invulnerable() or _two.combat.state == PlayerCombat.State.FREE
			_check(worst <= DuelRules.MAX_HITS and was_safe, "%s: из серии не выбраться" % weapon)


func test_parry_opens_attacker() -> void:
	await _setup_fight()
	_inputs[0].play(func(t: int, f: InputFrame) -> void: _button(f, H, t, 1, 1))
	_inputs[1].play(func(t: int, f: InputFrame) -> void:
		_button(f, B, t, 14, 6)
		_button(f, H, t, 30, 1))
	await _ticks(28)
	_check(_two.health.current == VersusSide.HEALTH, "парирование не спасло")
	_check(_one.combat.state == PlayerCombat.State.HURT, "нападавший не открылся")
	await _ticks(30)
	_check(_one.health.current < VersusSide.HEALTH, "контратака не успела")


func test_guard_breaks() -> void:
	await _setup_fight()
	_inputs[1].play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 10000))
	await _ticks(20)
	var state := {"broken": false}
	var spam: Array = []
	spam.resize(20)
	spam.fill(H)
	_inputs[0].play(_mash(spam))
	for i in 300:
		await _ticks(1)
		_two.global_position.x = _one.global_position.x + 30.0
		if _two.combat.state == PlayerCombat.State.HURT:
			state.broken = true
			break
	_check(state.broken, "вечный блок не ломается")


func test_fighters_do_not_pass_through() -> void:
	await _setup_fight()
	await _face_off(60.0)
	_inputs[0].play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _ticks(180)
	var gap := _two.global_position.x - _one.global_position.x
	_check(gap > VersusMatch.GAP - 2.0, "прошёл насквозь или вжал в стену: %.1f" % gap)
	_inputs[0].play(func(t: int, f: InputFrame) -> void: _button(f, D, t, 1, 1))
	await _face_off(40.0)
	_inputs[0].play(func(t: int, f: InputFrame) -> void: _button(f, D, t, 1, 1))
	await _ticks(40)
	_check(_one.global_position.x > _two.global_position.x, "рывок не проходит сквозь соперника")


## Удары в один и тот же миг не должны всегда доставаться одному.
func test_no_side_is_favoured() -> void:
	await _setup_fight()
	var hurt: Array[int] = [0, 0]
	for i in 12:
		await _face_off()
		await _ticks(i % 2)
		for source in _inputs:
			source.play(func(t: int, f: InputFrame) -> void: _button(f, L, t, 1, 1))
		await _ticks(14)
		for side in 2:
			hurt[side] += 1 if _match.players[side].health.current < VersusSide.HEALTH else 0
	_check(hurt[0] >= 3 and hurt[1] >= 3, "ранены %s: очередь нечестная" % str(hurt))


func test_echo_fights_for_owner() -> void:
	await _setup_fight()
	for side in 2:
		await _face_off()
		var owner_player := _match.players[side]
		var rival := _match.players[1 - side]
		_inputs[side].play(func(t: int, f: InputFrame) -> void:
			if t == 1 or t == 30: f.pressed = R
			if t == 5: f.pressed = L)
		await _ticks(60)
		_check(owner_player.echo.recording != null, "запись не сохранилась")
		await _face_off()
		_inputs[side].play(func(t: int, f: InputFrame) -> void:
			if t == 1: f.pressed = E)
		await _ticks(40)
		_check(rival.health.current < VersusSide.HEALTH, "Эхо игрока %d не ранит соперника" % (side + 1))
		_check(owner_player.health.current == VersusSide.HEALTH, "Эхо ранило своего")
		_check(owner_player.echo.echo.is_present(), "Эхо пропало раньше времени")
		await _ticks(30)
		rival.place_at(owner_player.echo.echo.global_position - Vector2(30.0 * rival.movement.facing, 0.0), rival.movement.facing)
		_inputs[1 - side].play(func(t: int, f: InputFrame) -> void: _button(f, H, t, 1, 1))
		await _ticks(24)
		_check(not owner_player.echo.echo.is_present(), "тяжёлый удар не рассеял Эхо")


func test_rounds() -> void:
	await _setup_fight()
	var ended: Array[int] = []
	var champion: Array[int] = []
	_match.round_ended.connect(func(winner: int) -> void: ended.append(winner))
	_match.match_ended.connect(func(winner: int) -> void: champion.append(winner))
	_one.health.damage(999)
	_two.health.damage(999)
	await _next_round()
	_check(ended == [VersusMatch.DRAW] and _match.wins == [0, 0], "ничья посчитана неверно")
	_check(_one.health.current == VersusSide.HEALTH and _one.combat.state != PlayerCombat.State.DEAD, "боец не поднялся")
	await _skip_intro()
	_one.health.damage(10)
	_match.ticks_left = 1
	await _next_round()
	_check(ended.back() == 1 and _match.wins == [0, 1], "время вышло, а победил не тот")
	await _skip_intro()
	_one.health.damage(999)
	await _next_round()
	_check(champion == [1] and _match.phase == VersusMatch.Phase.DONE, "матч не закончился")
	_check((_game.get_node(^"UI/Panel") as Control).visible, "нет экрана итогов")


func _next_round() -> void:
	await _ticks(2)
	_match.ticks_left = 1
	await _ticks(3)


func test_pause() -> void:
	await _setup_fight()
	_game.go_back()
	_check(get_tree().paused, "Esc не ставит паузу")
	_game.go_back()
	_check(not get_tree().paused and not (_game.get_node(^"UI/Panel") as Control).visible, "пауза не снялась")


func test_arenas() -> void:
	for index in VersusConfig.ARENAS.size():
		await _setup_fight(&"katana", &"katana", index)
		var arena := _game._arena
		var starts: Array[Vector2] = [(arena.get_node(^"Objects/Start1") as Node2D).position, (arena.get_node(^"Objects/Start2") as Node2D).position]
		_check(is_equal_approx(starts[0].x + starts[1].x, 1024.0), "арена %d: места неравны" % index)
		var tiles := arena.get_node(^"Tiles") as TileMapLayer
		for cell in tiles.get_used_cells():
			_check(tiles.get_cell_source_id(Vector2i(63 - cell.x, cell.y)) != -1, "арена %d несимметрична: %s" % [index, cell])
		# Карабкаемся на стену изо всех сил: с экрана не уйти.
		_one.place_at(starts[0], -1)
		_inputs[0].play(func(t: int, f: InputFrame) -> void:
			f.move_x = -1
			f.held = J
			f.pressed = J if t % 9 == 0 else 0)
		var top := FLOOR
		for i in 400:
			await _ticks(1)
			top = minf(top, _one.global_position.y)
			if not ArenaData.VIEW.has_point(_one.global_position + Vector2(0.0, -1.0)):
				_check(false, "арена %d: боец ушёл с экрана в %s" % [index, _one.global_position])
				break
		_check(top < FLOOR - 60.0, "арена %d: прыжок не работает" % index)


## Бой не трогает прогресс, а обычной игре его правила не достаются.
func test_story_is_untouched() -> void:
	SaveStorage.delete(get_test_save())
	await _setup_fight()
	_check(_game.find_children("*", "SaveManager", true, false).is_empty(), "в бою есть сохранение")
	_stage.free()
	_stage = null
	await _setup_stage()
	_check(_player.combat.duel == null and _player.health.maximum == 100, "правила боя попали в обычную игру")
