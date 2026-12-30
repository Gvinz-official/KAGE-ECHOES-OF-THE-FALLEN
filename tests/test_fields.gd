extends RegionSuite
## Блок 11, сборка 0.29: Рисовые поля, Мать урожая, первая дуэль с Маской, нагината.

const SCARECROW := preload("res://scenes/enemies/scarecrow.tscn")
const REAPER := preload("res://scenes/enemies/reaper.tscn")
const MOTHER := preload("res://scenes/enemies/harvest_mother.tscn")
const MASK := preload("res://scenes/enemies/mask.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const MOTHER_FLAG := &"mother_field/HarvestMother"
const MASK_FLAG := &"burnt_hill/Mask"
const F := "quest_fields/"


# --- Задания ----------------------------------------------------------------

## Пройти зону разговора: он начинается сам.
func _hear(manager: RoomManager, zone_name: String) -> DialogueData:
	var zone := manager.current_room.get_node("Objects/" + zone_name) as TalkZone
	_player.place_at(zone.global_position + Vector2(0, -1), 1)
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 60)
	return await _finish_talk(screen)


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


func test_fields_quest_from_start_to_end() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	var state := manager.state
	var quest := QuestData.find(&"fields")
	await manager.change_room(&"red_paddies", &"west")
	_check(not _get_npc(manager, "Villager").is_here(), "жители вышли раньше времени")
	await _talk(manager, "Reaping")
	await _talk(manager, "Headman")
	_check(quest.get_progress(state) == 1, "задание не взято")
	await _talk(manager, "Headman")
	_check(quest.get_progress(state) == 1, "задание сдвинулось само")
	await manager.change_room(&"sluice", &"east")
	_player.place_at(Vector2(32 * 16, 303), -1)
	_walk(-1)
	await _ticks(90)
	_check(_player.global_position.x > 29 * 16, "ворота шлюза открыты без Эхо")
	state.set_flag(F + "locks")
	await _until(func() -> bool: return _player.global_position.x < 24.5 * 16, 200)
	_idle()
	await _ticks(20)
	_input.play(func(t: int, f: InputFrame) -> void:
		f.move_y = -1 if t < 3 else 0
		_button(f, L, t, 12, 2))
	await _until(func() -> bool: return state.has_flag(F + "sluice"), 60)
	_check(state.has_flag(F + "sluice"), "рычаг шлюза не сработал")
	await manager.change_room(&"red_paddies", &"west")
	await _talk(manager, "Headman")
	_check(quest.get_progress(state) == 2, "шаг после шлюза: %d" % quest.get_progress(state))
	await manager.change_room(&"headman_house", &"down")
	_player.place_at(Vector2(44 * 16, 303), 1)
	_idle()
	await _until(func() -> bool: return state.has_flag(F + "ledger"), 60)
	_check(quest.get_progress(state) == 3, "книга не взята")
	_player.place_at(Vector2(7 * 16, 303), -1)
	_walk(-1)
	await _ticks(60)
	_check(manager.current_data.id == &"headman_house", "дверь открыта до признания старосты")
	await manager.change_room(&"red_paddies", &"west")
	await _talk(manager, "Headman")
	_check(quest.get_progress(state) == 4, "староста не признался")
	await manager.change_room(&"headman_house", &"down")
	_player.place_at(Vector2(7 * 16, 303), -1)
	_walk(-1)
	await _leave(manager, &"headman_house", &"mother_field", 200)
	_check(not _get_npc(manager, "Headman").is_here(), "староста на поле до победы")
	state.set_flag(MOTHER_FLAG)
	await manager.change_room(&"mother_field", &"east")
	_check(_get_npc(manager, "Headman").is_here() and _get_npc(manager, "MaskStranger").is_here(), "сцены со старостой нет")
	var scene := await _hear(manager, "BladeScene")
	_check(scene != null and scene.speakers.size() >= 2 and quest.get_progress(state) == 6, "клинок старосты цел")
	await _ticks(3)
	_check(not _get_npc(manager, "Headman").is_here(), "староста не ушёл")
	await manager.change_room(&"red_paddies", &"west")
	_check(not _get_npc(manager, "Headman").is_here(), "староста снова на Красной воде")
	_check(manager.current_room.find_children("Reaper*", "", true, false).all(func(n: Node) -> bool: return n.is_queued_for_deletion()), "жнецы всё ещё жнут")
	await _talk(manager, "Villager")
	_check(quest.get_progress(state) == 6, "житель закончил задание раньше")
	await manager.change_room(&"burnt_hill", &"east")
	await _hear(manager, "Meeting")
	_check(state.has_flag(F + "met"), "Маска не заговорила")
	state.set_flag(MASK_FLAG)
	await manager.change_room(&"red_paddies", &"west")
	await _talk(manager, "Villager")
	_check(quest.is_done(state), "задание не закончено")
	await _talk(manager, "Resting")


