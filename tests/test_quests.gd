extends RegionSuite
## Блок 11, сборка 0.28: разговоры, задания, Квартал красных фонарей, меч-зонт,
## погоня, Распорядитель праздника и Жила.

const HOST := preload("res://scenes/enemies/festival_host.tscn")
const VEIN := preload("res://scenes/enemies/crystal_vein.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const HOST_FLAG := &"festival_square/FestivalHost"
const VEIN_FLAG := &"vein_run/CrystalVein"
const Q := "quest_smith/"


# --- Данные -----------------------------------------------------------------

func test_dialogues_are_complete() -> void:
	for file in DirAccess.get_files_at("res://resources/dialogues"):
		var dialogue := load("res://resources/dialogues/" + file.trim_suffix(".remap")) as DialogueData
		_check(dialogue.lines.size() == dialogue.voices.size() and not dialogue.lines.is_empty(), "%s: строк и голосов не поровну" % file)
		_check(dialogue.lines.size() <= 6, "%s: слишком длинный разговор" % file)
		for i in dialogue.lines.size():
			_check(dialogue.get_speaker(i).portrait != null, "%s: нет портрета" % file)
			_check(dialogue.lines[i].length() <= 100, "%s: длинная строка" % file)


func test_quests_are_complete() -> void:
	for id in QuestData.ORDER:
		var quest := QuestData.find(id)
		_check(quest != null and quest.id == id, "%s: нет данных" % id)
		_check(quest.flags.size() == quest.steps.size() and quest.flags.size() > 1, "%s: флагов и шагов не поровну" % id)
		var state := WorldState.new()
		_check(quest.get_progress(state) == 0, "%s: взято само" % id)
		for i in quest.flags.size():
			state.set_flag(quest.flags[i])
			_check(quest.get_progress(state) == i + 1 and quest.get_task(state) == quest.steps[i], "%s: шаг %d" % [id, i])
		_check(quest.is_done(state), "%s: не заканчивается" % id)


## Длинные строки обязаны помещаться в окно разговора на обоих языках.
func test_lines_fit_the_window() -> void:
	var manager := await _setup_game()
	var screen := _get_dialogue_screen()
	var label := screen.get_node("Panel/Line") as Label
	for locale: String in ["ru", "en"]:
		TranslationServer.set_locale(locale)
		for file in DirAccess.get_files_at("res://resources/dialogues"):
			var dialogue := load("res://resources/dialogues/" + file.trim_suffix(".remap")) as DialogueData
			for line in dialogue.lines:
				label.text = tr(line)
				_check(label.get_line_count() * label.get_line_height() <= label.size.y + 1.0, "%s, %s: не помещается «%s»" % [file, locale, line])
	TranslationServer.set_locale("ru")
	_check(manager != null, "")


# --- Разговоры и журнал -----------------------------------------------------


## Всё задание от просьбы до награды, по дороге — что и когда открывается.
func test_smith_quest_from_start_to_reward() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	var state := manager.state
	var quest := QuestData.find(&"smith")
	var damage := _player.combat.runner.damage_scale
	await manager.change_room(&"canals", &"west")
	_check(not (manager.current_room.get_node("Objects/SmithBag") as FlagItem).visible, "сумка видна до рассказа фонарщика")
	await manager.change_room(&"camellia_house", &"down")
	_check(not _get_npc(manager, "Smith").is_here(), "Дзин дома раньше времени")
	await _talk(manager, "ORin")
	_check(quest.get_progress(state) == 1, "задание не взято")
	await _talk(manager, "ORin")
	_check(quest.get_progress(state) == 1, "задание сдвинулось само")
	await manager.change_room(&"red_street", &"house")
	await _talk(manager, "Lamplighter")
	_check(quest.get_progress(state) == 2, "фонарщик не помог")
	await manager.change_room(&"ore_tunnels", &"east")
	_player.place_at(Vector2(1768, 440), 1)
	await _ticks(60)
	_check(manager.current_data.id == &"ore_tunnels", "люк открыт без сумки")
	await manager.change_room(&"canals", &"west")
	_player.place_at(Vector2(300, 416), 1)
	_walk(1)
	await _until(func() -> bool: return quest.get_progress(state) == 3, 60)
	_check(quest.get_progress(state) == 3, "сумка не найдена")
	await manager.change_room(&"ore_tunnels", &"east")
	_player.place_at(Vector2(1768, 440), 1)
	_idle()
	await _leave(manager, &"ore_tunnels", &"prison", 200)
	await _ticks(30)
	await _talk(manager, "Smith", 0)
	_check(quest.get_progress(state) == 4 and state.has_flag(&"quest_smith/cage"), "клетка не открылась")
	await _ticks(2)
	_check(not _get_npc(manager, "Smith").is_here(), "Дзин остался в открытой клетке")
	_player.place_at(Vector2(93 * 16, 25 * 16), 1)
	_idle()
	await _leave(manager, &"prison", &"old_smithy", 200)
	await _ticks(60)
	var light := manager.current_room.get_node("Objects/LampLight") as LightWall
	_player.place_at(light.global_position + Vector2(-26, 160), 1)
	await _ticks(4)
	_check(_get_npc(manager, "Smith").get_overlapping_bodies().has(_player), "с Дзином не поговорить через свет")
	state.unlock_ability(&"phantom_guard")
	_player.echo.energy = 100.0
	await _raise_dome()
	await _until(light.is_dark, 120)
	_check(light.is_dark() and quest.get_progress(state) == 5, "купол не погасил лампу")
	_player.echo.echo.dissolve()
	await _talk(manager, "Smith")
	_check(quest.get_progress(state) == 6, "Дзин не отправил к вагонетке")
	_player.place_at(Vector2(57 * 16, 20 * 16 - 4), 1)
	_idle()
	await _leave(manager, &"old_smithy", &"vein_run", 200)
	state.set_flag(VEIN_FLAG)
	await manager.change_room(&"vein_run", &"up")
	await _ticks(4)
	_check(manager.current_room.get_node_or_null("Objects/SmithAlly") == null, "два Дзина в одной комнате")
	await _talk(manager, "Smith")
	_check(quest.get_progress(state) == 7, "Дзин не освобождён")
	await manager.change_room(&"dojo_hall", &"east")
	_check(not _get_npc(manager, "Smith").is_here(), "Дзин в додзё, не повидав жену")
	await manager.change_room(&"camellia_house", &"down")
	_check(_get_npc(manager, "Smith").is_here(), "Дзин не пришёл домой")
	var meeting := await _talk(manager, "ORin")
	_check(meeting != null and meeting.speakers.size() == 2, "встреча без Дзина")
	_check(is_equal_approx(_player.combat.runner.damage_scale, damage), "награда выдана раньше")
	await manager.change_room(&"dojo_hall", &"east")
	_check(_get_npc(manager, "Smith").is_here() and (manager.current_room.get_node("Decor/Forge") as Node2D).visible, "кузницы нет")
	await _talk(manager, "Smith")
	_check(quest.is_done(state), "задание не закончено")
	_check(is_equal_approx(_player.combat.runner.damage_scale, damage + 0.1), "урон вырос на %.2f" % (_player.combat.runner.damage_scale - damage))
	# Награда переживает сохранение.
	var copy := WorldState.from_dict(state.to_dict())
	_check(quest.is_done(copy), "задание не сохранилось")


## Весь экран стойки помещается по высоте, сколько бы ни было оружия.
func test_weapon_screen_fits() -> void:
	var manager := await _setup_game()
	for id in WeaponArsenal.ORDER:
		manager.state.unlock_weapon(id)
	var screen := _stage.find_children("*", "WeaponScreen", true, false)[0] as WeaponScreen
	screen.open()
	for i in 6:
		await get_tree().process_frame
	var list := screen.get_node("Panel/List") as Control
	_check(list.size.x <= 640.0 and list.size.y <= 360.0, "экран стойки: %s" % list.get_global_rect())
	var window := (screen.get_node("Panel/List/Scroll") as Control).get_global_rect().grow(1.0)
	for button in screen._buttons:
		button.grab_focus()
		for i in 3:
			await get_tree().process_frame
		var row := button.get_global_rect()
		_check(window.encloses(row), "ряд не виден: %s" % row)
	screen.close()


## Пока кузницы нет, нет и её света.
func test_hidden_forge_gives_no_light() -> void:
	var manager := await _setup_game()
	for is_open: bool in [false, true]:
		if is_open:
			manager.state.set_flag(Q + "met")
		await manager.change_room(&"dojo_hall", &"east")
		var glows := manager.current_room.get_node("Decor/Forge").get_child_count()
		_check((glows > 0) == is_open, "кузница открыта: %s, огней %d" % [is_open, glows])


func test_everyone_has_something_to_say() -> void:
	var manager := await _setup_game()
	for flags: Array in [[], [Q + "started"], [Q + "started", Q + "bag"], [HOST_FLAG, Q + "met"]]:
		for flag: StringName in flags:
			manager.state.set_flag(flag)
		for room: StringName in [&"quarter_gate", &"red_street", &"camellia_house"]:
			await manager.change_room(room, _any_exit(manager, room))
			for node in manager.current_room.find_children("*", "Area2D", true, false):
				var npc := node as Npc
				if npc != null and npc.is_here():
					_check(npc.get_dialogue() != null, "%s/%s молчит при %s" % [room, npc.name, flags])


func test_journal_lists_quests() -> void:
	var manager := await _setup_game()
	var journal := _stage.find_children("*", "JournalScreen", true, false)[0] as JournalScreen
	journal.open(manager.state)
	_check(journal._rows.get_child_count() == 1, "в пустом журнале %d строк" % journal._rows.get_child_count())
	manager.state.set_flag(Q + "started")
	journal.open(manager.state)
	_check(journal._rows.get_child_count() == 3, "задания нет в журнале")
	journal.close()


## Своя кнопка открывает задания прямо из игры, и она же возвращает в игру.
func test_journal_button() -> void:
	var manager := await _setup_game()
	var map := _stage.find_children("*", "MapScreen", true, false)[0] as MapScreen
	var journal := _stage.find_children("*", "JournalScreen", true, false)[0] as JournalScreen
	manager.state.set_flag(Q + "started")
	manager.state.set_flag(Q + "lamp")
	for key: Key in [KEY_Q, KEY_TAB, KEY_ESCAPE]: # закрыть можно любой из трёх
		await _tap(KEY_Q)
		_check(journal.is_visible_in_tree() and get_tree().paused, "журнал не открылся")
		var texts := journal._rows.get_children().map(func(row: Label) -> String: return row.text)
		_check(QuestData.find(&"smith").steps[0] in texts and QuestData.find(&"smith").get_task(manager.state) in texts, "не все шаги: %s" % [texts])
		await _tap(key)
		_check(not journal.visible and not map.visible and not get_tree().paused, "игра не продолжилась")
	# С карты журнал закрывается обратно на карту.
	map.open()
	await _tap(KEY_Q)
	_check(journal.visible, "с карты журнал не открылся")
	await _tap(KEY_Q)
	_check(not journal.visible and map.visible, "журнал закрыл и карту")
	map.close()


func _tap(code: Key) -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = is_pressed
		Input.parse_input_event(event)
		for i in 3:
			await get_tree().process_frame


# --- Меч-зонт ---------------------------------------------------------------

func _take_umbrella() -> void:
	await _setup_stage()
	_player.combat.equip(WeaponData.find(&"umbrella"), 0)
	await _ticks(2)


func test_umbrella_slows_the_fall() -> void:
	var time: Array[int] = []
	for id: StringName in [&"katana", &"umbrella"]:
		await _setup_stage()
		_player.combat.equip(WeaponData.find(id), 0)
		_player.place_at(_player.global_position + Vector2(0, -200), 1)
		await _ticks(2)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 2, 1000))
		var count := 0
		while not _player.is_on_floor() and count < 400:
			count += 1
			await _ticks(1)
		time.append(count)
		_clear_stage()
	_check(time[1] > time[0] * 2, "падение: катана %d, зонт %d тиков" % time)


