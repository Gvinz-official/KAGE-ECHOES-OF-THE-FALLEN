extends RegionSuite
## Блок 11, сборка 0.32: море и его имена, порт живых, Хаяо, чай Михару, канабо.

const T := 16
const N := "quest_names/"
const SEA_FLAG := &"drowning_deck/Umibozu"
const HUNTER_FLAG := &"night_pier/Hayao"
const NIGHT := &"asagiri/night"


func _enter(room: StringName, exit: StringName, flags: Array = [], with_enemies: bool = false) -> RoomManager:
	var manager := await _setup_game(with_enemies)
	_skip_memories(manager)
	_learn_all(manager)
	for flag: String in flags:
		manager.state.set_flag(StringName(flag))
	await manager.change_room(room, exit)
	_idle()
	await _ticks(10)
	return manager


## За море уходят после первой части: все способности уже есть.
func _learn_all(manager: RoomManager) -> void:
	for ability: StringName in [&"shadow_dash", &"wall_cling", &"phantom_guard", &"shadow_step", &"soul_break", &"deep_breath"]:
		manager.state.unlock_ability(ability)


## Встать туда, где разговор начинается сам, и дослушать его.
func _hear(manager: RoomManager, zone: String, flag: StringName) -> void:
	_player.place_at((manager.current_room.get_node("Objects/" + zone) as Node2D).global_position, 1)
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 120)
	_check(screen.data != null, "%s: разговор не начался" % zone)
	await _read(screen)
	await _ticks(3)
	_check(manager.state.has_flag(flag), "%s: нет флага %s" % [zone, flag])


# --- Имена моря -------------------------------------------------------------

func test_names_open_the_sea() -> void:
	var manager := await _enter(&"ferry_pier", &"east", ["part_one/done", "quest_alive/done"])
	var door := manager.current_room.get_node("Objects/SeaDoor") as FlagDoor
	_check(door.visible and _get_npc(manager, "Mask").is_here(), "море открыто заранее или Маски нет")
	await _talk(manager, "Ferryman")
	_check(manager.state.has_flag(N + "started"), "паромщик не попросил имён")
	for place: Array in [[&"sunken_market", &"west", "NameKosuke", "kosuke"], [&"net_loft", &"up", "NameFumi", "fumi"], [&"drowned_hold", &"east", "NameBrothers", "brothers"]]:
		await manager.change_room(place[0], place[1])
		await _ticks(5)
		await _hear(manager, place[2], StringName(N + place[3]))
	await manager.change_room(&"ferry_pier", &"down")
	await _ticks(5)
	await _talk(manager, "Ferryman")
	_check(manager.state.has_flag(N + "sail"), "паромщик не повёз")
	_check(not _get_npc(manager, "Ferryman").is_here() and not _get_npc(manager, "Mask").is_here(), "они остались на пристани")
	_player.place_at(Vector2(5 * T, 17 * T - 1), -1)
	await _ticks(30)
	_walk(-1)
	await _leave(manager, &"ferry_pier", &"storm_deck", 200)


## Без задания таблички молчат: игрок не должен гадать, что это было.
func test_tablets_are_silent_before_the_quest() -> void:
	var manager := await _enter(&"net_loft", &"up")
	_player.place_at((manager.current_room.get_node("Objects/NameFumi") as Node2D).global_position, 1)
	await _ticks(60)
	_check(_get_dialogue_screen().data == null and not manager.state.has_flag(N + "fumi"), "табличка заговорила сама")


func test_last_name_opens_the_bulkhead() -> void:
	var manager := await _enter(&"wreck_belly", &"up", [N + "started", N + "sail"])
	await _hear(manager, "NameGen", N + "gen")
	await manager.change_room(&"eye_of_storm", &"down")
	await _ticks(5)
	_check((manager.current_room.get_node("Objects/Bulkhead") as FlagDoor).visible, "дверь открыта заранее")
	await _talk(manager, "Mask")
	_check(manager.state.has_flag(N + "fifth"), "Маска не назвала имени")
	await _ticks(30)
	_player.place_at(Vector2(61 * T, 18 * T - 1), 1)
	_walk(1)
	await _leave(manager, &"eye_of_storm", &"drowning_deck", 240)