## Шлюз и книгу можно найти раньше, чем встретишь старосту: задание не ломается.
func test_fields_quest_out_of_order() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	for flag: String in ["locks", "sluice", "ledger"]:
		manager.state.set_flag(F + flag)
	await manager.change_room(&"red_paddies", &"west")
	for i in 3:
		await _talk(manager, "Headman")
	_check(manager.state.has_flag(F + "gate"), "староста не открыл дверь")
	_check(QuestData.find(&"fields").get_progress(manager.state) == 4, "журнал: %d" % QuestData.find(&"fields").get_progress(manager.state))


func test_sack_quest_gives_the_grain() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	var state := manager.state
	var quest := QuestData.find(&"sack")
	await manager.change_room(&"field_road", &"down")
	_player.place_at(Vector2(160, 431), 1)
	_idle()
	await _ticks(20)
	_check(state.relics.is_empty(), "зерно выдано заранее")
	await _talk(manager, "Toku")
	_check(quest.get_progress(state) == 1, "мешок не взят")
	await manager.change_room(&"granary", &"west")
	await _talk(manager, "Sota")
	_check(quest.get_progress(state) == 2, "мешок не отдан")
	await _talk(manager, "Sota")
	await manager.change_room(&"field_road", &"down")
	await _talk(manager, "Toku")
	_check(quest.is_done(state), "Току не дослушал")
	_player.place_at(Vector2(160, 431), 1)
	_idle()
	await _ticks(10)
	_check(state.relics.has(RelicData.GRAIN), "зерна нет")


func test_grain_heals_on_parry() -> void:
	for worn: bool in [false, true]:
		await _setup_stage()
		if worn:
			_player.combat.relics.append(load("res://resources/relics/last_grain.tres"))
		_player.health.current = 50
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 10))
		await _ticks(3)
		var hit := HitInfo.new()
		hit.attack = BLOW
		hit.damage = 10
		hit.facing = -1
		hit.attacker = _player
		_check(_player.combat.receive_hit(hit) == HitInfo.Result.PARRIED, "не парировал")
		_check(_player.health.current == (56 if worn else 50), "здоровье %d" % _player.health.current)
		_clear_stage()


func test_relic_screen_fits() -> void:
	var manager := await _setup_game()
	for id in RelicKeeper.ORDER:
		manager.state.unlock_relic(id)
	var screen := _stage.find_children("*", "RelicScreen", true, false)[0] as RelicScreen
	screen.open()
	for i in 6:
		await get_tree().process_frame
	var list := screen.get_node("Panel/List") as Control
	_check(list.size.x <= 640.0 and list.size.y <= 360.0, "экран реликвий: %s" % list.get_global_rect())
	var window := (screen.get_node("Panel/List/Scroll") as Control).get_global_rect().grow(1.0)
	var last := screen._buttons[-1] as Control
	last.grab_focus()
	for i in 3:
		await get_tree().process_frame
	_check(window.encloses(last.get_global_rect()), "последней реликвии не видно: %s" % last.get_global_rect())
	screen.close()


# --- Вода и колесо ----------------------------------------------------------

func test_water_slows_the_run_only() -> void:
	var speeds: Array[float] = []
	for is_wet: bool in [false, true]:
		await _setup_stage()
		if is_wet:
			var water := WaterZone.new()
			water.position = Vector2(-200, -12)
			water.size = Vector2(400, 12)
			_stage.add_child(water)
		_walk(1)
		await _ticks(40)
		speeds.append(_player.velocity.x)
		_clear_stage()
	_check(is_equal_approx(speeds[1], speeds[0] * WaterZone.WADE), "скорости: %s" % [speeds])


