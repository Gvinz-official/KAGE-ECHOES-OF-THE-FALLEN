extends TestSuite
## Блок 3: запись, повтор, обмен местами, головоломки.

const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const E := InputFrame.Btn.ECHO
const R := InputFrame.Btn.RECORD
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")


# --- Запись -----------------------------------------------------------------

func test_empty_echo_press_does_nothing() -> void:
	await _setup_stage()
	_press(E)
	await _ticks(10)
	_check(not _echo().is_present(), "Эхо появилось без записи")
	_check(_player.echo.energy == 100.0, "энергия потрачена впустую")


func test_accidental_double_press_keeps_old_recording() -> void:
	await _setup_stage()
	await _record(30, func(_t: int, _f: InputFrame) -> void: pass)
	var old := _player.echo.recording
	_check(old != null, "запись не сохранилась")
	await _record(3, func(_t: int, _f: InputFrame) -> void: pass)
	_check(_player.echo.recording == old, "случайное двойное нажатие стёрло запись")


func test_recording_stops_at_limits() -> void:
	await _setup_stage()
	_press(R)
	await _ticks(300)
	_check(not _player.echo.is_recording(), "запись не остановилась по времени")
	_check(_player.echo.recording.size() == 240, "тиков: %d" % _player.echo.recording.size())
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 0, 1)
		_button(f, L, t % 8, 2, 2))
	await _ticks(200)
	_check(_player.echo.recording.action_count == 12, "нажатий: %d" % _player.echo.recording.action_count)


func test_hit_and_death_stop_recording() -> void:
	await _setup_stage()
	_press(R)
	await _ticks(20)
	_player.combat.receive_hit(_fake_hit())
	await _ticks(20)
	_check(not _player.echo.is_recording(), "запись идёт во время оглушения")
	_check(_player.echo.recording.size() < 30, "в запись попало оглушение")


## Эхо не должно вызывать новое Эхо, даже если эти кнопки жали при записи.
func test_echo_buttons_are_never_recorded() -> void:
	var recording := EchoRecording.new()
	var frame := InputFrame.new()
	frame.pressed = E | R | L | B
	frame.held = E | R | L | B
	frame.move_x = -1
	frame.move_y = 1
	recording.add(frame)
	var out := recording.get_frame(0, 1)
	_check(out.pressed == L | B and out.held == L | B, "кнопки: %d" % out.pressed)
	_check(out.move_x == -1 and out.move_y == 1, "направление искажено")
	_check(recording.get_frame(0, -1).move_x == 1, "отражение не работает")


# --- Повтор -----------------------------------------------------------------

## Главное: Эхо проходит тот же путь, что и Рэй, но от нового места.
func test_echo_repeats_path_from_player() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-55, 0), 1)
	await _ticks(10)
	var path := await _record(110, _acrobatics)
	await _ticks(20)
	_player.place_at(Vector2(-30, 0), 1)
	await _ticks(10)
	await _compare_replay(path, 1)


func test_echo_mirrors_when_player_faces_back() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-55, 0), 1)
	await _ticks(10)
	var path := await _record(110, _acrobatics)
	_player.place_at(Vector2(150, 0), -1)
	await _ticks(10)
	await _compare_replay(path, -1)


## Рэй смотрел влево, но записал бег вправо: Эхо должно бежать туда,
## куда Рэй смотрит при вызове, а не наоборот.
func test_echo_starts_where_player_looks() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-55, 0), -1)
	await _ticks(5)
	await _record(40, func(t: int, f: InputFrame) -> void: f.move_x = 1 if t > 5 else 0)
	_player.place_at(Vector2(0, 0), 1)
	await _ticks(5)
	_press(E)
	await _ticks(45)
	_check(_echo().global_position.x > 50.0, "Эхо побежало не туда: %.0f" % _echo().global_position.x)


