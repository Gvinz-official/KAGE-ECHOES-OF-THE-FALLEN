extends RegionSuite
## Блок 11, сборка 0.34: Бумажный город, друзья в бою, погоня и «Чистый лист».

const T := 16
const Q := "paper/"
const NAME := "quest_name/"
const MET := "quest_smith/met"
const PAGE := &"blank_hall/BlankPage"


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


## Разрубить строку тремя ударами.
func _cut(manager: RoomManager) -> void:
	var bond := _object(manager, "Bond") as InkBond
	for i in 3:
		var hit := HitInfo.new()
		hit.attack = load("res://resources/attacks/katana/light_1.tres")
		hit.damage = 10
		hit.attacker = _player
		_check((bond.get_node("Hurtbox") as Hurtbox).receive(hit) == HitInfo.Result.HIT, "строка не рвётся от удара %d" % (i + 1))
		await _ticks(InkBond.SHAKE + 1)


# --- Город из бумаги ------------------------------------------------------------

func test_road_to_the_city_opens_after_the_well() -> void:
	for is_open: bool in [false, true]:
		var manager := await _enter(&"well_view", &"west", ["hills/truth"] if is_open else [])
		_player.place_at(Vector2(60 * T, 19 * T - 1), 1)
		_walk(1)
		await _ticks(110)
		_check((manager.current_data.id == &"letter_road") == is_open, "дорога в город: %s" % manager.current_data.id)
		_clear_stage()


## Лист предупреждает о капле, пропадает и возвращается сам.
func test_ink_rain_erases_and_rewrites() -> void:
	var manager := await _enter(&"letter_road", &"west")
	var sheet: PaperPiece
	for node in manager.current_room.get_node("Objects").get_children():
		if node is PaperPiece:
			sheet = node
			break
	await _until(func() -> bool: return sheet.is_written and sheet.get_drop() > 0.0 and sheet.get_drop() < 0.1, 400)
	_player.place_at(sheet.global_position + Vector2(40, -1), 1)
	await _ticks(20)
	_check(_player.is_on_floor(), "лист не держит до капли")
	await _ticks(70)
	_check(not sheet.is_written and _player.global_position.y > sheet.global_position.y + 4.0, "капля не стёрла лист")
	_player.place_at(Vector2(20 * T, 19 * T - 1), 1)
	await _ticks(PaperPiece.GONE_TICKS + 5)
	_check(sheet.is_written, "лист не вернулся")


func test_only_one_name_is_remembered() -> void:
	var manager := await _enter(&"scroll_houses", &"west", [NAME + "started"])
	var count := func(word: String) -> int:
		return manager.current_room.get_node("Objects").get_children().filter(
			func(node: Node) -> bool: return node is PaperPiece and (node as PaperPiece).word == word and (node as PaperPiece).is_written).size()
	_check(count.call("Аяме") == 0, "дом стоит без имени")
	for pair: Array in [["PlateAyame", "Аяме", "Кадзу"], ["PlateKazu", "Кадзу", "Аяме"]]:
		_player.place_at((_object(manager, pair[0]) as Node2D).global_position + Vector2(-8, -1), 1)
		_idle()
		await _ticks(6)
		_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 3 else 0)
		await _ticks(8)
		_check(count.call(pair[1]) == 4 and count.call(pair[2]) == 0, "%s: имя не сработало" % pair[1])


## Подъём по именам от земли до банки синих чернил.
func test_paper_climbs_are_possible() -> void:
	var manager := await _enter(&"scroll_houses", &"west", [NAME + "started", Q + "bard_told"])
	for part: Array in [["Аяме", [Vector2i(11, 58), Vector2i(16, 54), Vector2i(26, 50), Vector2i(17, 46), Vector2i(25, 42)]],
			["Кадзу", [Vector2i(22, 42), Vector2i(15, 38), Vector2i(23, 35), Vector2i(32, 35), Vector2i(39, 32)]],
			["Нао", [Vector2i(38, 32), Vector2i(31, 28), Vector2i(20, 24), Vector2i(30, 20), Vector2i(20, 16), Vector2i(11, 13)]]]:
		get_tree().call_group(PaperPiece.GROUP, &"read", part[0])
		await _ticks(4)
		await _check_climbs(manager, [[&"scroll_houses", &"west", true, part[1]]])
	_player.place_at(Vector2(9 * T, 13 * T - 1), -1)
	_walk(-1)
	await _ticks(20)
	_check(manager.state.has_flag(StringName(NAME + "ink")), "банка не взята")
	_idle()
	await _check_climbs(manager, [
		[&"mute_stage", &"east", true, [Vector2i(50, 21), Vector2i(39, 17), Vector2i(46, 13)]],
		[&"one_line_house", &"west", true, [Vector2i(10, 19), Vector2i(14, 15), Vector2i(22, 11)]],
		[&"nameless_desk", &"up", true, [Vector2i(21, 16), Vector2i(16, 12), Vector2i(9, 8)]],
		[&"name_archive", &"west", true, [Vector2i(8, 25), Vector2i(12, 21), Vector2i(20, 17), Vector2i(12, 13), Vector2i(22, 10)]],
		[&"name_archive", &"west", true, [Vector2i(40, 25), Vector2i(47, 21), Vector2i(54, 17), Vector2i(45, 13)]],
	])