func test_deep_water_returns_to_the_ground() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"shadow_dash")
	await manager.change_room(&"sluice", &"east")
	_player.place_at(Vector2(65 * 16, 303), -1)
	_idle()
	await _ticks(10)
	var health := _player.health.current
	_walk(-1)
	await _until(func() -> bool: return _player.health.current < health, 200)
	_idle()
	await _ticks(5)
	_check(_player.health.current == health - WaterZone.DROWN_DAMAGE, "урон воды: %d" % (health - _player.health.current))
	_check(_player.global_position.x > 62 * 16 and _player.global_position.y < 305.0, "вода выбросила в %s" % (_player.global_position / 16.0))


func test_wheel_lifts() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"water_mill", &"west")
	var wheel := manager.current_room.get_node("Objects/WheelA") as WaterWheel
	# Встать на лопасть, которая как раз внизу и идёт вверх.
	var best := {}
	await _until(func() -> bool:
		for i in WaterWheel.PADDLES:
			if wheel._paddles[i].position.y > wheel.radius * 0.6 and wheel._paddles[i].position.x < -20.0:
				best.id = i
				return true
		return false, 300)
	_player.place_at(wheel._paddles[best.id].global_position + Vector2(0, -2), 1)
	_idle()
	var start := _player.global_position.y
	var top := start
	for i in 200:
		await _ticks(1)
		top = minf(top, _player.global_position.y)
	_check(start - top > wheel.radius * 1.4, "колесо подняло на %.0f" % (start - top))


# --- Враги ------------------------------------------------------------------

func test_scarecrow_waits_until_you_look_away() -> void:
	await _setup_stage()
	var enemy := await _spawn(SCARECROW, 80) as Scarecrow
	_player.place_at(_player.global_position, 1)
	_idle()
	await _ticks(180)
	_check(enemy.is_still and _player.health.current == 100, "пугало ожило под взглядом")
	_input.play(func(t: int, f: InputFrame) -> void: f.move_x = -1 if t < 3 else 0)
	await _ticks(20)
	_check(not enemy.is_still, "пугало не ожило за спиной")
	await _until(func() -> bool: return _player.health.current < 100, 120)
	_check(_player.health.current < 100, "пугало не достало")


func test_reapers_leave_with_the_mother() -> void:
	await _setup_stage()
	var enemy := await _spawn(REAPER, 150) as Reaper
	var used := {}
	enemy.runner.attack_started.connect(func(a: AttackData) -> void: used[a.id] = true) if enemy.runner.has_signal(&"attack_started") else null
	_player.place_at(enemy.global_position + Vector2(-40, 0), 1)
	_player.combat.grant_invulnerability(600)
	_idle()
	await _until(func() -> bool:
		if enemy.runner.is_running():
			used[enemy.runner.attack.id] = true
		return used.size() >= 2, 300)
	_check(used.has(&"reaper_slash") and used.has(&"reaper_slash_up"), "удары жнеца: %s" % [used.keys()])


# --- Мать урожая ------------------------------------------------------------

func test_mother_frees_villagers() -> void:
	await _setup_stage()
	var mother := await _spawn(MOTHER, 90) as HarvestMother
	var freed: Array[int] = []
	mother.villager_freed.connect(func(i: int) -> void: freed.append(i))
	mother.wake()
	_player.combat.grant_invulnerability(4000)
	for i in 200:
		if not is_instance_valid(mother) or mother.state == Enemy.State.DEAD:
			break
		_hit_enemy(mother, "heavy" if i % 2 else "light_1")
		await _ticks(12)
	_check(freed == [0, 1, 2, 3, 4, 5], "вышли: %s" % [freed])


func test_mother_embrace_can_be_torn() -> void:
	await _setup_stage()
	var mother := await _spawn(MOTHER, 100) as HarvestMother
	mother.wake()
	mother._step = 3
	mother._cooldown_left = 0
	_idle()
	await _until(mother.is_embracing, 60)
	_check(mother.is_embracing(), "объятия нет")
	var before := _player.global_position.x
	await _ticks(20)
	_check(_player.global_position.x > before + 15.0, "объятие не тянет: %.0f" % (_player.global_position.x - before))
	_hit_enemy(mother, "heavy")
	_check(mother.state == Enemy.State.STAGGER, "тяжёлый удар не разорвал объятие")


