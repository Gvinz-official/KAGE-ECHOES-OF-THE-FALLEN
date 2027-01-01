extends TestSuite
## Блок 8, часть 3: Город без солнца — «Разлом души», враги, комнаты, Красная вдова.

const R := InputFrame.Btn.RECORD
const E := InputFrame.Btn.ECHO
const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const B := InputFrame.Btn.BLOCK
const SOUL := &"soul_break"
const CLING := &"wall_cling"
const LAMPLIGHTER := preload("res://scenes/enemies/lamplighter.tscn")
const SHADE := preload("res://scenes/enemies/roof_shade.tscn")
const WIDOW := preload("res://scenes/enemies/red_widow.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const WIDOW_FLAG := &"widow_hall/RedWidow"

var _bot_ticks: int = 0


# --- Разлом души ------------------------------------------------------------

func test_soul_break_needs_ability_and_energy() -> void:
	for case: Array in [[false, 100.0, false], [true, 10.0, false], [true, 100.0, true]]:
		await _setup_stage()
		_player.echo.can_soul_break = case[0]
		await _spawn(DUMMY, 30)
		_press(L)
		await _ticks(3)
		_player.echo.energy = case[1]
		_player.echo._on_echo_hit(null, HitInfo.Result.HIT)
		await _ticks(9)
		var bursts := _stage.get_children().filter(func(node: Node) -> bool: return node is SoulBurst).size()
		_check((bursts == 1) == case[2], "способность %s, энергия %.0f: волн %d" % [case[0], case[1], bursts])
		_stage.free()
		_stage = null


func test_cracked_wall_breaks_only_together() -> void:
	var manager := await _setup_game()
	for has_soul: bool in [false, true]:
		if has_soul:
			manager.state.unlock_ability(SOUL)
		await manager.change_room(&"watchtower", &"low")
		var wall := manager.current_room.get_node("Objects/HallWall") as CrackedWall
		var spot := wall.global_position + Vector2(-34, 64)
		_player.place_at(spot, 1)
		_player.echo.energy = 100.0
		for i in 3:
			_press(L)
			await _ticks(30)
		_check(not manager.state.has_flag(&"wall_tower"), "стену расколол один Рэй")
		await _ticks(60) # запись начинается только в покое
		await _record_attack()
		await _ticks(60)
		_player.global_position = spot
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, E, t, 0, 2)
			_button(f, L, t, 30, 2)
			_button(f, L, t, 60, 2))
		await _ticks(130)
		_check(manager.state.has_flag(&"wall_tower") == has_soul, "способность %s, стена расколота: %s" % [has_soul, manager.state.has_flag(&"wall_tower")])
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"watchtower", &"widow_hall", 400)


## Треснувшие стены есть и в старых местах: за каждой находка.
func test_old_walls_hide_finds() -> void:
	var manager := await _setup_game()
	for place: Array in [[&"old_well", &"wall_well"], [&"bell_temple", &"wall_temple"], [&"whisper_hall", &"wall_whisper"]]:
		for is_broken: bool in [false, true]:
			if is_broken:
				manager.state.set_flag(place[1])
			await manager.change_room(place[0], _any_exit(manager, place[0]))
			var wall := manager.current_room.get_node("Objects/SealedWall") as Node2D
			var before := manager.state.shards
			_player.place_at(wall.global_position + Vector2(-34, 64), 1)
			_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
			await _ticks(90)
			_check((manager.state.shards > before) == is_broken, "%s: стена %s, Рэй в %s" % [place[0], is_broken, _player.global_position])


# --- Враги ------------------------------------------------------------------

func test_lantern_burns_but_can_be_cut() -> void:
	for cuts: bool in [false, true]:
		await _setup_stage()
		var enemy := await _spawn(LAMPLIGHTER, 150)
		await _until(func() -> bool: return _find(FireLantern) != null, 300)
		var lantern := _find(FireLantern) as FireLantern
		_check(lantern != null, "фонарщик не бросил фонарь")
		if lantern == null:
			return
		enemy._cooldown_left = 10000
		if cuts:
			await _until(func() -> bool: return not is_instance_valid(lantern) or lantern.global_position.distance_to(_player.global_position + Vector2(0, -18)) < 50.0, 200)
			_press(L)
			await _ticks(12)
			_check(not is_instance_valid(lantern) and _player.health.current == 100, "клинок не погасил фонарь, здоровье %d" % _player.health.current)
		else:
			_player.global_position.x -= 60.0
			await _until(func() -> bool: return is_instance_valid(lantern) and lantern.is_burning, 200)
			_check(is_instance_valid(lantern) and lantern.is_burning, "огонь не разлился")
			_check(_player.health.current == 100, "огонь достал издалека")
			_player.global_position.x = lantern.global_position.x
			await _ticks(40)
			_check(_player.health.current < 100, "огонь не жжёт")
			await _ticks(200)
			_check(not is_instance_valid(lantern), "огонь не погас")
		_stage.free()
		_stage = null