func _sea_bot(sea: Umibozu) -> Callable:
	var goal := {"point": Vector2.ZERO, "at": 0}
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(sea) or sea.state == Enemy.State.DEAD or _avoid_hazards(sea, f):
			return
		var me := _player.global_position
		if sea.is_open():
			_reach_face(sea, t, f, goal)
			return
		if me.y > 24 * T + 6: # упал в пролом — выбраться
			f.move_x = 1 if me.x > 32 * T else -1
			f.held |= J if t % 26 < 22 else 0
			f.pressed |= J if t % 26 == 0 else 0
			return
		for node in sea.get_parent().get_children():
			if node is SeaHands and absf((node as SeaHands).global_position.x - me.x) < 34.0:
				f.move_x = _away_from_hole(sea, me.x, -1 if (node as SeaHands).global_position.x > me.x else 1)
				return
		var gap := sea.global_position.x - me.x
		var side := signi(int(gap)) if absf(gap) > 1.0 else 1
		if sea.step == Umibozu.Step.STRIKE:
			if sea.runner.attack == sea.sweep:
				if sea.runner.phase == AttackRunner.Phase.ACTIVE and absf(gap) < 105.0:
					f.held |= J
					f.pressed |= J if _player.is_on_floor() else 0
			elif sea.runner.attack == sea.palm and absf(gap) < 80.0:
				f.move_x = _away_from_hole(sea, me.x, -side if absf(me.x - 520.0) < 380.0 else signi(int(520.0 - me.x)))
		elif sea.is_lying() and (sea.phase == 1 or absf(gap) < 190.0):
			if absf(gap) > 46.0 or _player.movement.facing != side:
				f.move_x = side
				_leap(f)
			elif t % 34 < 2:
				f.pressed |= L if (t / 34) % 5 < 3 else H


## У пролома отступают от края, а не в воду.
func _away_from_hole(sea: Umibozu, x: float, side: int) -> int:
	if sea.phase == 2 and x > sea.hole.x - 60.0 and x < sea.hole.y + 60.0:
		return -1 if x < (sea.hole.x + sea.hole.y) * 0.5 else 1
	return side


## Прыжок через пролом в палубе.
func _leap(f: InputFrame) -> void:
	var x := _player.global_position.x + f.move_x * 10.0
	var over := x > 26 * T and x < 38 * T
	if over and _player.is_on_floor():
		var sea := get_tree().get_first_node_in_group(SeaWater.GROUP) as SeaWater
		if sea != null and (_stage.find_children("*", "DeckBreak", true, false)[0] as DeckBreak).is_open:
			f.pressed |= J
	if over:
		f.held |= J
		if _player.velocity.y > 40.0 and _player.movement._air_jump_ready:
			f.pressed |= J


func _reach_face(sea: Umibozu, t: int, f: InputFrame, goal: Dictionary) -> void:
	var me := _player.global_position
	if sea.can_name() and _player.is_on_floor():
		f.move_y = -1 if t % 16 < 3 else 0
		return
	if sea.called < Umibozu.LOW_NAMES:
		f.move_x = signi(int(sea.face.x - me.x))
		_leap(f)
		return
	var is_left := sea.face.x < 520.0
	var yards: Array[Vector2] = [Vector2(20, 21), Vector2(14.5, 18), Vector2(20, 15), Vector2(14.5, 12)]
	if not is_left:
		yards = [Vector2(44, 21), Vector2(49.5, 18), Vector2(44, 15), Vector2(49.5, 12)]
	if _player.is_on_floor():
		goal.at = t
		for yard in yards:
			if yard.y * T < me.y - 6.0:
				goal.point = yard * T
				break
	var offset: float = goal.point.x - me.x
	if absf(offset) > 8.0:
		f.move_x = signi(int(offset))
	if absf(offset) > 110.0:
		_leap(f)
		return
	var part: int = t - goal.at
	if _player.is_on_floor() and t % 12 == 0:
		f.pressed |= J
		f.held |= J
	if part > 0:
		f.held |= J
		if part == 24:
			f.held &= ~J
		elif part == 25:
			f.pressed |= J


func test_sea_stays_behind_the_deck() -> void:
	var manager := await _enter(&"drowning_deck", &"west", [N + "fifth"], true)
	var room := manager.current_room
	var visual := room.get_node("Enemies/Umibozu/Visual") as UmibozuVisual
	await _ticks(2)
	_check(visual._wave.get_parent() == room, "волна не в комнате")
	_check(visual._wave.get_index() < room.get_node("Tiles").get_index(), "волна рисуется поверх палубы")
	_check(visual._wave.get_index() > room.get_node("Background").get_index(), "волна спряталась за небом")


