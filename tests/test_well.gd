extends RegionSuite
## Блок 11, сборка 0.35: Колодец имён, «Та ночь», Писарь Содзю и Тысяча.

const T := 16
const W := "well/"
const N := "night/"
const TH := "thousand/"
const MET := "quest_smith/met"
const YUKARI := &"well_mouth/YukariOpen"
const LAST := &"well_bottom/LastExecutioner"
const SCRIBE := &"well_yard/Scribe"
const DRAGON := &"scroll_sky/Thousand"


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


func _object(manager: RoomManager, object_name: String) -> Node:
	return manager.current_room.get_node("Objects/" + object_name)


func _hear(manager: RoomManager, x: float, floor_row: int) -> void:
	_player.place_at(Vector2(x * T, floor_row * T - 1), 1)
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 120)
	_check(screen.data != null, "%s: разговор не начался" % manager.current_data.id)
	await _read(screen)
	await _ticks(3)


## Общий бот дуэлей: уходит от строк и волн, парирует, бьёт в ответ.
func _duel_bot(boss: Boss, reach: float = 40.0) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss) or _avoid_lines(boss, f) or _avoid_hazards(boss, f):
			return
		var gap := boss.global_position.x - _player.global_position.x
		var side := 1 if gap >= 0.0 else -1
		var master := boss as Executioner
		if master != null and (master.is_guarding() or boss.state == Enemy.State.STAGGER):
			if absf(gap) > 38.0 or _player.movement.facing != side:
				f.move_x = side
			elif master.is_guarding() and t % 34 == 0:
				f.pressed |= H
			elif t % 6 == 0 and not master.is_guarding():
				f.pressed |= [L, 0, H, 0][t / 6 % 4]
			return
		if master != null and boss.state == Enemy.State.ATTACK:
			if boss.runner.attack == master.slam: # целится туда, где Рэй был: уйти в сторону
				if boss.runner.phase != AttackRunner.Phase.RECOVERY and absf(gap) < 70.0:
					f.move_x = -side
				return
			if boss.runner.attack in [master.guard, master.dash, master.hop]:
				return
		if boss.state == Enemy.State.ATTACK and boss.runner.is_running() and boss.runner.phase != AttackRunner.Phase.RECOVERY and absf(gap) < 130.0 \
				and boss.runner.attack.hitbox.size.x > 0.0:
			if _player.movement.facing != side:
				f.move_x = side
			_parry(boss.runner, f)
			return
		if absf(gap) > reach or _player.movement.facing != side:
			f.move_x = side
		elif master != null:
			f.pressed |= L if t % 16 == 0 else 0
		elif t % 34 < 2:
			f.pressed |= L if (t / 34) % 5 < 3 else H


## Лежачую строку перепрыгнуть, от столбца отойти.
func _avoid_lines(boss: Boss, f: InputFrame) -> bool:
	for node in boss.get_parent().get_children():
		var line := node as InkLine
		if line == null or not line._runner.is_running() or line._runner.phase == AttackRunner.Phase.RECOVERY:
			continue
		var zone := line.attack.hitbox
		if zone.size.x > zone.size.y:
			var left := line.attack.startup - line._runner.phase_tick if line._runner.phase == AttackRunner.Phase.STARTUP else 0
			if left < 14:
				f.held |= J
				f.pressed |= J if _player.is_on_floor() and left > 6 else 0
				return true
		elif absf(_player.global_position.x - line.global_position.x) < 24.0:
			f.move_x = 1 if _player.global_position.x >= line.global_position.x else -1
			return true
	return false


# --- Колодец --------------------------------------------------------------------

func test_well_opens_when_the_inn_is_empty() -> void:
	for is_open: bool in [false, true]:
		var manager := await _enter(&"paper_inn", &"west", ["paper/left"] if is_open else [])
		_player.place_at(Vector2(54 * T, 16 * T - 1), 1)
		_walk(1)
		await _ticks(90)
		_check((manager.current_data.id == &"well_mouth") == is_open, "дорога в Колодец: %s" % manager.current_data.id)
		_clear_stage()


