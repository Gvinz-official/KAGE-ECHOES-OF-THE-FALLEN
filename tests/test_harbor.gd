extends RegionSuite
## Блок 11, сборка 0.30: Гавань, плавание, Капитан, дуэль под дождём, железные когти.

const CAPTAIN := preload("res://scenes/enemies/drowned_captain.tscn")
const HARPOONER := preload("res://scenes/enemies/harpooner.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const CAPTAIN_FLAG := &"captain_deck/DrownedCaptain"
const RAIN_FLAG := &"rain_roofs/Mask"
const A := "quest_alive/"
const T := 16


## Бассейн под сценой: дна нет, поверхность на уровне пола.
func _pool(depth: float = 200.0) -> SeaWater:
	var sea := SeaWater.new()
	sea.position = Vector2(300, -8)
	sea.size = Vector2(300, depth)
	_stage.add_child(sea)
	return sea


func _finish_talk(screen: DialogueScreen) -> DialogueData:
	var dialogue := screen.data
	_check(dialogue != null, "разговор не начался")
	if dialogue == null:
		return null
	for i in dialogue.lines.size() * 2 + 2:
		if screen.data == null:
			break
		screen.advance()
		await get_tree().process_frame
		await get_tree().process_frame
	_check(screen.data == null and not get_tree().paused, "разговор не закрылся")
	await _ticks(2)
	return dialogue


# --- Плавание ---------------------------------------------------------------

func test_rei_floats_and_leaps() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"ferry_pier", &"east")
	_player.place_at(Vector2(24 * T, 18 * T), 1)
	_idle()
	await _ticks(120)
	var level := _player.global_position.y
	_check(_player.movement.is_swimming(), "Рэй не плывёт")
	_check(absf(level - (19 * T + 4 + MovementController.FLOAT_DEPTH)) < 4.0, "держится на %.0f" % level)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_y = 1)
	await _ticks(60)
	_check(_player.global_position.y < level + 8.0, "нырнул без дыхания глубины")
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = 1
		_button(f, InputFrame.Btn.JUMP, t, 60, 26))
	await _until(func() -> bool: return _player.global_position.x > 35 * T and _player.is_on_floor(), 260)
	_check(_player.global_position.x > 34 * T and _player.global_position.y <= 19 * T + 1, "не выбрался из воды: %s" % (_player.global_position / 16.0))


func test_deep_breath_dives() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"deep_breath")
	await manager.change_room(&"drowned_hold", &"east")
	_player.place_at(Vector2(13 * T, 21 * T), 1)
	_input.play(func(_t: int, f: InputFrame) -> void: f.move_y = 1)
	await _ticks(160)
	_check(_player.movement.is_under_water() and _player.global_position.y > 30 * T, "не нырнул: %s" % (_player.global_position / 16.0))
	var deep := _player.global_position.y
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, InputFrame.Btn.JUMP, t % 20, 0, 10))
	await _ticks(100)
	_check(_player.global_position.y < deep - 60.0, "гребок не поднимает")


func test_fighting_in_water_works() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"ferry_pier", &"east")
	_player.place_at(Vector2(22 * T, 20 * T), 1)
	_idle()
	await _ticks(60)
	var used: Array[StringName] = []
	var on_swing := func(attack: AttackData, attacker: Node2D) -> void:
		if attacker == _player:
			used.append(attack.id)
	CombatEvents.attack_swung.connect(on_swing)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, L if t < 40 else H, t % 6, 0, 2))
	await _ticks(130)
	CombatEvents.attack_swung.disconnect(on_swing)
	_check(used.slice(0, 2) == [&"light_1", &"light_2"], "серия на воде: %s" % [used])
	_check(_player.combat.state == PlayerCombat.State.FREE or used.size() > 2, "Рэй застрял в ударе")


func test_echo_swims_too() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"ferry_pier", &"east")
	_player.place_at(Vector2(36 * T, 19 * T - 1), -1)
	_idle()
	await _ticks(20)
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, R, t, 1, 2)
		f.move_x = -1 if t in range(5, 70) else 0
		_button(f, R, t, 130, 2))
	await _ticks(140)
	_player.place_at(Vector2(36 * T, 19 * T - 1), -1)
	_press(E)
	await _ticks(100)
	var echo := _player.echo.echo
	_check(echo.is_present() and echo.movement.is_swimming(), "Эхо утонуло: %s, запись %s, Рэй %s" % [echo.global_position / 16.0, _player.echo.recording, _player.global_position])