func test_bot_names_the_sea() -> void:
	var manager := await _enter(&"drowning_deck", &"west", [N + "fifth"], true)
	var sea := manager.current_room.get_node("Enemies/Umibozu") as Umibozu
	_player.place_at(Vector2(12 * T, 24 * T - 1), 1)
	await _ticks(10)
	_check(sea.is_awake, "море не проснулось")
	_input.play(_sea_bot(sea))
	await _until(func() -> bool: return manager.state.has_flag(SEA_FLAG) or _player.health.current == 0, 60 * 300)
	print("      бот против моря: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(SEA_FLAG), "море не названо, имён %d" % (sea.called if is_instance_valid(sea) else -1))
	await _ticks(120)
	var title := _stage.find_children("*", "RoomTitle", true, false)[0] as RoomTitle
	_check(title.text == "Море названо", "надпись: %s" % title.text)
	await _hear(manager, "Dawn", N + "done")
	_walk(1)
	await _leave(manager, &"drowning_deck", &"morning_pier", 400)


func test_sea_cannot_be_killed() -> void:
	var manager := await _enter(&"drowning_deck", &"west", [N + "fifth"], true)
	var sea := manager.current_room.get_node("Enemies/Umibozu") as Umibozu
	_player.place_at(Vector2(12 * T, 24 * T - 1), 1)
	_player.combat.grant_invulnerability(20000)
	await _ticks(10)
	await _until(sea.is_lying, 600)
	for i in 40:
		_hit_enemy(sea, "heavy")
	_check(sea.is_open() and sea.health.current == sea.get_shell_floor(), "покров не сбит: %d" % sea.health.current)
	var before := sea.health.current
	_check(_hit_enemy(sea, "heavy") == HitInfo.Result.IGNORED, "лицо можно рубить")
	await _until(func() -> bool: return not sea.is_open(), Umibozu.OPEN_TICKS + 10)
	_check(sea.called == 0 and sea.health.current > before, "покров не вернулся")
	_check((_stage.find_children("*", "LessonGuide", true, false)[0] as LessonGuide).TEXTS.has(&"name"), "подсказки нет")


# --- Порт живых -------------------------------------------------------------

func test_everyone_in_the_port_speaks() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	for flags: Array in [[], ["asagiri/arrived"], ["asagiri/crane", "asagiri/table"], ["quest_rice/started"], [String(NIGHT)], [String(HUNTER_FLAG)], ["asagiri/done"], ["quest_rice/done"], ["asagiri/stay"]]:
		for flag: String in flags:
			manager.state.set_flag(StringName(flag))
		for id: StringName in [&"morning_pier", &"fish_market", &"tea_house", &"hill_road"]:
			await manager.change_room(id, _any_exit(manager, id))
			for npc in manager.current_room.find_children("*", "Npc", true, false):
				if (npc as Npc).is_here() and not (npc as Npc).dialogues.is_empty():
					_check((npc as Npc).get_dialogue() != null, "%s/%s молчит при %s" % [id, npc.name, flags])


func test_night_empties_the_port() -> void:
	var manager := await _enter(&"fish_market", &"west")
	_check(_get_npc(manager, "Kiku").is_here(), "Кику нет днём")
	manager.state.set_flag(NIGHT)
	_check(not _get_npc(manager, "Kiku").is_here() and not _get_npc(manager, "Trader").is_here(), "ночью на рынке люди")
	manager.state.set_flag(HUNTER_FLAG)
	_check(_get_npc(manager, "Kiku").is_here(), "утром Кику не вернулась")


func test_crane_flies_to_the_dojo() -> void:
	var manager := await _enter(&"fish_market", &"west")
	await _talk(manager, "Kiku")
	await manager.change_room(&"dojo_hall", &"east")
	await _ticks(5)
	_check((manager.current_room.get_node("Decor/Cranes") as CanvasItem).visible, "журавлика в додзё нет")


func test_taste_of_rice() -> void:
	var manager := await _enter(&"tea_house", &"west")
	var maximum := _player.health.maximum
	await _talk(manager, "Miharu")
	for place: Array in [[&"granary", "RiceBag"], [&"sunken_market", "SaltJar"], [&"market_street", "TeaTin"]]:
		await manager.change_room(place[0], _any_exit(manager, place[0]))
		_player.place_at((manager.current_room.get_node("Objects/" + place[1]) as Node2D).global_position, 1)
		await _ticks(10)
	await manager.change_room(&"tea_house", &"west")
	await _ticks(5)
	_check(not _player.has_tea, "чай раньше времени")
	await _talk(manager, "Miharu")
	_check(manager.state.has_flag(&"quest_rice/done"), "Михару не заварила чай")
	_check(_player.health.maximum == maximum + 20, "здоровье %d вместо %d" % [_player.health.maximum, maximum + 20])
	_check(_player.has_tea, "чая с собой нет")
	# Чай лечит один раз, пока Рэй не дойдёт до святилища.
	_player.health.restore()
	_player.health.damage(_player.health.maximum - 20)
	await _ticks(2)
	_check(_player.health.current == 20 + Player.TEA_HEAL, "чай не помог: %d" % _player.health.current)
	_player.health.damage(_player.health.current - 10)
	await _ticks(2)
	_check(_player.health.current == 10, "чай помог дважды")
	_player.refill()
	_player.health.damage(1)
	await _ticks(2)
	_check(_player.health.current == 9 + Player.TEA_HEAL, "святилище не вернуло чай")


## Удар, который убивает, чай не отменяет.
func test_tea_does_not_save_from_death() -> void:
	await _enter(&"tea_house", &"west", ["quest_rice/done"])
	_player.health.damage(_player.health.current)
	await _ticks(2)
	_check(_player.health.current == 0, "чай воскресил Рэя")


func test_letter_finds_jiro() -> void:
	var manager := await _enter(&"fish_market", &"west", ["quest_letter/started", "quest_letter/lamp", "quest_letter/done"])
	await _talk(manager, "Jiro")
	await manager.change_room(&"ferry_pier", &"east")
	var shards := manager.state.shards
	await _talk(manager, "Tami")
	_check(QuestData.find(&"letter").is_done(manager.state) and manager.state.shards == shards + 40, "ответ не дошёл")


# --- Человек, который ждал палача --------------------------------------------

func test_waiter_drops_his_sword() -> void:
	var manager := await _enter(&"hill_road", &"west")
	_check(not (manager.current_room.get_node("Objects/Kanabo") as WeaponStand).is_given(), "канабо выдано заранее")
	await _talk(manager, "Avenger")
	await _talk(manager, "Avenger", 1)
	_check(not manager.state.has_flag(&"quest_waiter/knelt"), "промолчал, а меч уже на земле")
	await _talk(manager, "Avenger", 0)
	_check(manager.state.has_flag(&"quest_waiter/knelt") and not _get_npc(manager, "Avenger").is_here(), "Рэй не положил меч")
	var trial := manager.current_room.get_node("Objects/Trial") as StillTrial
	_player.place_at(trial.global_position + Vector2(0, -1), 1)
	_idle()
	await _ticks(200)
	_check(trial.held > 150, "время не идёт: %d" % trial.held)
	_press(L)
	await _ticks(3)
	_check(trial.held < 5, "удар не прервал ожидание")
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, StillTrial.STILL_TICKS + 120)
	await _read(screen)
	_check(manager.state.has_flag(&"quest_waiter/done"), "старик не опустил меч")
	await _ticks(5)
	_check(_get_npc(manager, "AvengerRest").is_here() and not trial.visible, "старик не сел у могилы")
	_player.place_at((manager.current_room.get_node("Objects/Kanabo") as Node2D).global_position, 1)
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t > 5 and t < 9 else 0)
	await _ticks(30)
	_check(manager.state.weapons.has(&"kanabo"), "канабо не взять")