## Повтор совпадает, даже если при записи Рэй попадал и замирал, а Эхо бьёт воздух.
func test_hitstop_does_not_break_replay() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-150, 0), 1)
	var enemy := DUMMY.instantiate() as Enemy
	enemy.position = Vector2(-115, 0)
	_stage.add_child(enemy)
	await _ticks(10)
	var from := _player.global_position
	await _record(110, _strikes)
	await _ticks(40)
	var moved := _player.global_position - from
	_check(enemy.health.current < enemy.health.maximum, "при записи не было попаданий")
	enemy.free()
	_player.place_at(Vector2(-150, 0), 1)
	await _ticks(10)
	from = _player.global_position
	_press(E)
	await _ticks(130)
	var echo_moved := _echo().global_position - from
	_check(echo_moved.distance_to(moved) < 1.0, "Рэй %s, Эхо %s" % [moved, echo_moved])


func test_echo_hits_enemy_with_reduced_damage() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-150, 0), 1)
	await _ticks(5)
	await _record(30, func(t: int, f: InputFrame) -> void: _button(f, L, t, 3, 2))
	_player.place_at(Vector2(0, 0), 1)
	var enemy := DUMMY.instantiate() as Enemy
	enemy.position = Vector2(30, 0)
	_stage.add_child(enemy)
	await _ticks(5)
	_press(E)
	await _ticks(40)
	var damage := enemy.health.maximum - enemy.health.current
	_check(damage == 5, "урон Эхо %d вместо 5 (60%% от 8)" % damage)


func test_echo_costs_energy_and_vanishes() -> void:
	await _setup_stage()
	await _record(20, func(_t: int, _f: InputFrame) -> void: pass)
	_press(E)
	await _ticks(5)
	_check(_echo().is_present(), "Эхо не появилось")
	_check(_player.echo.energy < 70.0, "энергия не потрачена: %.0f" % _player.echo.energy)
	await _ticks(150)
	_check(not _echo().is_present(), "Эхо не исчезло")
	_player.echo._set_energy(10.0)
	_press(E)
	await _ticks(5)
	_check(not _echo().is_present(), "Эхо вызвано без энергии")


func test_echo_blocked_by_wall_stays_safe() -> void:
	await _setup_stage()
	_add_box(Rect2(60, -100, 20, 100), 1, false)
	_player.place_at(Vector2(-150, 0), 1)
	await _ticks(5)
	await _record(60, func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	_player.place_at(Vector2(0, 0), 1)
	await _ticks(5)
	_press(E)
	await _ticks(80)
	_check(_echo().global_position.x < 60.0 and _echo().is_on_floor(), "Эхо в %s" % _echo().global_position)


func test_leaving_room_removes_echo() -> void:
	var manager := await _setup_game()
	await _record(20, func(_t: int, _f: InputFrame) -> void: pass)
	_press(E)
	await _ticks(5)
	_check(_echo().is_present(), "Эхо не появилось")
	await manager.change_room(&"village_gate", &"west")
	_check(not _echo().is_present(), "Эхо перешло в другую комнату")
	_check(_player.echo.recording != null, "запись потеряна при переходе")
	await _ticks(60)
	_press(E)
	await _ticks(5)
	_check(_echo().is_present(), "Эхо не работает в новой комнате")


func test_death_during_replay() -> void:
	var manager := await _setup_game()
	await _record(60, _strikes)
	_press(E)
	await _ticks(5)
	_player.health.damage(1000)
	await _until(func() -> bool: return manager.is_changing(), 10)
	await _until(func() -> bool: return not manager.is_changing(), 200)
	await _ticks(10)
	_check(not _echo().is_present(), "Эхо пережило смерть Рэя")
	_check(_player.echo.energy == 100.0, "энергия не восстановлена")


func test_echo_breaker_attack_dissolves_echo() -> void:
	await _setup_stage()
	await _record(20, func(_t: int, _f: InputFrame) -> void: pass)
	_press(E)
	await _ticks(5)
	var hit := _fake_hit()
	_check(_echo().combat.hurtbox.receive(hit) == HitInfo.Result.IGNORED, "обычный удар задел Эхо")
	hit.attack = hit.attack.duplicate()
	hit.attack.breaks_echo = true
	_echo().combat.hurtbox.receive(hit)
	await _ticks(3)
	_check(not _echo().is_present(), "удар охотника не рассеял Эхо")


func test_echo_can_parry() -> void:
	await _setup_stage()
	await _record(30, func(t: int, f: InputFrame) -> void: _button(f, B, t, 2, 25))
	_press(E)
	await _until(func() -> bool: return _echo().is_present() \
		and _echo().combat.state == PlayerCombat.State.GUARD, 20)
	var hit := _fake_hit()
	hit.attacker = Node2D.new()
	hit.attacker.position = _echo().global_position + Vector2(30, 0)
	_stage.add_child(hit.attacker)
	_check(_echo().combat.hurtbox.receive(hit) == HitInfo.Result.PARRIED, "Эхо не парировало")


func test_synchronous_hits_reward_concentration() -> void:
	await _setup_stage()
	var enemy := DUMMY.instantiate() as Enemy
	_player.place_at(Vector2(-150, 0), 1)
	await _ticks(5)
	await _record(30, func(t: int, f: InputFrame) -> void: _button(f, L, t, 6, 2))
	enemy.position = Vector2(30, 0)
	_stage.add_child(enemy)
	_player.place_at(Vector2.ZERO, 1)
	_player.concentration.reset()
	await _ticks(5)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, E, t, 0, 1)
		_button(f, L, t, 6, 2))
	await _ticks(40)
	_check(_player.concentration.current == 10, "концентрация %d вместо 2 + 8" % _player.concentration.current)