func test_yard_leads_up_to_the_stage() -> void:
	var manager := await _enter(&"origami_yard", &"west")
	for node in manager.current_room.get_node("Objects").get_children():
		if node is PaperPiece:
			(node as PaperPiece).period = 0 # без дождя: проверяем только прыжки
			(node as PaperPiece).is_written = true
			(node.get_node("Shape") as CollisionShape2D).disabled = false
	await _check_climbs(manager, [[&"origami_yard", &"west", true, [Vector2i(28, 34), Vector2i(32, 30), Vector2i(42, 26), Vector2i(52, 22),
		Vector2i(42, 18), Vector2i(31, 17), Vector2i(18, 16), Vector2i(6, 14)]]])
	_walk(-1)
	await _leave(manager, &"origami_yard", &"mute_stage", 200)


# --- Друзья ---------------------------------------------------------------------

func test_musician_is_freed_and_fights() -> void:
	var manager := await _enter(&"mute_stage", &"east")
	_check((_object(manager, "Bond").get_node("Hurtbox") as Hurtbox).handler.is_valid(), "строку не разрубить")
	await _talk(manager, "Bard")
	await _cut(manager)
	_check(manager.state.has_flag(StringName(Q + "bard")), "строка не разорвана")
	_player.combat.grant_invulnerability(6000)
	await _ticks(Ambush.WAIT_TICKS + 4)
	var foes := manager.current_room.get_enemies()
	_check(foes.size() == 3 and (_object(manager, "BardAlly") as FriendAlly).is_here(), "засады или друга нет: %d" % foes.size())
	var before := 0
	for foe in foes:
		before += foe.health.current
	await _ticks(400)
	var after := 0
	for foe in manager.current_room.get_enemies():
		after += foe.health.current
	_check(after < before, "музыкантша не помогает")
	await _finish_ambush(manager)
	_check(manager.state.has_flag(StringName(Q + "bard_fight")), "засада не закончилась")
	await _talk(manager, "Bard")
	_check(manager.state.has_flag(StringName(Q + "bard_told")), "дорога дальше не открыта")


## Убивает всех, кто остался, и журавлей из тигров тоже.
func _finish_ambush(manager: RoomManager) -> void:
	for i in 300:
		if (_object(manager, "Ambush") as Ambush).is_over():
			return
		for foe in manager.current_room.get_enemies():
			if foe.state != Enemy.State.DEAD and foe.is_inside_tree():
				_hit_enemy(foe, "heavy")
		await _ticks(5)


## Дзин бьётся рядом, только если Рэй его когда-то спас.
func test_pair_handles_both_fates_of_jin() -> void:
	for has_jin: bool in [true, false]:
		var manager := await _enter(&"one_line_house", &"west", [MET] if has_jin else ["quest_smith/dead"])
		_check(_get_npc(manager, "Smith").is_here() == has_jin, "Дзин: %s" % has_jin)
		await _talk(manager, "ORin")
		await _cut(manager)
		_player.combat.grant_invulnerability(6000)
		await _ticks(Ambush.WAIT_TICKS + 4)
		_check((_object(manager, "SmithAlly") as FriendAlly).is_here() == has_jin, "Дзин в бою: %s" % has_jin)
		_check((_object(manager, "ORinAlly") as FriendAlly).is_here(), "О-Рин не сражается")
		await _ticks(500)
		await _finish_ambush(manager)
		await _ticks(4)
		await _talk(manager, "ORin")
		_check(manager.state.has_flag(StringName(Q + "pair_told")), "выход не открыт")
		_player.place_at(Vector2(66 * T, 19 * T - 1), 1)
		_walk(1)
		await _leave(manager, &"one_line_house", &"folding_streets", 200)
		_clear_stage()


## Друг никогда не добивает: последний удар за Рэем.
func test_friends_leave_the_last_blow() -> void:
	await _setup_stage()
	var tiger := await _spawn(load("res://scenes/enemies/paper_tiger.tscn"), 200.0)
	for i in 30:
		tiger.take_help(22, 10)
	_check(tiger.health.current == 1 and tiger.state != Enemy.State.DEAD, "друг добил врага: %d" % tiger.health.current)


func test_tiger_unfolds_into_a_crane() -> void:
	await _setup_stage()
	var tiger := await _spawn(load("res://scenes/enemies/paper_tiger.tscn"), 60.0)
	for i in 40:
		if tiger.state == Enemy.State.DEAD:
			break
		_hit_enemy(tiger, "heavy")
		await _ticks(2)
	await _ticks(4)
	var cranes := _stage.get_children().filter(func(node: Node) -> bool: return node is Enemy and (node as Enemy).data.id == &"paper_crane")
	_check(cranes.size() == 1, "журавлей %d" % cranes.size())


# --- Погоня ---------------------------------------------------------------------

func test_runner_escapes_the_folding_street() -> void:
	var manager := await _enter(&"folding_streets", &"west", [], true)
	_input.play(_run_bot(1))
	var gap := [999.0]
	await _until(func() -> bool:
		var wall := manager.current_room.get_node_or_null("Objects/Crumple") as CrumpleWall # после выхода её уже нет
		if wall != null and wall.is_chasing and wall._tick > CrumpleWall.WAKE_TICKS:
			gap[0] = minf(gap[0], _player.global_position.x - wall.front)
		return manager.state.has_flag(&"folding_streets/escaped") or manager.is_changing(), 60 * 60)
	print("      погоня: ближе всего стена была в %.0f px" % gap[0])
	_check(manager.state.has_flag(&"folding_streets/escaped"), "бот не убежал, Рэй в %s" % (_player.global_position / 16.0))


func test_crumpled_street_starts_again() -> void:
	var manager := await _enter(&"folding_streets", &"west")
	_player.place_at(Vector2(20 * T, 21 * T - 1), 1)
	await _until(func() -> bool: return manager.is_changing(), 900)
	_check(manager.is_changing(), "стена не догнала стоящего")
	await _until(func() -> bool: return not manager.is_changing(), 300)
	_check(manager.current_data.id == &"folding_streets" and _player.global_position.x < 12 * T and _player.health.current > 0,
		"после погони Рэй в %s" % (_player.global_position / 16.0))


# --- Чистый лист ----------------------------------------------------------------

func _meet_page(flags: Array = [MET]) -> BlankPage:
	var manager := await _enter(&"blank_hall", &"west", [Q + "page"] + flags, true)
	_player.place_at(Vector2(24 * T, 19 * T - 1), 1)
	await _ticks(10)
	return manager.current_room.get_node("Enemies/BlankPage") as BlankPage


func _find_trick(boss: BlankPage) -> FaceTrick:
	for node in boss.get_parent().get_children():
		if node is FaceTrick and not node.is_queued_for_deletion():
			return node
	return null


func _page_bot(boss: BlankPage) -> Callable:
	return func(t: int, f: InputFrame) -> void:
		_bot_ticks = t
		if not is_instance_valid(boss):
			return
		if _avoid_hazards(boss, f):
			return
		var trick := _find_trick(boss)
		var goal := boss.global_position.x
		if trick != null:
			goal = trick.global_position.x + trick.get_offset_of(trick.false_index)
		var gap := goal - _player.global_position.x
		var side := 1 if gap >= 0.0 else -1
		for node in boss.get_parent().get_children():
			if node is VoiceOrb and (node as Node2D).global_position.distance_to(_player.global_position + Vector2(0, -20)) < 80.0:
				f.held |= B
				return
		if trick == null and boss.state == Enemy.State.ATTACK and boss.runner.phase != AttackRunner.Phase.RECOVERY \
				and boss.runner.attack in [boss.slam, boss.slash, boss.slash_up] and absf(gap) < 120.0:
			if _player.movement.facing != side:
				f.move_x = side
			_parry(boss.runner, f)
			return
		if trick != null and absf(gap) > 30.0 and absf(gap) < 240.0: # мимо своих — не махая клинком
			f.move_x = side
		elif absf(gap) > 40.0 or _player.movement.facing != side:
			f.move_x = side
		elif t % 40 < 2:
			f.pressed |= H if (t / 40) % 3 == 0 else L


func test_bot_names_the_blank_page() -> void:
	var boss := await _meet_page()
	_check(boss.is_awake, "лист не проснулся")
	var manager := _stage.find_children("*", "RoomManager", true, false)[0] as RoomManager
	_input.play(_page_bot(boss))
	var tricks := [0]
	await _until(func() -> bool:
		if is_instance_valid(boss):
			tricks[0] = boss.tricks
		return manager.state.has_flag(PAGE) or _player.health.current == 0, 60 * 300)
	print("      бот против Чистого листа: %.0f с, здоровье %d, «Три лица» %d раз" % [_bot_ticks / 60.0, _player.health.current, tricks[0]])
	_check(manager.state.has_flag(PAGE), "бот проиграл, осталось %d" % (boss.health.current if is_instance_valid(boss) else -1))
	_check(tricks[0] >= 1, "трёх лиц не было")
	_idle()
	await _ticks(90)
	await _talk(manager, "NamedPage")
	_player.place_at(Vector2(77 * T, 19 * T - 1), 1)
	_walk(1)
	await _leave(manager, &"blank_hall", &"name_archive", 300)


## Угадал — лист открыт. Ударил своего — ответный удар, и лист закрыт.
func test_silent_face_is_the_false_one() -> void:
	for is_right: bool in [true, false]:
		var boss := await _meet_page()
		_player.combat.grant_invulnerability(6000)
		boss._play_trick()
		await _ticks(FaceTrick.APPEAR_TICKS + 4)
		var trick := _find_trick(boss)
		_check(trick != null and boss.is_hidden, "лиц нет")
		_check(trick.faces.size() == 3, "лиц %d" % trick.faces.size())
		var index := trick.false_index if is_right else (trick.false_index + 1) % 3
		trick._on_struck(index)
		await _ticks(2)
		_check(not boss.is_hidden and boss.is_open == is_right, "удар по лицу (%s): открыт %s" % [is_right, boss.is_open])
		_clear_stage()


func test_page_wears_other_faces_without_jin() -> void:
	var boss := await _meet_page(["quest_smith/dead"])
	await _ticks(5)
	_check(boss.form == BlankPage.Form.YUKARI and not boss._forms.has(BlankPage.Form.SMITH), "лист носит лицо Дзина, которого нет")


# --- Архив, ночлег и имя --------------------------------------------------------

func test_night_at_the_inn() -> void:
	for has_jin: bool in [true, false]:
		var flags := [Q + "arrived", Q + "bard_told", Q + "pair_told", String(PAGE)]
		var manager := await _enter(&"name_archive", &"west", flags + ([MET] if has_jin else []))
		await _talk(manager, "Yukari")
		_check(manager.state.has_flag(StringName(Q + "truth")), "правда не прозвучала")
		await manager.change_room(&"paper_inn", &"west")
		await _ticks(5)
		_check(_get_npc(manager, "Smith").is_here() == has_jin, "Дзин за столом: %s" % has_jin)
		await _talk(manager, "ORin")
		await _talk(manager, "Yukari")
		var bed := _object(manager, "Bed") as NightBed
		_player.place_at(bed.global_position + Vector2(0, -1), 1)
		_idle()
		await _ticks(6)
		_input.play(func(t: int, f: InputFrame) -> void: f.move_y = -1 if t < 3 else 0)
		await _ticks(NightBed.FADE_TICKS * 2 + NightBed.DARK_TICKS + 20)
		_check(manager.state.has_flag(StringName(Q + "night")) and not bed.is_sleeping(), "ночь не прошла")
		_check(not _get_npc(manager, "Yukari").is_here(), "Юкари не ушла")
		_check((manager.current_room.get_node("Decor/LeftMask") as CanvasItem).visible, "маски на подушке нет")
		await _talk(manager, "MaskPillow")
		_check(manager.state.has_flag(StringName(Q + "gone")), "глава не закончена")
		await _talk(manager, "ORin")
		await manager.change_room(&"dojo_hall", _any_exit(manager, &"dojo_hall"))
		await _ticks(5)
		_check(_get_npc(manager, "Smith").is_here() == has_jin, "кузнец в додзё: %s" % has_jin)
		_clear_stage()


func test_copyist_gets_a_name() -> void:
	for pick: int in 3:
		var manager := await _enter(&"nameless_desk", &"up")
		await _talk(manager, "Nameless")
		manager.state.set_flag(StringName(NAME + "ink"))
		await _ticks(3)
		var before := manager.state.shards
		await _talk(manager, "Nameless", pick)
		_check(manager.state.has_flag(StringName(NAME + "done")) and manager.state.shards == before + 90, "ответ %d: имя не записано" % pick)
		_clear_stage()