func test_kanabo_breaks_shields() -> void:
	await _setup_stage()
	_player.combat.combo.weapon = WeaponData.find(&"kanabo")
	var guard := await _spawn(load("res://scenes/enemies/fallen_guardian.tscn"), 60) as FallenGuardian
	var heavy := _player.combat.combo.weapon.get_attack(&"heavy")
	_check(heavy.breaks_guard and not _player.combat.combo.weapon.get_attack(&"light_1").breaks_guard, "щит ломает не тот удар")
	guard.facing = -1
	guard.state = Enemy.State.CHASE
	guard.is_awake = true
	for attack: AttackData in [load("res://resources/attacks/katana/heavy.tres"), heavy]:
		var hit := HitInfo.new()
		hit.attack = attack
		hit.damage = attack.damage
		hit.attacker = _player
		hit.facing = 1
		var result := guard.hurtbox.receive(hit)
		_check((result == HitInfo.Result.HIT) == attack.breaks_guard, "щит против %s: %d" % [attack.resource_path, result])


# --- Хаяо -------------------------------------------------------------------

## Бежит вправо, прыгает с самого края крыши, у стены цепляется и прыгает выше.
func _roof_bot() -> Callable:
	var press := {"at": -100}
	return func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		var space := _player.get_world_2d().direct_space_state
		var chest := _player.global_position + Vector2(0.0, -8.0)
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(chest, chest + Vector2(24.0, 0.0), 1))
		var edge := chest + Vector2(12.0, 0.0)
		var ground := space.intersect_ray(PhysicsRayQueryParameters2D.create(edge, edge + Vector2(0.0, 26.0), 3))
		var can_jump := _player.is_on_floor() and (ground.is_empty() or not wall.is_empty())
		can_jump = can_jump or _player.movement.is_clinging() or (_player.velocity.y > 30.0 and _player.movement._air_jump_ready)
		if can_jump and t - press.at > 10:
			press.at = t
			f.pressed |= J
		if t - press.at < 22:
			f.held |= J