func test_bot_wins_the_lesson_without_masks() -> void:
	var manager := await _enter(&"well_mouth", &"west", [W + "met"], true)
	_player.place_at(Vector2(27 * T, 19 * T - 1), 1)
	await _ticks(10)
	var boss := manager.current_room.get_node("Enemies/YukariOpen") as MaskDuelist
	_check(boss.is_awake, "Юкари не вышла")
	_input.play(_duel_bot(boss))
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null or _player.health.current == 0, 60 * 200)
	print("      бот против Юкари: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(_player.health.current > 0, "бот проиграл, осталось %d" % boss.health.current)
	_idle()
	await _read(screen)
	await _until(func() -> bool: return manager.state.has_flag(YUKARI), 300)
	_check(manager.state.has_flag(YUKARI), "урок не засчитан")


func _shade(manager: RoomManager, shade_name: String) -> NameShade:
	return manager.current_room.get_node("Enemies/" + shade_name) as NameShade


## Мимо ниши — имя запомнено; без способности оно не помогает; с ней тень уходит навсегда.
func test_named_shade_bows_and_never_returns() -> void:
	var manager := await _enter(&"name_rings", &"west", [], true)
	_player.place_at((_object(manager, "NicheIsamu") as Node2D).global_position + Vector2(0, -1), 1)
	await _ticks(5)
	_check(manager.state.has_flag(NameShade.get_known_flag(&"isamu")), "имя не запомнено")
	_player.combat.grant_invulnerability(6000)
	for can_call: bool in [false, true]:
		if can_call:
			manager.state.unlock_ability(NameShade.VOICE)
		var shade := _shade(manager, "ShadeIsamu")
		_player.place_at(shade.global_position + Vector2(-60, -1), 1)
		_idle()
		await _ticks(3)
		_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t > 2 and t < 6 else 0)
		await _ticks(8)
		_check(shade.is_bowing == can_call, "тень поклонилась: %s" % shade.is_bowing)
	await _ticks(NameShade.BOW_TICKS + 5)
	_check(manager.current_room.get_node_or_null("Enemies/ShadeIsamu") == null, "тень не ушла")
	await manager.change_room(&"voices_hall", &"west")
	await manager.change_room(&"name_rings", &"east")
	await _ticks(3)
	_check(manager.current_room.get_node_or_null("Enemies/ShadeIsamu") == null, "тень вернулась")


## У каждой тени есть ниша, и стоит она раньше или рядом.
func test_every_shade_has_a_niche() -> void:
	var niches := {}
	var shades := {}
	for room: String in ["name_rings", "voices_hall", "name_stair"]:
		var scene := (load("res://scenes/rooms/well/%s.tscn" % room) as PackedScene).instantiate()
		for node in scene.get_node("Objects").get_children():
			if node is NameNiche:
				niches[node.id] = node.word
		for node in scene.get_node("Enemies").get_children():
			if node is NameShade:
				shades[node.id] = node.word
				_check(niches.get(node.id) == node.word, "%s: имя узнают слишком поздно" % node.word)
		scene.free()
	_check(shades.size() == 8 and niches.size() == 8, "теней %d, ниш %d" % [shades.size(), niches.size()])


func test_altar_gives_the_voice() -> void:
	var manager := await _enter(&"name_rings", &"west")
	_player.place_at((_object(manager, "Shrine") as Node2D).global_position + Vector2(0, -1), 1)
	await _ticks(10)
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 3 else 0)
	await _until(func() -> bool: return manager.state.has_ability(NameShade.VOICE), 200)
	_check(manager.state.has_ability(NameShade.VOICE), "способность не получена")


func test_well_climbs_are_possible() -> void:
	var manager := await _enter(&"name_rings", &"west")
	await _check_climbs(manager, [
		[&"name_rings", &"east", true, [Vector2i(30, 52), Vector2i(24, 47), Vector2i(13, 42), Vector2i(21, 38), Vector2i(30, 34), Vector2i(24, 30), Vector2i(15, 26), Vector2i(22, 22), Vector2i(31, 18), Vector2i(24, 14), Vector2i(12, 10)]],
		[&"voices_hall", &"west", true, [Vector2i(37, 25), Vector2i(25, 20), Vector2i(15, 16), Vector2i(6, 12)]],
		[&"name_stair", &"east", true, [Vector2i(54, 31), Vector2i(48, 28), Vector2i(40, 25), Vector2i(34, 22), Vector2i(27, 19), Vector2i(20, 16), Vector2i(13, 13), Vector2i(6, 10)]],
	])


