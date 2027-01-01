extends TestSuite
## Блок 8, часть 1: Лес тысячи голосов — хватка стены, новые враги, комнаты, босс.

const R := InputFrame.Btn.RECORD
const E := InputFrame.Btn.ECHO
const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const CLING := &"wall_cling"
const DASH := &"shadow_dash"
const SPEARMAN := preload("res://scenes/enemies/faceless_spearman.tscn")
const SPIRIT := preload("res://scenes/enemies/voice_spirit.tscn")
const MASTER := preload("res://scenes/enemies/blind_master.tscn")
const MASTER_FLAG := &"silence_court/BlindMaster"

var _bot_ticks: int = 0


# --- Хватка стены -----------------------------------------------------------

func test_wall_is_climbed_only_with_ability() -> void:
	for has_cling: bool in [false, true]:
		await _setup_stage()
		_add_box(Rect2(60, -400, 20, 400), 1, false)
		_player.movement.can_wall_cling = has_cling
		_input.play(_wall_bot(1))
		var height := 0.0
		for i in 240:
			await get_tree().physics_frame
			height = maxf(height, -_player.global_position.y)
		_check((height > 160.0) == has_cling, "способность %s, высота %.0f" % [has_cling, height])
		_stage.free()
		_stage = null


func test_cling_slows_the_fall() -> void:
	await _setup_stage()
	_add_box(Rect2(60, -600, 20, 600), 1, false)
	_player.movement.can_wall_cling = true
	_player.place_at(Vector2(52, -500), 1)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _ticks(30)
	_check(_player.movement.is_clinging(), "Рэй не держится за стену")
	_check(_player.velocity.y <= _player.movement.stats.wall_slide_speed + 1.0, "скорость %.0f" % _player.velocity.y)
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	await _ticks(3)
	_check(not _player.movement.is_clinging(), "держится, хотя направление отпущено")


## Эхо обязано повторить подъём по стене точь-в-точь.
func test_echo_repeats_the_climb() -> void:
	await _setup_stage()
	_add_box(Rect2(60, -400, 20, 400), 1, false)
	_player.movement.can_wall_cling = true
	_player.echo.energy = 100.0
	var climb := _wall_bot(1)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		if t > 5 and t < 125:
			climb.call(t, f)
		_button(f, R, t, 130, 2))
	var top := 0.0
	for i in 140:
		await get_tree().physics_frame
		top = minf(top, _player.global_position.y)
	await _ticks(60)
	_player.place_at(Vector2.ZERO, 1)
	await _ticks(60)
	_press(E)
	var echo_top := 0.0
	for i in 140:
		await get_tree().physics_frame
		if _player.echo.echo.is_present():
			echo_top = minf(echo_top, _player.echo.echo.global_position.y)
	_check(top < -100.0, "Рэй не поднялся: %.0f" % top)
	_check(absf(top - echo_top) < 1.0, "Рэй поднялся на %.1f, Эхо на %.1f" % [top, echo_top])


## По стенам нельзя вылезти за край комнаты.
func test_no_climbing_out_of_the_world() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(CLING)
	for id: StringName in [&"village_gate", &"forest_edge", &"bamboo_court"]:
		await manager.change_room(id, &"west")
		_player.place_at(Vector2(56, 200), -1)
		_input.play(_wall_bot(-1))
		await _ticks(400)
		_check(_player.global_position.y > 16.0 and _player.global_position.x > 40.0, "%s: Рэй вылез в %s" % [id, _player.global_position])


# --- Враги ------------------------------------------------------------------

func test_spearman_outranges_and_hops_back() -> void:
	await _setup_stage()
	var enemy := await _spawn(SPEARMAN, 76)
	await _until(func() -> bool: return _player.health.current < 100, 200)
	_check(_player.health.current == 83, "копьё не достало: здоровье %d" % _player.health.current)
	await _until(func() -> bool: return enemy.state == Enemy.State.CHASE, 120)
	_player.combat.grant_invulnerability(200)
	_player.place_at(enemy.global_position + Vector2(-26, 0), 1)
	await _ticks(20)
	_check(absf(enemy.global_position.x - _player.global_position.x) > 50.0, "копейщик не отскочил")


