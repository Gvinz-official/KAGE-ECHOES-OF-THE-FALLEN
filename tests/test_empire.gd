extends RegionSuite
## Блок 8, часть 6: Империя теней — луна, враги, печати, Император, концовки.

const GLARE := preload("res://scenes/world/objects/moon_glare.tscn")
const GUARD := preload("res://scenes/enemies/shadow_guard.tscn")
const ARCHER := preload("res://scenes/enemies/palace_archer.tscn")
const EMPEROR := preload("res://scenes/enemies/shadow_emperor.tscn")
const EMPEROR_FLAG := &"shadow_throne/ShadowEmperor"
const ABILITIES: Array[StringName] = [&"shadow_dash", &"wall_cling", &"soul_break", &"phantom_guard", &"shadow_step"]


# --- Красная луна -----------------------------------------------------------

func test_moon_burns_only_the_open_sky() -> void:
	# крыша, блок, купол, должен ли обжечь
	for case: Array in [[false, false, false, true], [true, false, false, false], [false, true, false, true], [false, false, true, false]]:
		await _setup_stage()
		if case[0]:
			_add_box(Rect2(-40, -90, 80, 6), 2, true)
		var moon := GLARE.instantiate() as MoonGlare
		moon.position = Vector2(-200, -200)
		moon.size = Vector2(400, 210)
		if case[2]:
			_player.echo.can_shield = true
			moon.calm_ticks = 200
			moon.warn_ticks = 4
		_stage.add_child(moon)
		if case[2]:
			await _raise_dome()
			_player.echo.energy = 100.0
		elif case[1]:
			_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 1000))
		if not case[2]:
			await _ticks(moon.calm_ticks + moon.warn_ticks - 4)
			_check(_player.health.current == 100, "луна жжёт без предупреждения")
		await _ticks(40)
		_check((_player.health.current < 100) == case[3], "%s: здоровье %d" % [case, _player.health.current])
		_clear_stage()


# --- Враги ------------------------------------------------------------------

func test_guard_steps_behind_and_warns() -> void:
	await _setup_stage()
	var guard := await _spawn(GUARD, 140) as ShadowGuard
	await _until(func() -> bool: return guard.is_hidden, 300)
	_check(guard.is_hidden, "страж не растворился")
	_check(_hit_enemy(guard, "heavy") == HitInfo.Result.IGNORED, "по невидимому стражу можно попасть")
	await _until(func() -> bool: return not guard.is_hidden, 60)
	_check(guard.global_position.x < _player.global_position.x, "страж вышел не за спиной: %.0f" % guard.global_position.x)
	var warned := 0
	while guard.runner.phase == AttackRunner.Phase.STARTUP and warned < 100:
		warned += 1
		await _ticks(1)
	_check(warned >= 20, "после выхода замах всего %d тиков" % warned)


func test_guard_never_steps_into_walls() -> void:
	await _setup_stage()
	_player.place_at(Vector2(-150, 0), 1)
	_add_box(Rect2(-190, -120, 20, 120), 1, false)
	await _ticks(2)
	var guard := await _spawn(GUARD, 120) as ShadowGuard
	var spot := ShadowGuard.find_spot_behind(guard, _player, ShadowGuard.STEP_BEHIND)
	_check(spot.x > _player.global_position.x, "за спиной стена, а страж встаёт туда: %s" % spot)


func test_arrow_can_be_returned() -> void:
	await _setup_stage()
	var archer := await _spawn(ARCHER, 150) as PalaceArcher
	await _until(func() -> bool: return _find(PalaceArrow) != null, 300)
	var arrow := _find(PalaceArrow) as PalaceArrow
	_check(arrow != null, "лучник не стреляет")
	if arrow == null:
		return
	await _until(func() -> bool: return arrow.global_position.x < _player.global_position.x + 38.0, 60)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 20))
	await _ticks(70)
	_check(_player.health.current == 100, "парирование не спасло")
	_check(archer.health.current < archer.health.maximum, "стрела не вернулась лучнику")


# --- Император --------------------------------------------------------------

func test_emperor_steps_stay_in_the_hall() -> void:
	await _setup_stage()
	var emperor := await _spawn(EMPEROR, 40) as ShadowEmperor
	emperor.half_width = 120.0
	for x: float in [-60.0, 0.0, 140.0]:
		for facing: int in [-1, 1]:
			_player.place_at(Vector2(x, 0), facing)
			var point := emperor.get_step_point()
			_check(absf(point.x - 40.0) <= 160.0 and absf(point.x - x) < 60.0, "Рэй в %.0f, шаг в %.0f" % [x, point.x])