func test_tide_rises_and_falls() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"sunken_market", &"west")
	var sea := manager.current_room.get_node("Objects/Tide") as SeaWater
	var raft := manager.current_room.get_node("Objects/RaftWest") as Raft
	var low := -INF
	var high := INF
	var raft_low := -INF
	var raft_high := INF
	for i in 2 * (SeaWater.HOLD_TICKS + SeaWater.MOVE_TICKS):
		await _ticks(1)
		low = maxf(low, sea.get_surface())
		high = minf(high, sea.get_surface())
		raft_low = maxf(raft_low, raft.global_position.y)
		raft_high = minf(raft_high, raft.global_position.y)
	_check(low - high > 120.0 and raft_low - raft_high > 100.0, "прилив %.0f, плот %.0f" % [low - high, raft_low - raft_high])


# --- Задания ----------------------------------------------------------------

func test_alive_quest() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	var state := manager.state
	var quest := QuestData.find(&"alive")
	await manager.change_room(&"ferry_pier", &"east")
	await _talk(manager, "Ferryman")
	_check(quest.get_progress(state) == 1, "задание не взято")
	await _talk(manager, "Ferryman")
	await manager.change_room(&"drowned_hold", &"east")
	_player.place_at(Vector2(34 * T, 36 * T - 1), 1)
	_idle()
	await _until(func() -> bool: return state.has_flag(A + "sandal"), 60)
	_check(quest.get_progress(state) == 2, "сандалия не взята")
	await manager.change_room(&"ferry_pier", &"east")
	await _talk(manager, "Ferryman")
	_check(quest.get_progress(state) == 3, "паромщик не рассказал о капитане")
	state.set_flag(CAPTAIN_FLAG)
	await _talk(manager, "Ferryman")
	_check(quest.is_done(state), "задание не закончено")
	await _talk(manager, "Ferryman")


## Капитана и сандалию можно найти раньше разговора.
func test_alive_quest_out_of_order() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	manager.state.set_flag(A + "sandal")
	manager.state.set_flag(CAPTAIN_FLAG)
	await manager.change_room(&"ferry_pier", &"east")
	await _talk(manager, "Ferryman")
	_check(QuestData.find(&"alive").is_done(manager.state), "паромщик не ответил")


func test_letter_quest() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	var state := manager.state
	await manager.change_room(&"ferry_pier", &"east")
	await _talk(manager, "Tami")
	await manager.change_room(&"lighthouse", &"west")
	_player.place_at(Vector2(25 * T, 9 * T - 1), 1)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, L, t, 20, 2))
	await _until(func() -> bool: return state.has_flag(&"quest_letter/lamp"), 90)
	_check(state.has_flag(&"quest_letter/lamp"), "маяк не зажёгся")
	await manager.change_room(&"ferry_pier", &"east")
	_check(not state.relics.has(RelicData.LETTER), "письмо выдано заранее")
	await _talk(manager, "Tami")
	_check(QuestData.find(&"letter").is_done(state), "О-Тами не дослушала")
	var stand := manager.current_room.get_node("Objects/UnsentLetter") as Node2D
	_player.place_at(stand.global_position + Vector2(0, -1), 1)
	_idle()
	await _ticks(10)
	_check(state.relics.has(RelicData.LETTER), "реликвии нет")


func test_everyone_in_the_harbor_speaks() -> void:
	var manager := await _setup_game()
	for flags: Array in [[], [A + "started", "quest_letter/started"], [A + "sandal", "quest_letter/lamp"], [A + "bell"],
			[CAPTAIN_FLAG], [A + "done", "quest_letter/done"]]:
		for flag: StringName in flags:
			manager.state.set_flag(flag)
		await manager.change_room(&"ferry_pier", &"east")
		for node in manager.current_room.find_children("*", "Area2D", true, false):
			var npc := node as Npc
			if npc != null and npc.is_here():
				_check(npc.get_dialogue() != null, "%s молчит при %s" % [npc.name, flags])


func test_letter_returns_energy() -> void:
	var left: Array[float] = []
	for worn: bool in [false, true]:
		await _setup_stage()
		if worn:
			_player.combat.relics.append(load("res://resources/relics/unsent_letter.tres"))
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, R, t, 1, 2)
			_button(f, L, t, 6, 2)
			_button(f, R, t, 40, 2)
			_button(f, E, t, 60, 2))
		await _ticks(64)
		await _until(func() -> bool: return not _player.echo.echo.is_present(), 200)
		await _ticks(2)
		left.append(_player.echo.energy)
		_clear_stage()
	_check(left[1] - left[0] > 8.0, "энергия без письма и с ним: %s" % [left])


