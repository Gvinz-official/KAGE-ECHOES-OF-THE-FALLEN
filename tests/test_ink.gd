extends RegionSuite
## Блок 11, сборка 0.31: тюрьма и выбор, боевые веера и лук, задания старых глав,
## опустевшее додзё, Чернильный пёс и конец первой части.

const HOUND := preload("res://scenes/enemies/ink_hound.tscn")
const DUMMY := preload("res://scenes/enemies/training_dummy.tscn")
const HOUND_FLAG := &"dojo_ink/InkHound"
const EMPEROR_FLAG := &"shadow_throne/ShadowEmperor"
const Q := "quest_smith/"
const T := 16


func _enter_prison() -> RoomManager:
	var manager := await _setup_game()
	_skip_memories(manager)
	manager.state.set_flag(&"quest_smith/started")
	manager.state.set_flag(&"quest_smith/bag")
	await manager.change_room(&"prison", &"up")
	await _ticks(20)
	return manager


func _get_guard(manager: RoomManager, number: int) -> PrisonGuard:
	return manager.current_room.get_node("Objects/Guard%d" % number) as PrisonGuard


# --- Тюрьма -----------------------------------------------------------------

func test_guard_sends_rei_back() -> void:
	var manager := await _enter_prison()
	var guard := _get_guard(manager, 1)
	var room := manager.current_room
	var health := _player.health.current
	guard.facing = 1
	_player.place_at(guard.global_position + Vector2(90, 0), -1)
	_idle()
	await _ticks(PrisonGuard.NOTICE_TICKS - 8)
	_check(is_instance_valid(room) and guard.alert > 0, "страж не заметил Рэя")
	var link: WeakRef = weakref(room)
	await _until(func() -> bool: return link.get_ref() == null, 120)
	await _ticks(60)
	_check(manager.current_data.id == &"prison", "Рэй в %s" % manager.current_data.id)
	_check(_player.global_position.x < 14 * T, "Рэй не у входа: %s" % _player.global_position)
	_check(_player.health.current == health and _player.is_physics_processing(), "Рэй ранен или не двигается")


func test_niche_hides_only_the_still() -> void:
	var manager := await _enter_prison()
	var guard := _get_guard(manager, 1)
	var niche := manager.current_room.get_node("Objects/Niche2") as HideSpot
	guard.facing = 1
	guard.position.x = niche.position.x - 80.0
	_player.place_at(niche.global_position, 1)
	_idle()
	await _ticks(3)
	_check(HideSpot.is_hidden(_player) and not guard.sees(_player), "в нише видно")
	guard.alert = 0
	guard.position.x = niche.position.x - 80.0
	guard.facing = 1
	_walk(1)
	await _ticks(8)
	_check(guard.sees(_player), "бегущего в нише не видно")


func test_echo_lures_the_guard() -> void:
	var manager := await _enter_prison()
	var guard := _get_guard(manager, 1)
	_player.place_at(Vector2(13 * T, 26 * T), 1)
	_player.echo.energy = 100.0
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, InputFrame.Btn.RECORD, t, 0, 2)
		_button(f, InputFrame.Btn.RECORD, t, 200, 2)
		_button(f, InputFrame.Btn.ECHO, t, 230, 2))
	await _ticks(210)
	guard.position.x = guard._home - guard.left
	await _until(func() -> bool: return guard.is_lured, 60)
	var was_x := guard.position.x
	await _ticks(40)
	_check(guard.is_lured and guard.facing == -1 and guard.position.x < was_x, "страж не пошёл к Эхо")
	_check(guard.alert == 0, "страж поднял тревогу из-за Эхо")


