extends RegionSuite
## Блок 11, сборка 0.33: Чайные холмы, «Бумажное крыло», О-Сэй и перелом Эхо.

const T := 16
const Q := "hills/"
const CHAIR := "quest_chair/"
const ABBESS := &"chair_hall/OSei"
const MASK := &"burning_hill/Mask"


func _enter(room: StringName, exit: StringName, flags: Array = [], with_enemies: bool = false) -> RoomManager:
	var manager := await _setup_game(with_enemies)
	_skip_memories(manager)
	for ability: StringName in [&"shadow_dash", &"wall_cling", &"phantom_guard", &"shadow_step", &"soul_break", &"deep_breath", &"paper_wing"]:
		manager.state.unlock_ability(ability)
	for flag: String in flags:
		manager.state.set_flag(StringName(flag))
	await manager.change_room(room, exit)
	_idle()
	await _ticks(10)
	return manager


func _hear(manager: RoomManager, zone: String, flag: StringName) -> void:
	_player.place_at((manager.current_room.get_node("Objects/" + zone) as Node2D).global_position, 1)
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 120)
	_check(screen.data != null, "%s: разговор не начался" % zone)
	await _read(screen)
	await _ticks(3)
	_check(manager.state.has_flag(flag), "%s: нет флага %s" % [zone, flag])


## Прыжок, второй прыжок и крыло. goal_x — куда лететь.
func _fly(goal_x: float) -> void:
	_input.play(func(t: int, f: InputFrame) -> void:
		var offset := goal_x - _player.global_position.x
		if absf(offset) > 5.0:
			f.move_x = 1 if offset > 0.0 else -1
		_button(f, J, t, 2, 18)
		_button(f, J, t, 22, 36)
		_button(f, J, t, 40, 4000))


# --- Дорога и крыло -----------------------------------------------------------

func test_road_to_hills_waits_for_the_port() -> void:
	for is_open: bool in [false, true]:
		var manager := await _enter(&"hill_road", &"west", ["asagiri/done"] if is_open else [])
		_player.place_at(Vector2(78 * T, 16 * T - 1), 1)
		_walk(1)
		await _ticks(150)
		_check((manager.current_data.id == &"hill_gate") == is_open, "путь на холмы: %s" % manager.current_data.id)
		_clear_stage()


func test_wing_slows_the_fall_only_when_held() -> void:
	var manager := await _enter(&"wind_ravine", &"west")
	manager.current_room.get_node("Objects/LiftA").free()
	var falls: Array[float] = []
	for has_wing: bool in [false, true]:
		_player.movement.can_glide = has_wing
		_player.place_at(Vector2(10 * T, 22 * T - 1), 1)
		await _ticks(5)
		_fly(26 * T)
		await _ticks(110)
		falls.append(_player.velocity.y)
		_idle()
		await _ticks(20)
	_check(falls[1] <= MovementController.WING_FALL + 1.0, "крыло не держит: %.0f" % falls[1])
	_check(falls[0] > falls[1] * 2.0, "без крыла падение такое же: %s" % [falls])


## В ущелье без крыла не пройти, с крылом — весь путь до дороги.
func test_ravine_needs_the_wing() -> void:
	for has_wing: bool in [false, true]:
		var manager := await _enter(&"wind_ravine", &"west")
		_player.movement.can_glide = has_wing
		for island: Array in [[11, 37, 26], [40, 66, 22], [69, 91, 27], [93, 110, 20]]:
			_player.place_at(Vector2(island[0] * T, (22 if island[0] == 11 else (26 if island[0] == 40 else (22 if island[0] == 69 else 27))) * T - 1), 1)
			await _ticks(4)
			_fly(island[1] * T)
			var goal: Vector2i = Vector2i(island[1], island[2])
			await _until(func() -> bool: return _player.is_on_floor() and _bot_ticks == 0 and absf(_player.global_position.x - goal.x * T) < 60.0 and _player.global_position.y < goal.y * T + 2.0, 420)
			var is_there := _player.is_on_floor() and _player.global_position.y < goal.y * T + 2.0 and absf(_player.global_position.x - goal.x * T) < 60.0
			_check(is_there == has_wing, "крыло %s, остров %s: Рэй в %s" % [has_wing, goal, _player.global_position / 16.0])
			_idle()
			await _ticks(4)
		if has_wing:
			_walk(1)
			await _leave(manager, &"wind_ravine", &"queue_road", 600)
		_clear_stage()