## Бежит по ярусам вниз: к дыре в полу, потом к следующей.
func _tower_bot(_t: int, f: InputFrame) -> void:
	var y := _player.global_position.y
	var index := int(floorf((y / T - 7.4) / 10.0))
	var goal := (36.5 if index % 2 == 0 else 7.0) * T
	if y > 112 * T:
		goal = 60.0 * T
	f.move_x = 1 if _player.global_position.x < goal - 4.0 else -1 if _player.global_position.x > goal + 4.0 else 0
	var space := _player.get_world_2d().direct_space_state
	var chest := _player.global_position + Vector2(0.0, -8.0)
	var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(chest, chest + Vector2(f.move_x * 26.0, 0.0), 1))
	if not wall.is_empty() and _player.is_on_floor() and absf(wall.position.x - goal) > 40.0:
		f.pressed |= J
		f.held |= J
	if _player.velocity.y < 0.0:
		f.held |= J


func test_runner_escapes_the_falling_tower() -> void:
	var manager := await _enter(&"falling_tower", &"west", [], true)
	var fall := _object(manager, "Fall") as TowerFall
	_input.play(_tower_bot)
	var gap := [999.0]
	await _until(func() -> bool:
		var now := manager.current_room.get_node_or_null("Objects/Fall") as TowerFall # после выхода его уже нет
		if now != null and now.is_falling and now._tick > TowerFall.WAKE_TICKS:
			gap[0] = minf(gap[0], _player.global_position.y - now.front)
		return manager.state.has_flag(&"falling_tower/escaped") or manager.is_changing(), 60 * 90)
	print("      обвал: за %d тиков, " % (fall._tick if is_instance_valid(fall) else 0))
	print("      обвал: ближе всего был в %.0f px" % gap[0])
	_check(manager.state.has_flag(&"falling_tower/escaped"), "бот не убежал, Рэй в %s" % (_player.global_position / 16.0))


func test_tower_catches_the_one_who_waits() -> void:
	var manager := await _enter(&"falling_tower", &"west")
	_player.place_at(Vector2(20 * T, 22 * T - 1), 1)
	await _until(func() -> bool: return manager.is_changing(), 900)
	_check(manager.is_changing(), "обвал не догнал стоящего")
	await _until(func() -> bool: return not manager.is_changing(), 300)
	_check(manager.current_data.id == &"falling_tower" and _player.global_position.y < 14 * T and _player.health.current > 0, "после обвала Рэй в %s" % (_player.global_position / 16.0))


func test_bot_beats_the_last_executioner() -> void:
	var manager := await _enter(&"well_bottom", &"west", [], true)
	_player.place_at(Vector2(24 * T, 19 * T - 1), 1)
	await _ticks(10)
	var boss := manager.current_room.get_node("Enemies/LastExecutioner") as LastExecutioner
	_check(boss.is_awake, "Палач не проснулся")
	_input.play(_duel_bot(boss))
	await _until(func() -> bool: return manager.state.has_flag(LAST) or _player.health.current == 0, 60 * 300)
	print("      бот против Последнего Палача: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(LAST), "бот проиграл, осталось %d" % (boss.health.current if is_instance_valid(boss) else -1))


## Рэя стойка ловит, а Эхо Палач не помнит: его удар ранит, и сильнее обычного.
func test_executioner_does_not_see_echo() -> void:
	await _setup_stage()
	var boss := await _spawn(load("res://scenes/enemies/last_executioner.tscn"), 60.0) as LastExecutioner
	boss.wake()
	await _ticks(100)
	var echo := (load("res://scenes/echo/echo.tscn") as PackedScene).instantiate() as Echo
	for is_echo: bool in [false, true]:
		boss.runner.start(boss.guard, -1)
		boss.state = Enemy.State.ATTACK
		await _until(func() -> bool: return boss.is_guarding(), 60)
		var hit := HitInfo.new()
		hit.attack = load("res://resources/attacks/katana/light_1.tres")
		hit.damage = 20
		hit.facing = 1
		hit.attacker = echo if is_echo else _player
		var before := boss.health.current
		boss._receive_hit(hit)
		_check((boss.health.current < before) == is_echo, "Эхо: %s, урон %d" % [is_echo, before - boss.health.current])
	echo.free()


# --- Та ночь ---------------------------------------------------------------------

func test_sword_stays_in_its_sheath() -> void:
	var manager := await _enter(&"festival_gate", &"west")
	_check(_player.disguise != null, "Рэй без маски палача")
	for button: InputFrame.Btn in [L, H, B]:
		_press(button)
		await _ticks(4)
		_check(_player.combat.state == PlayerCombat.State.FREE, "кнопка %d сработала на празднике" % button)
		_idle()
		await _ticks(4)
	await manager.change_room(&"ink_mirror", &"west")
	await _ticks(6)
	_check(_player.disguise == null, "маска осталась на Рэе")
	_press(L)
	await _ticks(3)
	_check(_player.combat.state != PlayerCombat.State.FREE, "удары не вернулись")


func test_last_evening_is_walked_to_the_end() -> void:
	var manager := await _enter(&"ink_mirror", &"west", [String(LAST)])
	await _talk(manager, "Scribe")
	_check(manager.state.has_flag(StringName(N + "arrived")), "ночь не началась")
	await manager.change_room(&"festival_street", &"west")
	await _ticks(4)
	await _talk(manager, "LastDoor")
	_check(not manager.state.has_flag(StringName(N + "street")), "дверь открыли раньше времени")
	await manager.change_room(&"festival_gate", &"west")
	await _ticks(4)
	await _talk(manager, "Headman")
	await manager.change_room(&"festival_street", &"west")
	await _ticks(4)
	for person: String in ["Miller", "OldMan", "Girl", "Tami", "LastDoor"]:
		await _talk(manager, person)
	_check(manager.state.has_flag(StringName(N + "street")), "в дверь не постучали")
	_player.place_at(Vector2(113 * T, 19 * T - 1), 1)
	_walk(1)
	await _leave(manager, &"festival_street", &"last_house", 200)


## Любая кнопка отодвигает конец. Ничего не нажимать — пощадить.
func test_mercy_is_doing_nothing() -> void:
	var manager := await _enter(&"last_house", &"west", [N + "street"])
	var trial := _object(manager, "Mercy") as MercyTrial
	_player.place_at(Vector2(24 * T, 15 * T - 1), 1)
	_idle()
	await _ticks(200)
	_check(trial.step == MercyTrial.Step.RAISED and trial.held > 150, "меч не занесён")
	_press(L)
	await _ticks(3)
	_check(trial.held <= 24 and trial.refusals > 0, "удар не отодвинул конец: %d" % trial.held)
	_check(_player.combat.state == PlayerCombat.State.FREE, "удар состоялся")
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, MercyTrial.STILL_TICKS + 600)
	_check(manager.state.has_flag(StringName(N + "mercy")), "пощады не было")
	await _read(screen)
	await _ticks(4)
	_check(manager.state.has_flag(StringName(N + "after")), "дверь во двор закрыта")
	_walk(1)
	await _leave(manager, &"last_house", &"well_yard", 300)


# --- Писарь ----------------------------------------------------------------------

func _meet_scribe() -> ScribeBoss:
	var manager := await _enter(&"well_yard", &"west", [N + "scribe"], true)
	_player.place_at(Vector2(26 * T, 21 * T - 1), 1)
	await _ticks(10)
	return manager.current_room.get_node("Enemies/Scribe") as ScribeBoss