## Тюрьму можно пройти, не попавшись: от ниши к нише, без способностей.
func test_prison_can_be_sneaked_through() -> void:
	var manager := await _enter_prison()
	var room := manager.current_room
	_player.place_at(Vector2(13 * T, 26 * T), 1)
	var stops: Array[float] = []
	for i in 5:
		stops.append((room.get_node("Objects/Niche%d" % (i + 1)) as Node2D).position.x)
	var goal := [0]
	_input.play(func(_t: int, f: InputFrame) -> void:
		if not is_instance_valid(room):
			return
		var x := _player.global_position.x
		if goal[0] == stops.size(): # крадётся за спиной третьего стража и залезает на балку над ним
			var last := _get_guard(manager, 3)
			if last.facing > 0 and last.position.x - x > 45.0 or x > 1140.0:
				f.move_x = 1 if x < 1200.0 else 0
			if x > 1140.0:
				f.held |= J
				f.pressed |= J if _player.is_on_floor() and _player.global_position.y > 400.0 and x < 1190.0 else 0
			if x >= 1200.0 and (last.facing < 0 and last.position.x < 1150.0 or x > 1225.0):
				f.move_x = 1
			return
		if absf(stops[goal[0]] - x) > 5.0:
			f.move_x = signi(int(stops[goal[0]] - x))
			return
		if goal[0] + 1 == stops.size():
			var last := _get_guard(manager, 3)
			goal[0] += 1 if last.facing > 0 and last.position.x > 1110.0 and last.position.x < 1140.0 else 0
			return
		# Перебежка, когда по дороге никто не смотрит навстречу.
		var next := stops[goal[0] + 1]
		for i in 3:
			var guard := _get_guard(manager, i + 1)
			var ahead := guard.global_position.x - x
			if ahead > -30.0 and guard.global_position.x < next + 150.0 and guard.facing < 0:
				return
			if ahead > -30.0 and ahead < 120.0 + (next - x) * 0.4:
				return
			if ahead <= -30.0 and ahead > -150.0 and guard.facing > 0:
				return
		goal[0] += 1)
	var link: WeakRef = weakref(room)
	await _until(func() -> bool: return link.get_ref() == null or _player.global_position.x > 1300.0, 60 * 50)
	_check(is_instance_valid(room), "бот попался у ниши %d" % goal[0])
	_check(_player.global_position.x > 1300.0, "бот застрял у ниши %d, %s" % [goal[0], _player.global_position])


func test_prison_climbs_are_possible() -> void:
	var manager := await _setup_game()
	manager.state.set_flag(&"quest_smith/cage")
	await _check_climbs(manager, [
		[&"prison", &"up", false, [Vector2i(5, 26), Vector2i(6, 22), Vector2i(11, 19), Vector2i(6, 16), Vector2i(9, 13), Vector2i(5, 10), Vector2i(8, 7), Vector2i(5, 4)]],
		[&"prison", &"up", false, [Vector2i(27, 26), Vector2i(31, 22), Vector2i(36, 19)]],
		[&"prison", &"up", false, [Vector2i(50, 26), Vector2i(57, 22), Vector2i(54, 19)]],
	])


## Пока Рэй говорит с узником, страж до него светом не достаёт.
func test_cage_is_out_of_sight() -> void:
	var manager := await _enter_prison()
	var smith := _get_npc(manager, "Smith")
	for i in 3:
		var guard := _get_guard(manager, i + 1)
		var reach := guard._home + guard.right + PrisonGuard.SIGHT
		_check(reach < smith.position.x - 24.0, "страж %d видит у клетки: %.0f" % [i + 1, reach])


func test_thinking_changes_nothing() -> void:
	var manager := await _enter_prison()
	await _talk(manager, "Smith", 2)
	_check(not manager.state.has_flag(&"quest_smith/cage") and not manager.state.has_flag(&"quest_smith/left"), "раздумье что-то решило")
	_check(_get_npc(manager, "Smith").is_here() and _get_npc(manager, "Smith").get_dialogue().is_news(manager.state), "Дзин больше не спрашивает")


