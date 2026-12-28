extends RegionSuite
## Блок 8, часть 5: Гора мёртвых — «Шаг тени», ветер, лёд, враги, Зеркальный ронин.

const STEP := &"shadow_step"
const NOVICE := preload("res://scenes/enemies/frozen_novice.tscn")
const RAVEN := preload("res://scenes/enemies/snow_raven.tscn")
const RONIN := preload("res://scenes/enemies/mirror_ronin.tscn")
const WIND := preload("res://scenes/world/objects/wind_zone.tscn")
const LEDGE := preload("res://scenes/world/objects/ice_ledge.tscn")
const RONIN_FLAG := &"mirror_lake/MirrorRonin"


# --- Шаг тени ---------------------------------------------------------------

func test_second_jump_needs_the_ability() -> void:
	await _setup_stage()
	var twice := func(t: int, f: InputFrame) -> void:
		_button(f, J, t, 0, 20)
		_button(f, J, t, 22, 30)
	var plain := await _measure_jump(twice)
	await _ticks(40)
	_player.movement.can_air_jump = true
	var stepped := await _measure_jump(twice)
	_check(plain < 73.0, "без способности прыжок %.0f" % plain)
	_check(stepped > 7.5 * 16 and stepped < 9 * 16, "со способностью %.0f, нужно около 8 плиток" % stepped)


func test_only_one_step_until_ground() -> void:
	await _setup_stage()
	_player.movement.can_air_jump = true
	var steps := {"count": 0}
	_player.movement.air_jumped.connect(func() -> void: steps.count += 1)
	_input.play(func(t: int, f: InputFrame) -> void:
		for at: int in [0, 16, 30, 44]:
			_button(f, J, t, at, 6))
	await _ticks(58)
	_check(steps.count == 1, "шагов в воздухе: %d" % steps.count)
	await _until(func() -> bool: return _player.is_on_floor(), 120)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, J, t, 0, 6)
		_button(f, J, t, 16, 6))
	await _ticks(24)
	_check(steps.count == 2, "после приземления шаг не вернулся")


func test_echo_repeats_the_step() -> void:
	await _setup_stage()
	_player.movement.can_air_jump = true
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, J, t, 8, 20)
		_button(f, J, t, 30, 30)
		_button(f, R, t, 90, 2))
	var tops := {"rei": 0.0, "echo": 0.0}
	for i in 110:
		await _ticks(1)
		tops.rei = minf(tops.rei, _player.global_position.y)
	_press(E)
	for i in 90:
		await _ticks(1)
		if _player.echo.echo.is_present():
			tops.echo = minf(tops.echo, _player.echo.echo.global_position.y)
	_check(tops.rei < -7 * 16 and absf(tops.rei - tops.echo) < 1.0, "Рэй %.1f, Эхо %.1f" % [tops.rei, tops.echo])


# --- Ветер и лёд ------------------------------------------------------------

func test_wind_pushes_unless_guarding() -> void:
	# блок, стена с наветренной стороны, должно ли снести
	for case: Array in [[false, false, true], [true, false, false], [false, true, false]]:
		await _setup_stage()
		var zone := WIND.instantiate() as WindZone
		zone.position = Vector2(-200, -200)
		zone.size = Vector2(400, 210)
		_stage.add_child(zone)
		if case[1]:
			_add_box(Rect2(20, -40, 16, 40), 1, false)
		if case[0]:
			_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 1000))
		await _ticks(zone.calm_ticks + zone.warn_ticks - 4)
		_check(absf(_player.global_position.x) < 1.0, "ветер дует без предупреждения")
		await _ticks(60)
		_check((_player.global_position.x < -40.0) == case[2], "%s: Рэй в %.0f" % [case, _player.global_position.x])
		_clear_stage()