func test_emperor_calls_the_fallen() -> void:
	await _setup_stage()
	var emperor := await _spawn(EMPEROR, 100) as ShadowEmperor
	emperor.half_width = 150.0
	emperor.wake()
	emperor._cooldown_left = 10000
	emperor.set_physics_process(false)
	for type: GDScript in [ThreadStrike, FallingCrystal, Shockwave]:
		emperor._give_order()
		await _ticks(1)
		_check(_find(type) != null, "приказ не вызвал %s" % type.get_global_name())


func test_emperor_second_phase() -> void:
	await _setup_stage()
	var emperor := await _spawn(EMPEROR, 60) as ShadowEmperor
	_check(_hit_enemy(emperor, "heavy") == HitInfo.Result.IGNORED, "спящего Императора можно ранить")
	emperor.wake()
	emperor.health.damage(emperor.health.maximum / 2 - 1)
	_hit_enemy(emperor, "light_2")
	_check(emperor.phase == 2 and emperor.is_roaring, "вторая фаза не началась")
	_check(_hit_enemy(emperor, "heavy") == HitInfo.Result.IGNORED, "во время рёва он уязвим")


func test_bot_beats_emperor_without_echo() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"shadow_throne", &"down")
	_walk(1)
	await _until(func() -> bool: return _player.global_position.x > 25 * 16, 300)
	var emperor := manager.current_room.get_node("Enemies/ShadowEmperor") as ShadowEmperor
	_check(emperor.is_awake, "Император не проснулся")
	_check(not (manager.current_room.get_node("Objects/GateWest") as Gate).is_open(), "решётка не закрылась")
	_input.play(_emperor_bot(manager, emperor))
	await _until(func() -> bool: return manager.state.has_flag(EMPEROR_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против Императора: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(EMPEROR_FLAG), "бот проиграл, у Императора осталось %s" % (str(emperor.health.current) if is_instance_valid(emperor) else "0"))
	await _ticks(40)
	_check((manager.current_room.get_node("Objects/GateEast") as Gate).is_open(), "решётка закрыта после победы")


# --- Комнаты ----------------------------------------------------------------

func test_empire_walk() -> void:
	var manager := await _start_empire()
	await manager.change_room(&"moon_bridge", &"west")
	_player.combat.grant_invulnerability(20000)
	_input.play(_run_bot(1))
	await _leave(manager, &"moon_bridge", &"outer_palace", 1500)
	_input.play(_run_bot(1))
	await _leave(manager, &"outer_palace", &"trial_hall", 1500)
	await _ticks(20)
	_check(manager.current_data.id == &"trial_hall" and _player.is_on_floor(), "Рэй появился не на полу")


## Путь к трону закрыт, пока не сняты обе печати.
func test_seals_hold_the_way_up() -> void:
	var manager := await _start_empire()
	for flags: Array in [[], [&"seal_archive"], [&"seal_archive", &"seal_yard"]]:
		for flag: StringName in flags:
			manager.state.set_flag(flag)
		await manager.change_room(&"trial_hall", &"west")
		_player.place_at(Vector2(24 * 16, 37 * 16), 1)
		var best := {"y": 1000.0}
		_input.play(func(t: int, f: InputFrame) -> void:
			best.y = minf(best.y, _player.global_position.y)
			var part := t % 90
			f.move_x = _get_shaft_move(22 * 16, 29 * 16)
			for press: Array in [[4, 19], [24, 24], [50, 30]]:
				_button(f, J, part, press[0], press[1]))
		await _ticks(500)
		_check((best.y <= 28 * 16 + 1) == (flags.size() == 2), "печати %s: высота %.1f" % [flags, best.y / 16.0])


func test_archive_opens_for_two_voices() -> void:
	var manager := await _start_empire()
	await manager.change_room(&"sealed_archive", &"east")
	_player.place_at(Vector2(66 * 16, 28 * 16), -1)
	_walk(-1)
	await _ticks(60)
	_check(_player.global_position.x > 62 * 16, "дверь архива не держит")
	# Рэй на одной плите, Эхо на другой.
	var low := (manager.current_room.get_node("Objects/PlateLow") as Node2D).global_position
	var high := (manager.current_room.get_node("Objects/PlateHigh") as Node2D).global_position
	_player.place_at(low, 1)
	await _ticks(5)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		if t > 4 and _player.global_position.x < high.x - 3.0:
			f.move_x = 1
			_button(f, J, t % 32, 5, 24)
		_button(f, R, t, 150, 2))
	await _ticks(160)
	_check(absf(_player.global_position.x - high.x) < 14.0 and _player.global_position.y < high.y + 2.0, "до верхней плиты не допрыгнуть: %s" % _player.global_position)
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	_player.place_at(low, 1)
	await _ticks(20)
	_press(E)
	await _until(func() -> bool: return manager.state.has_flag(&"archive_door"), 240)
	_check(manager.state.has_flag(&"archive_door"), "две плиты не открыли дверь")
	_player.place_at(Vector2(66 * 16, 28 * 16), -1)
	_walk(-1)
	await _ticks(200)
	_check(_player.global_position.x < 60 * 16, "дверь открыта, а Рэй в %s" % (_player.global_position / 16.0))
	manager.state.set_flag(&"light_archive")
	await manager.change_room(&"sealed_archive", &"east")
	var lever := manager.current_room.get_node("Objects/SealLever") as Node2D
	_player.place_at(Vector2(38 * 16, 28 * 16), -1)
	_walk(-1)
	await _until(func() -> bool: return _player.global_position.x < lever.global_position.x + 26.0, 400)
	_press(L)
	await _ticks(20)
	_check(manager.state.has_flag(&"seal_archive"), "рычаг архива не сработал, Рэй в %s" % (_player.global_position / 16.0))