## Кнопка, которой листают строки, не должна сама сделать выбор.
func test_choice_waits_and_moves() -> void:
	var manager := await _enter_prison()
	var screen := _get_dialogue_screen()
	manager.current_room.dialogue_requested.emit(load("res://resources/dialogues/jin_cage.tres"))
	for i in 20:
		if screen.is_choosing():
			break
		screen.advance()
	_check(screen.is_choosing() and screen._answers.get_child_count() == 3, "выбора нет")
	var press := InputEventAction.new()
	press.action = &"jump"
	press.pressed = true
	screen._input(press)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(screen.is_choosing(), "выбор сделан случайно")
	var down := InputEventAction.new()
	down.action = &"move_down"
	down.pressed = true
	screen._input(down)
	_check(screen.answer == 1, "вниз не выбирает второй ответ")
	screen.choose(-1)
	_check(screen.answer == 2, "вверх от первого — не последний")
	for i in 3:
		await get_tree().process_frame
	var panel := (screen.get_node("Panel") as Control).get_global_rect()
	for row: Label in screen._answers.get_children():
		var rect := row.get_global_rect()
		_check(rect.position.y >= 0.0 and rect.end.y <= panel.position.y + 1.0, "ответ не на месте: %s, окно %s" % [rect, panel])
	screen._since = 1.0
	screen._input(press)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(screen.data == null and not get_tree().paused, "выбор не подтвердился")


## Второй путь: Рэй оставил Дзина. Казнь, пустая кузня, разговор с О-Рин, награды нет.
func test_leaving_the_smith() -> void:
	var manager := await _enter_prison()
	var state := manager.state
	var quest := QuestData.find(&"smith")
	var damage := _player.combat.runner.damage_scale
	await _talk(manager, "Smith", 1)
	await _ticks(2)
	_check(state.has_flag(&"quest_smith/left") and quest.is_other(state), "выбор не сохранён")
	_check(not _get_npc(manager, "Smith").is_here() and _get_npc(manager, "Condemned").is_here(), "Дзина не увели")
	_player.place_at(Vector2(36 * T, 26 * T), -1)
	_walk(-1)
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 300)
	_check(screen.data != null, "казни нет")
	await _read(screen)
	await _ticks(2)
	_check(state.has_flag(&"quest_smith/dead") and not _get_npc(manager, "Condemned").is_here(), "казнь не случилась")
	_check((manager.current_room.get_node("Decor/Hammer") as Node2D).visible, "молота на полу нет")
	_player.place_at(Vector2(93 * T, 25 * T), 1)
	_idle()
	await _leave(manager, &"prison", &"old_smithy", 200)
	_check(not _get_npc(manager, "Smith").is_here(), "казнённый у горна")
	_player.place_at(Vector2(18 * T, 20 * T), 1)
	_walk(1)
	await _until(func() -> bool: return screen.data != null, 200)
	await _read(screen)
	await _ticks(60)
	_check(state.has_flag(&"quest_smith/lamp"), "лампа не погасла")
	_player.place_at(Vector2(57 * T, 19 * T), 1)
	_idle()
	await _leave(manager, &"old_smithy", &"vein_run", 200)
	await _ticks(2)
	_check(manager.current_room.get_node_or_null("Objects/SmithAlly") == null, "казнённый дерётся с Жилой")
	state.set_flag(&"vein_run/CrystalVein")
	await manager.change_room(&"vein_run", &"up")
	_check(not _get_npc(manager, "Smith").is_here(), "казнённый благодарит")
	await manager.change_room(&"camellia_house", &"down")
	var shards := state.shards
	await _talk(manager, "ORin", 0)
	_check(quest.is_done(state) and state.shards == shards + 40, "правда не закончила задание")
	var after := await _talk(manager, "ORin")
	_check(after != null and state.shards == shards + 40, "О-Рин платит второй раз")
	await manager.change_room(&"dojo_hall", &"east")
	_check(not _get_npc(manager, "Smith").is_here(), "казнённый в додзё")
	_check(is_equal_approx(_player.combat.runner.damage_scale, damage), "награда без кузнеца")