func test_ice_cracks_and_returns() -> void:
	await _setup_stage()
	var ice := LEDGE.instantiate() as IceLedge
	ice.position = Vector2(100, -50)
	_stage.add_child(ice)
	await _ticks(60)
	_check(not ice.is_gone(), "лёд треснул сам")
	_player.place_at(Vector2(100, -52), 1)
	await _ticks(20)
	_check(_player.global_position.y < -48.0, "лёд не держит")
	await _ticks(60)
	_check(ice.is_gone() and _player.global_position.y > -2.0, "лёд не упал")
	await _ticks(ice.return_ticks)
	_check(not ice.is_gone(), "лёд не вернулся")


# --- Враги ------------------------------------------------------------------

func test_novice_stance_punishes_light_hits() -> void:
	for heavy: bool in [false, true]:
		await _setup_stage()
		var novice := await _spawn(NOVICE, 34) as FrozenNovice
		novice._step = 1
		_player.combat.grant_invulnerability(2000)
		await _until(func() -> bool: return novice.is_waiting(), 300)
		_check(novice.is_waiting(), "послушник не встал в стойку")
		var result := _hit_enemy(novice, "heavy" if heavy else "light_2")
		await _ticks(2)
		if heavy:
			_check(result == HitInfo.Result.HIT and novice.state == Enemy.State.STAGGER, "тяжёлый удар не расколол лёд")
		else:
			_check(result == HitInfo.Result.BLOCKED and novice.health.current == novice.health.maximum, "лёгкий удар прошёл")
			_check(novice.runner.attack == novice.riposte, "послушник не ответил")
		_clear_stage()


func test_raven_dive_can_be_dodged() -> void:
	for moves: bool in [false, true]:
		await _setup_stage()
		var raven := await _spawn(RAVEN, 90, -80) as SnowRaven
		await _until(func() -> bool: return raven.state == Enemy.State.ATTACK, 400)
		_check(raven.state == Enemy.State.ATTACK, "ворон не нападает, он в %s" % raven.global_position)
		if moves:
			_walk(1)
		await _until(func() -> bool: return raven.state != Enemy.State.ATTACK, 160)
		_check((_player.health.current == 100) == moves, "уход %s: здоровье %d" % [moves, _player.health.current])
		if moves:
			await _ticks(10)
			_check(raven.state == Enemy.State.STAGGER and raven.is_on_floor(), "ворон не застрял в снегу")
		_clear_stage()


# --- Зеркальный ронин -------------------------------------------------------

func test_ronin_learns_a_habit() -> void:
	# чем били, чем ударили по стойке, должен ли поймать
	for case: Array in [["light_2", "light_2", true], ["light_2", "heavy", false], ["heavy", "light_2", false], ["heavy", "heavy", true]]:
		await _setup_stage()
		var ronin := await _calm_ronin()
		for i in MirrorRonin.LEARN_COUNT:
			_check(ronin.learned == MirrorRonin.Kind.NONE, "выучил раньше срока")
			_hit_enemy(ronin, case[0])
			ronin._cooldown_left = 10000
			await _ticks(70)
		_check(ronin.learned != MirrorRonin.Kind.NONE, "%s: привычка не замечена" % [case])
		ronin._cooldown_left = 0
		ronin.global_position.x = _player.global_position.x + 60.0
		_player.combat.grant_invulnerability(2000)
		await _until(func() -> bool: return ronin.is_countering(), 200)
		_check(ronin.is_countering(), "%s: ронин не встал в стойку" % [case])
		var before := ronin.health.current
		var result := _hit_enemy(ronin, case[1])
		_check((result == HitInfo.Result.BLOCKED) == case[2], "%s: итог %d" % [case, result])
		_check((ronin.health.current == before) == case[2], "%s: урон" % [case])
		_check(ronin.is_broken != case[2], "%s: стойка разбита %s" % [case, ronin.is_broken])
		_clear_stage()


func test_mixed_hits_teach_nothing() -> void:
	await _setup_stage()
	var ronin := await _calm_ronin()
	for i in 6:
		_hit_enemy(ronin, ["light_2", "heavy"][i % 2])
		ronin._cooldown_left = 10000
		await _ticks(70)
	_check(ronin.learned == MirrorRonin.Kind.NONE, "ронин выучил чередование")


