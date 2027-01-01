extends RegionSuite
## Блок 11, сборка 0.36: чернильный прилив, рассвет, прощания и сцены после концовок.

const PART := "part_two/done"
## Комната, флаг прилива, флаг босса.
const PLACES: Array = [
	["guardian_arena", "village", "guardian_arena/FallenGuardian"], ["silence_court", "forest", "silence_court/BlindMaster"],
	["widow_hall", "city", "widow_hall/RedWidow"], ["soul_forge", "mines", "soul_forge/IronMonk"],
	["mirror_lake", "mountain", "mirror_lake/MirrorRonin"]]
const TIDES: Array = ["tide/village", "tide/forest", "tide/city", "tide/mines", "tide/mountain"]


func _enter(room: StringName, exit: StringName, flags: Array = [], with_enemies: bool = true) -> RoomManager:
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


## Войти в залитую арену: разговор уже был, враг выходит сразу.
func _flood(place: Array, skip_talk: bool = true) -> RoomManager:
	var flags: Array = [PART, place[2]]
	if skip_talk:
		flags.append("tide/%s_met" % place[1])
	return await _enter(StringName(place[0]), &"west", flags)


func _object(manager: RoomManager, object_name: String) -> Node:
	return manager.current_room.get_node("Objects/" + object_name)


func _tide(manager: RoomManager) -> InkTide:
	return _object(manager, "InkTide") as InkTide


func _step_in(x: float = 200.0) -> void:
	_player.place_at(Vector2(x, 303.0), 1)
	await _ticks(4)


func _talk_to(manager: RoomManager, node_name: String) -> void:
	_player.place_at((_object(manager, node_name) as Node2D).global_position - Vector2(0.0, 1.0), 1)
	await _ticks(8)
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 4 else 0)
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 60)
	_check(screen.data != null, "%s: разговор не начался" % node_name)
	await _read(screen)
	_idle()
	await _ticks(4)


func _win(manager: RoomManager) -> void:
	_player.combat.grant_invulnerability(60 * 60)
	for i in 500:
		if manager.state.has_flag(_tide(manager).flag):
			return
		for foe in manager.current_room.get_enemies():
			if foe.state != Enemy.State.DEAD and foe.is_inside_tree():
				_hit_enemy(foe, "heavy")
		await _ticks(5)


# --- Прилив -----------------------------------------------------------------

func test_tide_waits_for_the_second_part() -> void:
	var manager := await _enter(&"widow_hall", &"west", ["widow_hall/RedWidow"])
	await _step_in()
	await _ticks(60)
	_check(not _tide(manager).is_on and not (_object(manager, "OldBoss") as OldBoss).visible, "прилив начался до конца второй части")
	_check(manager.current_room.get_node_or_null("MoodView") == null, "город залит раньше времени")


func test_every_tide_can_be_fought_back() -> void:
	for place: Array in PLACES:
		var manager := await _flood(place)
		var tide := _tide(manager)
		_check(RegionMood.of(manager.current_room) == RegionMood.Mood.FLOODED, "%s: не залит" % place[0])
		await _step_in()
		var gate := _object(manager, "GateWest") as ArenaGate
		_check(tide.is_on and gate.is_closed, "%s: бой не начался" % place[0])
		_check((_object(manager, "OldBoss") as OldBoss).is_here(), "%s: старого босса нет" % place[0])
		await _until(func() -> bool: return manager.current_room.get_enemies().size() > 0, 200)
		_check(manager.current_room.get_enemies().size() == tide.counts[0], "%s: врагов %d" % [place[0], manager.current_room.get_enemies().size()])
		for foe in manager.current_room.get_enemies():
			_check(absf(foe.global_position.x - _player.global_position.x) > 80.0, "%s: враг встал вплотную" % place[0])
		await _win(manager)
		_check(manager.state.has_flag(StringName("tide/" + place[1])) and tide.wave == 3, "%s: прилив не отбит" % place[0])
		_check(not gate.is_closed, "%s: ворота закрыты" % place[0])
		_check(RegionMood.of(manager.current_room) == RegionMood.Mood.DAWN, "%s: не рассвело" % place[0])
		_check(not manager.state.has_flag(RegionMood.CLEAR), "%s: рассвело везде" % place[0])
		_clear_stage()