## Зонт только замедляет падение: выше и дальше в прыжке без него не улететь за счёт подъёма.
func test_umbrella_does_not_lift() -> void:
	var tops: Array[float] = []
	for holds: bool in [false, true]:
		await _take_umbrella()
		var start := _player.global_position.y
		_input.play(func(t: int, f: InputFrame) -> void:
			_button(f, J, t, 0, 30)
			if holds:
				_button(f, B, t, 4, 1000))
		var top := 0.0
		for i in 60:
			await _ticks(1)
			top = maxf(top, start - _player.global_position.y)
		tops.append(top)
		_clear_stage()
	_check(absf(tops[0] - tops[1]) < 1.0, "высота прыжка %s" % [tops])


func test_umbrella_stops_shots_from_behind() -> void:
	for id: StringName in [&"katana", &"umbrella"]:
		await _setup_stage()
		_player.combat.equip(WeaponData.find(id), 0)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, B, t, 0, 1000))
		await _ticks(20)
		var hit := HitInfo.new()
		var shot := Node2D.new()
		shot.position = _player.position + Vector2(-_player.movement.facing * 40, 0)
		_stage.add_child(shot)
		hit.attacker = shot
		hit.attack = BLOW
		hit.damage = 20
		var result := _player.combat.receive_hit(hit)
		_check((result == HitInfo.Result.BLOCKED) == (id == &"umbrella"), "%s: снаряд сзади — %d" % [id, result])
		_clear_stage()