func test_shrine_of_wind_lets_rei_out() -> void:
	var manager := await _enter(&"wind_shrine", &"up")
	_player.place_at(Vector2(40 * T, 50 * T - 1), 1)
	await _ticks(4)
	_fly(41 * T)
	await _until(func() -> bool: return _player.global_position.y < 22 * T, 600)
	_fly(47 * T)
	await _until(func() -> bool: return _player.is_on_floor(), 400)
	_check(_player.is_on_floor() and _player.global_position.y < 25 * T, "восточный поток не вынес: %s" % (_player.global_position / 16.0))
	_player.place_at(Vector2(45 * T, 24 * T - 1), -1) # с острова посередине, под столбом
	await _ticks(4)
	_fly(22 * T)
	await _until(func() -> bool: return _player.global_position.y < 9 * T, 700)
	_fly(17 * T)
	await _until(func() -> bool: return _player.is_on_floor(), 300)
	_check(_player.global_position.y < 9 * T, "западный поток не вынес: %s" % (_player.global_position / 16.0))


func test_hill_climbs_are_possible() -> void:
	var manager := await _enter(&"hill_gate", &"west", [Q + "arrived", Q + "queue"])
	await _check_climbs(manager, [
		[&"hill_gate", &"west", true, [Vector2i(17, 21), Vector2i(22, 17), Vector2i(29, 13), Vector2i(38, 16), Vector2i(45, 12)]],
		[&"tea_terraces", &"west", true, [Vector2i(18, 40), Vector2i(21, 38), Vector2i(26, 36), Vector2i(41, 32), Vector2i(57, 28), Vector2i(74, 24), Vector2i(76, 20), Vector2i(82, 16), Vector2i(76, 12)]],
		[&"tea_terraces", &"east", true, [Vector2i(92, 19), Vector2i(95, 15), Vector2i(101, 11)]],
		[&"queue_road", &"west", true, [Vector2i(50, 25), Vector2i(54, 21), Vector2i(62, 17), Vector2i(55, 13), Vector2i(64, 9)]],
		[&"guest_house", &"down", true, [Vector2i(16, 19), Vector2i(20, 15), Vector2i(27, 11)]],
		[&"well_view", &"west", true, [Vector2i(18, 23), Vector2i(22, 19), Vector2i(29, 15)]],
	])


# --- Разговоры и стул ----------------------------------------------------------

func test_story_of_the_queue() -> void:
	var manager := await _enter(&"hill_gate", &"west")
	await _talk(manager, "Mask")
	_check(manager.state.has_flag(StringName(Q + "arrived")), "Маска не рассказала о дороге")
	await _talk(manager, "CampOld")
	await manager.change_room(&"queue_road", &"west")
	await _ticks(5)
	await _hear(manager, "Queue", StringName(Q + "queue"))
	await _talk(manager, "QueueWoman")
	await _talk(manager, "QueueMan")
	_check(_get_npc(manager, "Guest1").is_here(), "очереди нет")
	manager.state.set_flag(MASK)
	await _ticks(3)
	_check(not _get_npc(manager, "Guest1").is_here(), "очередь стоит, хотя списка нет")


func test_chair_goes_to_the_window() -> void:
	var manager := await _enter(&"chair_hall", &"west", [Q + "met", String(ABBESS)])
	var stand := manager.current_room.get_node("Objects/Seat") as RelicStand
	_check(not stand.is_given(), "подушка отдана заранее")
	await _talk(manager, "OSeiRest")
	await _talk(manager, "ChairTake")
	_check(not (manager.current_room.get_node("Objects/Chair") as Node2D).visible, "стул остался в зале")
	await manager.change_room(&"guest_house", &"down")
	await _ticks(5)
	_check(not (manager.current_room.get_node("Decor/Chair") as Node2D).visible, "стул у окна раньше времени")
	await _talk(manager, "WindowPlace")
	_check((manager.current_room.get_node("Decor/Chair") as Node2D).visible, "стул не поставлен")
	await manager.change_room(&"chair_hall", &"west")
	await _ticks(5)
	await _talk(manager, "OSeiRest")
	_check(manager.state.has_flag(StringName(CHAIR + "done")), "задание не закончено")
	_check((manager.current_room.get_node("Objects/Seat") as RelicStand).is_given(), "подушки нет")


## Подушка: энергия копится быстрее, только пока Рэй стоит.
func test_seat_rewards_standing_still() -> void:
	await _setup_stage()
	_player.combat.relics = [RelicData.find(RelicData.SEAT)] as Array[RelicData]
	var gains: Array[float] = []
	for side: int in [0, 1]:
		_player.echo.energy = 0.0
		_walk(side)
		await _ticks(60)
		gains.append(_player.echo.energy)
	_check(gains[0] > gains[1] * 2.0, "стоя %.1f, на бегу %.1f" % gains)


# --- О-Сэй ----------------------------------------------------------------------

func _meet_abbess() -> OSei:
	var manager := await _enter(&"chair_hall", &"west", [Q + "met"], true)
	_player.place_at(Vector2(24 * T, 19 * T - 1), 1)
	await _ticks(10)
	return manager.current_room.get_node("Enemies/OSei") as OSei


func _abbess_bot(boss: OSei) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss):
			return
		var gap := boss.global_position.x - _player.global_position.x
		var side := 1 if gap >= 0.0 else -1
		if _avoid_hazards(boss, f):
			return
		for node in boss.get_parent().get_children():
			if node is VoiceOrb and (node as Node2D).global_position.distance_to(_player.global_position + Vector2(0, -20)) < 90.0:
				f.held |= B
				if _player.movement.facing != side:
					f.move_x = side
				return
		var runner := boss.runner
		if boss.state == Enemy.State.ATTACK and runner.phase != AttackRunner.Phase.RECOVERY and runner.attack in [boss.sweep, boss.sweep_back, boss.thrust]:
			if _player.movement.facing != side:
				f.move_x = side
			_parry(runner, f)
			return
		if absf(gap) > 46.0 or _player.movement.facing != side:
			f.move_x = side
		elif t % 40 < 2:
			f.pressed |= H if (t / 40) % 3 == 0 else L


func test_bot_reaches_the_abbess() -> void:
	var boss := await _meet_abbess()
	_check(boss.is_awake, "О-Сэй не проснулась")
	var manager := _stage.find_children("*", "RoomManager", true, false)[0] as RoomManager
	_input.play(_abbess_bot(boss))
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null or _player.health.current == 0, 60 * 240)
	print("      бот против О-Сэй: %.0f с, здоровье %d, стул %d" % [_bot_ticks / 60.0, _player.health.current, boss.saved if is_instance_valid(boss) else -1])
	_check(_player.health.current > 0 and screen.data != null, "бот проиграл, осталось %d" % (boss.health.current if is_instance_valid(boss) else -1))
	_idle()
	await _read(screen)
	await _until(func() -> bool: return manager.state.has_flag(ABBESS), 200)
	_check(manager.state.has_flag(ABBESS), "победа не засчитана")
	await _ticks(30)
	_check(_get_npc(manager, "OSeiRest").is_here(), "О-Сэй исчезла")
	_player.place_at(Vector2(80 * T, 19 * T - 1), 1)
	_walk(1)
	await _leave(manager, &"chair_hall", &"burning_hill", 300)