# --- Обмен местами ----------------------------------------------------------

func test_shadow_swap_exchanges_places() -> void:
	await _setup_stage()
	await _record(40, func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	_player.place_at(Vector2(-100, 0), 1)
	await _ticks(5)
	_press(E)
	await _ticks(50)
	var player_at := _player.global_position
	var echo_at := _echo().global_position
	_check(echo_at.x - player_at.x > 60.0, "Эхо не отошло")
	_press(E)
	await _ticks(3)
	_check(_player.global_position.distance_to(echo_at) < 2.0, "Рэй в %s" % _player.global_position)
	_check(_echo().global_position.distance_to(player_at) < 2.0, "Эхо в %s" % _echo().global_position)
	_check(_player.combat.is_invulnerable(), "нет неуязвимости после обмена")


func test_swap_refuses_blocked_place() -> void:
	await _setup_stage()
	await _record(40, func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	_player.place_at(Vector2(-100, 0), 1)
	await _ticks(5)
	_press(E)
	await _ticks(60)
	var before := _player.global_position
	# Преграда только для Рэя (слой завесы): Эхо стоит внутри неё спокойно.
	_add_box(Rect2(_echo().global_position - Vector2(10, 40), Vector2(20, 38)), 256, false)
	await _ticks(2)
	_check(not _player.echo.swap(), "обмен внутрь стены разрешён")
	_check(_player.global_position == before, "Рэй сдвинулся")


# --- Головоломки ------------------------------------------------------------

func test_player_cannot_pass_chamber_alone() -> void:
	await _enter_chamber()
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		_button(f, D, t % 45, 0, 1)
		_button(f, J, t % 45, 20, 20))
	await _ticks(400)
	_check(_player.global_position.x < 28 * 16, "решётка пройдена без Эхо: %.0f" % _player.global_position.x)
	_player.place_at(Vector2(40 * 16, 288), 1)
	await _ticks(300)
	_check(_player.global_position.x < 47 * 16, "завеса пройдена без Эхо: %.0f" % _player.global_position.x)


## Вся комната решается только вводом игрока — туда и обратно.
func test_chamber_is_solvable_both_ways() -> void:
	await _enter_chamber()
	await _solve_gate(17 * 16, 1)
	_check(_player.global_position.x > 29 * 16, "не прошёл решётку: %.0f" % _player.global_position.x)
	await _ticks(500) # энергия восстанавливается сама
	await _solve_veil(44 * 16, 1)
	_check(_player.global_position.x > 48 * 16, "не прошёл завесу: %.0f" % _player.global_position.x)
	await _ticks(500)
	await _solve_veil(50 * 16, -1)
	_check(_player.global_position.x < 46 * 16, "не вернулся через завесу: %.0f" % _player.global_position.x)
	await _ticks(500)
	await _solve_gate(35 * 16, -1)
	_check(_player.global_position.x < 27 * 16, "не вернулся через решётку: %.0f" % _player.global_position.x)


func test_gate_never_closes_on_player() -> void:
	var manager := await _enter_chamber()
	var gate: Gate = manager.current_room.get_node("Objects/Gate")
	var plate: PressurePlate = manager.current_room.get_node("Objects/PlateLeft")
	_player.place_at(plate.global_position, 1)
	await _ticks(20)
	_check(gate.is_open(), "плита не открыла решётку")
	_player.global_position = gate.global_position
	await _ticks(60)
	_check(gate.is_open(), "решётка закрылась на Рэе")
	_player.global_position = gate.global_position + Vector2(60, 0)
	await _ticks(60)
	_check(not gate.is_open(), "решётка не закрылась")


# --- Помощники --------------------------------------------------------------

func _echo() -> Echo:
	return _player.echo.echo


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 1))