func test_shade_waits_above_and_drops() -> void:
	await _setup_stage()
	var shade := await _spawn(SHADE, 120, -90) as RoofShade
	await _ticks(60)
	_check(shade.is_perched and absf(shade.global_position.y + 90.0) < 1.0, "тень упала раньше времени")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1 if _player.global_position.x < shade.global_position.x - 6.0 else 0)
	await _until(func() -> bool: return _player.health.current < 100, 200)
	_check(not shade.is_perched, "тень не упала")
	_check(_player.health.current == 84, "падение: здоровье %d" % _player.health.current)
	await _ticks(90)
	_check(shade.is_on_floor(), "тень висит в воздухе")


func test_running_past_the_shade_is_safe() -> void:
	await _setup_stage()
	var shade := await _spawn(SHADE, 120, -90) as RoofShade
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _until(func() -> bool: return not shade.is_perched, 200)
	await _ticks(20)
	_check(_player.health.current == 100, "от падения нельзя убежать")


# --- Красная вдова ----------------------------------------------------------

func test_cutting_both_spools_drops_the_widow() -> void:
	await _setup_stage()
	var widow := await _aloft_widow()
	widow._cooldown_left = 10000
	_check(widow.global_position.y < -100.0, "вдова не поднялась: %.0f" % widow.global_position.y)
	_check(widow.spools.size() == 2, "катушек %d" % widow.spools.size())
	_cut(widow.spools[0])
	await _ticks(WidowSpool.REWIND_TICKS + 5)
	_check(widow.is_aloft and not widow.spools[0].is_cut(), "нить не намоталась заново")
	_cut(widow.spools[0])
	await _ticks(100)
	_cut(widow.spools[1])
	await _ticks(60)
	_check(not widow.is_aloft and widow.is_fallen and widow.is_on_floor(), "вдова не упала")
	for i in 3:
		_player.place_at(widow.global_position + Vector2(-34, 0), 1)
		_press(L)
		await _ticks(20)
	_check(widow.state == Enemy.State.STAGGER, "удары подняли её раньше срока")


func test_widow_does_not_hang_forever() -> void:
	await _setup_stage()
	var widow := await _aloft_widow()
	_player.combat.grant_invulnerability(2000)
	await _until(func() -> bool: return not widow.is_aloft, 900)
	await _ticks(90)
	_check(not widow.is_aloft and widow.is_on_floor(), "вдова осталась под потолком")
	_check(_find(WidowSpool) == null, "катушки остались")


func test_threads_warn_before_they_fall() -> void:
	await _setup_stage()
	var widow := await _aloft_widow()
	await _until(func() -> bool: return _find(ThreadStrike) != null, 300)
	var strike := _find(ThreadStrike) as ThreadStrike
	_check(strike != null, "нити не падают")
	if strike == null:
		return
	widow._cooldown_left = 10000
	_check(absf(strike.global_position.x - _player.global_position.x) < 2.0, "нить не целится в Рэя")
	await _ticks(40)
	_check(_player.health.current == 100, "нить ударила без предупреждения")
	await _ticks(16)
	_check(_player.health.current < 100, "нить не ударила стоящего")


func test_widow_second_phase() -> void:
	await _setup_stage()
	var widow := await _spawn(WIDOW, 120) as RedWidow
	widow.wake()
	widow.health.damage(widow.health.maximum / 2 - 1)
	_player.place_at(widow.global_position + Vector2(-34, 0), 1)
	_press(L)
	await _ticks(14)
	_check(widow.phase == 2 and widow.is_roaring, "вторая фаза не началась")
	_player.combat.grant_invulnerability(600)
	await _until(func() -> bool: return widow.is_aloft, 300)
	await _until(func() -> bool: return _find(ThreadStrike) != null, 300)
	var count := _stage.get_children().filter(func(node: Node) -> bool: return node is ThreadStrike).size()
	_check(count == 3, "нитей: %d" % count)


## Бой обязан быть честным: одни кнопки, без Эхо и без улучшений.
func test_bot_beats_widow_without_echo() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"widow_hall", &"west")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _until(func() -> bool: return _player.global_position.x > 15 * 16, 200)
	var widow := manager.current_room.get_node("Enemies/RedWidow") as RedWidow
	_check(widow.is_awake, "вдова не проснулась")
	_input.play(_widow_bot(manager, widow))
	await _until(func() -> bool: return manager.state.has_flag(WIDOW_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против вдовы: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(WIDOW_FLAG), "бот проиграл, у вдовы осталось %s" % (str(widow.health.current) if is_instance_valid(widow) else "0"))
	await _ticks(40)
	_check((manager.current_room.get_node("Objects/GateEast") as Gate).is_open(), "решётка закрыта после победы")


# --- Комнаты ----------------------------------------------------------------

func test_city_opens_after_the_master() -> void:
	var manager := await _setup_game()
	manager.state.set_flag(&"silence_court/BlindMaster")
	for memory in manager.world.memories: # сцены ставят игру на паузу
		manager.state.set_flag(memory.flag)
	await manager.change_room(&"silence_court", &"west")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"silence_court", &"city_gate", 700)
	_input.play(_run_right())
	await _leave(manager, &"city_gate", &"lantern_street", 1200)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		_button(f, J, t % 45, 0, 30))
	await _until(func() -> bool: return manager.current_data.id != &"lantern_street", 1500)
	_check(manager.current_data.id == &"canals", "без хватки улица должна вести в канал, Рэй в %s %s" % [manager.current_data.id, _player.global_position])


## Поверху: улица -> крыши -> башня.
func test_street_leads_to_rooftops() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(CLING)
	manager.state.unlock_ability(&"shadow_dash")
	await manager.change_room(&"lantern_street", &"east")
	var path: Array[Vector2i] = [Vector2i(84, 34), Vector2i(92, 31)]
	_input.play(_path_bot(path))
	await _until(func() -> bool: return _player.is_on_floor() and _player.global_position.y <= 31 * 16 + 1, 900)
	_check(_player.global_position.y <= 31 * 16 + 1, "не залезть на навес: %s" % _player.global_position)
	# С верхнего навеса обычного прыжка должно хватать до выхода на крыши.
	_player.place_at(Vector2(104 * 16, 6 * 16), 1)
	await _ticks(3)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, J, t % 60, 0, 30))
	await _leave(manager, &"lantern_street", &"rooftops", 200)


## Каждый прыжок между соседними ярусами: стоя внизу, Рэй достаёт до следующего.
func test_city_climbs_are_possible() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(CLING)
	manager.state.unlock_ability(&"shadow_dash")
	var climbs: Array[Array] = [
		[&"lantern_street", &"east", [Vector2i(81, 21), Vector2i(88, 18), Vector2i(95, 15), Vector2i(88, 12), Vector2i(96, 9), Vector2i(103, 6)]],
		[&"rooftops", &"down", [Vector2i(20, 25), Vector2i(21, 22), Vector2i(26, 20)]],
		[&"rooftops", &"down", [Vector2i(30, 20), Vector2i(26, 16), Vector2i(30, 12), Vector2i(31, 8)]],
		[&"rooftops", &"down", [Vector2i(70, 12), Vector2i(66, 9), Vector2i(69, 5)]],
		[&"city_gate", &"west", [Vector2i(22, 20), Vector2i(26, 16), Vector2i(41, 14), Vector2i(50, 11), Vector2i(55, 8)]],
		[&"lantern_street", &"west", [Vector2i(22, 38), Vector2i(24, 34), Vector2i(30, 30), Vector2i(41, 30), Vector2i(46, 27), Vector2i(55, 26), Vector2i(61, 24), Vector2i(62, 20), Vector2i(54, 20)]],
		[&"canals", &"up", [Vector2i(60, 26), Vector2i(67, 22), Vector2i(75, 19), Vector2i(82, 16)]],
		[&"rooftops", &"down", [Vector2i(38, 25), Vector2i(40, 21), Vector2i(40, 18), Vector2i(46, 16)]],
		[&"rooftops", &"down", [Vector2i(58, 25), Vector2i(60, 21), Vector2i(60, 17), Vector2i(60, 14), Vector2i(66, 12)]],
		[&"rooftops", &"down", [Vector2i(80, 25), Vector2i(80, 21), Vector2i(80, 17), Vector2i(86, 17)]],
		[&"watchtower", &"low", [Vector2i(25, 68), Vector2i(25, 65), Vector2i(18, 62), Vector2i(25, 59), Vector2i(32, 56), Vector2i(25, 53), Vector2i(18, 50), Vector2i(25, 47), Vector2i(32, 44), Vector2i(25, 41), Vector2i(18, 38), Vector2i(25, 35), Vector2i(32, 32)]],
		[&"watchtower", &"low", [Vector2i(32, 32), Vector2i(25, 29), Vector2i(18, 26), Vector2i(25, 23), Vector2i(32, 20), Vector2i(25, 17), Vector2i(18, 14), Vector2i(12, 10)]],
		[&"canals", &"east", [Vector2i(89, 26), Vector2i(89, 23), Vector2i(96, 20), Vector2i(91, 17), Vector2i(96, 14), Vector2i(94, 11), Vector2i(97, 8), Vector2i(93, 5)]],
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


func test_street_and_canals_meet_the_tower_and_temple() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"canals", &"up")
	_player.place_at(Vector2(10.6 * 16, 26 * 16), -1)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _ticks(90)
	_check(manager.current_data.id == &"canals", "дверь в храм открыта без рычага")
	_player.place_at(Vector2(10.4 * 16, 26 * 16), -1)
	_press(L)
	await _ticks(20)
	_check(manager.state.has_flag(&"temple_shortcut"), "рычаг не сработал")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = -1)
	await _leave(manager, &"canals", &"bell_temple", 400)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"bell_temple", &"canals", 400)
	manager.state.set_flag(&"wall_canals")
	await manager.change_room(&"canals", &"east")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"canals", &"shadow_theatre", 400)
	await manager.change_room(&"lantern_street", &"east")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"lantern_street", &"watchtower", 400)
	await manager.change_room(&"rooftops", &"east")
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_x = 1)
	await _leave(manager, &"rooftops", &"watchtower", 400)


func test_tower_shrine_teaches_soul_break() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"watchtower", &"low")
	_player.place_at((manager.current_room.get_node("Objects/SoulShrine") as Node2D).global_position, 1)
	await _ticks(5)
	_check(manager.state.has_ability(SOUL) and _player.echo.can_soul_break, "алтарь не дал Разлом")


# --- Помощники --------------------------------------------------------------

func _any_exit(manager: RoomManager, room_id: StringName) -> StringName:
	for link in manager.world.connections:
		if link.room_a == room_id:
			return link.exit_a
		if link.room_b == room_id:
			return link.exit_b
	return &""


func _find(type: GDScript) -> Node:
	for node in _stage.get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			return node
	return null


func _aloft_widow() -> RedWidow:
	var widow := await _spawn(WIDOW, 100) as RedWidow
	widow.wake()
	widow._step = 3
	widow._cooldown_left = 0
	await _until(func() -> bool: return widow.is_aloft, 60)
	await _ticks(38)
	return widow


func _cut(spool: WidowSpool) -> void:
	spool.handler.call(null)


## Одна запись: лёгкий удар через полсекунды.
func _record_attack() -> void:
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		_button(f, L, t, 34, 2)
		_button(f, L, t, 64, 2)
		_button(f, R, t, 90, 2))
	await _ticks(110)


## Прыжок с места к точке: сначала вверх, над целью — к ней.
func _hop_bot(goal: Vector2) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		var offset := goal.x - _player.global_position.x
		if absf(offset) > 6.0:
			f.move_x = 1 if offset > 0.0 else -1
		_button(f, J, t % 50, 4, 34)


func _path_bot(path: Array[Vector2i]) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		var goal := path[-1]
		for point in path:
			if _player.global_position.y > point.y * 16 + 2.0:
				goal = point
				break
		var offset := goal.x * 16.0 - _player.global_position.x
		if absf(offset) > 5.0:
			f.move_x = 1 if offset > 0.0 else -1
		_button(f, J, t % 40, 0, 30)


## Парирует веер, отбивается от игл, рубит катушки, добивает упавшую.
func _widow_bot(manager: RoomManager, widow: RedWidow) -> Callable:
	_bot_ticks = 0
	var widow_id := widow.get_instance_id()
	return func(t: int, f: InputFrame) -> void:
		var target := instance_from_id(widow_id) as RedWidow
		if target == null or manager.state.has_flag(WIDOW_FLAG):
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
					f.pressed |= B if gap.length() < 30.0 and t % 14 == 0 else 0
					return
			elif node is ThreadStrike and (node as ThreadStrike)._runner.phase != AttackRunner.Phase.RECOVERY:
				var gap := _player.global_position.x - (node as Node2D).global_position.x
				if absf(gap) < 25.0:
					f.move_x = 1 if gap >= 0.0 else -1
					return
		if target.is_aloft:
			_bot_cuts_spools(target, t, f)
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
				if target._stun_left < 26:
					return # замах не успеет до того, как она встанет
				if absf(offset) > 34.0:
					f.move_x = toward
				else:
					f.pressed |= [L, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0][t % 12]
			_:
				if absf(offset) > 60.0:
					f.move_x = toward


func _bot_cuts_spools(target: RedWidow, t: int, f: InputFrame) -> void:
	var best: WidowSpool = null
	for spool in target.spools:
		if not spool.is_cut() and (best == null or absf(spool.global_position.x - _player.global_position.x) < absf(best.global_position.x - _player.global_position.x)):
			best = spool
	if best == null:
		return
	var way := best.global_position.x - _player.global_position.x
	if absf(way) > 30.0 or way * _player.movement.facing < 0.0:
		f.move_x = 1 if way > 0.0 else -1
	elif t % 10 == 0:
		f.pressed |= L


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