# --- Распорядитель ----------------------------------------------------------

func test_host_mask_tells_the_next_move() -> void:
	await _setup_stage()
	var host := await _spawn(HOST, 60) as FestivalHost
	host.wake()
	var moves: Dictionary[FestivalHost.Mask, Array] = {
		FestivalHost.Mask.JOY: [host.spin, host.spin_up], FestivalHost.Mask.ANGER: [host.slam, host.leap],
		FestivalHost.Mask.SORROW: [host.throw]}
	var seen: Dictionary[FestivalHost.Mask, bool] = {}
	for i in 1500:
		_player.combat.grant_invulnerability(10)
		await _ticks(1)
		if host.state == Enemy.State.ATTACK and host.runner.attack != host.swap:
			seen[host.mask] = true
			_check(host.runner.attack in moves[host.mask], "маска %d, а удар %s" % [host.mask, host.runner.attack.id])
	_check(seen.size() == 3, "масок показано %d" % seen.size())


func test_host_second_phase_is_empty() -> void:
	await _setup_stage()
	var host := await _spawn(HOST, 60) as FestivalHost
	host.wake()
	@warning_ignore("integer_division")
	host.health.damage(host.health.maximum / 2 - 1)
	_hit_enemy(host, "light_1")
	_check(host.phase == 2 and host.mask == FestivalHost.Mask.EMPTY and host.is_roaring, "вторая фаза не началась")
	var used: Array[StringName] = []
	for i in 900:
		_player.combat.grant_invulnerability(10)
		await _ticks(1)
		if host.state == Enemy.State.ATTACK and (used.is_empty() or used[-1] != host.runner.attack.id):
			used.append(host.runner.attack.id)
	_check(&"host_spin" in used and &"host_throw" in used and (&"host_slam" in used or &"host_leap" in used), "приёмы: %s" % [used])
	_check(not &"host_swap" in used, "пустая маска меняется")


## Бот: уклоняется от замаха, бьёт в паузах. Без Эхо и улучшений.
func _boss_bot(boss: Boss) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss) or _avoid_hazards(boss, f):
			return
		var gap := boss.global_position.x - _player.global_position.x
		var side := signi(int(gap)) if absf(gap) > 1.0 else 1
		var runner := boss.runner
		if boss.state == Enemy.State.ATTACK:
			if boss is CrystalVein and _dodge_vein(boss as CrystalVein, f, gap):
				return
			if absf(gap) < 130.0 and not runner.attack.id in [&"host_throw", &"host_swap", &"vein_rain"] \
					and runner.phase != AttackRunner.Phase.RECOVERY:
				f.move_x = side if _player.movement.facing != side else 0
				_parry(runner, f)
				return
		if absf(gap) > 44.0:
			f.move_x = side
		elif _player.movement.facing != side:
			f.move_x = side
		elif t % 34 < 2:
			f.pressed |= L if (t / 34) % 5 < 3 else H


func _dodge_vein(vein: CrystalVein, f: InputFrame, gap: float) -> bool:
	var runner := vein.runner
	if runner.attack == vein.tail:
		if runner.phase == AttackRunner.Phase.STARTUP and vein.tail.startup - runner.phase_tick < 10 or runner.phase == AttackRunner.Phase.ACTIVE:
			f.held |= J
			f.pressed |= J if _player.is_on_floor() else 0
		return true
	if vein.is_underground():
		var is_left := _player.global_position.x < 3530.0
		var is_right := _player.global_position.x > 3930.0
		f.move_x = 1 if is_left else -1 if is_right else (-1 if gap > 0.0 else 1)
		return true
	return false