func test_voice_can_be_cut_or_returned() -> void:
	for parries: bool in [false, true]:
		await _setup_stage()
		var enemy := await _spawn(SPIRIT, 130, -40)
		await _until(func() -> bool: return _find_orb() != null, 300)
		var orb := _find_orb()
		_check(orb != null, "дух не закричал")
		if orb == null:
			return
		var button := B if parries else L
		var distance := 24.0 if parries else 46.0
		await _until(func() -> bool: return not is_instance_valid(orb) or orb.global_position.distance_to(_player.global_position + Vector2(0, -18)) < distance, 200)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 8))
		await _ticks(12)
		_check(_player.health.current == 100, "крик ранил Рэя: %d" % _player.health.current)
		if parries:
			_check(is_instance_valid(orb) and orb.is_returned, "крик не отразился")
			await _until(func() -> bool: return not is_instance_valid(enemy) or enemy.health.current < enemy.health.maximum, 120)
			_check(not is_instance_valid(enemy) or enemy.health.current == 0, "отражённый крик не поразил духа")
		else:
			_check(not is_instance_valid(orb), "удар не разрубил крик")
		_stage.free()
		_stage = null


func test_voice_stops_at_walls() -> void:
	await _setup_stage()
	_add_box(Rect2(60, -100, 10, 100), 1, false)
	var enemy := await _spawn(SPIRIT, 120, -40)
	var orb := VoiceOrb.launch((enemy as VoiceSpirit).orb_scene, enemy, Vector2(110, -20), Vector2(0, -20))
	await _ticks(60)
	_check(not is_instance_valid(orb) and _player.health.current == 100, "крик прошёл сквозь стену")


# --- Слепой мастер ----------------------------------------------------------

func test_master_hears_steps_but_not_silence() -> void:
	await _setup_stage()
	var boss := await _spawn(MASTER, 150) as BlindMaster
	boss.wake()
	boss._cooldown_left = 1000
	await _ticks(60)
	_check(boss.silence > 40, "мастер слышит неподвижного Рэя")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _ticks(20)
	_check(boss.silence == 0 and absf(boss.heard.x - _player.global_position.x) < 8.0, "мастер не услышал шаги")


## Главная связка боя: Эхо шумит, мастер рубит пустоту и теряется.
func test_echo_lures_the_master() -> void:
	await _setup_stage()
	await _record_attack()
	var boss := await _spawn(MASTER, 50) as BlindMaster
	_press(E)
	await _ticks(2)
	_player.global_position = Vector2(-150, 0) # тихо ушли, Эхо осталось
	boss.wake()
	boss._cooldown_left = 0
	boss._iai_cooldown = 400
	boss.heard = _player.echo.echo.global_position
	await _until(func() -> bool: return boss.is_lost(), 160)
	_check(boss.is_lost(), "мастер не потерялся, состояние %d" % boss.state)
	_check(_player.health.current == 100, "мастер ударил Рэя")


## Отстояться в тишине нельзя: отзвук выдаёт Рэя.
func test_silence_is_answered_with_the_tap() -> void:
	await _setup_stage()
	var boss := await _spawn(MASTER, 150) as BlindMaster
	boss.wake()
	boss._iai_cooldown = 2000
	var used := _record_swings()
	await _until(func() -> bool: return &"master_iai" in used, 400)
	_check(used.slice(0, 2) == [&"master_tap", &"master_iai"], "удары: %s" % [used])


func test_master_second_phase_casts_voices() -> void:
	await _setup_stage()
	var boss := await _spawn(MASTER, 120) as BlindMaster
	boss.wake()
	boss.health.damage(boss.health.maximum / 2 - 1)
	_player.place_at(boss.global_position + Vector2(-34, 0), 1)
	_press(L)
	await _ticks(14)
	_check(boss.phase == 2 and boss.is_roaring, "вторая фаза не началась")
	_player.place_at(boss.global_position + Vector2(-110, 0), 1)
	_player.combat.grant_invulnerability(400)
	await _until(func() -> bool: return _find_orb() != null, 300)
	var count := 0
	for node in _stage.get_children():
		count += 1 if node is VoiceOrb else 0
	_check(count == 3, "голосов: %d" % count)


## Бой обязан быть честным: одни кнопки, без Эхо и без улучшений.
func test_bot_beats_master_without_echo() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"silence_court", &"west")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _until(func() -> bool: return _player.global_position.x > 15 * 16, 200)
	var boss := manager.current_room.get_node("Enemies/BlindMaster") as BlindMaster
	_check(boss.is_awake, "мастер не проснулся")
	await _ticks(20)
	_check(not (manager.current_room.get_node("Objects/GateWest") as Gate).is_open(), "арена не закрылась")
	_input.play(_master_bot(manager, boss))
	await _until(func() -> bool: return manager.state.has_flag(MASTER_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против мастера: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(MASTER_FLAG), "бот проиграл, у мастера осталось %s" % (
		str(boss.health.current) if is_instance_valid(boss) else "0"))
	await _ticks(40)
	_check((manager.current_room.get_node("Objects/GateEast") as Gate).is_open(), "решётка закрыта после победы")


# --- Комнаты ----------------------------------------------------------------

func test_forest_opens_after_the_guardian() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"market_street", &"well")
	var walk := func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		_button(f, J, t % 45, 0, 30)
	_input.play(walk)
	await _ticks(300)
	_check(manager.current_data.id == &"market_street", "лес открыт без победы над стражем")
	manager.state.set_flag(&"guardian_arena/FallenGuardian")
	await _until(func() -> bool: return manager.current_data.id == &"forest_edge", 300)
	_check(manager.current_data.id == &"forest_edge", "дорога в лес закрыта, Рэй в %s" % _player.global_position)


## Главный путь леса только кнопками: опушка -> двор -> водопад -> зал шёпота.
func test_bot_walks_into_the_forest() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"forest_edge", &"west")
	_input.play(_run_right())
	await _leave(manager, &"forest_edge", &"bamboo_court")
	# До колодца: бежать и упасть.
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		if _player.global_position.x < 50 * 16:
			_button(f, J, t % 45, 0, 30))
	await _leave(manager, &"bamboo_court", &"silent_falls")
	_input.play(func(t: int, f: InputFrame) -> void:
		if _player.global_position.y > 58 * 16:
			f.move_x = 1
		else:
			f.move_y = 1
			f.move_x = 1 if _player.global_position.x < 24 * 16 else -1
			_button(f, J, t % 20, 0, 2))
	await _leave(manager, &"silent_falls", &"whisper_hall")


func test_falls_can_be_climbed_back() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"silent_falls", &"east")
	# Центры платформ снизу вверх; прыгаем к следующей с каждой.
	var path: Array[Vector2i] = [Vector2i(24, 57), Vector2i(18, 54), Vector2i(23, 51), Vector2i(29, 48), Vector2i(25, 45),
		Vector2i(20, 41), Vector2i(23, 38), Vector2i(29, 35), Vector2i(25, 32), Vector2i(17, 30), Vector2i(23, 26),
		Vector2i(18, 22), Vector2i(23, 19), Vector2i(29, 16), Vector2i(25, 13), Vector2i(20, 9), Vector2i(23, 5)]
	_input.play(_path_bot(path))
	await _leave(manager, &"silent_falls", &"bamboo_court", 4000)


## Плиты нужно нажать вдвоём: одного Рэя мало, с Эхо дверь открывается навсегда.
func test_whisper_door_needs_two_voices() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"whisper_hall", &"west")
	var low := (manager.current_room.get_node("Objects/PlateLow") as Node2D).global_position
	var high := (manager.current_room.get_node("Objects/PlateHigh") as Node2D).global_position
	for point: Vector2 in [low, high]:
		_player.place_at(point, 1)
		await _ticks(10)
	_check(not manager.state.has_flag(&"whisper_door"), "дверь открылась одному")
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
	await _until(func() -> bool: return manager.state.has_flag(&"whisper_door"), 240)
	_check(manager.state.has_flag(&"whisper_door"), "Эхо не нажало вторую плиту")


## Из алтарной комнаты зала выход наверх — первый урок хватки.
func test_cling_opens_the_way_to_the_temple() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"whisper_hall", &"west")
	var shrine := manager.current_room.get_node("Objects/ClingShrine") as AbilityShrine
	_player.place_at(shrine.global_position, 1)
	await _ticks(5)
	_check(manager.state.has_ability(CLING) and _player.movement.can_wall_cling, "алтарь не дал хватку")
	_input.play(_wall_bot(1))
	await _leave(manager, &"whisper_hall", &"bell_temple", 900)


func test_temple_top_needs_cling() -> void:
	var manager := await _setup_game()
	for has_cling: bool in [false, true]:
		if has_cling:
			manager.state.unlock_ability(CLING)
		await manager.change_room(&"bell_temple", &"west")
		_player.place_at(Vector2(38 * 16, 34 * 16), 1)
		_input.play(_wall_bot(1))
		await _until(func() -> bool: return manager.current_data.id == &"silence_court", 900)
		_check((manager.current_data.id == &"silence_court") == has_cling, "хватка %s, комната %s" % [has_cling, manager.current_data.id])


func test_secret_nest_needs_cling() -> void:
	var manager := await _setup_game()
	for has_cling: bool in [false, true]:
		if has_cling:
			manager.state.unlock_ability(CLING)
		await manager.change_room(&"silent_falls", &"west")
		_player.place_at(Vector2(5 * 16, 30 * 16), -1)
		_input.play(_wall_bot(-1))
		await _until(func() -> bool: return manager.current_data.id == &"voice_nest", 900)
		_check((manager.current_data.id == &"voice_nest") == has_cling, "хватка %s, комната %s" % [has_cling, manager.current_data.id])


## С новой способностью есть зачем вернуться в старые комнаты.
func test_cling_reaches_finds_in_old_rooms() -> void:
	var manager := await _setup_game()
	for find: Array in [[&"market_street", "WallShards", Vector2(1590, 304), 1, 128.0], [&"echo_chamber", "WallShards", Vector2(790, 288), -1, 128.0],
			[&"bamboo_court", "NestShards", Vector2(1780, 416), 1, 160.0]]:
		var room: StringName = find[0]
		for has_cling: bool in [false, true]:
			manager.state.abilities.erase(CLING)
			_player.movement.can_wall_cling = false
			if has_cling:
				manager.state.unlock_ability(CLING)
			await manager.change_room(room, &"west")
			var before := manager.state.shards
			_player.place_at(find[2], find[3])
			_input.play(_wall_bot(find[3], find[4]))
			await _until(func() -> bool: return manager.state.shards > before, 500)
			_check((manager.state.shards > before) == has_cling, "%s: хватка %s, Рэй в %s" % [room, has_cling, _player.global_position])


## Рычаг у водопада навсегда соединяет лес с Залом отголосков.
func test_lever_joins_forest_and_echo_chamber() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"silent_falls", &"east")
	_player.place_at(Vector2(13.2 * 16, 60 * 16), -1)
	_press(L)
	await _ticks(20)
	_check(manager.state.has_flag(&"echo_shortcut"), "рычаг не сработал")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _leave(manager, &"silent_falls", &"echo_chamber")


# --- Помощники --------------------------------------------------------------

func _leave(manager: RoomManager, from: StringName, to: StringName, limit: int = 2000) -> void:
	await _until(func() -> bool: return manager.current_data.id != from, limit)
	_check(manager.current_data.id == to, "%s -> %s: бот застрял в %s" % [from, manager.current_data.id, _player.global_position])
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	await _until(func() -> bool: return not manager.is_changing(), 200)


func _run_right() -> Callable:
	return func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		_button(f, J, t % 45, 0, 30)


## Жаться к стене и отталкиваться от неё, как только ухватился.
## ledge — высота уступа за спиной: оказавшись над ним, отойти от стены.
func _wall_bot(side: int, ledge: float = -INF) -> Callable:
	var press := {"at": -100, "above": false}
	return func(t: int, f: InputFrame) -> void:
		press.above = press.above or _player.global_position.y <= ledge - 4.0
		f.move_x = side
		if press.above:
			f.move_x = -side if _player.is_on_floor() else 0
		var can_jump := _player.is_on_floor() or _player.movement.is_clinging()
		if can_jump and not press.above and t - press.at > 12:
			press.at = t
			f.pressed |= J
		if t - press.at < 20:
			f.held |= J


## Прыгать по платформам: точки заданы в клетках, y — верх платформы.
func _path_bot(path: Array[Vector2i]) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		var goal := 0
		if _player.is_on_floor():
			for i in path.size():
				if _player.global_position.y <= path[i].y * 16 + 2.0:
					goal = i + 1
			_player.set_meta(&"goal", goal)
		goal = _player.get_meta(&"goal", 0)
		var x := path[mini(goal, path.size() - 1)].x * 16.0
		if goal == path.size():
			x = 25 * 16.0
		var offset := x - _player.global_position.x
		if absf(offset) > 5.0:
			f.move_x = 1 if offset > 0.0 else -1
		if absf(offset) < 110.0:
			_button(f, J, t % 40, 0, 30)


func _spawn(scene: PackedScene, x: float, y: float = 0.0) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	enemy.position = Vector2(_player.global_position.x + x, y)
	_stage.add_child(enemy)
	await _ticks(3)
	return enemy


func _find_orb() -> VoiceOrb:
	for node in _stage.get_children():
		if node is VoiceOrb and not node.is_queued_for_deletion():
			return node
	return null


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 2))


func _record_attack() -> void:
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, L, t, 5, 2)
		_button(f, L, t, 45, 2)
		_button(f, R, t, 80, 2))
	await _ticks(100)


func _record_swings() -> Array[StringName]:
	var used: Array[StringName] = []
	var on_swing := func(attack: AttackData, _attacker: Node2D) -> void: used.append(attack.id)
	CombatEvents.attack_swung.connect(on_swing)
	_stage.tree_exiting.connect(func() -> void: CombatEvents.attack_swung.disconnect(on_swing))
	return used


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame


## Парирует вспышку, рубит открытого мастера, голоса разрубает.
func _master_bot(manager: RoomManager, boss: BlindMaster) -> Callable:
	_bot_ticks = 0
	var boss_id := boss.get_instance_id()
	return func(t: int, f: InputFrame) -> void:
		var target := instance_from_id(boss_id) as BlindMaster
		if target == null or manager.state.has_flag(MASTER_FLAG):
			return
		_bot_ticks = t
		var offset := target.global_position.x - _player.global_position.x
		var toward := 1 if offset > 0.0 else -1
		for node in target.get_parent().get_children():
			if node is VoiceOrb and not (node as VoiceOrb).is_returned:
				var gap := (node as Node2D).global_position - _player.global_position - Vector2(0, -18)
				if gap.length() < 60.0:
					if gap.x * _player.movement.facing < 0.0:
						f.move_x = -_player.movement.facing
					f.held |= B
					f.pressed |= B if gap.length() < 26.0 and t % 14 == 0 else 0
					return
		match target.state:
			Enemy.State.ATTACK:
				if _player.movement.facing != toward:
					f.move_x = toward
				var runner := target.runner
				var left := runner.attack.startup - runner.phase_tick
				if runner.attack in [target.iai, target.iai_return]:
					left += int(maxf(absf(offset) - 58.0, 0.0) * 60.0 / runner.attack.lunge_speed)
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


## В подвал храма можно упасть без хватки, когда обе его двери ещё заперты.
func test_temple_cellar_is_not_a_trap() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"shadow_dash")
	await manager.change_room(&"bell_temple", &"west")
	for step: Array in [[21, 41, 18, 38], [18, 38, 18, 34]]:
		_player.place_at(Vector2(step[0] * 16 + 8, step[1] * 16), -1)
		await _ticks(3)
		var goal := Vector2(step[2] * 16 + 8, step[3] * 16)
		_input.play(func(t: int, f: InputFrame) -> void:
			var offset := goal.x - _player.global_position.x
			f.move_x = signi(int(offset)) if absf(offset) > 6.0 else 0
			_button(f, J, t % 80, 4, 20))
		var is_there := func() -> bool: return _player.is_on_floor() and _player.global_position.y < goal.y + 2.0 \
			and absf(_player.global_position.x - goal.x) < 40.0
		await _until(is_there, 240)
		_check(is_there.call(), "из подвала не выбраться: %s, Рэй в %s" % [step, _player.global_position / 16.0])


## Справа от блока в Зале шёпота закрыто дверью: наверх должна вести ступень.
func test_whisper_hall_pit_has_a_way_back() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"whisper_hall", &"west")
	_player.place_at(Vector2(36 * 16, 24 * 16), -1)
	await _ticks(3)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = -1
		_button(f, J, t % 60, 10, 30))
	await _until(func() -> bool: return _player.global_position.x < 24 * 16, 400)
	_check(_player.global_position.x < 24 * 16, "из ямы не выбраться: %s" % _player.global_position)