func test_bot_takes_the_brush_away() -> void:
	var boss := await _meet_scribe()
	_check(boss.is_awake, "Писарь не заметил Рэя")
	_input.play(_duel_bot(boss, 46.0))
	var screen := _get_dialogue_screen()
	var most := [0]
	await _until(func() -> bool:
		most[0] = maxi(most[0], boss.unlocked)
		return screen.data != null or _player.health.current == 0, 60 * 300)
	print("      бот против Писаря: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(_player.health.current > 0, "бот проиграл, осталось %d" % boss.health.current)
	_check(most[0] == 3, "вычеркнул только %d" % most[0])
	_idle()
	await _read(screen)
	var manager := _stage.find_children("*", "RoomManager", true, false)[0] as RoomManager
	await _until(func() -> bool: return manager.state.has_flag(SCRIBE), 200)
	_check(manager.state.has_flag(SCRIBE) and _player.erased == 0, "бой не закончился")


## Вычеркнутое пропадает с экрана и молчит, а отбитая кисть его возвращает.
func test_parry_returns_what_was_struck_out() -> void:
	var boss := await _meet_scribe()
	_player.combat.grant_invulnerability(6000)
	boss.unlocked = 3
	for i in 3:
		boss._take()
	await _ticks(3)
	_check(_player.erased == 7, "вычеркнуто %d" % _player.erased)
	_player.echo.energy = _player.echo.stats.max_energy if "max_energy" in _player.echo.stats else _player.echo.energy
	_press(InputFrame.Btn.RECORD)
	await _ticks(3)
	_check(not _player.echo.is_recording(), "вычеркнутое Эхо записывает")
	var hit := HitInfo.new()
	hit.attack = boss.stroke
	boss._on_attack_connected(hit, HitInfo.Result.PARRIED)
	_idle()
	await _ticks(3)
	_check(not _player.is_erased(Player.Erased.ECHO) and _player.is_erased(Player.Erased.HEALTH), "кисть вернула не то: %d" % _player.erased)


# --- Тысяча ----------------------------------------------------------------------

func _meet_dragon(flags: Array = [MET]) -> Thousand:
	var manager := await _enter(&"scroll_sky", &"west", [TH + "start"] + flags, true)
	_player.place_at(Vector2(34 * T, 22 * T - 1), 1)
	await _ticks(10)
	return manager.current_room.get_node("Enemies/Thousand") as Thousand


func _dragon_bot(boss: Thousand) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss) or boss.is_over() or _avoid_lines(boss, f):
			return
		var gap := boss.global_position.x - _player.global_position.x
		var side := 1 if gap >= 0.0 else -1
		match boss.step:
			Thousand.Step.SWEEP:
				if gap * boss.facing < 0.0 and absf(gap) < 105.0:
					f.held |= J
					f.pressed |= J if _player.is_on_floor() or (_player.velocity.y > 20.0 and absf(gap) < 60.0) else 0
			Thousand.Step.AIM, Thousand.Step.DIVE:
				if boss.runner.attack == boss.sweep: # подальше от края, откуда он понесётся
					if absf(gap) < 200.0:
						f.move_x = -side
				elif boss._left <= Thousand.LOCK_TICKS + 4 or boss.step == Thousand.Step.DIVE:
					var away := _player.global_position.x - boss.get_target().x
					if absf(away) < 64.0:
						f.move_x = 1 if (away >= 0.0) == (_player.global_position.x < boss.ground.y - 90.0) else -1
			Thousand.Step.LIE:
				if absf(gap) > 46.0 or _player.movement.facing != side:
					f.move_x = side
				elif t % 30 < 2:
					f.pressed |= H if (t / 30) % 3 == 0 else L


func test_bot_tames_the_thousand() -> void:
	var boss := await _meet_dragon()
	_check(boss.is_awake, "дракон не проснулся")
	_input.play(_dragon_bot(boss))
	var manager := _stage.find_children("*", "RoomManager", true, false)[0] as RoomManager
	var phases := [0]
	await _until(func() -> bool:
		if is_instance_valid(boss):
			phases[0] = maxi(phases[0], boss.phase)
		return manager.state.has_flag(DRAGON) or _player.health.current == 0, 60 * 400)
	print("      бот против Тысячи: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(DRAGON), "бот проиграл, осталось %d, фаза %d" % [boss.health.current, phases[0]])
	_check(phases[0] == 3, "фаз %d" % phases[0])
	# Последняя строка: пять коротких разговоров, конец части, дорога домой.
	_idle()
	var screen := _get_dialogue_screen()
	for flag: String in ["shield", "brush", "look", "signed", "done"]:
		await _until(func() -> bool: return screen.data != null, 300)
		await _read(screen)
		await _ticks(2)
		_check(manager.state.has_flag(StringName(TH + flag)), "сцена «%s» не прошла" % flag)
	var titles := _stage.find_children("*", "EndingScreen", true, false)[0] as EndingScreen
	await _until(func() -> bool: return titles.ending != null, 60)
	_check(titles.ending != null, "титров нет")
	for i in 12:
		if titles.ending == null:
			break
		titles._time += 1.0 if titles._time > 0.0 else 0.0
		titles._advance()
		await get_tree().process_frame
	await _until(func() -> bool: return manager.current_data.id == &"dojo_hall", 300)
	_check(manager.current_data.id == &"dojo_hall" and manager.state.has_flag(&"part_two/done"), "Рэй не вернулся домой")


## Юкари в пасти: пока её держат, она не дерётся; отбили — дракон лежит открытым.
func test_dragon_lets_go_of_yukari() -> void:
	for is_saved: bool in [true, false]:
		var boss := await _meet_dragon()
		_player.combat.grant_invulnerability(6000)
		_idle()
		boss.health.damage(300)
		boss._next_phase()
		await _until(func() -> bool: return boss.is_holding, 600)
		_check(boss.is_holding and not boss.calls(boss.ally), "дракон не схватил Юкари")
		var before := boss.health.current
		if is_saved:
			while boss.is_holding:
				_hit_enemy(boss, "heavy")
				await _ticks(2)
			_check(boss.is_lying() and boss.health.current < before, "отбили, а дракон не открыт")
		else:
			await _until(func() -> bool: return not boss.is_holding, Thousand.HOLD_TICKS + 20)
			_check(boss.health.current > before - 60 and not boss.ally.is_taken, "дракон не вылечился: %d → %d" % [before, boss.health.current])
		_clear_stage()


func test_friends_take_turns_against_the_dragon() -> void:
	var boss := await _meet_dragon([])
	_player.combat.grant_invulnerability(6000)
	_idle()
	var manager := _stage.find_children("*", "RoomManager", true, false)[0] as RoomManager
	var seen := {}
	for i in 40:
		for friend: String in ["YukariAlly", "SmithAlly", "ORinAlly", "BardAlly"]:
			if (_object(manager, friend) as FriendAlly).is_here():
				seen[friend] = true
		await _ticks(40)
	_check(seen.has("YukariAlly") and seen.has("ORinAlly") and seen.has("BardAlly"), "друзей не хватает: %s" % [seen.keys()])
	_check(not seen.has("SmithAlly"), "пришёл Дзин, которого не спасли")


# --- Непозванные -------------------------------------------------------------------

func test_lost_spirits_wait_for_the_voice() -> void:
	var rooms := {&"market_street": &"west", &"bamboo_court": &"west", &"canals": &"west", &"ore_tunnels": &"east", &"monastery": &"west"}
	var manager := await _enter(&"market_street", &"west", ["quest_spirits/none"])
	for room: StringName in rooms:
		await manager.change_room(room, rooms[room])
		await _ticks(4)
		var spirit := _object(manager, "LostSpirit") as LostSpirit
		for can_call: bool in [false, true]:
			if can_call:
				manager.state.unlock_ability(NameShade.VOICE)
			else:
				manager.state.abilities.erase(NameShade.VOICE)
			_player.place_at(spirit.global_position + Vector2(-10, -1), 1)
			_idle()
			await _ticks(8)
			_check(_player.is_on_floor(), "%s: дух висит в воздухе" % room)
			_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 3 else 0)
			await _ticks(6)
			_check(manager.state.has_flag(StringName("%s/LostSpirit" % room)) == can_call, "%s: назван %s" % [room, not can_call])
	manager.state.set_flag(&"spirits/started")
	await manager.change_room(&"well_mouth", &"west")
	await _ticks(5)
	manager.state.set_flag(YUKARI)
	await _talk(manager, "StoneVoices")
	_check(manager.state.has_flag(&"spirits/done"), "задание не засчитано")


## Игру закрыли посреди финальной сцены: дракон на месте, но боя уже нет.
func test_dragon_waits_for_the_last_line() -> void:
	var manager := await _enter(&"scroll_sky", &"west", [DRAGON], true)
	var dragon := manager.current_room.get_node_or_null("Enemies/Thousand") as Thousand
	_check(dragon != null and dragon.is_over(), "дракон исчез посреди сцены")
	_check(not (_object(manager, "GateWest") as ArenaGate).is_closed, "бой начался снова")
	_clear_stage()
	manager = await _enter(&"scroll_sky", &"west", [DRAGON, "thousand/signed"], true)
	_check(manager.current_room.get_node_or_null("Enemies/Thousand") == null, "дописанный дракон вернулся")