func test_bot_beats_host() -> void:
	var manager := await _setup_game(true)
	await manager.change_room(&"festival_square", &"east")
	_walk(-1)
	await _until(func() -> bool: return _player.global_position.x < 52 * 16, 300)
	var host := manager.current_room.get_node("Enemies/FestivalHost") as FestivalHost
	_check(host.is_awake, "Распорядитель не проснулся")
	_input.play(_boss_bot(host))
	await _until(func() -> bool: return manager.state.has_flag(HOST_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против Распорядителя: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(HOST_FLAG), "бот проиграл, осталось %s" % (str(host.health.current) if is_instance_valid(host) else "0"))


# --- Жила -------------------------------------------------------------------

func test_vein_is_safe_only_underground() -> void:
	await _setup_stage()
	var vein := await _spawn(VEIN, 60) as CrystalVein
	vein.wake()
	vein._step = 2
	vein._cooldown_left = 0
	await _until(vein.is_underground, 120)
	_check(vein.is_underground(), "Жила не ныряет")
	_check(_hit_enemy(vein, "heavy") == HitInfo.Result.IGNORED, "её ранят под полом")
	_player.combat.grant_invulnerability(400)
	await _until(func() -> bool: return not vein.is_underground(), 300)
	_check(absf(vein.global_position.x - _player.global_position.x) < 20.0, "вылезла не под Рэем")
	_check(_hit_enemy(vein, "heavy") != HitInfo.Result.IGNORED, "её не ранить и наверху")


func test_smith_stuns_the_vein() -> void:
	var manager := await _setup_game(true)
	manager.state.set_flag(&"quest_smith/cage")
	await manager.change_room(&"vein_run", &"up")
	_player.place_at(Vector2(3680, 320), 1)
	await _ticks(10)
	var vein := manager.current_room.get_node("Enemies/CrystalVein") as CrystalVein
	_check(vein.is_awake, "Жила не проснулась")
	var stunned := 0
	for i in 1500:
		_player.combat.grant_invulnerability(10)
		await _ticks(1)
		if vein.state == Enemy.State.STAGGER:
			stunned += 1
	_check(stunned >= CrystalVein.HAMMER_TICKS - 5, "Дзин оглушил её на %d тиков" % stunned)
	_check(vein.health.current < vein.health.maximum, "молот не ранит")


func test_bot_beats_vein() -> void:
	for has_ally: bool in [true, false]: # кто оставил Дзина в клетке, дерётся один
		await _fight_vein(has_ally)
		_clear_stage()


func _fight_vein(has_ally: bool) -> void:
	var manager := await _setup_game(true)
	if has_ally:
		manager.state.set_flag(&"quest_smith/cage")
	await manager.change_room(&"vein_run", &"up")
	_player.place_at(Vector2(3560, 320), 1)
	await _ticks(10)
	var vein := manager.current_room.get_node("Enemies/CrystalVein") as CrystalVein
	_input.play(_boss_bot(vein))
	await _until(func() -> bool: return manager.state.has_flag(VEIN_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против Жилы: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(VEIN_FLAG), "бот проиграл, осталось %s" % (str(vein.health.current) if is_instance_valid(vein) else "0"))


# --- Погоня -----------------------------------------------------------------

## Кто просто стоит на вагонетке, тот доедет израненным; кто прыгает — почти целым.
func test_cart_ride_can_be_survived() -> void:
	var left: Array[int] = []
	for jumps: bool in [false, true]:
		var manager := await _setup_game()
		await manager.change_room(&"vein_run", &"up")
		var cart := manager.current_room.get_node("Objects/Cart") as RideCart
		var chaser := manager.current_room.get_node("Objects/VeinChaser") as VeinChaser
		_player.place_at(cart.global_position + Vector2(10, -2), 1)
		_input.play(func(_t: int, f: InputFrame) -> void:
			if not jumps:
				return
			if not is_instance_valid(manager.current_room) or not is_instance_valid(chaser):
				return
			var next := INF
			for node in manager.current_room.find_children("Barrier*", "", true, false):
				var gap := (node as Node2D).global_position.x - _player.global_position.x
				if gap > -12.0 and not (node as RailBarrier).is_broken:
					next = minf(next, gap)
			if next < 34.0:
				f.held |= J
				f.pressed |= J if _player.is_on_floor() else 0
			elif chaser.runner.phase == AttackRunner.Phase.STARTUP and chaser.runner.phase_tick > 24:
				_parry(chaser.runner, f)
				f.move_x = -1 if _player.movement.facing > 0 else 0)
		await _until(func() -> bool: return cart.position.x > 3340.0 or _player.health.current == 0, 60 * 40)
		left.append(_player.health.current)
		if jumps:
			_check(absf(_player.global_position.x - cart.global_position.x) < 60.0, "Рэй упал с вагонетки: %.0f" % (_player.global_position.x - cart.global_position.x))
			await _ticks(60)
			_check(not chaser.is_chasing, "погоня не кончилась у арены")
			_idle()
			await manager.change_room(&"vein_run", &"up")
			await _ticks(2)
			_check(manager.current_room.get_node_or_null("Objects/VeinChaser") == null, "погоня началась второй раз")
		_clear_stage()
	print("      погоня: стоял — %d, прыгал — %d здоровья" % left)
	_check(left[1] > left[0] + 30, "прыжки не помогают: %s" % [left])
	_check(left[1] >= 60, "погоню не пройти: осталось %d" % left[1])


func test_cart_waits_and_goes_back() -> void:
	var manager := await _setup_game()
	manager.state.set_flag(VEIN_FLAG)
	await manager.change_room(&"vein_run", &"up")
	var cart := manager.current_room.get_node("Objects/Cart") as RideCart
	await _ticks(2)
	_check(manager.current_room.get_node_or_null("Objects/VeinChaser") == null, "погоня после победы")
	var start := cart.position.x
	await _ticks(60)
	_check(is_equal_approx(cart.position.x, start), "вагонетка уехала пустой")
	cart.position.x = start + cart.length
	await _ticks(3)
	_player.place_at(cart.global_position + Vector2(0, -2), -1)
	await _ticks(120)
	_check(cart.position.x < start + cart.length - 60.0, "назад не везёт")


# --- Квартал ----------------------------------------------------------------

func test_quarter_climbs_are_possible() -> void:
	var manager := await _setup_game()
	manager.state.unlock_ability(&"wall_cling")
	manager.state.unlock_ability(&"shadow_dash")
	await _check_climbs(manager, [
		[&"quarter_gate", &"east", false, [Vector2i(18, 20), Vector2i(22, 16), Vector2i(29, 12), Vector2i(24, 8)]],
		[&"quarter_gate", &"east", false, [Vector2i(48, 20), Vector2i(52, 17)]],
		[&"red_street", &"east", false, [Vector2i(22, 28), Vector2i(25, 25), Vector2i(29, 22), Vector2i(27, 18), Vector2i(22, 14), Vector2i(25, 10), Vector2i(19, 7), Vector2i(22, 4)]],
		[&"red_street", &"east", false, [Vector2i(40, 28), Vector2i(43, 24), Vector2i(49, 21), Vector2i(55, 21), Vector2i(59, 18), Vector2i(53, 15), Vector2i(57, 12)]],
		[&"red_street", &"east", false, [Vector2i(80, 28), Vector2i(84, 24), Vector2i(80, 20), Vector2i(87, 16), Vector2i(94, 13), Vector2i(90, 10), Vector2i(93, 7), Vector2i(90, 4)]],
		[&"camellia_house", &"down", false, [Vector2i(20, 19), Vector2i(17, 16), Vector2i(22, 14)]],
		[&"umbrella_yard", &"down", false, [Vector2i(16, 22), Vector2i(19, 19), Vector2i(25, 18)]],
		[&"umbrella_yard", &"down", false, [Vector2i(33, 18), Vector2i(39, 18), Vector2i(35, 16), Vector2i(40, 14), Vector2i(31, 11), Vector2i(20, 8)]],
		[&"umbrella_yard", &"down", false, [Vector2i(41, 18), Vector2i(47, 16)]],
		[&"old_smithy", &"up", false, [Vector2i(8, 20), Vector2i(9, 17), Vector2i(12, 14), Vector2i(8, 11), Vector2i(11, 8), Vector2i(7, 5)]],
		[&"vein_run", &"up", false, [Vector2i(8, 20), Vector2i(8, 17), Vector2i(5, 14), Vector2i(10, 11), Vector2i(6, 8), Vector2i(10, 5)]],
	])


## Мирные комнаты: врагов нет, и пройти их можно пешком.
func test_quarter_can_be_walked() -> void:
	var manager := await _setup_game()
	for room: StringName in [&"quarter_gate", &"red_street", &"camellia_house"]:
		await manager.change_room(room, _any_exit(manager, room))
		_check(manager.current_room.get_node_or_null("Enemies") == null, "%s: враги в мирной комнате" % room)
	await manager.change_room(&"rooftops", &"west")
	_walk(-1)
	await _leave(manager, &"rooftops", &"quarter_gate", 400)
	_input.play(_run_bot(-1))
	await _leave(manager, &"quarter_gate", &"red_street", 900)
	_input.play(_run_bot(-1))
	await _leave(manager, &"red_street", &"festival_square", 1500)