func test_roof_chase_ends_on_the_pier() -> void:
	var manager := await _enter(&"roof_lane", &"down", [String(NIGHT)])
	var hunter := manager.current_room.get_node("Objects/Hunter") as RoofHunter
	_input.play(_roof_bot())
	await _until(func() -> bool: return is_instance_valid(hunter) and hunter.is_chasing, 400)
	_check(is_instance_valid(hunter) and hunter.is_chasing, "погоня не началась")
	await _until(func() -> bool: return manager.state.has_flag(RoofHunter.REACHED) or _player.health.current == 0, 3000)
	print("      погоня: здоровье %d из %d" % [_player.health.current, _player.health.maximum])
	_check(manager.state.has_flag(RoofHunter.REACHED), "Рэй застрял: %s" % (_player.global_position / 16.0))
	await _leave(manager, &"roof_lane", &"night_pier", 600)


func test_hunter_catches_those_who_wait() -> void:
	var manager := await _enter(&"roof_lane", &"down", [String(NIGHT)])
	var health := _player.health.current
	_player.place_at(Vector2(28 * T, 14 * T - 1), 1)
	await _ticks(400)
	_check(_player.health.current < health or manager.current_data.id != &"roof_lane", "охотник не ударил стоящего")
	_check((manager.current_room.get_node("Objects/Hunter") as RoofHunter).is_chasing, "погони нет")


func _hayao_bot(boss: Hayao, is_parrying: bool = true) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss):
			return
		var me := _player.global_position
		var gap := boss.global_position.x - me.x
		var side := signi(int(gap)) if absf(gap) > 1.0 else 1
		for node in boss.get_parent().get_children():
			if node is VoiceOrb and (node as Node2D).global_position.distance_to(me + Vector2(0, -20)) < 90.0:
				if _player.movement.facing != side:
					f.move_x = side
				f.held |= B
				f.pressed |= B if (node as Node2D).global_position.distance_to(me + Vector2(0, -20)) < 40.0 and t % 6 == 0 else 0
				return
		var runner := boss.runner
		if boss.state == Enemy.State.ATTACK and runner.attack != boss.knives and runner.phase != AttackRunner.Phase.RECOVERY:
			if not is_parrying:
				if runner.phase == AttackRunner.Phase.STARTUP and runner.attack.startup - runner.phase_tick < 5:
					f.pressed |= InputFrame.Btn.DODGE
				f.move_x = side
				return
			if _player.movement.facing != side:
				f.move_x = side
			if runner.attack == boss.leap and runner.phase == AttackRunner.Phase.ACTIVE:
				var is_near := absf(gap) < 60.0 and boss.velocity.y > 0.0 and boss.global_position.y > me.y - 46.0
				f.held |= B if is_near else 0
				f.pressed |= B if is_near and t % 9 == 0 else 0
			elif absf(gap) < 170.0:
				_parry(runner, f)
			return
		if boss.is_disarmed_now() or boss.is_kneeling:
			return
		if absf(gap) > 50.0 or _player.movement.facing != side:
			f.move_x = side
		elif t % 34 < 2:
			f.pressed |= L if (t / 34) % 5 < 3 else H


func _meet_hayao(flags: Array = []) -> RoomManager:
	var manager := await _enter(&"night_pier", &"up", [String(NIGHT), "asagiri/met"] + flags, true)
	_player.place_at(Vector2(24 * T, 19 * T - 1), 1)
	await _ticks(10)
	return manager