## Записать length тиков действий fn. Возвращает путь Рэя относительно старта.
func _record(length: int, fn: Callable) -> PackedVector2Array:
	var start := _player.global_position
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 0, 1)
		_button(f, R, t, length, 1)
		if t < length:
			fn.call(t, f))
	var path := PackedVector2Array()
	while _input.tick <= length:
		await get_tree().physics_frame
		path.append(_player.global_position - start)
	await _until(func() -> bool: return not _player.echo.is_recording(), 60)
	_input.play(Callable())
	await _ticks(2)
	return path


func _acrobatics(t: int, f: InputFrame) -> void:
	f.move_x = 1 if t < 60 else -1
	_button(f, J, t, 8, 16)
	_button(f, D, t, 64, 1)
	_button(f, L, t, 85, 2)


func _strikes(t: int, f: InputFrame) -> void:
	_button(f, L, t, 4, 2)
	_button(f, L, t, 18, 2)
	_button(f, H, t, 36, 2)


## Сравнивает форму пути: у Эхо она та же, при mirror = -1 — отражённая.
func _compare_replay(path: PackedVector2Array, mirror: int) -> void:
	var start := _player.global_position
	_press(E)
	await _until(func() -> bool: return _echo().is_present(), 10)
	var worst := 0.0
	var farthest := 0.0
	for i in range(0, 105):
		await get_tree().physics_frame
		var moved := _echo().global_position - start
		moved.x *= mirror
		var nearest := INF
		for shift in range(-2, 4): # начало отсчёта может отличаться на пару тиков
			if i + shift >= 0 and i + shift < path.size():
				nearest = minf(nearest, moved.distance_to(path[i + shift]))
		worst = maxf(worst, nearest)
		farthest = maxf(farthest, moved.length())
	_check(worst < 1.5, "путь Эхо отличается на %.1f px" % worst)
	_check(farthest > 60.0, "Эхо почти не двигалось")


func _enter_chamber() -> RoomManager:
	var manager := await _setup_game()
	await manager.change_room(&"echo_chamber", &"west")
	await _ticks(20)
	return manager


func _walk_to(x: float) -> void:
	_input.play(func(_t: int, f: InputFrame) -> void:
		if absf(x - _player.global_position.x) > 4.0:
			f.move_x = 1 if x > _player.global_position.x else -1)
	await _ticks(150)


## Встать на плиту, записать себя стоящим, оставить Эхо и бежать.
func _solve_gate(plate_x: float, direction: int) -> void:
	await _walk_to(plate_x)
	await _record(30, func(_t: int, _f: InputFrame) -> void: pass)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, E, t, 0, 1)
		f.move_x = direction if t > 1 else 0)
	await _ticks(100)


## Упереться в завесу, записать бег, послать Эхо и поменяться.
func _solve_veil(x: float, direction: int) -> void:
	await _walk_to(x)
	await _record(50, func(_t: int, f: InputFrame) -> void: f.move_x = direction)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, E, t, 0, 1)
		_button(f, E, t, 60, 1))
	await _ticks(70)


func _fake_hit() -> HitInfo:
	var hit := HitInfo.new()
	hit.attack = load("res://resources/attacks/enemies/fallen_swing.tres")
	hit.damage = hit.attack.damage
	hit.attacker = _player
	hit.facing = -1
	return hit


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame
