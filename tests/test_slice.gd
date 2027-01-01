extends TestSuite
## Блок 5: новые враги, босс, арена, улучшения, полный цикл MVP.

const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const E := InputFrame.Btn.ECHO
const R := InputFrame.Btn.RECORD
const DUELIST := preload("res://scenes/enemies/duelist.tscn")
const HUNTER := preload("res://scenes/enemies/echo_hunter.tscn")
const GUARDIAN := preload("res://scenes/enemies/fallen_guardian.tscn")
const BLADE: UpgradeData = preload("res://resources/upgrades/blade.tres")
const BODY: UpgradeData = preload("res://resources/upgrades/body.tres")
const DEPTH: UpgradeData = preload("res://resources/upgrades/echo.tres")
const BOSS_FLAG := &"guardian_arena/FallenGuardian"


# --- Дуэлянт ----------------------------------------------------------------

func test_duelist_strikes_twice_then_hops_away() -> void:
	await _setup_stage()
	var enemy := await _spawn(DUELIST, 60)
	var used := _record_swings()
	await _until(func() -> bool: return used.size() >= 2, 300)
	_check(used.slice(0, 2) == [&"duelist_cut", &"duelist_rise"], "серия дуэлянта: %s" % [used])
	await _until(func() -> bool: return enemy.state == Enemy.State.CHASE, 120)
	var before := absf(enemy.global_position.x - _player.global_position.x)
	await _ticks(Duelist.HOP_TICKS + 4)
	_check(absf(enemy.global_position.x - _player.global_position.x) > before + 20.0, "дуэлянт не отскочил")


func test_every_enemy_attack_has_telegraph() -> void:
	for file in DirAccess.get_files_at("res://resources/attacks/enemies"):
		var attack := load("res://resources/attacks/enemies/" + file.trim_suffix(".remap")) as AttackData
		# Волна и крик видны издалека; продолжение серии предупреждает первый удар.
		if attack.id in [&"guardian_wave", &"duelist_rise", &"master_cut_back", &"voice_orb", &"voice_orb_returned",
				&"widow_fan_back", &"widow_needle", &"widow_needle_returned", &"lantern_hit", &"lantern_fire", &"crystal_fall",
				&"novice_riposte", &"mirror_slash_up", &"mirror_riposte", &"executioner_riposte", &"guard_slash_up", &"palace_arrow", &"palace_arrow_returned", &"emperor_sweep_back", &"keeper_sweep_back", &"host_spin_up", &"rail_splinters",
				&"mask_slash_up", &"mask_riposte", &"reaper_slash_up", &"crow_hit", &"crow_hit_returned",
				&"harpoon_hit", &"harpoon_hit_returned", &"drowned_claw", &"rain_slash_up", &"rain_riposte", &"rain_last", &"ink_burn", &"hunter_knife", &"hunter_knife_returned", &"paper_charm", &"paper_charm_returned", &"hill_slash_up", &"hill_riposte",
				&"page_ring", &"page_ring_returned", &"last_riposte"]:
			continue
		_check(attack.startup >= 20, "%s: замах слишком короткий" % attack.id)


# --- Охотник на Эхо ---------------------------------------------------------

func test_hunter_leaves_player_for_echo() -> void:
	await _setup_stage()
	await _summon_waiting_echo()
	var echo := _player.echo.echo
	var enemy := await _spawn(HUNTER, 80) as EchoHunter
	_player.global_position = Vector2(150, 0)
	await _ticks(3)
	_check(enemy.is_hunting_echo(), "охотник не выбрал Эхо")
	await _until(func() -> bool: return not echo.is_present(), 90)
	_check(_player.health.current == 100, "охотник ударил Рэя вместо Эхо")
	_check(enemy.state == Enemy.State.ATTACK, "Эхо рассеял не удар охотника")
	await _ticks(15) # охотник замирает от собственного попадания
	_check(not enemy.is_hunting_echo(), "охотник гонится за исчезнувшим Эхо")


# --- Страж ------------------------------------------------------------------

func test_guardian_sleeps_until_woken() -> void:
	await _setup_stage()
	var boss := await _spawn(GUARDIAN, 60) as FallenGuardian
	_press(L)
	await _ticks(60)
	_check(boss.state == Enemy.State.PATROL and boss.health.current == boss.health.maximum, "страж не спит")


func test_shield_covers_front_only() -> void:
	await _setup_stage()
	var boss := await _spawn(GUARDIAN, 34) as FallenGuardian
	boss.wake()
	_press(L)
	await _ticks(20)
	_check(boss.health.maximum - boss.health.current == 2, "щит пропустил %d" % (boss.health.maximum - boss.health.current))
	_check(boss.health.current > 0, "страж погиб через щит")
	var before := boss.health.current
	boss.facing = 1 # спиной к Рэю
	_press(L)
	await _ticks(12)
	_check(before - boss.health.current >= 8, "удар в спину снял %d" % (before - boss.health.current))


## Главная связка боя: Эхо бьёт в щит, страж занят им, спина открыта.
func test_echo_turns_the_shield_away() -> void:
	await _setup_stage()
	await _record_attack()
	var boss := await _spawn(GUARDIAN, 34) as FallenGuardian
	boss.wake()
	boss._cooldown_left = 400
	_press(E)
	await _until(func() -> bool: return boss._distract_left > 0, 40)
	_check(boss._distract_left > 0, "удар Эхо не отвлёк стража")
	_player.global_position = boss.global_position + Vector2(34, 0)
	_player.movement.facing = -1
	await _ticks(FallenGuardian.TURN_TICKS + 12)
	_check(boss.facing == -1, "страж бросил Эхо и повернулся к Рэю")
	var before := boss.health.current
	_press(L)
	await _ticks(12)
	_check(before - boss.health.current >= 8, "спина не открыта: снято %d" % (before - boss.health.current))


func test_charge_into_wall_stuns() -> void:
	await _setup_stage()
	_add_box(Rect2(-200, -100, 20, 100), 1, false)
	var boss := await _spawn(GUARDIAN, 60) as FallenGuardian
	boss.wake()
	boss._cooldown_left = 0
	boss._charge_cooldown_left = 0
	_player.place_at(Vector2(-160, 0), 1)
	_player.combat.grant_invulnerability(400)
	await _until(func() -> bool: return boss.state == Enemy.State.STAGGER, 200)
	_check(boss.state == Enemy.State.STAGGER and not boss.is_shielded(), "страж не врезался в стену")


func test_second_phase_drops_shield_and_sends_waves() -> void:
	await _setup_stage()
	var boss := await _spawn(GUARDIAN, 120) as FallenGuardian
	boss.wake()
	boss.health.damage(boss.health.maximum / 2 - 1)
	boss.facing = 1
	_player.place_at(boss.global_position + Vector2(-34, 0), 1)
	_press(L)
	await _ticks(12)
	_check(boss.phase == 2 and boss.is_roaring, "вторая фаза не началась")
	var health := boss.health.current
	_press(H)
	await _ticks(30)
	_check(boss.health.current == health, "во время рёва страж уязвим")
	_player.place_at(boss.global_position + Vector2(-100, 0), 1)
	_player.combat.grant_invulnerability(20)
	var waves := [0]
	_stage.child_entered_tree.connect(func(node: Node) -> void: waves[0] += 1 if node is Shockwave else 0)
	await _until(func() -> bool: return waves[0] > 0, 300)
	_check(waves[0] == 2, "волн: %d" % waves[0])
	_check(not boss.is_shielded(), "щит вернулся")


func test_wave_can_be_jumped() -> void:
	for jumps: bool in [false, true]:
		await _setup_stage()
		var wave := (load("res://scenes/combat/shockwave.tscn") as PackedScene).instantiate() as Shockwave
		wave.position = Vector2(-110, 0)
		_stage.add_child(wave)
		_input.play(func(t: int, f: InputFrame) -> void:
			if jumps:
				_button(f, J, t, 20, 25))
		await _ticks(100)
		_check((_player.health.current == 100) == jumps, "прыжок %s, здоровье %d" % [jumps, _player.health.current])
		_check(not is_instance_valid(wave), "волна не исчезла")
		_stage.free()
		_stage = null


## Бой обязан быть честным: одни кнопки, без Эхо и без улучшений.
## Исход боя зависит от того, в какой момент бот вступил в него. Поэтому боёв три,
## с разным началом, и выиграть нужно большинство.
func test_bot_beats_guardian_without_echo() -> void:
	var wins := 0
	for delay: int in [0, 12, 25]:
		var trial := await _enter_arena()
		var boss := trial.current_room.get_node("Enemies/FallenGuardian") as FallenGuardian
		await _ticks(delay)
		_input.play(_boss_bot(trial, boss))
		await _until(func() -> bool: return trial.state.has_flag(BOSS_FLAG) or _player.health.current == 0, 60 * 120)
		print("      бот против стража: %.0f с, здоровье %d" % [_input_ticks() / 60.0, _player.health.current])
		if trial.state.has_flag(BOSS_FLAG):
			wins += 1
		_stage.free()
		_stage = null
	_check(wins >= 2, "бот победил стража только %d раз из 3" % wins)


func test_guardian_defeat_opens_the_arena() -> void:
	var manager := await _enter_arena()
	var boss := manager.current_room.get_node("Enemies/FallenGuardian") as FallenGuardian
	boss.health.damage(boss.health.current - 1)
	var hit := HitInfo.new()
	hit.attack = load("res://resources/attacks/katana/heavy.tres")
	hit.damage = hit.attack.damage
	hit.attacker = _player
	hit.facing = boss.facing # в спину, мимо щита
	_player.place_at(boss.global_position - Vector2(boss.facing * 40.0, 0.0), boss.facing)
	boss.hurtbox.receive(hit)
	await _until(func() -> bool: return manager.state.has_flag(BOSS_FLAG), 300)
	_check(manager.state.has_flag(BOSS_FLAG), "страж не побеждён")
	_check(manager.state.shards >= 120, "нет награды за стража")
	await _ticks(40)
	for id: String in ["GateEast", "GateWest"]:
		_check((manager.current_room.get_node("Objects/" + id) as Gate).is_open(), "%s закрыта после победы" % id)
	await manager.change_room(&"guardian_arena", &"east")
	_check(manager.current_room.get_enemies().is_empty(), "страж вернулся")
	_player.place_at(Vector2(28 * 16, 19 * 16), -1)
	await _ticks(30)
	_check((manager.current_room.get_node("Objects/GateWest") as Gate).is_open(), "арена закрылась без босса")


func test_arena_locks_and_resets_after_death() -> void:
	var manager := await _enter_arena()
	for id: String in ["GateEast", "GateWest"]:
		_check(not (manager.current_room.get_node("Objects/" + id) as Gate).is_open(), "%s открыта в бою" % id)
	var boss := manager.current_room.get_node("Enemies/FallenGuardian") as FallenGuardian
	_check(boss.is_awake, "страж не проснулся")
	boss.health.damage(100)
	var bar := _stage.find_child("BossBar", true, false) as BossBar
	await _frames(3)
	_check(bar.visible, "нет полосы босса")
	_player.health.damage(1000)
	await _until(func() -> bool: return not manager.is_changing() and _player.health.current > 0, 300)
	await _frames(3)
	_check(not bar.visible, "полоса босса осталась после смерти")
	await manager.change_room(&"guardian_arena", &"east")
	boss = manager.current_room.get_node("Enemies/FallenGuardian")
	_check(not boss.is_awake and boss.health.current == boss.health.maximum, "страж не восстановился")


# --- Улучшения --------------------------------------------------------------

func test_upgrades_cost_and_apply() -> void:
	var manager := await _setup_game()
	var state := manager.state
	_check(not state.buy_upgrade(BLADE), "куплено без осколков")
	state.add_shards(20000)
	for data: UpgradeData in [BLADE, BODY, DEPTH]:
		for level in data.costs.size():
			var before := state.shards
			_check(state.buy_upgrade(data) and before - state.shards == data.costs[level], "%s: неверная цена" % data.id)
		_check(not state.buy_upgrade(data), "%s: куплен лишний уровень" % data.id)
	_check(is_equal_approx(_player.combat.runner.damage_scale, 2.1), "клинок не усилен")
	_check(_player.health.maximum == 320 and _player.health.current == 320, "здоровье не выросло")
	_check(is_equal_approx(_player.echo.max_energy, 320.0), "энергия не выросла")
	await _ticks(5)
	_stage.free()
	await _setup_game(false, true)
	_check(_player.health.maximum == 320, "улучшение не сохранилось")


func test_health_upgrade_does_not_revive() -> void:
	await _setup_stage()
	_player.health.damage(1000)
	_player.health.set_maximum(120)
	_check(_player.health.current == 0, "улучшение оживило Рэя")


func test_altar_opens_and_buys() -> void:
	var manager := await _setup_game()
	manager.state.add_shards(25)
	var screen := _stage.find_child("UpgradeScreen", true, false) as UpgradeScreen
	_player.place_at((manager.current_room.get_node("Objects/UpgradeAltar") as Node2D).global_position, 1)
	await _ticks(10)
	_check(not screen.visible, "экран открылся сам")
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t > 2 else 0)
	await _ticks(8)
	_check(screen.visible and get_tree().paused, "«вверх» не открывает алтарь")
	screen._buttons[0].pressed.emit()
	_check(manager.state.get_upgrade_level(BLADE.id) == 1 and manager.state.shards == 5, "покупка не прошла")
	_key(KEY_ESCAPE, true)
	await _frames(4)
	_key(KEY_ESCAPE, false)
	var map := _stage.find_child("MapScreen", true, false) as MapScreen
	_check(not screen.visible and not map.visible and not get_tree().paused, "Esc закрывает неверно")


# --- Маршрут ----------------------------------------------------------------

func test_branch_shards_need_jump_and_dash() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"shrine_path", &"east")
	manager.state.unlock_ability(&"shadow_dash")
	var steps: Array = [[48, 20, 16], [45, 16, 13], [47, 13, 10]]
	for step: Array in steps:
		_player.place_at(Vector2(step[0] * 16, step[1] * 16), 1)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, J, t, 3, 30))
		if step[0] == 45:
			_player.place_at(Vector2(46 * 16 + 4, 16 * 16), -1)
			_input.play(func(t: int, f: InputFrame) -> void:
				f.move_x = -1 if t < 26 else 0
				_button(f, J, t, 1, 30))
		elif step[0] == 47:
			_player.place_at(Vector2(44 * 16, 13 * 16), 1)
			_input.play(func(t: int, f: InputFrame) -> void:
				f.move_x = 1 if t < 34 else 0
				_button(f, J, t, 1, 30))
		await _ticks(70)
		_check(absf(_player.global_position.y - step[2] * 16) < 2.0, "ступень %d не взята: %s" % [step[2], _player.global_position])
	_player.place_at(Vector2(47 * 16, 10 * 16), -1)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = -1
		_button(f, J, t, 5, 30)
		_button(f, D, t, 28, 2))
	await _until(func() -> bool: return manager.state.shards == 30, 120)
	_check(manager.state.shards == 30, "осколки на ветке не достать, Рэй в %s" % _player.global_position)


## После босса путь возвращается в додзё: подъём по шахте, рычаг, дверь.
func test_archive_leads_back_to_dojo() -> void:
	var manager := await _setup_game()
	_player.place_at(Vector2(60, 18 * 16), -1)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _ticks(60)
	_check(manager.current_data.id == &"dojo_hall", "дверь архива открыта с начала")
	await manager.change_room(&"silent_archive", &"east")
	_input.play(func(t: int, f: InputFrame) -> void:
		var point := _player.global_position
		if point.y > 14 * 16 + 4:
			var offset := 9.5 * 16 - point.x
			if absf(offset) > 5.0:
				f.move_x = 1 if offset > 0.0 else -1
			if point.y < 16 * 16 + 4:
				f.move_x = 1
			_button(f, J, t % 45, 0, 30)
		elif not manager.state.has_flag(&"archive_door") and point.x > 39 * 16 - 8:
			_button(f, L, t % 40, 0, 2)
		else:
			f.move_x = 1)
	await _until(func() -> bool: return manager.current_data.id == &"dojo_hall", 3000)
	_check(manager.state.has_flag(&"archive_door"), "рычаг не сработал, Рэй в %s" % _player.global_position)
	_check(manager.current_data.id == &"dojo_hall", "архив не ведёт в додзё, Рэй в %s" % _player.global_position)


## Осколков за один проход хватает хотя бы на пару улучшений.
func test_economy_is_reachable() -> void:
	var manager := await _setup_game(true)
	var total := 0
	for data in manager.world.rooms:
		var room := (load(data.scene_path) as PackedScene).instantiate() as Room
		for enemy in room.get_enemies():
			total += enemy.data.shards
		for node in room.find_children("*", "Area2D", true, true):
			total += (node as ShardCluster).amount if node is ShardCluster else 0
		room.free()
	var price := 0
	for data: UpgradeData in [BLADE, BODY, DEPTH]:
		for cost in data.costs:
			price += cost
	print("      осколков за проход: %d, все улучшения: %d" % [total, price])
	_check(total >= price / 2 and total < price, "экономика: %d из %d" % [total, price])


# --- Помощники --------------------------------------------------------------

var _bot_ticks: int = 0


func _input_ticks() -> int:
	return _bot_ticks


func _enter_arena() -> RoomManager:
	var manager := await _setup_game(true)
	await manager.change_room(&"guardian_arena", &"east")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _until(func() -> bool: return _player.global_position.x < 45 * 16, 120)
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	await _ticks(20)
	return manager


## Ждёт красной вспышки, парирует и бьёт открытого стража. Волны перепрыгивает.
func _boss_bot(manager: RoomManager, boss: FallenGuardian) -> Callable:
	_bot_ticks = 0
	var boss_id := boss.get_instance_id() # сам босс исчезнет раньше бота
	return func(t: int, f: InputFrame) -> void:
		var target := instance_from_id(boss_id) as FallenGuardian
		if target == null or manager.state.has_flag(BOSS_FLAG):
			return
		_bot_ticks = t
		var offset := target.global_position.x - _player.global_position.x
		var toward := 1 if offset > 0.0 else -1
		for node in target.get_parent().get_children():
			if node is Shockwave:
				var gap: float = _player.global_position.x - (node as Shockwave).global_position.x
				if gap * node.direction > 0.0 and absf(gap) < 62.0:
					f.held |= J
					f.pressed |= J if _player.is_on_floor() else 0
					return
		match target.state:
			Enemy.State.ATTACK:
				if _player.movement.facing != toward:
					f.move_x = toward
				var runner := target.runner
				var left := runner.attack.startup - runner.phase_tick
				if runner.phase == AttackRunner.Phase.ACTIVE or (runner.phase == AttackRunner.Phase.STARTUP and left <= 4):
					f.held |= B
					f.pressed |= B if left == 4 and runner.phase == AttackRunner.Phase.STARTUP else 0
			Enemy.State.STAGGER:
				if target.is_roaring:
					return
				if absf(offset) > 34.0:
					f.move_x = toward
				else:
					f.pressed |= [L, 0, H, 0][t / 6 % 4] if t % 6 == 0 else 0
			_:
				if absf(offset) > 52.0 or _player.movement.facing != toward:
					f.move_x = toward


func _spawn(scene: PackedScene, x: float) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	enemy.position = Vector2(_player.global_position.x + x, 0)
	_stage.add_child(enemy)
	await _ticks(3)
	return enemy


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 2))


## Записать один лёгкий удар на месте.
func _record_attack() -> void:
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, L, t, 5, 2)
		_button(f, R, t, 30, 2))
	await _ticks(50)


func _summon_waiting_echo() -> void:
	await _record_attack()
	_press(E)
	await _ticks(4)
	_check(_player.echo.echo.is_present(), "Эхо не появилось")


func _record_swings() -> Array[StringName]:
	var used: Array[StringName] = []
	var on_swing := func(attack: AttackData, _attacker: Node2D) -> void: used.append(attack.id)
	CombatEvents.attack_swung.connect(on_swing)
	_stage.tree_exiting.connect(func() -> void: CombatEvents.attack_swung.disconnect(on_swing))
	return used


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame
