extends TestSuite
## Блок 8, часть 4: Проклятые шахты — «Призрачная стража», враги, комнаты, Железный монах.

const R := InputFrame.Btn.RECORD
const E := InputFrame.Btn.ECHO
const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const GUARD := &"phantom_guard"
const CLING := &"wall_cling"
const MINER := preload("res://scenes/enemies/cursed_miner.tscn")
const LENS := preload("res://scenes/enemies/crystal_lens.tscn")
const MONK := preload("res://scenes/enemies/iron_monk.tscn")
const CRYSTAL := preload("res://scenes/combat/falling_crystal.tscn")
const HACK := preload("res://resources/attacks/enemies/miner_hack.tres")
const MONK_FLAG := &"soul_forge/IronMonk"

var _bot_ticks: int = 0


# --- Призрачная стража ------------------------------------------------------

func test_dome_shields_rei() -> void:
	# способность, где стоит Рэй, энергия, спасает ли купол
	for case: Array in [[false, 0.0, 100.0, false], [true, 0.0, 100.0, true], [true, 90.0, 100.0, false], [true, 0.0, 2.0, false]]:
		await _setup_stage()
		_player.echo.can_shield = case[0]
		await _raise_dome()
		_check(_player.echo.echo.is_shielding() == case[0], "купол стоит: %s" % _player.echo.echo.is_shielding())
		_player.global_position.x += case[1]
		_player.echo.energy = case[2]
		var result := _hit_player()
		_check((_player.health.current == 100) == case[3], "%s: здоровье %d" % [case, _player.health.current])
		_check((result == HitInfo.Result.BLOCKED) == case[3], "%s: итог удара %d" % [case, result])
		_check(not case[3] or _player.echo.energy < case[2], "защита не стоила энергии")
		_stage.free()
		_stage = null


func test_dome_ends_with_the_echo() -> void:
	await _setup_stage()
	_player.echo.can_shield = true
	await _raise_dome()
	_player.echo.echo.dissolve()
	await _ticks(2)
	_hit_player()
	_check(_player.health.current < 100, "купол остался без Эхо")


func test_light_wall_needs_the_dome() -> void:
	var manager := await _setup_game()
	for has_guard: bool in [false, true]:
		if has_guard:
			manager.state.unlock_ability(GUARD)
		await manager.change_room(&"quiet_vein", &"west")
		var wall := manager.current_room.get_node("Objects/VeinLight") as LightWall
		_player.place_at(wall.global_position + Vector2(-26, 64), 1)
		_player.echo.energy = 100.0
		await _raise_dome()
		await _ticks(LightWall.HOLD_TICKS + 10)
		_check(wall.is_dark() == has_guard, "способность %s, свет погас: %s" % [has_guard, wall.is_dark()])
		_input.play(func(t: int, f: InputFrame) -> void:
			f.move_x = 1
			_button(f, InputFrame.Btn.DODGE, t % 40, 5, 2))
		await _ticks(120)
		_check((_player.global_position.x > wall.global_position.x) == has_guard, "способность %s, Рэй в %s" % [has_guard, _player.global_position])
	await manager.change_room(&"quiet_vein", &"west")
	_check((manager.current_room.get_node("Objects/VeinLight") as LightWall).is_dark(), "свет загорелся снова")


## Стены света есть и в старых местах: за каждой находка.
func test_old_lights_hide_finds() -> void:
	var manager := await _setup_game()
	for place: Array in [[&"silent_falls", &"light_falls", "VeiledLight"], [&"canals", &"light_canals", "VeiledLight"], [&"mine_gate", &"light_gate", "NicheLight"]]:
		for is_dark: bool in [false, true]:
			if is_dark:
				manager.state.set_flag(place[1])
			await manager.change_room(place[0], _any_exit(manager, place[0]))
			var wall := manager.current_room.get_node("Objects/" + place[2]) as Node2D
			var before := manager.state.shards
			_player.place_at(wall.global_position + Vector2(-30, 64), 1)
			_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
			await _ticks(100)
			_check((manager.state.shards > before) == is_dark, "%s: погас %s, Рэй в %s" % [place[0], is_dark, _player.global_position])


# --- Враги ------------------------------------------------------------------

func test_miner_back_is_armoured() -> void:
	await _setup_stage()
	var miner := await _spawn(MINER, 34) as CursedMiner
	miner._cooldown_left = 10000
	miner.facing = 1 # спиной к Рэю
	miner.set_physics_process(false)
	_press(L)
	await _ticks(16)
	_check(miner.health.current == miner.health.maximum, "лёгкий удар пробил кристаллы")
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	await _ticks(50)
	_press(H)
	await _ticks(40)
	_check(miner.is_bare and miner.state == Enemy.State.STAGGER, "тяжёлый удар не сбил кристаллы")
	_check(miner.health.current < miner.health.maximum, "тяжёлый удар не ранил")


func test_miner_front_is_open() -> void:
	await _setup_stage()
	var miner := await _spawn(MINER, 34) as CursedMiner
	miner.facing = -1
	miner.set_physics_process(false)
	_press(L)
	await _ticks(16)
	_check(miner.health.current < miner.health.maximum and not miner.is_bare, "спереди каторжник неуязвим")


func test_lens_beam_can_be_seen_and_avoided() -> void:
	for jumps: bool in [false, true]:
		await _setup_stage()
		var lens := await _spawn(LENS, 130, -10) as CrystalLens
		await _until(func() -> bool: return lens.state == Enemy.State.ATTACK, 400)
		_check(lens.state == Enemy.State.ATTACK, "линза не стреляет, она в %s" % lens.global_position)
		var warned := 0
		while lens.runner.phase == AttackRunner.Phase.STARTUP and warned < 200:
			warned += 1
			if jumps and lens.runner.attack.startup - lens.runner.phase_tick == 14:
				_input.play(func(t: int, f: InputFrame) -> void: _button(f, J, t, 0, 30))
			await _ticks(1)
		await _ticks(10)
		_check(warned > 35, "предупреждение %d тиков" % warned)
		_check((_player.health.current == 100) == jumps, "прыжок %s: здоровье %d" % [jumps, _player.health.current])
		_stage.free()
		_stage = null


func test_wall_stops_the_beam() -> void:
	await _setup_stage()
	var lens := await _spawn(LENS, 130, -10) as CrystalLens
	lens.facing = -1
	lens.set_physics_process(false)
	_add_box(Rect2(_player.global_position.x + 50, -80, 16, 80), 1, false)
	await _ticks(2)
	_check(lens.get_beam_length() < 70.0, "луч прошёл сквозь стену: %.0f" % lens.get_beam_length())


func test_crystal_waits_then_warns() -> void:
	await _setup_stage()
	var crystal := CRYSTAL.instantiate() as FallingCrystal
	crystal.position = Vector2(_player.global_position.x + 100, -120)
	_stage.add_child(crystal)
	await _ticks(60)
	_check(crystal.is_waiting, "кристалл упал сам")
	_player.global_position.x += 100.0
	await _ticks(FallingCrystal.WARN_TICKS - 4)
	_check(_player.health.current == 100 and not crystal.is_falling, "кристалл упал без предупреждения")
	await _ticks(50)
	_check(_player.health.current < 100, "кристалл не ударил стоящего")
	await _ticks(60)
	_check(not is_instance_valid(crystal), "кристалл не разбился")


# --- Подъёмники -------------------------------------------------------------

func test_lifts_carry_rei() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"lift_shaft", &"upper")
	var spots := {LiftLower = Vector2(19, 76), LiftUpper = Vector2(33, 52)}
	for lift_name: String in spots:
		var lift := manager.current_room.get_node("Objects/" + lift_name) as Lift
		var bottom: Vector2 = spots[lift_name] * 16.0
		await _until(func() -> bool: return absf(lift.global_position.y - lift._start.y) < 1.0, 1500)
		_player.place_at(Vector2(bottom.x, lift.global_position.y - 2.0), 1)
		_input.play(func(_t: int, _f: InputFrame) -> void: pass)
		await _until(func() -> bool: return _player.global_position.y < bottom.y - 23.5 * 16, 1000)
		_check(_player.global_position.y < bottom.y - 23.5 * 16, "%s не поднял Рэя: %s" % [lift_name, _player.global_position / 16.0])
		_check(_player.is_on_floor(), "%s: Рэй не стоит на площадке" % lift_name)
		# Вниз тоже едет без тряски: Рэй не отрывается от площадки.
		var airborne := 0
		for i in 300:
			await _ticks(1)
			airborne += 0 if _player.is_on_floor() else 1
		_check(airborne < 4, "%s: Рэй подпрыгивает, тиков в воздухе %d" % [lift_name, airborne])


func test_same_lift_ride_every_time() -> void:
	var lift := Lift.new()
	lift.travel = Vector2(0, -320)
	var cycle := (240 + lift.wait_ticks) * 2
	for tick: int in [0, 100, 240, 300, 500]:
		_check(is_equal_approx(lift.get_part(tick), lift.get_part(tick + cycle)), "тик %d: ход не повторяется" % tick)
	_check(is_equal_approx(lift.get_part(260), 1.0) and is_equal_approx(lift.get_part(cycle - 5), 0.0), "подъёмник не доезжает")
	lift.free()


# --- Железный монах ---------------------------------------------------------

func test_iron_cracks_under_heavy_hits() -> void:
	await _setup_stage()
	var monk := await _calm_monk()
	_strike(monk, L)
	await _ticks(20)
	var light_loss := monk.health.maximum - monk.health.current
	_check(light_loss > 0 and light_loss <= 5, "лёгкий удар по железу снял %d" % light_loss)
	for i in 4:
		if monk.is_cracked:
			break
		_strike(monk, H)
		await _ticks(60)
	_check(monk.is_cracked and monk.is_fallen, "кожа не треснула, осталось %d" % monk.iron)
	var before := monk.health.current
	_strike(monk, L)
	await _ticks(20)
	_check(before - monk.health.current > light_loss, "расколотая кожа держит урон")
	_check(monk.state == Enemy.State.STAGGER, "удар поднял монаха раньше срока")


func test_reforge_can_be_stopped() -> void:
	for strikes: bool in [false, true]:
		await _setup_stage()
		var monk := await _calm_monk()
		monk._wear_iron(IronMonk.IRON)
		monk._stun_left = 1
		monk._cracked_left = 0
		monk._cooldown_left = 0
		_player.combat.grant_invulnerability(2000)
		await _until(func() -> bool: return monk.is_reforging(), 60)
		_check(monk.is_reforging(), "монах не куёт кожу")
		if strikes:
			_strike(monk, H)
		await _ticks(100)
		_check(monk.is_cracked == strikes, "удар %s, расколот: %s" % [strikes, monk.is_cracked])
		_stage.free()
		_stage = null


func test_monk_second_phase_drops_crystals() -> void:
	await _setup_stage()
	var monk := await _calm_monk()
	monk.health.damage(monk.health.maximum / 2 - 1)
	monk._cooldown_left = 0
	_strike(monk, L)
	await _ticks(14)
	_check(monk.phase == 2 and monk.is_roaring and not monk.is_cracked, "вторая фаза не началась")
	_player.combat.grant_invulnerability(900)
	await _until(func() -> bool: return _find(FallingCrystal) != null, 400)
	_check(_find(FallingCrystal) != null, "кристаллы не падают")


## Бой обязан быть честным: одни кнопки, без Эхо и без улучшений.
func test_bot_beats_monk_without_echo() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"soul_forge", &"west")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _until(func() -> bool: return _player.global_position.x > 15 * 16, 200)
	var monk := manager.current_room.get_node("Enemies/IronMonk") as IronMonk
	_check(monk.is_awake, "монах не проснулся")
	_input.play(_monk_bot(manager, monk))
	await _until(func() -> bool: return manager.state.has_flag(MONK_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против монаха: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(MONK_FLAG), "бот проиграл, у монаха осталось %s" % (str(monk.health.current) if is_instance_valid(monk) else "0"))
	await _ticks(40)
	_check((manager.current_room.get_node("Objects/GateEast") as Gate).is_open(), "решётка закрыта после победы")


# --- Комнаты ----------------------------------------------------------------

func test_mines_open_after_the_widow() -> void:
	var manager := await _setup_game()
	for memory in manager.world.memories: # сцены ставят игру на паузу
		manager.state.set_flag(memory.flag)
	manager.state.set_flag(&"widow_hall/RedWidow")
	await manager.change_room(&"widow_hall", &"west")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"widow_hall", &"mine_gate", 700)
	_input.play(_run_right())
	await _leave(manager, &"mine_gate", &"lift_shaft", 1200)
	await _ticks(60)
	await manager.change_room(&"lift_shaft", &"upper")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"lift_shaft", &"crystal_gallery", 400)
	_player.combat.grant_invulnerability(3000)
	_input.play(_run_right())
	await _leave(manager, &"crystal_gallery", &"quiet_vein", 2000)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _until(func() -> bool: return manager.state.has_ability(GUARD), 300)
	_check(manager.state.has_ability(GUARD) and _player.echo.can_shield, "алтарь не дал Призрачную стражу")


## Из шахт всегда можно выйти наверх, даже без подъёмника и без новой способности.
func test_shaft_exits() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(CLING)
	await manager.change_room(&"lift_shaft", &"west")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _ticks(300)
	_check(manager.current_data.id == &"lift_shaft" and _player.global_position.x < 43 * 16, "к монаху пускают без света")
	manager.state.set_flag(&"light_forge")
	await manager.change_room(&"lift_shaft", &"west")
	await _leave(manager, &"lift_shaft", &"soul_forge", 500)
	await manager.change_room(&"mine_gate", &"down")
	_check(manager.current_data.id == &"mine_gate" and _player.is_on_floor(), "Рэй падает обратно в шахту")


func test_tunnels_lead_home() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(CLING)
	await manager.change_room(&"canals", &"up")
	_player.place_at(Vector2(70 * 16, 26 * 16), 1)
	await _ticks(60)
	_check(manager.current_data.id == &"canals", "люк открыт без рычага")
	await manager.change_room(&"ore_tunnels", &"east")
	var lever := manager.current_room.get_node("Objects/HatchLever") as Node2D
	_player.place_at(lever.global_position + Vector2(-24, 0), 1)
	_press(L)
	await _ticks(20)
	_check(manager.state.has_flag(&"canal_hatch"), "рычаг не сработал")
	_player.place_at(Vector2(25 * 16, 5 * 16), 1)
	_input.play(_wall_bot(1))
	await _leave(manager, &"ore_tunnels", &"canals", 500)
	_check(_player.global_position.y <= 26 * 16 + 2, "Рэй не вышел в канал: %s" % (_player.global_position / 16.0))
	await _ticks(60)
	_check(manager.current_data.id == &"canals", "Рэй упал обратно")
	_player.place_at(Vector2(70 * 16, 26 * 16), 1)
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	await _leave(manager, &"canals", &"ore_tunnels", 300)
	manager.state.set_flag(&"light_vault")
	await manager.change_room(&"ore_tunnels", &"east")
	_player.place_at(Vector2(18 * 16, 28 * 16), -1)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _leave(manager, &"ore_tunnels", &"blade_vault", 400)


## Каждый прыжок между соседними ярусами: стоя внизу, Рэй достаёт до следующего.
func test_mines_climbs_are_possible() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(CLING)
	manager.state.unlock_ability(&"shadow_dash")
	var climbs: Array[Array] = [
		[&"lift_shaft", &"up", [Vector2i(36, 28), Vector2i(27, 26), Vector2i(18, 23), Vector2i(26, 20), Vector2i(33, 17), Vector2i(26, 14), Vector2i(18, 11), Vector2i(26, 8), Vector2i(18, 5)]],
		[&"mine_gate", &"west", [Vector2i(24, 20), Vector2i(27, 17), Vector2i(40, 14), Vector2i(48, 11)]],
		[&"mine_gate", &"west", [Vector2i(48, 20), Vector2i(51, 18)]],
		[&"crystal_gallery", &"west", [Vector2i(22, 26), Vector2i(25, 23)]],
		[&"crystal_gallery", &"west", [Vector2i(39, 20), Vector2i(45, 17), Vector2i(52, 14)]],
		[&"crystal_gallery", &"west", [Vector2i(56, 14), Vector2i(61, 17)]],
		[&"ore_tunnels", &"east", [Vector2i(23, 28), Vector2i(23, 25), Vector2i(30, 23), Vector2i(23, 20), Vector2i(29, 17), Vector2i(23, 14), Vector2i(27, 11), Vector2i(23, 8), Vector2i(25, 5)]],
		[&"ore_tunnels", &"east", [Vector2i(54, 25), Vector2i(58, 22)]],
		[&"ore_tunnels", &"east", [Vector2i(59, 22), Vector2i(66, 19)]],
		[&"ore_tunnels", &"east", [Vector2i(68, 19), Vector2i(72, 17)]],
		[&"ore_tunnels", &"east", [Vector2i(82, 24), Vector2i(87, 21)]],
		[&"blade_vault", &"up", [Vector2i(10, 20), Vector2i(10, 17), Vector2i(7, 14), Vector2i(10, 11), Vector2i(7, 8), Vector2i(9, 5)]],
		[&"crystal_gallery", &"west", [Vector2i(48, 26), Vector2i(51, 22)]],
	]
	for climb in climbs:
		await manager.change_room(climb[0], climb[1])
		var steps: Array = climb[2]
		for i in steps.size() - 1:
			var from: Vector2i = steps[i]
			var to: Vector2i = steps[i + 1]
			_player.place_at(Vector2(from.x * 16 + 8, from.y * 16), 1)
			await _ticks(3)
			_input.play(_hop_bot(Vector2(to.x * 16 + 8, to.y * 16)))
			var goal := func() -> bool: return _player.is_on_floor() and absf(_player.global_position.y - to.y * 16) < 2.0 and absf(_player.global_position.x - to.x * 16 - 8) < 70.0
			await _until(goal, 160)
			_check(goal.call(), "%s: с %s не допрыгнуть до %s, Рэй в %s" % [climb[0], from, to, _player.global_position / 16.0])


# --- Помощники --------------------------------------------------------------

## Записать удержанный блок и вызвать Эхо, которое его повторит.
func _raise_dome() -> void:
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, B, t, 6, 150)
		_button(f, R, t, 160, 2))
	await _ticks(175)
	_press(E)
	await _ticks(24)


func _hit_player() -> HitInfo.Result:
	var hit := HitInfo.new()
	hit.attack = HACK
	hit.damage = HACK.damage
	hit.attacker = _player
	hit.facing = 1
	return _player.combat.hurtbox.receive(hit)


## Монах проснулся, но сам не нападает.
func _calm_monk() -> IronMonk:
	var monk := await _spawn(MONK, 100) as IronMonk
	monk.wake()
	monk._cooldown_left = 10000
	return monk


func _strike(monk: IronMonk, button: InputFrame.Btn) -> void:
	_player.place_at(monk.global_position + Vector2(-34, 0), 1)
	_press(button)


## Парирует размахи, прыгает через волны, уходит от кристаллов, срывает ковку.
func _monk_bot(manager: RoomManager, monk: IronMonk) -> Callable:
	_bot_ticks = 0
	var monk_id := monk.get_instance_id()
	return func(t: int, f: InputFrame) -> void:
		var target := instance_from_id(monk_id) as IronMonk
		if target == null or manager.state.has_flag(MONK_FLAG):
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
		for node in target.get_parent().get_children():
			if node is FallingCrystal:
				var gap := _player.global_position.x - (node as FallingCrystal).global_position.x
				if absf(gap) < 24.0:
					f.move_x = 1 if gap >= 0.0 else -1
					return
		if target.is_reforging():
			if absf(offset) > 34.0:
				f.move_x = toward
			elif t % 40 == 0:
				f.pressed |= H
			return
		match target.state:
			Enemy.State.ATTACK:
				if _player.movement.facing != toward:
					f.move_x = toward
				var runner := target.runner
				if runner.attack == target.leap: # уйти из-под прыжка
					f.move_x = -toward if absf(offset) < 70.0 else 0
					return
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


func _find(type: GDScript) -> Node:
	for node in _stage.get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			return node
	return null


## Прыжок с места к точке: сначала вверх, над целью — к ней.
func _hop_bot(goal: Vector2) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		var offset := goal.x - _player.global_position.x
		if absf(offset) > 6.0:
			f.move_x = 1 if offset > 0.0 else -1
		_button(f, J, t % 50, 4, 34)


func _leave(manager: RoomManager, from: StringName, to: StringName, limit: int = 2000) -> void:
	await _until(func() -> bool: return manager.current_data.id != from, limit)
	_check(manager.current_data.id == to, "%s -> %s: бот застрял в %s" % [from, manager.current_data.id, _player.global_position])
	_input.play(func(_t: int, _f: InputFrame) -> void: pass)
	await _until(func() -> bool: return not manager.is_changing(), 200)


func _run_right() -> Callable:
	return func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		_button(f, J, t % 45, 0, 30)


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


func _spawn(scene: PackedScene, x: float, y: float = 0.0) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	enemy.position = Vector2(_player.global_position.x + x, y)
	_stage.add_child(enemy)
	await _ticks(3)
	return enemy


func _press(button: InputFrame.Btn) -> void:
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, button, t, 0, 2))


func _until(condition: Callable, limit: int) -> void:
	for i in limit:
		if condition.call():
			return
		await get_tree().physics_frame


func _any_exit(manager: RoomManager, room_id: StringName) -> StringName:
	for link in manager.world.connections:
		if link.room_a == room_id:
			return link.exit_a
		if link.room_b == room_id:
			return link.exit_b
	return &""