func _fields_bot(boss: Boss) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss) or _avoid_hazards(boss, f):
			return
		var gap := boss.global_position.x - _player.global_position.x
		var side := signi(int(gap)) if absf(gap) > 1.0 else 1
		var runner := boss.runner
		var mother := boss as HarvestMother
		if boss.state == Enemy.State.ATTACK:
			if mother != null and mother.is_embracing():
				if absf(gap) > 40.0 or _player.movement.facing != side:
					f.move_x = side
				elif t % 30 < 2:
					f.pressed |= H
				return
			if mother != null and runner.attack == mother.leap and runner.phase != AttackRunner.Phase.RECOVERY:
				f.move_x = -side
				return
			if absf(gap) < 130.0 and runner.phase != AttackRunner.Phase.RECOVERY and (mother == null or runner.attack != mother.throw):
				f.move_x = side if _player.movement.facing != side else 0
				_parry(runner, f)
				return
		for node in boss.get_parent().get_children():
			var orb := node as VoiceOrb
			if orb != null and orb.global_position.distance_to(_player.global_position) < 60.0:
				f.held |= B
				return
		if absf(gap) > 44.0 or _player.movement.facing != side:
			f.move_x = side
		elif t % 34 < 2:
			f.pressed |= L if (t / 34) % 5 < 3 else H


func test_bot_beats_mother() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"mother_field", &"east")
	_walk(-1)
	await _until(func() -> bool: return _player.global_position.x < 68 * 16, 400)
	var boss := manager.current_room.get_node("Enemies/HarvestMother") as HarvestMother
	_check(boss.is_awake, "Мать урожая не проснулась")
	_input.play(_fields_bot(boss))
	await _until(func() -> bool: return manager.state.has_flag(MOTHER_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против Матери урожая: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(MOTHER_FLAG), "бот проиграл, осталось %s" % (str(boss.health.current) if is_instance_valid(boss) else "0"))


# --- Маска ------------------------------------------------------------------

func test_bot_makes_mask_leave() -> void:
	var manager := await _setup_game(true)
	manager.state.set_flag(F + "met")
	manager.state.set_flag(F + "blade")
	await manager.change_room(&"burnt_hill", &"east")
	_walk(-1)
	await _until(func() -> bool: return _player.global_position.x < 73 * 16, 300)
	var mask := manager.current_room.get_node("Enemies/Mask") as MaskDuelist
	_check(mask.is_awake, "Маска не проснулась")
	_input.play(_fields_bot(mask))
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null or _player.health.current == 0, 60 * 240)
	print("      бот против Маски: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(_player.health.current > 0, "бот проиграл, осталось %d" % mask.health.current)
	_check(mask.health.current * 2 <= mask.health.maximum and mask.health.current > 0, "здоровье Маски %d" % mask.health.current)
	_idle()
	await _finish_talk(screen)
	await _until(func() -> bool: return manager.state.has_flag(MASK_FLAG), 200)
	_check(manager.state.has_flag(MASK_FLAG), "дуэль не засчитана")
	await _ticks(60)
	_check(manager.current_room.get_node_or_null("Enemies/Mask") == null, "Маска не ушла")


## Самый тяжёлый удар не убивает Маску, а во время разговора она неуязвима.
func test_mask_cannot_be_killed() -> void:
	await _setup_stage()
	var mask := await _spawn(MASK, 40) as MaskDuelist
	mask.wake()
	await _ticks(100)
	for i in 80:
		if mask.is_listening:
			break
		_hit_enemy(mask, "heavy" if i % 2 else "light_2", -1)
		_player.combat.grant_invulnerability(30)
		await _ticks(10)
	_check(mask.is_listening and mask.health.current > 0, "Маска не остановилась, здоровье %d" % mask.health.current)
	_check(_hit_enemy(mask, "heavy") == HitInfo.Result.IGNORED, "её ранят во время разговора")


# --- Нагината ---------------------------------------------------------------

func test_naginata_is_weak_up_close() -> void:
	var dealt: Array[int] = []
	for distance: int in [10, 40]:
		await _setup_stage()
		_player.combat.equip(WeaponData.find(&"naginata"), 0)
		var dummy := await _spawn(DUMMY, distance)
		var before := dummy.health.current
		_press(L)
		await _ticks(30)
		dealt.append(before - dummy.health.current)
		_clear_stage()
	_check(dealt[0] > 0 and dealt[1] >= dealt[0] * 1.8, "вплотную и вдали: %s" % [dealt])


# --- Комнаты ----------------------------------------------------------------

func test_field_climbs_are_possible() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"shadow_dash")
	await _check_climbs(manager, [
		[&"forest_edge", &"west", false, [Vector2i(14, 15), Vector2i(7, 12), Vector2i(13, 9), Vector2i(6, 6), Vector2i(13, 3)]],
		[&"red_paddies", &"west", false, [Vector2i(58, 28), Vector2i(58, 25), Vector2i(64, 22), Vector2i(58, 19), Vector2i(52, 16), Vector2i(59, 13), Vector2i(66, 10), Vector2i(59, 7), Vector2i(68, 5)]],
		[&"headman_house", &"down", false, [Vector2i(8, 19), Vector2i(8, 16), Vector2i(15, 13), Vector2i(8, 10), Vector2i(15, 7), Vector2i(8, 4)]],
		[&"burnt_hill", &"low", false, [Vector2i(13, 55), Vector2i(6, 52), Vector2i(12, 49), Vector2i(6, 46), Vector2i(11, 43), Vector2i(6, 40), Vector2i(11, 37), Vector2i(6, 34), Vector2i(11, 31), Vector2i(6, 28), Vector2i(11, 25), Vector2i(6, 22)]],
	])