func test_abbess_shields_the_chair() -> void:
	var boss := await _meet_abbess()
	_player.combat.grant_invulnerability(3000)
	_check(_hit_enemy(boss, "light_1") == HitInfo.Result.BLOCKED, "лёгкий удар не отведён")
	var before := boss.health.current
	boss.chair.struck.emit()
	_check(boss.is_saving, "она не бросилась к стулу")
	await _until(func() -> bool: return boss.is_open, 90)
	_check(boss.is_open and boss.saved == 1 and boss.health.current < before, "стул не заслонён")
	_check(_hit_enemy(boss, "light_1") == HitInfo.Result.HIT, "открытая О-Сэй отводит удар")
	await _until(func() -> bool: return not boss.is_open, 300)
	boss.chair.struck.emit()
	_check(not boss.is_saving, "стулом можно держать её без конца")


# --- Перелом --------------------------------------------------------------------

func _meet_mask() -> RoomManager:
	var manager := await _enter(&"burning_hill", &"west", [String(ABBESS), Q + "burn"], true)
	_player.place_at(Vector2(28 * T, 19 * T - 1), 1)
	await _ticks(10)
	return manager


## Досмотреть сцену до конца: два разговора и флаг победы.
func _watch_refusal(manager: RoomManager, from: String) -> void:
	var screen := _get_dialogue_screen()
	for i in 2:
		await _until(func() -> bool: return screen.data != null, 1800)
		_check(screen.data != null, "%s: сцена не дошла до разговора %d" % [from, i + 1])
		await _read(screen)
	await _until(func() -> bool: return manager.state.has_flag(MASK), 400)
	_check(manager.state.has_flag(MASK), "%s: перелом не засчитан" % from)


func _mask_bot(mask: HillMask) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(mask):
			return
		var gap := mask.global_position.x - _player.global_position.x
		var side := 1 if gap >= 0.0 else -1
		if _avoid_hazards(mask, f):
			return
		if mask.state == Enemy.State.ATTACK and mask.runner.phase != AttackRunner.Phase.RECOVERY and absf(gap) < 150.0:
			if _player.movement.facing != side:
				f.move_x = side
			_parry(mask.runner, f)
			return
		if absf(gap) > 42.0 or _player.movement.facing != side:
			f.move_x = side
		elif t % 40 < 2:
			f.pressed |= L if (t / 40) % 4 < 3 else H


func test_echo_refuses_to_strike() -> void:
	var manager := await _meet_mask()
	var mask := manager.current_room.get_node("Enemies/Mask") as HillMask
	_check(mask.is_awake, "Маска не проснулась")
	_input.play(_mask_bot(mask))
	var refusal := manager.current_room.get_node("Objects/Refusal") as EchoRefusal
	await _until(func() -> bool: return refusal.step != EchoRefusal.Step.WAIT or _player.health.current == 0, 60 * 240)
	print("      бот против Маски среди огня: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(_player.health.current > 0 and refusal.step != EchoRefusal.Step.WAIT, "бот проиграл, осталось %d" % mask.health.current)
	_idle()
	await _watch_refusal(manager, "бот")
	await _ticks(90)
	_check(_player.is_on_floor() and not manager.is_changing(), "Рэй завис после сцены")
	_player.place_at(Vector2(95 * T, 19 * T - 1), 1)
	_walk(1)
	await _leave(manager, &"burning_hill", &"well_view", 300)
	await _talk(manager, "Yukari")
	_check(manager.state.has_flag(StringName(Q + "truth")), "глава не закончена")


## Перелом играется из любого места площадки, и список стоит на своём.
func test_refusal_works_from_any_place() -> void:
	for x: int in [20, 49, 78]:
		var manager := await _meet_mask()
		var mask := manager.current_room.get_node("Enemies/Mask") as HillMask
		_player.place_at(Vector2(x * T, 19 * T - 1), 1)
		_player.combat.grant_invulnerability(6000)
		for i in 200:
			if mask.is_unbeatable:
				break
			_hit_enemy(mask, "heavy" if i % 2 else "light_2", -1)
			await _ticks(8)
		_check(mask.is_unbeatable, "из %d: половина здоровья не наступила" % x)
		_player.echo.energy = _player.echo.stats.max_energy
		await _watch_refusal(manager, "из %d" % x)
		_check(_player.global_position.x > 18 * T and _player.global_position.x < 80 * T, "из %d: Рэй в %s" % [x, _player.global_position / 16.0])
		_clear_stage()