## Кто спас Дзина в прошлой версии, тому тюрьма ничего не ломает.
func test_old_save_has_an_open_cage() -> void:
	var old := WorldState.new()
	old.set_flag(&"quest_smith/lamp")
	old.set_flag(&"quest_smith/done")
	var state := WorldState.from_dict(old.to_dict())
	_check(state.has_flag(&"quest_smith/cage") and QuestData.find(&"smith").is_done(state), "старое сохранение потеряло Дзина")


# --- Оружие -----------------------------------------------------------------

func test_bow_counts_arrows() -> void:
	await _setup_stage()
	_player.combat.equip(WeaponData.find(&"bow"), 0)
	var dummy := await _spawn(DUMMY, 170)
	_check(_player.combat.arrows == 6, "стрел %d" % _player.combat.arrows)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, H, t, 0, 2))
	await _ticks(70)
	_check(_player.combat.arrows == 5 and dummy.health.current < dummy.health.maximum, "стрела не долетела, стрел %d" % _player.combat.arrows)
	_player.combat.arrows = 0
	var was := dummy.health.current
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, H, t, 0, 2))
	await _ticks(70)
	_check(dummy.health.current == was, "выстрел без стрел")
	_player.place_at(Vector2(dummy.global_position.x - 30, _player.global_position.y), 1)
	_input.play(func(t: int, f: InputFrame) -> void: _button(f, L, t, 0, 2))
	await _ticks(50)
	_check(_player.combat.arrows == 1, "удар вблизи вернул %d" % _player.combat.arrows)


## Веера отбивают снаряд назад обычным ударом, катана только разрубает.
func test_fans_return_shots() -> void:
	for id: StringName in [&"katana", &"fans"]:
		await _setup_stage()
		_player.combat.equip(WeaponData.find(id), 0)
		var orb := (load("res://scenes/combat/voice_orb.tscn") as PackedScene).instantiate() as VoiceOrb
		orb.position = _player.position + Vector2(200, -24)
		_stage.add_child(orb)
		await _ticks(2)
		var hit := HitInfo.new()
		hit.attacker = _player
		hit.facing = 1
		hit.attack = _player.combat.combo.weapon.get_attack(&"heavy")
		orb._on_cut(hit)
		await _ticks(2)
		var is_returned := is_instance_valid(orb) and orb.is_returned
		_check(is_returned == (id == &"fans"), "%s: снаряд вернулся — %s" % [id, is_returned])
		_clear_stage()


func test_kite_reel_slows_the_fall() -> void:
	var time: Array[int] = []
	for has_reel: bool in [false, true]:
		await _setup_stage()
		if has_reel:
			_player.combat.relics.assign([RelicData.find(&"kite_reel")])
		_player.place_at(_player.global_position + Vector2(0, -200), 1)
		await _ticks(2)
		_input.play(func(t: int, f: InputFrame) -> void: _button(f, J, t, 2, 1000))
		var count := 0
		while not _player.is_on_floor() and count < 400:
			count += 1
			await _ticks(1)
		time.append(count)
		_clear_stage()
	_check(time[1] > time[0] * 1.5, "падение: без катушки %d, с ней %d" % time)


# --- Задания старых глав ----------------------------------------------------

## Каждое задание проходит от первой строки до награды.
func test_side_quests_can_be_finished() -> void:
	var manager := await _setup_game()
	_skip_memories(manager)
	for item: Array in [
		[&"bride", &"lantern_street", "Musician", [[&"whisper_hall", "SongSheet"]], "Fans", &"fans"],
		[&"archer", &"outer_palace", "Archer", [[&"moon_bridge", "MoonArrow"]], "Bow", &"bow"],
		[&"kite", &"outer_palace", "Teru", [[&"wind_pass", "Kite"]], "KiteReel", &"kite_reel"],
		[&"doll", &"shadow_theatre", "Puppeteer", [[&"watchtower", "DollHead"], [&"canals", "DollHand"]], "", &""],
	]:
		var quest := QuestData.find(item[0])
		for find: Array in item[3]:
			await manager.change_room(find[0], _any_exit(manager, find[0]))
			_check(not (manager.current_room.get_node("Objects/%s" % find[1]) as FlagItem).visible, "%s видно до задания" % find[1])
		await manager.change_room(item[1], _any_exit(manager, item[1]))
		if item[4] != "":
			_check(not manager.current_room.get_node("Objects/%s" % item[4]).call(&"is_given"), "%s: награда лежит заранее" % item[0])
		await _talk(manager, item[2])
		_check(quest.get_progress(manager.state) == 1, "%s не началось" % item[0])
		for find: Array in item[3]:
			await manager.change_room(find[0], _any_exit(manager, find[0]))
			_player.place_at((manager.current_room.get_node("Objects/%s" % find[1]) as Node2D).global_position, 1)
			_idle()
			await _ticks(6)
		await manager.change_room(item[1], _any_exit(manager, item[1]))
		await _talk(manager, item[2])
		_check(quest.is_done(manager.state), "%s не закончено: %d" % [item[0], quest.get_progress(manager.state)])
		if item[4] != "":
			_player.place_at((manager.current_room.get_node("Objects/%s" % item[4]) as Node2D).global_position, 1)
			_idle()
			await _ticks(6)
			_check(item[5] in manager.state.weapons or item[5] in manager.state.relics, "%s: награда не взята" % item[0])
	manager.state._flags.erase(&"shadow_theatre/MemoryDoll")
	await manager.change_room(&"shadow_theatre", _any_exit(manager, &"shadow_theatre"))
	_check((manager.current_room.get_node("Objects/MemoryDoll") as Node2D).visible, "воспоминания о кукле нет")


func test_lantern_for_a_brother() -> void:
	var manager := await _setup_game()
	manager.state.set_flag(&"quest_smith/bag")
	await manager.change_room(&"red_street", &"house")
	await _talk(manager, "Lamplighter")
	await manager.change_room(&"snow_gate", _any_exit(manager, &"snow_gate"))
	await _talk(manager, "LampGrave")
	await manager.change_room(&"red_street", &"house")
	var shards := manager.state.shards
	await _talk(manager, "Lamplighter")
	_check(manager.state.has_flag(&"quest_lantern/done") and manager.state.shards == shards + 80, "фонарщик не поблагодарил")
	await _ticks(2)
	_check(not _get_npc(manager, "Lamplighter").is_here(), "фонарщик в двух местах")
	await manager.change_room(&"dojo_hall", &"east")
	_check(_get_npc(manager, "Lamplighter").is_here(), "фонарщик не пришёл в додзё")


func test_novice_speaks_to_the_echo() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"monk_cells", _any_exit(manager, &"monk_cells"))
	await _talk(manager, "Novice")
	var energy := _player.echo.max_energy
	var screen := _get_dialogue_screen()
	await _ticks(90)
	_check(screen.data == null, "послушник заговорил без Эхо")
	_player.echo.energy = 100.0
	_input.play(func(t: int, f: InputFrame) -> void:
		_button(f, InputFrame.Btn.RECORD, t, 0, 2)
		_button(f, InputFrame.Btn.RECORD, t, 120, 2)
		_button(f, InputFrame.Btn.ECHO, t, 130, 2))
	await _until(func() -> bool: return screen.data != null, 300)
	await _read(screen)
	await _ticks(2)
	_check(manager.state.has_flag(&"quest_silence/done"), "послушник молчит и с Эхо")
	_check(is_equal_approx(_player.echo.max_energy, energy + 10.0), "энергия %.0f" % _player.echo.max_energy)