func test_reflection_repeats_the_blow() -> void:
	await _setup_stage()
	var ronin := await _calm_ronin()
	ronin.health.damage(ronin.health.maximum / 2 - 1)
	_hit_enemy(ronin, "light_2")
	_check(ronin.phase == 2 and ronin.is_roaring, "вторая фаза не началась")
	_player.combat.grant_invulnerability(3000)
	ronin._cooldown_left = 0
	await _until(func() -> bool: return ronin.state == Enemy.State.ATTACK, 400)
	var attack := ronin.runner.attack
	var reflection := _find(MirrorReflection) as MirrorReflection
	_check(reflection != null, "отражения нет")
	if reflection != null:
		await _until(func() -> bool: return reflection._runner.phase == AttackRunner.Phase.STARTUP, 100)
		_check(reflection._runner.attack == attack, "отражение бьёт другим ударом")


func test_bot_beats_ronin_without_echo() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"mirror_lake", &"west")
	_walk(1)
	await _until(func() -> bool: return _player.global_position.x > 15 * 16, 200)
	var ronin := manager.current_room.get_node("Enemies/MirrorRonin") as MirrorRonin
	_check(ronin.is_awake, "ронин не проснулся")
	_input.play(_ronin_bot(manager, ronin))
	await _until(func() -> bool: return manager.state.has_flag(RONIN_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против ронина: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(RONIN_FLAG), "бот проиграл, у ронина осталось %s" % (str(ronin.health.current) if is_instance_valid(ronin) else "0"))
	await _ticks(40)
	_check((manager.current_room.get_node("Objects/GateEast") as Gate).is_open(), "решётка закрыта после победы")


# --- Комнаты ----------------------------------------------------------------

func test_mountain_walk() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	for id: StringName in [&"shadow_dash", &"wall_cling", &"soul_break", &"phantom_guard"]:
		manager.state.unlock_ability(id)
	await manager.change_room(&"soul_forge", &"west")
	_player.place_at(Vector2(62 * 16, 19 * 16), 1)
	manager.state.set_flag(&"soul_forge/IronMonk")
	_walk(1)
	await _leave(manager, &"soul_forge", &"snow_gate", 300)
	_input.play(_run_bot(1))
	await _leave(manager, &"snow_gate", &"ice_ascent", 1500)
	await manager.change_room(&"wind_pass", &"west")
	_input.play(_run_bot(1))
	await _leave(manager, &"wind_pass", &"monk_cells", 2600)
	_walk(1)
	await _until(func() -> bool: return manager.state.has_ability(STEP), 500)
	_check(manager.state.has_ability(STEP) and _player.movement.can_air_jump, "алтарь не дал Шаг тени, Рэй в %s" % (_player.global_position / 16.0))
	# Обратно — через карниз, до которого достаёт только второй прыжок.
	_player.place_at(Vector2(37 * 16, 25 * 16), -1)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = -1 if _player.global_position.y < 19 * 16 else 0
		_button(f, J, t % 80, 4, 20)
		_button(f, J, t % 80, 25, 34))
	await _until(func() -> bool: return _player.is_on_floor() and _player.global_position.y < 18.5 * 16, 400)
	_walk(-1)
	await _leave(manager, &"monk_cells", &"wind_pass", 900)
	await manager.change_room(&"monastery", &"east")
	_walk(1)
	await _leave(manager, &"monastery", &"mirror_lake", 200)
	manager.state.set_flag(RONIN_FLAG)
	await manager.change_room(&"mirror_lake", &"east")
	_walk(1)
	await _leave(manager, &"mirror_lake", &"moon_bridge", 200)