# --- Капитан ----------------------------------------------------------------

func test_bell_calls_the_tide() -> void:
	for broken: bool in [false, true]:
		var manager := await _setup_game(true)
		await manager.change_room(&"captain_deck", &"east")
		_player.place_at(Vector2(60 * T, 16 * T - 1), -1)
		_idle()
		await _ticks(20)
		var captain := manager.current_room.get_node("Enemies/DrownedCaptain") as DrownedCaptain
		var sea := manager.current_room.get_node("Objects/Tide") as SeaWater
		_check(captain.is_awake, "Капитан спит")
		_player.combat.grant_invulnerability(4000)
		await _until(captain.is_ringing, 1500)
		_check(captain.is_ringing(), "колокола нет")
		if broken:
			_hit_enemy(captain, "heavy")
			_check(captain.state == Enemy.State.STAGGER, "звон не оборван")
			await _ticks(60)
			_check(not sea.is_called(), "море пришло и без колокола")
		else:
			await _until(sea.is_called, 120)
			await _ticks(120)
			_check(sea.is_called() and captain.is_afloat(), "прилива нет: %s, вода %.0f, Капитан %.0f, Рэй %s" % [sea.is_called(), sea.get_surface(), captain.global_position.y, _player.global_position])
			_check(_player.movement.is_swimming(), "Рэй стоит под водой")
			await _until(func() -> bool: return manager.current_room.find_children("*", "CharacterBody2D", true, false).any(func(n: Node) -> bool: return n is WaterSpout), 300)
			await _until(func() -> bool: return not sea.is_called(), 700)
			await _ticks(150)
			_check(captain.global_position.y > 15.5 * T, "Капитан повис в воздухе: %.1f" % (captain.global_position.y / T))
		_clear_stage()


func test_bell_hint() -> void:
	var manager := await _setup_game(true)
	var guide := _stage.find_children("*", "LessonGuide", true, false)[0] as LessonGuide
	await manager.change_room(&"captain_deck", &"east")
	_player.place_at(Vector2(60 * T, 16 * T - 1), -1)
	_idle()
	_player.combat.grant_invulnerability(4000)
	await _ticks(20)
	var captain := manager.current_room.get_node("Enemies/DrownedCaptain") as DrownedCaptain
	await _until(captain.is_ringing, 1500)
	_check(guide._choose() == &"bell", "подсказки про колокол нет: %s" % guide._choose())


func _bot(boss: Boss, breaks_bell: bool = true) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss):
			return
		var me := _player.global_position
		for node in boss.get_parent().get_children():
			var spout := node as WaterSpout
			if spout != null and absf(spout.global_position.x - me.x) < 34.0:
				f.move_x = -1 if spout.global_position.x > me.x else 1
				_button(f, InputFrame.Btn.DODGE, t % 40, 0, 2)
				return
		if _avoid_hazards(boss, f):
			return
		var gap := boss.global_position.x - me.x
		var side := signi(int(gap)) if absf(gap) > 1.0 else 1
		var runner := boss.runner
		var captain := boss as DrownedCaptain
		if captain != null and captain.is_ringing() and breaks_bell:
			if absf(gap) > 42.0 or _player.movement.facing != side:
				f.move_x = side
			elif t % 30 < 2:
				f.pressed |= H
			return
		var reach := 230.0 if captain != null and runner.attack == captain.throw else 130.0
		if boss.state == Enemy.State.ATTACK and absf(gap) < reach and runner.phase != AttackRunner.Phase.RECOVERY \
				and (captain == null or runner.attack != captain.spout):
			f.move_x = side if _player.movement.facing != side else 0
			_parry(runner, f)
			return
		if absf(gap) > 44.0 or _player.movement.facing != side:
			f.move_x = side
		elif t % 34 < 2:
			f.pressed |= L if (t / 34) % 5 < 3 or not breaks_bell else H


func test_bot_beats_captain() -> void:
	await _fight_captain(true)


## Кто не понял про колокол, тоже должен победить: прилив не приговор.
func test_bot_beats_captain_in_the_tide() -> void:
	await _fight_captain(false)