func test_yard_and_the_secret_room() -> void:
	var manager := await _start_empire()
	_player.combat.grant_invulnerability(20000)
	await manager.change_room(&"execution_yard", &"west")
	_input.play(_run_bot(1))
	await _until(func() -> bool: return _player.global_position.x > 78 * 16, 900)
	_check(_player.global_position.x > 78 * 16, "двор не пройти, Рэй в %s" % (_player.global_position / 16.0))
	await _ticks(60)
	_check(_player.global_position.x < 82 * 16, "треснувшая стена не держит")
	manager.state.set_flag(&"wall_yard")
	await manager.change_room(&"execution_yard", &"west")
	var lever := manager.current_room.get_node("Objects/SealLever") as Node2D
	_player.place_at(Vector2(79 * 16, 24 * 16), 1)
	_walk(1)
	await _until(func() -> bool: return _player.global_position.x > lever.global_position.x - 26.0, 200)
	_press(L)
	await _ticks(20)
	_check(manager.state.has_flag(&"seal_yard"), "рычаг двора не сработал")
	manager.state.set_flag(&"light_yard")
	await manager.change_room(&"execution_yard", &"west")
	_player.place_at(Vector2(92 * 16, 24 * 16), 1)
	_walk(1)
	await _leave(manager, &"execution_yard", &"executioner_room", 300)
	await manager.change_room(&"execution_yard", &"down")
	await _ticks(60)
	_check(manager.current_data.id == &"execution_yard" and _player.is_on_floor(), "Рэй падает обратно")


func test_empire_climbs_are_possible() -> void:
	var manager := await _start_empire()
	_player.combat.grant_invulnerability(20000)
	await _check_climbs(manager, [
		[&"moon_bridge", &"west", true, [Vector2i(20, 20), Vector2i(20, 14)]],
		[&"moon_bridge", &"west", true, [Vector2i(74, 14), Vector2i(74, 7)]],
		[&"outer_palace", &"west", false, [Vector2i(13, 34), Vector2i(14, 30), Vector2i(17, 27), Vector2i(23, 24)]],
		[&"outer_palace", &"west", true, [Vector2i(49, 34), Vector2i(49, 28), Vector2i(43, 24)]],
		[&"outer_palace", &"west", true, [Vector2i(33, 24), Vector2i(33, 17)]],
		[&"outer_palace", &"west", true, [Vector2i(63, 24), Vector2i(63, 17)]],
		[&"trial_hall", &"west", true, [Vector2i(18, 84), Vector2i(18, 80), Vector2i(30, 76), Vector2i(20, 72), Vector2i(29, 68), Vector2i(23, 65)]],
		[&"trial_hall", &"west", true, [Vector2i(24, 65), Vector2i(29, 60)]],
		[&"trial_hall", &"west", true, [Vector2i(32, 60), Vector2i(32, 57), Vector2i(20, 53), Vector2i(32, 49), Vector2i(20, 45), Vector2i(32, 41), Vector2i(25, 37)]],
		[&"trial_hall", &"west", true, [Vector2i(32, 28), Vector2i(35, 24), Vector2i(26, 21), Vector2i(17, 18), Vector2i(25, 14), Vector2i(35, 11), Vector2i(28, 8)]],
		[&"trial_hall", &"west", false, [Vector2i(28, 8), Vector2i(20, 5)]],
		[&"sealed_archive", &"east", false, [Vector2i(72, 28), Vector2i(76, 26), Vector2i(81, 24)]],
		[&"sealed_archive", &"east", true, [Vector2i(45, 28), Vector2i(45, 21), Vector2i(54, 18)]],
		[&"sealed_archive", &"east", true, [Vector2i(21, 28), Vector2i(21, 20)]],
		[&"execution_yard", &"west", true, [Vector2i(32, 24), Vector2i(32, 18), Vector2i(32, 11)]],
		[&"execution_yard", &"west", true, [Vector2i(72, 24), Vector2i(72, 18)]],
		[&"executioner_room", &"up", false, [Vector2i(10, 20), Vector2i(10, 17), Vector2i(7, 14), Vector2i(10, 11), Vector2i(7, 8), Vector2i(9, 5)]],
	])