func test_bot_disarms_hayao() -> void:
	var manager := await _meet_hayao()
	var boss := manager.current_room.get_node("Enemies/Hayao") as Hayao
	_check(boss.is_awake, "Хаяо не проснулся")
	_input.play(_hayao_bot(boss))
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null or _player.health.current == 0, 60 * 240)
	print("      бот против Хаяо: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(_player.health.current > 0 and screen.data != null, "бот проиграл, хватка %d" % (boss.health.current if is_instance_valid(boss) else -1))
	_idle()
	await _read(screen)
	await _until(func() -> bool: return manager.state.has_flag(HUNTER_FLAG), 200)
	_check(manager.state.has_flag(HUNTER_FLAG), "победа не засчитана")
	await _ticks(30)
	_check(_get_npc(manager, "HayaoRest").is_here(), "Хаяо исчез с пирса")
	await _talk(manager, "HayaoRest")
	_player.place_at(Vector2(4 * T, 19 * T - 1), -1)
	_walk(-1)
	await _leave(manager, &"night_pier", &"hill_road", 300)
	_walk(-1)
	await _ticks(90)
	_check(_player.global_position.x < 80 * T, "ворота на холм закрыты")


## Одними ударами его не взять: он живой, и Рэй не режет.
func test_hits_alone_do_not_finish_hayao() -> void:
	var manager := await _meet_hayao()
	var boss := manager.current_room.get_node("Enemies/Hayao") as Hayao
	for i in 200:
		_hit_enemy(boss, "heavy" if i % 2 == 0 else "light_1")
	_check(boss.is_armed() and boss.health.current >= boss.health.maximum / 2, "меч выбит ударами: %d" % boss.health.current)
	boss.lose_grip()
	_check(not boss.is_armed() or boss.is_disarmed_now(), "парирование не выбило меч")


# --- Комнаты ----------------------------------------------------------------

func test_sea_and_port_climbs_are_possible() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	_learn_all(manager)
	for flag: String in [N + "sail", N + "fifth", "sea/deck", "asagiri/met", String(NIGHT), "asagiri/arrived"]:
		manager.state.set_flag(StringName(flag))
	await _check_climbs(manager, [
		[&"mast_forest", &"west", true, [Vector2i(17, 55), Vector2i(10, 51), Vector2i(17, 47), Vector2i(24, 44), Vector2i(14, 41), Vector2i(10, 37), Vector2i(5, 33), Vector2i(13, 31), Vector2i(22, 28)]],
		[&"mast_forest", &"east", true, [Vector2i(44, 21), Vector2i(37, 18), Vector2i(42, 15), Vector2i(47, 11)]],
		[&"storm_deck", &"west", true, [Vector2i(20, 17), Vector2i(12, 13), Vector2i(18, 9)]],
		[&"eye_of_storm", &"west", true, [Vector2i(9, 18), Vector2i(14, 14), Vector2i(20, 10)]],
		[&"eye_of_storm", &"east", true, [Vector2i(44, 18), Vector2i(48, 14), Vector2i(54, 10), Vector2i(47, 6)]],
		[&"fish_market", &"west", true, [Vector2i(14, 23), Vector2i(18, 19), Vector2i(24, 15), Vector2i(30, 11), Vector2i(22, 7)]],
		[&"tea_house", &"east", true, [Vector2i(42, 19), Vector2i(46, 15), Vector2i(54, 11), Vector2i(48, 8)]],
		[&"hill_road", &"west", true, [Vector2i(56, 22), Vector2i(62, 23), Vector2i(68, 19), Vector2i(62, 15), Vector2i(50, 18)]],
		[&"hill_road", &"west", true, [Vector2i(46, 22), Vector2i(50, 18), Vector2i(42, 14), Vector2i(50, 10)]],
		[&"night_pier", &"west", true, [Vector2i(4, 19), Vector2i(7, 16), Vector2i(13, 13), Vector2i(8, 10), Vector2i(13, 7)]],
	])
	# С верхней доски прыжок ведёт прямо в выход наверх: потолка над пирсом нет.
	_player.place_at(_find_edge(Vector2i(13, 7), Vector2i(8, 5)), 1)
	await _ticks(3)
	_input.play(_hop_bot(Vector2(8 * 16 + 8, 5 * 16), true))
	await _until(func() -> bool: return manager.current_data.id != &"night_pier", 240)
	_idle()
	_check(manager.current_data.id != &"night_pier", "с пирса не уйти наверх, Рэй в %s" % (_player.global_position / 16.0))