func _fight_captain(breaks_bell: bool) -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"captain_deck", &"east")
	_player.place_at(Vector2(68 * T, 16 * T - 1), -1)
	_idle()
	await _ticks(10)
	var boss := manager.current_room.get_node("Enemies/DrownedCaptain") as DrownedCaptain
	_check(boss.is_awake, "Капитан не проснулся")
	_input.play(_bot(boss, breaks_bell))
	await _until(func() -> bool: return manager.state.has_flag(CAPTAIN_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против Капитана: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(CAPTAIN_FLAG), "бот проиграл, осталось %s" % (str(boss.health.current) if is_instance_valid(boss) else "0"))


# --- Дуэль под дождём -------------------------------------------------------

func test_mask_catches_rei_by_the_hand() -> void:
	var manager := await _setup_game(true)
	manager.state.set_flag(&"rain/met")
	await manager.change_room(&"rain_roofs", &"down")
	_player.place_at(Vector2(30 * T, 14 * T - 1), 1)
	_idle()
	await _ticks(10)
	var mask := manager.current_room.get_node("Enemies/Mask") as RainMask
	_check(mask.is_awake, "Маска не проснулась")
	_input.play(_bot(mask))
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null or _player.health.current == 0, 60 * 240)
	print("      бот против Маски под дождём: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(_player.health.current > 0, "бот проиграл, осталось %d" % mask.health.current)
	_check(_player.movement.is_hanging, "Рэй не висит")
	_idle()
	await _finish_talk(screen)
	await _until(func() -> bool: return manager.state.has_flag(RAIN_FLAG) and _player.is_on_floor(), 300)
	var title := _stage.find_children("*", "RoomTitle", true, false)[0] as RoomTitle
	_check(title.text == "Дуэль окончена", "надпись: %s" % title.text)
	_check(manager.state.has_flag(RAIN_FLAG), "дуэль не засчитана")
	_check(_player.global_position.y > 28 * T, "Рэй не на нижней крыше: %s" % (_player.global_position / 16.0))
	_check(not _player.movement.is_hanging and _player.health.current > 0, "Рэй завис")
	# С нижней крыши есть выход.
	_player.place_at(Vector2(23 * T, 34 * T - 1), -1)
	_walk(-1)
	await _leave(manager, &"rain_roofs", &"rooftops", 300)
	await manager.change_room(&"rain_roofs", &"down")
	_check((manager.current_room.get_node("Objects/Roof") as RoofFall).step == RoofFall.Step.OPEN, "крыша снова цела")


## Крыша падает не позже, чем кончился бой, даже если Рэй стоит у дальнего края.
func test_roof_scene_works_from_any_place() -> void:
	for x: int in [26, 45, 72]:
		var manager := await _setup_game(true)
		manager.state.set_flag(&"rain/met")
		await manager.change_room(&"rain_roofs", &"down")
		_player.place_at(Vector2(x * T, 14 * T - 1), 1)
		_idle()
		await _ticks(10)
		var mask := manager.current_room.get_node("Enemies/Mask") as RainMask
		_player.combat.grant_invulnerability(3000)
		var screen := _get_dialogue_screen()
		for i in 120:
			if mask.is_listening:
				break
			_hit_enemy(mask, "heavy" if i % 2 else "light_2", -1)
			await _ticks(8)
		await _until(func() -> bool: return screen.data != null, 400)
		await _finish_talk(screen)
		await _until(func() -> bool: return manager.state.has_flag(RAIN_FLAG) and _player.is_on_floor(), 300)
		_check(manager.state.has_flag(RAIN_FLAG) and _player.global_position.y > 28 * T, "из %d: Рэй в %s" % [x, _player.global_position / 16.0])
		_clear_stage()


func test_rain_needs_the_first_duel() -> void:
	var manager := await _setup_game()
	for opened: bool in [false, true]:
		if opened:
			manager.state.set_flag(&"burnt_hill/Mask")
		await manager.change_room(&"rooftops", &"down")
		_player.place_at(Vector2(13 * T, 4 * T - 1), 1)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, InputFrame.Btn.JUMP, t, 5, 30))
		await _ticks(70)
		await _until(func() -> bool: return not manager.is_changing(), 200)
		_check((manager.current_data.id == &"rain_roofs") == opened, "путь под дождь: %s" % manager.current_data.id)


# --- Когти ------------------------------------------------------------------

func test_claws_make_wounds_bleed() -> void:
	await _setup_stage()
	_player.combat.equip(WeaponData.find(&"claws"), 0)
	var enemy := await _spawn(HARPOONER, 24)
	enemy.set_physics_process(true)
	_player.combat.grant_invulnerability(900)
	_press(L)
	await _ticks(12)
	var after := enemy.health.current
	_check(after < enemy.health.maximum, "когти не достали")
	await _ticks(120)
	_check(enemy.health.current < after and enemy.health.current > 0, "рана не кровоточит: %d -> %d" % [after, enemy.health.current])


func test_claws_strike_from_the_wall() -> void:
	for heavy: bool in [false, true]:
		var manager := await _setup_game()
		for ability: StringName in [&"shadow_dash", &"wall_cling"]:
			manager.state.unlock_ability(ability)
		manager.state.unlock_weapon(&"claws")
		manager.state.equip_weapon(&"claws")
		await manager.change_room(&"rain_roofs", &"down")
		_player.combat.equip(WeaponData.find(&"claws"), 0)
		_player.place_at(Vector2(3 * T + 8, 20 * T), -1)
		var used: Array[StringName] = []
		var on_swing := func(attack: AttackData, attacker: Node2D) -> void:
			if attacker == _player:
				used.append(attack.id)
		CombatEvents.attack_swung.connect(on_swing)
		_input.play(func(t: int, f: InputFrame) -> void:
			f.move_x = -1
			_button(f, H if heavy else L, t, 16, 2))
		await _ticks(26)
		CombatEvents.attack_swung.disconnect(on_swing)
		_check(used == ([&"wall_leap"] if heavy else [&"wall_cut"]), "со стены: %s" % [used])
		_check(_player.movement.facing == 1 or not heavy, "удар в стену")
		_check((_player.global_position.x > 4 * T) == heavy, "Рэй в %.1f" % (_player.global_position.x / T))
		_clear_stage()


# --- Комнаты ----------------------------------------------------------------

func test_harbor_climbs_are_possible() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"shadow_dash")
	manager.state.set_flag(&"burnt_hill/Mask")
	await _check_climbs(manager, [
		[&"harbor_gate", &"west", false, [Vector2i(22, 40), Vector2i(22, 36), Vector2i(29, 32), Vector2i(24, 28), Vector2i(17, 24), Vector2i(10, 20), Vector2i(17, 17), Vector2i(25, 14), Vector2i(31, 10), Vector2i(25, 8), Vector2i(18, 6), Vector2i(12, 4)]],
		[&"rooftops", &"down", false, [Vector2i(20, 25), Vector2i(20, 22), Vector2i(13, 18), Vector2i(19, 14), Vector2i(13, 10), Vector2i(19, 7), Vector2i(13, 4)]],
		[&"net_loft", &"west", false, [Vector2i(15, 19), Vector2i(15, 15), Vector2i(9, 12), Vector2i(15, 9), Vector2i(8, 5)]],
		[&"ship_graveyard", &"west", false, [Vector2i(27, 24), Vector2i(38, 24), Vector2i(43, 21), Vector2i(38, 17), Vector2i(43, 13), Vector2i(38, 9), Vector2i(43, 5)]],
		[&"lighthouse", &"west", false, [Vector2i(10, 25), Vector2i(10, 21), Vector2i(17, 17), Vector2i(10, 13), Vector2i(17, 10), Vector2i(24, 9)]],
		[&"rain_roofs", &"down", false, [Vector2i(6, 34), Vector2i(6, 30), Vector2i(12, 27), Vector2i(6, 23), Vector2i(12, 20), Vector2i(6, 16), Vector2i(14, 14)]],
	])


func test_depth_opens_the_deck() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"deep_breath")
	await manager.change_room(&"lighthouse", &"west")
	_player.place_at(Vector2(16 * T, 49 * T), 1)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_y = 1
		f.move_x = -1 if t > 220 else 0)
	await _leave(manager, &"lighthouse", &"captain_deck", 900)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_x = -1 if t < 60 or t > 220 else 0
		_button(f, InputFrame.Btn.JUMP, t % 24, 0, 14))
	await _until(func() -> bool: return _player.global_position.y < 16 * T + 1 and _player.is_on_floor(), 700)
	_check(_player.global_position.y < 16 * T + 1, "не выплыл на палубу: %s" % (_player.global_position / 16.0))