## Убитый исчезает с арены, но волна не кончается, пока живы остальные.
func test_wave_waits_for_everyone() -> void:
	var manager := await _flood(PLACES[2])
	var tide := _tide(manager)
	await _step_in()
	_player.combat.grant_invulnerability(60 * 60)
	await _until(func() -> bool: return manager.current_room.get_enemies().size() > 0, 200)
	var first := tide._foes[0]
	first.health.damage(first.health.current - 1)
	while first.state != Enemy.State.DEAD:
		_hit_enemy(first, "heavy")
		await _ticks(2)
	first = null
	await _until(func() -> bool: return not is_instance_valid(tide._foes[0]), 400)
	_check(not is_instance_valid(tide._foes[0]), "убитый не исчез")
	await _ticks(10)
	_check(tide.wave == 1 and tide._wait == 0, "вторая волна вышла, хотя первая ещё жива")


func test_death_starts_the_tide_again() -> void:
	var manager := await _flood(PLACES[2])
	await _step_in()
	await _until(func() -> bool: return manager.current_room.get_enemies().size() > 0, 200)
	_player.health.damage(9999)
	await _until(func() -> bool: return _player.health.current > 0 and not manager.is_changing(), 600)
	await manager.change_room(&"widow_hall", &"west")
	_check(not _tide(manager).is_on and not manager.state.has_flag(&"tide/city"), "прилив не начался заново")
	_check(not (_object(manager, "GateWest") as ArenaGate).is_closed, "ворота остались закрыты")
	await _step_in()
	_check(_tide(manager).is_on and _tide(manager).wave == 1, "второй раз бой не идёт")


## Старый босс ранит, но последний удар всегда за Рэем.
func test_old_bosses_help() -> void:
	for place: Array in PLACES:
		var manager := await _flood(place)
		await _step_in()
		_player.combat.grant_invulnerability(60 * 30)
		await _until(func() -> bool: return manager.current_room.get_enemies().size() > 0, 200)
		var before := _sum_health(manager)
		for i in 9: # ронин отвечает на удары Рэя
			_input.play(func(t: int, f: InputFrame) -> void: _button(f, L, t, 0, 2))
			await _ticks(60)
		_check(_sum_health(manager) < before, "%s: босс не помогает" % place[0])
		_check(manager.current_room.get_enemies().any(func(foe: Enemy) -> bool: return foe.state != Enemy.State.DEAD), "%s: босс всех убил сам" % place[0])
		_clear_stage()


func _sum_health(manager: RoomManager) -> int:
	return manager.current_room.get_enemies().reduce(func(sum: int, foe: Enemy) -> int: return sum + foe.health.current, 0)


func test_guardian_breaks_the_surge() -> void:
	var manager := await _flood(PLACES[0])
	await _step_in(700.0)
	_player.combat.grant_invulnerability(60 * 30)
	var tide := _tide(manager)
	tide._send_surge()
	var surge: Shockwave = null
	for node in tide.get_parent().get_children():
		if node is Shockwave:
			surge = node
	_check(surge != null and surge.direction == 1, "волна не пошла")
	await _ticks(260)
	_check(not is_instance_valid(surge), "волна прошла сквозь стража")


func test_knock_shows_the_dark() -> void:
	var manager := await _flood(PLACES[1])
	await _step_in()
	var dark := _object(manager, "TideDark") as TideDark
	_check(dark.dark < 0.5, "темнота наступила сразу")
	await _until(dark.is_shown, 200)
	_check(dark.dark > 0.9 and dark.is_shown(), "стук ничего не показал")
	await _win(manager)
	await _ticks(80)
	_check(dark.dark <= 0.0, "лес остался тёмным")


# --- Рассвет ----------------------------------------------------------------

func test_dawn_sends_old_soldiers_to_rest() -> void:
	for is_dawn: bool in [false, true]:
		var manager := await _enter(&"market_street", &"west", [PART] + (["tide/village"] if is_dawn else []))
		var count := manager.current_room.get_enemies().size()
		_check((count == 0) == is_dawn, "рассвет %s, врагов %d" % [is_dawn, count])
		var view := manager.current_room.get_node("MoodView") as MoodView
		_check(view._dawn == (1.0 if is_dawn else 0.0), "вид не совпал с флагом")
		_clear_stage()