func test_mountain_climbs_are_possible() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	for id: StringName in [&"shadow_dash", &"wall_cling", STEP]:
		manager.state.unlock_ability(id)
	await _check_climbs(manager, [
		[&"snow_gate", &"west", false, [Vector2i(22, 20), Vector2i(26, 18), Vector2i(39, 15), Vector2i(51, 13)]],
		[&"snow_gate", &"west", true, [Vector2i(16, 20), Vector2i(16, 13)]],
		[&"ice_ascent", &"west", false, [Vector2i(20, 84), Vector2i(20, 80), Vector2i(25, 76), Vector2i(20, 72)]],
		[&"ice_ascent", &"west", true, [Vector2i(21, 72), Vector2i(32, 69), Vector2i(39, 66)]],
		[&"ice_ascent", &"west", false, [Vector2i(32, 69), Vector2i(39, 66), Vector2i(31, 62), Vector2i(22, 58)]],
		[&"ice_ascent", &"west", false, [Vector2i(22, 58), Vector2i(29, 54), Vector2i(22, 50), Vector2i(18, 46), Vector2i(28, 42), Vector2i(21, 38), Vector2i(18, 34), Vector2i(17, 31), Vector2i(12, 28)]],
		[&"ice_ascent", &"west", false, [Vector2i(18, 31), Vector2i(25, 30)]],
		[&"ice_ascent", &"west", false, [Vector2i(32, 20), Vector2i(33, 16), Vector2i(39, 12)]],
		[&"monastery", &"west", true, [Vector2i(24, 34), Vector2i(24, 27), Vector2i(39, 24)]],
		[&"monastery", &"west", true, [Vector2i(20, 27), Vector2i(13, 20)]],
		[&"monastery", &"west", false, [Vector2i(44, 24), Vector2i(52, 27), Vector2i(60, 25)]],
		[&"monastery", &"west", true, [Vector2i(65, 25), Vector2i(73, 16)]],
		[&"wind_pass", &"west", true, [Vector2i(61, 18), Vector2i(60, 11)]],
		[&"avalanche_shrine", &"up", false, [Vector2i(10, 20), Vector2i(10, 17), Vector2i(7, 14), Vector2i(10, 11), Vector2i(7, 8), Vector2i(9, 5)]],
	])


## Верх Ледяного подъёма закрыт, пока нет второго прыжка.
func test_peak_needs_the_step() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"shadow_dash")
	manager.state.unlock_ability(&"wall_cling")
	for has_step: bool in [false, true]:
		if has_step:
			manager.state.unlock_ability(STEP)
		await manager.change_room(&"ice_ascent", &"west")
		var best := {"y": 1000.0}
		_player.place_at(Vector2(24 * 16, 30 * 16), 1)
		_input.play(func(t: int, f: InputFrame) -> void:
			best.y = minf(best.y, _player.global_position.y)
			var part := t % 90
			f.move_x = _get_shaft_move(23 * 16, 23 * 16)
			for press: Array in [[4, 19], [24, 24], [50, 30]]:
				_button(f, J, part, press[0], press[1]))
		await _ticks(500)
		_check((best.y < 20 * 16) == has_step, "шаг %s: высота %.1f плитки" % [has_step, best.y / 16.0])


func test_mountain_shortcut_and_secret() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	for id: StringName in [&"shadow_dash", &"wall_cling"]:
		manager.state.unlock_ability(id)
	await manager.change_room(&"quiet_vein", &"west")
	_player.place_at(Vector2(46 * 16, 20 * 16), 1)
	_walk(1)
	await _ticks(90)
	_check(manager.current_data.id == &"quiet_vein", "короткий путь открыт без рычага")
	await manager.change_room(&"ice_ascent", &"west")
	var lever := manager.current_room.get_node("Objects/VeinLever") as Node2D
	_player.place_at(lever.global_position + Vector2(24, 0), -1)
	_press(L)
	await _ticks(20)
	_check(manager.state.has_flag(&"vein_gate"), "рычаг не сработал")
	_player.place_at(lever.global_position + Vector2(-24, 0), -1)
	_walk(-1)
	await _leave(manager, &"ice_ascent", &"quiet_vein", 300)
	_check(_player.is_on_floor(), "Рэй появился не на полу")
	await manager.change_room(&"wind_pass", &"west")
	_player.place_at(Vector2(89 * 16, 30 * 16), 1)
	_walk(1)
	await _ticks(60)
	_check(_player.global_position.x < 94 * 16, "стена не держит")
	manager.state.set_flag(&"wall_avalanche")
	await manager.change_room(&"wind_pass", &"east")
	_player.place_at(Vector2(89 * 16, 30 * 16), 1)
	_walk(1)
	await _leave(manager, &"wind_pass", &"avalanche_shrine", 300)
	await manager.change_room(&"wind_pass", &"down")
	await _ticks(30)
	_check(manager.current_data.id == &"wind_pass" and _player.is_on_floor(), "Рэй падает обратно в святилище")
	_input.play(_run_bot(-1))
	await _until(func() -> bool: return _player.global_position.x < 91 * 16, 100)