func test_throne_leads_to_the_heart() -> void:
	var manager := await _start_empire()
	manager.state.set_flag(&"seal_archive")
	manager.state.set_flag(&"seal_yard")
	await manager.change_room(&"trial_hall", &"up")
	_check(_player.is_on_floor(), "Рэй падает из-под трона")
	_input.play(_hop_bot(_player.global_position, true))
	await _leave(manager, &"trial_hall", &"shadow_throne", 200)
	await _ticks(30)
	_check(manager.current_data.id == &"shadow_throne" and _player.is_on_floor(), "Рэй падает обратно")
	manager.state.set_flag(EMPEROR_FLAG)
	await manager.change_room(&"shadow_throne", &"down")
	_walk(1)
	await _leave(manager, &"shadow_throne", &"heart_of_blades", 700)


# --- Концовки ---------------------------------------------------------------

func test_choice_asks_twice_then_ends_the_game() -> void:
	for altar_name: String in ["AltarRelease", "AltarMerge"]:
		var manager := await _start_empire()
		var ui := manager.get_node("../UI")
		var screen := ui.get_node("EndingScreen") as EndingScreen
		var scene := ui.get_node("MemoryScene") as MemoryScene
		manager.state.set_flag(&"dawn/done")
		await manager.change_room(&"heart_of_blades", &"west")
		var altar := manager.current_room.get_node("Objects/" + altar_name) as EndingAltar
		_player.place_at(altar.global_position, 1)
		await _ticks(10)
		var up := func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 4 else 0
		_input.play(up)
		await _ticks(10)
		_check(not scene.is_playing() and not manager.state.has_flag(altar.ending.flag), "%s: выбрано с первого нажатия" % altar_name)
		_input.play(up)
		await _until(func() -> bool: return scene.is_playing(), 60)
		_check(scene.is_playing() and scene.data == altar.ending.scene, "%s: сцена не началась" % altar_name)
		_check(manager.state.has_flag(altar.ending.flag), "%s: выбор не сохранён" % altar_name)
		scene.time = scene.data.get_duration()
		await _until(func() -> bool: return screen.visible, 30)
		_check(screen.visible and get_tree().paused, "%s: последнего экрана нет" % altar_name)
		for i in altar.ending.words.size():
			_check(not screen.is_final(), "%s: конец раньше слов" % altar_name)
			screen._advance()
			await _ticks(2)
		_check(scene.is_playing() and scene.data == altar.ending.epilogue, "%s: нет сцены с Юкари" % altar_name)
		scene.time = scene.data.get_duration()
		await _until(func() -> bool: return screen.visible, 30)
		screen._advance()
		await _ticks(2)
		_check(screen.is_final(), "%s: слова не кончились" % altar_name)
		get_tree().paused = false
		_clear_stage()


# --- Помощники --------------------------------------------------------------

func _start_empire() -> RoomManager:
	var manager := await _setup_game()
	_skip_memories(manager)
	for id in ABILITIES:
		manager.state.unlock_ability(id)
	return manager


func _emperor_bot(manager: RoomManager, emperor: ShadowEmperor) -> Callable:
	_bot_ticks = 0
	var id := emperor.get_instance_id()
	return func(t: int, f: InputFrame) -> void:
		var target := instance_from_id(id) as ShadowEmperor
		if target == null or manager.state.has_flag(EMPEROR_FLAG):
			return
		_bot_ticks = t
		var offset := target.global_position.x - _player.global_position.x
		var toward := 1 if offset > 0.0 else -1
		var runner := target.runner
		var is_melee: bool = target.state == Enemy.State.ATTACK and runner.attack not in [target.vanish, target.command]
		if is_melee and absf(offset) < 100.0 and runner.phase != AttackRunner.Phase.RECOVERY:
			if _player.movement.facing != toward:
				f.move_x = toward
				return
			_parry(runner, f)
			if f.held != 0 or runner.attack.startup - runner.phase_tick < 10:
				return
		if _avoid_hazards(target, f):
			return
		if target.is_hidden or target.is_roaring or is_melee:
			return
		if absf(offset) > 40.0 or _player.movement.facing != toward:
			f.move_x = toward
		elif target.state == Enemy.State.STAGGER:
			f.pressed |= [L, 0, H, 0][t / 6 % 4] if t % 6 == 0 else 0
		elif t % 14 == 0:
			f.pressed |= L