## Совпавшие id связей Godot молча склеивает: часть мира пропадает без ошибки.
func test_world_ids_are_unique() -> void:
	var seen := {}
	for line in FileAccess.get_file_as_string("res://resources/world/world_graph.tres").split("\n"):
		if line.begins_with("[sub_resource") or line.begins_with("[ext_resource"):
			var id := line.get_slice(' id="', 1).get_slice('"', 0)
			_check(not seen.has(id), "id повторяется: %s" % id)
			seen[id] = true


## Новость о любом шаге помещается на экран, и журнал со всеми заданиями — тоже.
func test_quest_news_fit_the_screen() -> void:
	var manager := await _setup_game()
	var title := _stage.find_children("*", "RoomTitle", true, false)[0] as RoomTitle
	var journal := _stage.find_children("*", "JournalScreen", true, false)[0] as JournalScreen
	for locale: String in ["ru", "en"]:
		TranslationServer.set_locale(locale)
		for id in QuestData.ORDER:
			var quest := QuestData.find(id)
			for i in quest.steps.size() + quest.other_steps.size():
				var step := (quest.steps + quest.other_steps)[i]
				title._show_quest(quest, step, i == 0, i == quest.steps.size() - 1)
				var width := title.get_theme_font(&"font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				_check(width <= 630.0, "%s, %s: заголовок шире экрана, %.0f" % [id, locale, width])
				_check(title.details.get_line_count() <= 3, "%s, %s: шаг %d в %d строк" % [id, locale, i, title.details.get_line_count()])
			manager.state.set_flag(quest.flags[0])
			manager.state.set_flag(quest.flags[1])
		journal.open(manager.state)
		for i in 4:
			await get_tree().process_frame
		var list := journal.get_node("Panel/List") as Control
		_check(list.size.y <= 350.0, "журнал выше экрана: %.0f" % list.size.y)
		journal.close()
	TranslationServer.set_locale("ru")


func test_embrace_hint() -> void:
	var manager := await _setup_game(true)
	var guide := _stage.find_children("*", "LessonGuide", true, false)[0] as LessonGuide
	await manager.change_room(&"mother_field", &"east")
	_player.place_at(Vector2(60 * 16, 303), -1)
	_idle()
	await _ticks(10)
	var mother := manager.current_room.get_node("Enemies/HarvestMother") as HarvestMother
	_player.combat.grant_invulnerability(2000)
	await _until(mother.is_embracing, 1500)
	_check(mother.is_embracing() and guide._choose() == &"embrace", "подсказки про объятие нет: %s" % guide._choose())


func test_everyone_in_the_fields_speaks() -> void:
	var manager := await _setup_game()
	for flags: Array in [[], [F + "started", "quest_sack/started"], [F + "sluice", "quest_sack/given"], [F + "ledger"], [F + "gate"],
			[MOTHER_FLAG, "quest_sack/done"], [F + "blade"], [MASK_FLAG], [F + "done"]]:
		for flag: StringName in flags:
			manager.state.set_flag(flag)
		for room: StringName in [&"field_road", &"red_paddies", &"granary"]:
			await manager.change_room(room, _any_exit(manager, room))
			for node in manager.current_room.find_children("*", "Area2D", true, false):
				var npc := node as Npc
				if npc != null and npc.is_here():
					_check(npc.get_dialogue() != null, "%s/%s молчит при %s" % [room, npc.name, flags])