## Новые уступы в старых местах доступны только со вторым прыжком.
func test_old_ledges_need_the_step() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"wall_cling")
	for has_step: bool in [false, true]:
		if has_step:
			manager.state.unlock_ability(STEP)
		for place: Array in [[&"shrine_path", 69, 20], [&"city_gate", 11, 20], [&"lantern_street", 107, 38]]:
			var link: ConnectionData = manager.world.get_links(place[0])[0]
			await manager.change_room(place[0], link.exit_a if link.room_a == place[0] else link.exit_b)
			var before := manager.state.shards
			_player.place_at(Vector2(place[1] * 16 + 8, place[2] * 16), 1)
			_input.play(_hop_bot(_player.global_position, true))
			await _ticks(100)
			_check((manager.state.shards > before) == has_step, "%s, шаг %s: осколки %d -> %d" % [place[0], has_step, before, manager.state.shards])


# --- Помощники --------------------------------------------------------------

func _calm_ronin() -> MirrorRonin:
	var ronin := await _spawn(RONIN, 60) as MirrorRonin
	ronin.wake()
	ronin._cooldown_left = 10000
	return ronin


## Парирует удары, по знаку меняет вид удара.
func _ronin_bot(manager: RoomManager, ronin: MirrorRonin) -> Callable:
	_bot_ticks = 0
	var id := ronin.get_instance_id()
	return func(t: int, f: InputFrame) -> void:
		var target := instance_from_id(id) as MirrorRonin
		if target == null or manager.state.has_flag(RONIN_FLAG):
			return
		_bot_ticks = t
		var offset := target.global_position.x - _player.global_position.x
		var toward := 1 if offset > 0.0 else -1
		for node in target.get_parent().get_children():
			if node is MirrorReflection and node._delay == 0 and node._runner.is_running():
				var gap: float = node.global_position.x - _player.global_position.x
				var left: int = node._runner.attack.startup - node._runner.phase_tick
				if absf(gap) < 90.0 and node._runner.phase != AttackRunner.Phase.RECOVERY and left <= 6 and target.state != Enemy.State.ATTACK:
					f.move_x = 1 if gap > 0.0 else -1
					_parry(node._runner, f)
					return
		var wants_heavy := target.learned == MirrorRonin.Kind.LIGHT
		if target.is_countering():
			if absf(offset) > 36.0:
				f.move_x = toward
			elif t % 30 == 0:
				f.pressed |= H if wants_heavy else L
			return
		match target.state:
			Enemy.State.ATTACK:
				if _player.movement.facing != toward:
					f.move_x = toward
				if target.runner.attack == target.leap:
					f.move_x = -toward if absf(offset) < 70.0 else 0
					return
				if target.runner.attack != target.stance:
					_parry(target.runner, f)
			Enemy.State.STAGGER:
				if target.is_roaring:
					return
				if absf(offset) > 34.0:
					f.move_x = toward
				else:
					f.pressed |= [L, 0, H, 0][t / 6 % 4] if t % 6 == 0 else 0
			_:
				if absf(offset) > 50.0 or _player.movement.facing != toward:
					f.move_x = toward