## Последние слова звучат один раз, и только после победы.
func test_last_words() -> void:
	for item: Array in [["master", &"silence_court", &"silence_court/BlindMaster"], ["widow", &"widow_hall", &"widow_hall/RedWidow"],
			["monk", &"soul_forge", &"soul_forge/IronMonk"], ["ronin", &"mirror_lake", &"mirror_lake/MirrorRonin"], ["emperor", &"shadow_throne", EMPEROR_FLAG]]:
		var manager := await _setup_game()
		manager.state._flags.erase(StringName("words/" + item[0]))
		var screen := _get_dialogue_screen()
		await manager.change_room(item[1], _any_exit(manager, item[1]))
		var zone := manager.current_room.get_node("Objects/LastWords") as Node2D
		_player.place_at(zone.global_position, 1)
		_idle()
		await _ticks(110)
		_check(screen.data == null, "%s говорит до боя" % item[0])
		manager.state.set_flag(item[2])
		await _until(func() -> bool: return screen.data != null, 200)
		_check(screen.data != null, "%s молчит" % item[0])
		await _read(screen)
		await _ticks(110)
		_check(screen.data == null and manager.state.has_flag(StringName("words/" + item[0])), "%s повторяется" % item[0])
		_clear_stage()


# --- Писарь и пустое додзё --------------------------------------------------

func test_scribe_moves_in() -> void:
	var manager := await _setup_game()
	await manager.change_room(&"dojo_hall", &"east")
	_check(not _get_npc(manager, "Scribe").is_here() and not _get_npc(manager, "ScribeGuest").is_here(), "писарь в додзё раньше времени")
	await manager.change_room(&"silent_archive", _any_exit(manager, &"silent_archive"))
	await _talk(manager, "Scribe")
	_check(not _get_npc(manager, "Scribe").is_here(), "писарь остался в архиве")
	await manager.change_room(&"dojo_hall", &"east")
	await _talk(manager, "Scribe")
	_check(QuestData.find(&"journal").is_done(manager.state), "писарь не поселился")


## Кто пропустил архив, к тому писарь придёт сам.
func test_scribe_comes_himself() -> void:
	var manager := await _setup_game()
	manager.state.set_flag(&"silence_court/BlindMaster")
	await manager.change_room(&"dojo_hall", &"east")
	await _talk(manager, "ScribeGuest")
	_check(not _get_npc(manager, "ScribeGuest").is_here() and _get_npc(manager, "Scribe").is_here(), "писарей двое или ни одного")


func _empty_dojo() -> RoomManager:
	var manager := await _setup_game(true)
	_skip_memories(manager)
	for flag: String in ["quest_journal/started", "quest_journal/done", "quest_smith/started", "quest_smith/cage", "quest_smith/met", "quest_smith/done",
			"quest_lantern/done", "silence_court/BlindMaster"]:
		manager.state.set_flag(StringName(flag))
	await manager.change_room(&"dojo_hall", &"east")
	for who: String in ["Smith", "Scribe", "Lamplighter"]:
		_check(_get_npc(manager, who).is_here(), "%s не живёт в додзё" % who)
	manager.state.set_flag(EMPEROR_FLAG)
	await manager.change_room(&"dojo_hall", &"east")
	await _ticks(3)
	return manager


func test_dojo_is_empty_after_the_emperor() -> void:
	var manager := await _empty_dojo()
	var state := manager.state
	_check(state.has_flag(&"part_one/empty"), "додзё не опустело")
	for who: String in ["Smith", "Scribe", "Lamplighter"]:
		_check(not _get_npc(manager, who).is_here(), "%s остался" % who)
	await _talk(manager, "ClueTea")
	await _talk(manager, "ClueForge")
	_check(is_equal_approx(_player.combat.runner.damage_scale, 1.1), "закалка пропала вместе с кузнецом")
	var book := manager.current_room.get_node("Objects/InkJournal") as InkJournal
	_check(book.is_ready(), "журнала нет на столе")
	await _open_journal(manager)
	await _until(func() -> bool: return manager.current_data.id == &"dojo_ink", 200)
	_check(manager.current_data.id == &"dojo_ink" and state.has_flag(&"part_one/list"), "журнал не увёл в бой")
	var journal := _stage.find_children("*", "JournalScreen", true, false)[0] as JournalScreen
	journal.open(state)
	_check(journal._heading.text == "СПИСОК" and journal._note.visible, "журнал не стал списком")
	journal.close()


func _open_journal(manager: RoomManager) -> void:
	var book := manager.current_room.get_node("Objects/InkJournal") as InkJournal
	_player.place_at(book.global_position, 1)
	_idle()
	await _ticks(6)
	var screen := _get_dialogue_screen()
	_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 3 else 0)
	await _until(func() -> bool: return screen.data != null, 30)
	_check(screen.data != null, "журнал не открылся")
	await _read(screen)
	_idle()


# --- Чернильный пёс ---------------------------------------------------------

func test_hound_crashes_into_the_wall() -> void:
	await _setup_stage()
	_add_box(Rect2(_player.global_position.x - 130, -200, 32, 300), 1, false)
	var hound := await _spawn(HOUND, 60) as InkHound
	hound.wake()
	_player.combat.grant_invulnerability(600)
	hound.state = Enemy.State.ATTACK
	hound.runner.start(hound.charge, -1)
	await _until(func() -> bool: return hound.state == Enemy.State.STAGGER, 200)
	_check(hound.state == Enemy.State.STAGGER, "пёс не оглушён стеной")


func test_heavy_hit_breaks_the_howl() -> void:
	for attack: String in ["light_1", "heavy"]:
		await _setup_stage()
		var hound := await _spawn(HOUND, 60) as InkHound
		hound.wake()
		hound.state = Enemy.State.ATTACK
		hound.runner.start(hound.howl, -1)
		await _ticks(20)
		_hit_enemy(hound, attack)
		_check((hound.state == Enemy.State.STAGGER) == (attack == "heavy"), "%s: состояние %d" % [attack, hound.state])
		_clear_stage()


func test_howl_erases_a_platform() -> void:
	var manager := await _setup_game(true)
	_skip_memories(manager)
	await manager.change_room(&"dojo_ink", &"hall")
	var planks := manager.current_room.get_node("Objects/Planks1") as InkPlatform
	var hound := manager.current_room.get_node("Enemies/InkHound") as InkHound
	hound._cooldown_left = 5000
	hound.set_physics_process(false)
	hound._erase()
	_check(not planks.is_gone(), "помост исчез без предупреждения")
	await _ticks(InkPlatform.WARN_TICKS + 2)
	_check(planks.is_gone(), "помост не стёрт")
	_check(manager.current_room.find_children("*", "InkPool", true, false).size() == 2, "луж нет")
	await _ticks(InkPlatform.GONE_TICKS + 2)
	_check(not planks.is_gone(), "помост не вернулся")
	_check(manager.current_room.find_children("*", "InkPool", true, false).is_empty(), "лужи не высохли")


func test_mask_joins_the_fight() -> void:
	var manager := await _setup_game(true)
	_skip_memories(manager)
	await manager.change_room(&"dojo_ink", &"hall")
	await _ticks(30)
	var hound := manager.current_room.get_node("Enemies/InkHound") as InkHound
	var ally := manager.current_room.get_node("Objects/MaskAlly") as MaskAlly
	_check(hound.is_awake and not ally.is_here, "Маска пришла раньше времени")
	@warning_ignore("integer_division")
	hound.health.damage(hound.health.maximum / 2 - 1)
	_hit_enemy(hound, "light_1")
	_check(hound.phase == 2 and ally.is_here, "Маска не пришла")
	var health := hound.health.current
	for i in 1500:
		_player.combat.grant_invulnerability(10)
		await _ticks(1)
		if hound.health.current < health:
			break
	_check(hound.health.current < health, "Маска не бьёт пса")
	_check(ally.position.x > 3 * T and ally.position.x < 43 * T, "Маска ушла в стену")


func _hound_bot(hound: InkHound) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(hound) or _avoid_hazards(hound, f):
			return
		var gap := hound.global_position.x - _player.global_position.x
		var side := signi(int(gap)) if absf(gap) > 1.0 else 1
		var runner := hound.runner
		for pool: InkPool in hound.get_parent().find_children("*", "InkPool", true, false):
			var from_pool := _player.global_position.x - pool.global_position.x
			if absf(from_pool) < InkPool.HALF + 8.0 and pool._tick > 10:
				f.move_x = 1 if from_pool >= 0.0 else -1
				return
		if hound.is_in_puddle():
			f.move_x = 1 if _player.global_position.x < 120.0 else -1 if _player.global_position.x > 616.0 else -side
			return
		if hound.state == Enemy.State.ATTACK and runner.phase != AttackRunner.Phase.RECOVERY:
			if runner.attack == hound.charge:
				if runner.phase == AttackRunner.Phase.ACTIVE and absf(gap) < 100.0 and signi(int(gap)) == -hound.facing:
					f.held |= J
					f.pressed |= J if _player.is_on_floor() else 0
				return
			if absf(gap) < 140.0 and runner.attack != hound.howl:
				f.move_x = side if _player.movement.facing != side else 0
				_parry(runner, f)
				return
		if absf(gap) > 58.0:
			f.move_x = side
		elif _player.movement.facing != side:
			f.move_x = side
		elif hound.is_howling():
			f.pressed |= H if t % 20 < 2 else 0
		elif t % 34 < 2:
			f.pressed |= L if (t / 34) % 5 < 3 else H


## Бот побеждает пса без Эхо и улучшений, дальше — разговор, титры и снова додзё.
func test_first_part_ends_in_the_dojo() -> void:
	var manager := await _empty_dojo()
	await _open_journal(manager)
	await _until(func() -> bool: return manager.current_data.id == &"dojo_ink", 200)
	await _ticks(30)
	var hound := manager.current_room.get_node("Enemies/InkHound") as InkHound
	_check(hound.is_awake, "пёс не проснулся")
	_input.play(_hound_bot(hound))
	await _until(func() -> bool: return manager.state.has_flag(HOUND_FLAG) or _player.health.current == 0, 60 * 240)
	print("      бот против Чернильного пса: %.0f с, здоровье %d" % [_bot_ticks / 60.0, _player.health.current])
	_check(manager.state.has_flag(HOUND_FLAG), "бот проиграл, осталось %s" % (str(hound.health.current) if is_instance_valid(hound) else "0"))
	if not manager.state.has_flag(HOUND_FLAG):
		return
	_idle()
	var screen := _get_dialogue_screen()
	await _until(func() -> bool: return screen.data != null, 300)
	_check(screen.data != null and _get_npc(manager, "Mask").is_here(), "Маска не заговорила")
	await _read(screen)
	var titles := _stage.find_children("*", "EndingScreen", true, false)[0] as EndingScreen
	await _until(func() -> bool: return titles.ending != null, 30)
	_check(titles.ending != null, "титров нет")
	for i in 12:
		if titles.ending == null:
			break
		titles._time += 1.0 if titles._time > 0.0 else 0.0
		titles._advance()
		await get_tree().process_frame
	await _until(func() -> bool: return manager.current_data.id == &"dojo_hall", 300)
	_check(manager.current_data.id == &"dojo_hall" and manager.state.has_flag(&"part_one/done"), "Рэй не вернулся в додзё")
	_check(_get_npc(manager, "Mask").is_here() and QuestData.find(&"tea").is_done(manager.state), "часть не закончена")
	_check(not get_tree().paused and _player.is_physics_processing(), "игра стоит")