func test_old_bosses_say_goodbye() -> void:
	for place: Array in PLACES:
		var manager := await _flood(place)
		await _step_in()
		await _win(manager)
		var boss := _object(manager, "OldBoss") as OldBoss
		await _ticks(200)
		await _talk_to(manager, "Farewell")
		_check(manager.state.has_flag(StringName("tide/%s_bye" % place[1])), "%s: прощания нет" % place[0])
		if place[1] == "forest":
			_check(boss.frames == boss.last_frames, "учитель не снял повязку")
		await _ticks(OldBoss.LEAVE_TICKS + 4)
		_check(not boss.visible, "%s: босс не ушёл" % place[0])
		_clear_stage()


func test_dojo_calls_gathers_and_opens_the_heart() -> void:
	var manager := await _enter(&"dojo_hall", &"scroll", ["thousand/done", PART], false)
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 120)
	await _read(screen)
	await _ticks(4)
	_check(manager.state.has_flag(&"dawn/started"), "Юкари не позвала")
	await _talk_to(manager, "YukariDesk")
	_check(not manager.state.has_flag(&"dawn/done"), "сердце открылось до прилива")
	for tide: String in TIDES:
		manager.state.set_flag(StringName(tide))
	manager.state.set_flag(RegionMood.CLEAR)
	await manager.change_room(&"dojo_hall", &"west")
	await _ticks(6)
	_player.place_at(Vector2(110.0, 287.0), 1)
	await _until(func() -> bool: return screen.data != null, 120)
	await _read(screen)
	await _ticks(4)
	_check(manager.state.has_flag(&"dawn/gathered"), "за стол не сели")
	await _talk_to(manager, "YukariTable")
	_check(manager.state.has_flag(&"dawn/done"), "Юкари ничего не сказала")
	await manager.change_room(&"heart_of_blades", &"west")
	for altar: String in ["AltarRelease", "AltarMerge"]:
		_check(EndingAltar.is_awake(manager.state, (_object(manager, altar) as EndingAltar).needs), "%s спит" % altar)


func test_heart_sleeps_before_dawn() -> void:
	var manager := await _enter(&"heart_of_blades", &"west", ["shadow_throne/ShadowEmperor"])
	var altar := _object(manager, "AltarRelease") as EndingAltar
	_player.place_at(altar.global_position, 1)
	for i in 3:
		await _ticks(10)
		_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 4 else 0)
	await _ticks(10)
	_check(not manager.state.has_flag(altar.ending.flag), "клинок проснулся раньше времени")
	_check(tr("Ещё не время") in altar._hint.text, "подсказка: %s" % altar._hint.text)


## Кто дошёл до выбора в старой сборке, у того он не закрывается.
func test_old_save_keeps_the_heart_open() -> void:
	for was_there: bool in [true, false]:
		var data := {"rooms": {"heart_of_blades": WorldState.RoomStatus.VISITED if was_there else WorldState.RoomStatus.DISCOVERED}, "flags": []}
		var moved := SaveStorage._migrate(data, 1)
		_check(("heart/open" in moved["flags"]) == was_there, "был там %s: %s" % [was_there, moved["flags"]])
		_check(not "heart/open" in SaveStorage._migrate({"rooms": {"heart_of_blades": 2}, "flags": []}, 2)["flags"], "новое сохранение тронуто")


func test_everyone_has_a_goodbye() -> void:
	var state := WorldState.new()
	state.set_flag(RegionMood.CLEAR)
	for quest in QuestData.ORDER:
		for flag in QuestData.find(quest).flags:
			state.set_flag(flag)
	for flag: String in ["quest_smith/met", "shadow_throne/ShadowEmperor", "night_pier/Hayao", "chair_hall/OSei"]:
		state.set_flag(StringName(flag))
	var count := 0
	for graph_room in (load("res://resources/world/world_graph.tres") as WorldGraph).rooms:
		var room := (load(graph_room.scene_path) as PackedScene).instantiate()
		for node in room.find_children("*", "Area2D"):
			var npc := node as Npc
			if npc == null or npc.dialogues.is_empty() or npc.dialogues[0].requires.is_empty() or npc.dialogues[0].requires[0] != RegionMood.CLEAR:
				continue
			count += 1
			_check(npc.dialogues[0].fits(state), "%s/%s: прощание не звучит" % [graph_room.id, npc.name])
		room.free()
	_check(count >= 19, "прощаний мало: %d" % count)


# --- После концовок ---------------------------------------------------------

func test_epilogue_shows_jin_only_if_he_lives() -> void:
	for is_alive: bool in [true, false]:
		var manager := await _setup_game()
		if is_alive:
			manager.state.set_flag(&"quest_smith/met")
		var scene := manager.get_node("../UI/MemoryScene") as MemoryScene
		scene.play_now((load("res://resources/endings/release.tres") as EndingData).epilogue)
		_check(scene._ghosts[1].visible == is_alive, "Дзин: %s" % is_alive)
		_check(scene._ghosts[0].material == null, "люди остались силуэтами")
		scene._finish()
		_check(scene._backdrop.is_empty() and not get_tree().paused, "сцена не убрала за собой")
		_clear_stage()


# --- Бот проходит приливы без Эхо и улучшений --------------------------------

func test_bot_survives_the_tides() -> void:
	for place: Array in PLACES:
		var manager := await _flood(place)
		await _step_in()
		var tide := _tide(manager)
		_input.play(_tide_bot(manager, tide))
		await _until(func() -> bool: return manager.state.has_flag(tide.flag) or _player.health.current == 0, 60 * 200)
		print("      прилив %s: %.0f с, волна %d, здоровье %d" % [place[1], _bot_ticks / 60.0, tide.wave, _player.health.current])
		_check(manager.state.has_flag(StringName("tide/" + place[1])), "%s: бот погиб на волне %d" % [place[0], tide.wave])
		_clear_stage()


func _tide_bot(manager: RoomManager, tide: InkTide) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(tide):
			return
		var foes := manager.current_room.get_enemies().filter(func(foe: Enemy) -> bool: return foe.state != Enemy.State.DEAD)
		if foes.is_empty() or _player.combat.state == PlayerCombat.State.ATTACK and t % 6 != 0:
			return
		for foe: Enemy in foes: # замах рядом — уйти рывком сквозь врага
			var close := foe.global_position.x - _player.global_position.x
			if foe.state == Enemy.State.ATTACK and foe.runner.phase == AttackRunner.Phase.STARTUP and absf(close) < 80.0 and foe.runner.get_phase_progress() > 0.65:
				f.move_x = 1 if close >= 0.0 else -1
				f.pressed |= InputFrame.Btn.DODGE
				return
		for node in tide.get_parent().get_children():
			var surge := node as Shockwave
			if surge != null and absf(surge.global_position.x - _player.global_position.x) < 46.0 and _player.is_on_floor():
				f.pressed |= InputFrame.Btn.JUMP
				f.held |= InputFrame.Btn.JUMP
				return
		foes.sort_custom(func(a: Enemy, b: Enemy) -> bool:
			return absf(a.global_position.x - _player.global_position.x) < absf(b.global_position.x - _player.global_position.x))
		var goal: Enemy = foes[0]
		var gap := goal.global_position.x - _player.global_position.x
		var side := 1 if gap >= 0.0 else -1
		var high := _player.global_position.y - goal.global_position.y
		if absf(gap) > 36.0 or _player.movement.facing != side:
			f.move_x = side
		elif high > 34.0 and _player.is_on_floor():
			f.pressed |= InputFrame.Btn.JUMP
			f.held |= InputFrame.Btn.JUMP
		elif t % 6 == 0:
			f.pressed |= [L, L, H][t / 6 % 3]


## Отбитый регион звучит по-другому, и у додзё после рассвета своя музыка.
func test_dawn_changes_the_music() -> void:
	var manager := await _setup_game()
	var player := manager.get_tree().root.find_children("*", "MusicPlayer", true, false)[0] as MusicPlayer
	for id: StringName in [&"ash_village", &"forest", &"city", &"mines", &"mountain", &"dojo"]:
		var region := manager.world.get_region(id)
		var room: RoomData = manager.world.rooms.filter(func(data: RoomData) -> bool: return data.region_id == id and data.music == null)[0]
		_check(player._get_room_music(room) == region.music, "%s: рассвет раньше времени" % id)
		manager.state.set_flag(region.calm_flag)
		_check(player._get_room_music(room) == region.calm_music and region.calm_music != null, "%s: музыка не сменилась" % id)
