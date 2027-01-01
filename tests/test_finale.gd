extends RegionSuite
## Скрытый бой с Палачом и настоящий финал «Оба свободны».

const EXECUTIONER := preload("res://scenes/enemies/executioner.tscn")
const BOSS_FLAG := &"last_heart/Executioner"
const FREE := &"ending_free"


# --- Палач ------------------------------------------------------------------

## Лёгкий удар он парирует и отвечает, тяжёлый разбивает его защиту.
func test_guard_catches_light_and_breaks_from_heavy() -> void:
	for case: Array in [["light_2", true], ["heavy", false]]:
		await _setup_stage()
		var boss := await _wake_boss()
		boss._step = 1 # следующим он закроется
		boss._cooldown_left = 0
		await _until(func() -> bool: return boss.is_guarding(), 120)
		_check(boss.is_guarding(), "Палач не закрылся")
		var before := boss.health.current
		var result := _hit_enemy(boss, case[0])
		_check((result == HitInfo.Result.BLOCKED) == case[1], "%s: итог %d" % [case, result])
		_check((boss.health.current == before) == case[1], "%s: урон" % [case])
		_check(boss.is_broken != case[1], "%s: защита разбита: %s" % [case, boss.is_broken])
		_check((boss.runner.is_running() and boss.runner.attack == boss.riposte) == case[1], "%s: ответный удар" % [case])
		_clear_stage()


func test_dash_goes_through_and_strikes_from_behind() -> void:
	await _setup_stage()
	var boss := await _wake_boss()
	_player.combat.grant_invulnerability(1000)
	boss._step = 4
	boss._cooldown_left = 0
	await _until(func() -> bool: return boss.is_dashing(), 120)
	_check(_hit_enemy(boss, "heavy") == HitInfo.Result.IGNORED, "в рывке его можно ранить")
	await _until(func() -> bool: return boss.runner.attack == boss.thrust, 60)
	_check(boss.runner.attack == boss.thrust, "после рывка нет выпада")
	_check(boss.global_position.x < _player.global_position.x and boss.facing == 1, "Палач не за спиной: %.0f" % boss.global_position.x)


## Второй прыжок поднимает выше первого, удар падает рядом с Рэем.
func test_double_jump_lands_near_the_player() -> void:
	await _setup_stage()
	var boss := await _wake_boss()
	_player.combat.grant_invulnerability(1000)
	boss._step = 2
	boss._cooldown_left = 0
	var top := {"hop": 0.0, "slam": 0.0}
	await _until(func() -> bool:
		if boss.state == Enemy.State.ATTACK:
			var key := "hop" if boss.runner.attack == boss.hop else "slam"
			top[key] = maxf(top[key], -boss.global_position.y)
		return boss.runner.attack == boss.slam and boss.runner.phase == AttackRunner.Phase.RECOVERY, 200)
	_check(top.slam > top.hop + 10.0, "высота прыжков: %s" % [top])
	_check(boss.is_on_floor() and absf(boss.global_position.x - _player.global_position.x) < 50.0, "Палач упал в %.0f" % boss.global_position.x)


## Во второй фазе Эхо повторяет ровно ту серию, которую провёл Палач.
func test_echo_repeats_the_series() -> void:
	for step: int in [0, 2, 4]:
		await _setup_stage()
		var boss := await _wake_boss()
		await _start_second_phase(boss)
		_player.combat.grant_invulnerability(3000)
		boss._step = step
		boss._cooldown_left = 0
		var done: Array[AttackData] = []
		await _until(func() -> bool:
			if boss.state == Enemy.State.ATTACK and (done.is_empty() or done[-1] != boss.runner.attack):
				done.append(boss.runner.attack)
			return boss.has_echo(), 500)
		_check(boss.has_echo(), "шаг %d: Эхо не появилось" % step)
		if boss.has_echo():
			var echo := boss._echo
			_check(echo._facing == boss.facing, "Эхо смотрит не туда")
			var repeated: Array[AttackData] = []
			var id := echo.get_instance_id()
			await _until(func() -> bool:
				var current := instance_from_id(id) as ExecutionerEcho
				if current == null:
					return true
				if current.is_fighting() and (repeated.is_empty() or repeated[-1] != current._runner.attack):
					repeated.append(current._runner.attack)
				return false, 500)
			_check(done.size() >= 2 and str(done) == str(repeated), "шаг %d: Эхо повторило %d ударов из %d" % [step, repeated.size(), done.size()])
			_check(not boss.has_echo(), "Эхо не исчезло после серии")
		_clear_stage()


func test_no_echo_in_the_first_phase_or_after_a_parry() -> void:
	await _setup_stage()
	var boss := await _wake_boss()
	_player.combat.grant_invulnerability(3000)
	boss._cooldown_left = 0
	await _until(func() -> bool: return boss.state == Enemy.State.ATTACK, 60)
	await _until(func() -> bool: return boss.state != Enemy.State.ATTACK, 300)
	_check(not boss.has_echo(), "Эхо в первой фазе")
	await _start_second_phase(boss)
	boss._step = 0
	boss._cooldown_left = 0
	await _until(func() -> bool: return boss.is_recording(), 100)
	_check(boss.is_recording(), "Палач не записывает серию")
	_hit_enemy(boss, "heavy")
	boss._stagger(_make_hit(), 40) # то же, что после парирования
	await _ticks(120)
	_check(not boss.has_echo(), "прерванная серия стала Эхо")


func test_echo_is_dispelled_by_any_hit() -> void:
	await _setup_stage()
	var boss := await _wake_boss()
	await _start_second_phase(boss)
	_player.combat.grant_invulnerability(3000)
	boss._step = 0
	boss._cooldown_left = 0
	await _until(func() -> bool: return boss.has_echo(), 500)
	var echo := boss._echo
	_check(echo._hurtbox.receive(_make_hit()) == HitInfo.Result.IGNORED, "Эхо рассеялось, не успев появиться")
	await _until(func() -> bool: return echo.is_fighting(), 60)
	_check(boss._cooldown_left > 0, "Палач не ждёт своё Эхо")
	_check(echo._hurtbox.receive(_make_hit()) == HitInfo.Result.HIT, "Эхо нельзя задеть")
	await _ticks(2)
	_check(not boss.has_echo(), "Эхо не рассеялось")


# --- Третий клинок ----------------------------------------------------------

func test_blade_waits_for_all_memories() -> void:
	var manager := await _start_finale(false)
	_player.place_at(_get_blade(manager).global_position, 1)
	await _ticks(10)
	_check("41 из 42" in _get_blade(manager)._hint.text, "подсказка: %s" % _get_blade(manager)._hint.text)
	for i in 2:
		_press_up()
		await _ticks(12)
	_check(not manager.state.has_flag(&"nameless_blade"), "клинок дался без последнего воспоминания")
	_skip_memories(manager)
	await manager.change_room(&"heart_of_blades", &"west")
	_player.place_at(_get_blade(manager).global_position, 1)
	await _ticks(10)
	_press_up()
	await _ticks(12)
	_check(manager.current_data.id == &"heart_of_blades" and not manager.state.has_flag(&"nameless_blade"), "хватило одного нажатия")
	_press_up()
	await _leave(manager, &"heart_of_blades", &"last_heart", 100)
	_check(_player.is_on_floor(), "Рэй появился не на полу")
	# Назад — к тому же клинку.
	_walk(-1)
	await _leave(manager, &"last_heart", &"heart_of_blades", 200)
	_check(absf(_player.global_position.x - _get_blade(manager).global_position.x) < 30.0, "Рэй вернулся в %s" % _player.global_position)


## Обе обычные концовки не требуют воспоминаний и стоят на своих местах.
func test_altars_do_not_overlap() -> void:
	var manager := await _start_finale(true)
	var points: Array[float] = []
	for node_name: String in ["AltarRelease", "NamelessBlade", "AltarMerge"]:
		points.append((manager.current_room.get_node("Objects/" + node_name) as Node2D).position.x)
	_check(points[1] - points[0] > 80.0 and points[2] - points[1] > 80.0, "клинки стоят тесно: %s" % [points])


# --- Бой и финал целиком ----------------------------------------------------

func test_bot_beats_executioner_and_sees_the_finale() -> void:
	for delay: int in [0, 13]:
		var manager := await _start_finale(true, true)
		manager.state.set_flag(&"nameless_blade")
		await manager.change_room(&"last_heart", &"west")
		await _ticks(delay)
		var altar := manager.current_room.get_node("Objects/AltarFree") as EndingAltar
		_check(not altar.visible and not altar.can_process(), "клинок финала виден до боя")
		_walk(1)
		await _until(func() -> bool: return _player.global_position.x > 16 * 16, 300)
		var boss := manager.current_room.get_node("Enemies/Executioner") as Executioner
		_check(boss.is_awake, "Палач не проснулся")
		await _ticks(20)
		_check(not (manager.current_room.get_node("Objects/GateWest") as Gate).is_open(), "решётка не закрылась")
		var echoes := {"seen": 0, "had": false}
		_input.play(_executioner_bot(manager, boss, echoes))
		await _until(func() -> bool: return manager.state.has_flag(BOSS_FLAG) or _player.health.current == 0, 60 * 240)
		print("      бот против Палача: %.0f с, здоровье %d, Эхо %d" % [_bot_ticks / 60.0, _player.health.current, echoes.seen])
		_check(manager.state.has_flag(BOSS_FLAG), "бот проиграл, у Палача осталось %d" % boss.health.current)
		if manager.state.has_flag(BOSS_FLAG):
			await _check_finale(manager, boss)
		get_tree().paused = false
		_clear_stage()


func _check_finale(manager: RoomManager, boss: Executioner) -> void:
	_idle()
	var ui := manager.get_node("../UI")
	var screen := ui.get_node("EndingScreen") as EndingScreen
	var scene := ui.get_node("MemoryScene") as MemoryScene
	await _ticks(60)
	_check(is_instance_valid(boss) and (boss.get_node("Visual") as AnimatedSprite2D).animation == &"rest", "Палач не опустил меч")
	await _until(func() -> bool: return scene.is_playing(), 200)
	_check(scene.is_playing() and screen.ending != null and screen.ending.flag == FREE, "финал не начался")
	_check(manager.state.has_flag(FREE), "финал не сохранён")
	scene.time = scene.data.get_duration()
	await _until(func() -> bool: return screen.visible, 30)
	for i in screen.ending.words.size():
		screen._advance()
		await _ticks(2)
	_check(scene.is_playing() and scene.data == screen.ending.epilogue, "нет сцены с Юкари")
	scene.time = scene.data.get_duration()
	await _until(func() -> bool: return screen.visible, 30)
	screen._advance()
	await _ticks(2)
	_check(screen.is_final(), "нет последнего экрана")


## Игру закрыли сразу после боя: финал ждёт у клинка в пустом зале.
func test_finale_can_be_seen_after_reload() -> void:
	var manager := await _start_finale(true, true)
	manager.state.set_flag(&"nameless_blade")
	manager.state.set_flag(BOSS_FLAG)
	await manager.change_room(&"last_heart", &"west")
	await _ticks(4)
	_check(not manager.current_room.has_node("Enemies/Executioner"), "Палач вернулся")
	var altar := manager.current_room.get_node("Objects/AltarFree") as EndingAltar
	_check(altar.visible, "клинка финала нет")
	_player.place_at(altar.global_position, 1)
	await _ticks(10)
	for i in 2:
		_press_up()
		await _ticks(12)
	var scene := manager.get_node("../UI/MemoryScene") as MemoryScene
	await _until(func() -> bool: return scene.is_playing(), 60)
	_check(scene.is_playing() and manager.state.has_flag(FREE), "финал не показан")
	get_tree().paused = false


func test_still_blade_appears_in_dojo() -> void:
	var manager := await _setup_game()
	var blade := func() -> StillBlade: return manager.current_room.get_node("Objects/StillBlade") as StillBlade
	_check(not blade.call().visible, "катана в додзё до финала")
	manager.state.set_flag(FREE)
	await manager.change_room(&"village_gate", &"west")
	await manager.change_room(&"dojo_hall", &"east")
	_check(blade.call().visible, "катаны в додзё нет")


# --- Помощники --------------------------------------------------------------

func _start_finale(has_all: bool, with_enemies: bool = false) -> RoomManager:
	var manager := await _setup_game(with_enemies)
	_skip_memories(manager)
	if not has_all:
		manager.state._flags.erase(manager.world.memories[-1].flag)
	manager.state.set_flag(&"dawn/done")
	manager.state.set_flag(&"shadow_throne/ShadowEmperor")
	await manager.change_room(&"heart_of_blades", &"west")
	return manager


func _get_blade(manager: RoomManager) -> NamelessBlade:
	return manager.current_room.get_node("Objects/NamelessBlade") as NamelessBlade


func _press_up() -> void:
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 4 else 0)


func _wake_boss() -> Executioner:
	var boss := await _spawn(EXECUTIONER, 50) as Executioner
	boss.wake()
	boss._cooldown_left = 10000
	return boss


func _start_second_phase(boss: Executioner) -> void:
	await _until(func() -> bool: return boss.state == Enemy.State.CHASE, 300)
	boss.health.damage(boss.health.current - boss.health.maximum / 2 - 1)
	_hit_enemy(boss, "light_2")
	_check(boss.phase == 2 and boss.is_roaring, "вторая фаза не началась")
	await _until(func() -> bool: return not boss.is_roaring, 200)
	boss._cooldown_left = 10000


func _make_hit() -> HitInfo:
	var hit := HitInfo.new()
	hit.attack = load("res://resources/attacks/katana/light_1.tres")
	hit.damage = hit.attack.damage
	hit.attacker = _player
	hit.facing = 1
	return hit


## Парирует Палача и его Эхо, закрытого бьёт тяжёлым ударом.
func _executioner_bot(manager: RoomManager, boss: Executioner, echoes: Dictionary) -> Callable:
	_bot_ticks = 0
	return func(t: int, f: InputFrame) -> void:
		if manager.state.has_flag(BOSS_FLAG):
			return
		_bot_ticks = t
		if boss.has_echo() and not echoes.had:
			echoes.seen += 1
		echoes.had = boss.has_echo()
		var offset := boss.global_position.x - _player.global_position.x
		var toward := 1 if offset > 0.0 else -1
		var is_attacking: bool = boss.state == Enemy.State.ATTACK and boss.runner.attack not in [boss.guard, boss.dash, boss.hop]
		if boss.has_echo() and boss._echo.is_fighting() and not is_attacking:
			var gap: float = boss._echo.global_position.x - _player.global_position.x
			var runner := boss._echo._runner
			if absf(gap) < 90.0 and runner.phase != AttackRunner.Phase.RECOVERY and runner.attack.id not in [&"executioner_dash", &"executioner_hop"]:
				if _player.movement.facing != (1 if gap > 0.0 else -1):
					f.move_x = 1 if gap > 0.0 else -1
				_parry(runner, f)
				return
		if boss.is_guarding():
			if absf(offset) > 38.0 or _player.movement.facing != toward:
				f.move_x = toward
			elif t % 34 == 0:
				f.pressed |= H
			return
		if is_attacking:
			if _player.movement.facing != toward:
				f.move_x = toward
			elif boss.runner.attack == boss.slam:
				if boss.runner.phase == AttackRunner.Phase.ACTIVE and absf(offset) < 60.0:
					f.held |= B
					f.pressed |= B if boss.runner.phase_tick == 1 else 0
			else:
				_parry(boss.runner, f)
			return
		if boss.is_roaring or boss.state == Enemy.State.ATTACK:
			return
		if absf(offset) > 36.0 or _player.movement.facing != toward:
			f.move_x = toward
		elif boss.state == Enemy.State.STAGGER:
			f.pressed |= [L, 0, H, 0][t / 6 % 4] if t % 6 == 0 else 0
		elif t % 16 == 0:
			f.pressed |= L
