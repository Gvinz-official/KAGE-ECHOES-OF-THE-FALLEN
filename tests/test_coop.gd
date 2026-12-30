extends TestSuite
## Главы на двоих: загадки проходимы вдвоём, павшего можно поднять, боссы честные.

const GAME := preload("res://scenes/coop/coop.tscn")
const L := InputFrame.Btn.LIGHT
const T := 16.0

var _game: CoopGame
var _run: CoopRun
var _bots: Array[CoopBot] = []


## Глава с нужной комнаты, вступление пропущено.
func _setup_chapter(chapter: int, room: int, with_enemies: bool = true) -> void:
	if _stage != null:
		_stage.free()
	CoopChapter.path = "user://test_coop_%d.cfg" % OS.get_process_id()
	_stage = Node2D.new()
	add_child(_stage)
	_game = GAME.instantiate()
	_stage.add_child(_game)
	_run = _game.run
	_bots.clear()
	for side in 2:
		var bot := CoopBot.new()
		bot.run = _run
		bot.side = side
		bot.is_idle = true
		_run.players[side].add_child(bot)
		_run.players[side].input_source = bot
		_bots.append(bot)
	_game.start(CoopChapter.find(chapter), [&"katana", &"katana"], 0)
	_run.room_index = room
	await _until(func() -> bool: return _run.phase == CoopRun.Phase.PLAY, 1200)
	if not with_enemies:
		for enemy in _run.room.get_enemies():
			enemy.free()
		await _ticks(2)


func _until(condition: Callable, limit: int) -> bool:
	for i in limit:
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


## Шаги: [кто, клетка x, пол y, ударить ли]. Ходит один, второй стоит на месте.
func _solve(chapter: int, room: int, steps: Array) -> void:
	await _setup_chapter(chapter, room, false)
	var title := _run.chapter.rooms[room].resource_path.get_file()
	for step: Array in steps:
		var bot := _bots[step[0]]
		bot.goal = Vector2(step[1] * T + 8.0, step[2] * T)
		bot.is_idle = false
		var limit := 700
		while limit > 0 and not bot.has_arrived() and _run.phase == CoopRun.Phase.PLAY:
			limit -= 1
			await get_tree().physics_frame
		bot.is_idle = true
		if limit == 0:
			_check(false, "%s: игрок %d не дошёл до %s, стоит в %s" % [title, step[0] + 1, step.slice(1), _run.players[step[0]].global_position / T])
			return
		if step.size() > 3:
			_run.players[step[0]].combat.combo.reset()
			await _strike(step[0])
		await _ticks(12)
	_check(await _until(func() -> bool: return _run.room_index == room + 1, 200), "%s: выход не открылся" % title)


func _strike(side: int) -> void:
	var source := ScriptedInputSource.new()
	var player := _run.players[side]
	player.add_child(source)
	player.input_source = source
	source.play(func(t: int, f: InputFrame) -> void: _button(f, L, t, 2, 2))
	await _ticks(40)
	player.input_source = _bots[side]


func test_first_chapter_rooms_are_passable() -> void:
	await _solve(0, 0, [[0, 28, 20], [1, 40, 20], [0, 44, 20], [1, 46, 20], [0, 69, 20], [0, 69, 16], [0, 69, 12],
		[1, 69, 20], [0, 94, 20], [1, 94, 20]])
	await _solve(0, 1, [[0, 11, 22], [0, 16, 18], [0, 17, 14], [0, 31, 14, true], [1, 41, 26, true], [0, 53, 14, true],
		[1, 67, 26, true], [0, 81, 14], [0, 90, 26], [1, 90, 26]])


func test_second_chapter_rooms_are_passable() -> void:
	await _solve(1, 0, [[0, 20, 12], [0, 30, 32], [1, 20, 12], [1, 28, 32], [0, 35, 32], [1, 12, 32], [0, 43, 32],
		[1, 9, 59], [1, 7, 59], [0, 46, 59], [0, 48, 59], [1, 27, 59], [0, 28, 59]])
	await _solve(1, 1, [[0, 20, 18], [0, 25, 15], [0, 31, 18], [0, 36, 18], [1, 20, 18], [1, 25, 15], [1, 31, 18], [1, 48, 18],
		[0, 50, 18], [0, 60, 18], [0, 64, 17], [0, 68, 16], [0, 74, 18], [1, 60, 18], [1, 64, 17], [1, 68, 16], [1, 74, 18],
		[0, 79, 14], [0, 79, 10], [1, 79, 18], [0, 99, 18], [1, 99, 18]])


func test_third_chapter_rooms_are_passable() -> void:
	await _solve(2, 0, [[0, 14, 18], [0, 20, 15], [0, 20, 12], [0, 35, 12, true], [1, 43, 22, true], [0, 47, 12], [0, 56, 13],
		[0, 62, 12], [0, 70, 12], [1, 70, 22], [0, 98, 22], [1, 98, 22]])
	await _solve(2, 1, [[0, 18, 18], [0, 25, 15], [0, 32, 18], [0, 37, 18], [1, 18, 18], [1, 25, 15], [1, 32, 18], [1, 47, 18],
		[0, 50, 18], [0, 57, 15], [0, 62, 13], [0, 68, 18], [0, 73, 18], [1, 50, 18], [1, 57, 15], [1, 62, 13], [1, 68, 18], [1, 83, 18],
		[0, 82, 18], [0, 87, 14], [0, 95, 18], [1, 87, 14], [1, 95, 18], [0, 106, 18], [1, 106, 18]])


## Реплики помещаются в окно на обоих языках.
func test_talk_fits() -> void:
	var label := Label.new()
	add_child(label)
	for index in CoopChapter.PATHS.size():
		var chapter := CoopChapter.find(index)
		_check(chapter.intro.size() == chapter.intro_who.size() and chapter.outro.size() == chapter.outro_who.size(),
			"%s: не у каждой реплики указано, кто говорит" % chapter.id)
		for locale: String in GameSettings.LANGUAGES:
			TranslationServer.set_locale(locale)
			for line: String in chapter.intro + chapter.outro:
				var rows := CoopHud.split_rows(tr(line), label.get_theme_default_font(), CoopHud.TALK.size.x - 28.0)
				_check(not rows.is_empty() and " ".join(rows) == tr(line), "слова потерялись: «%s»" % tr(line))
				_check(rows.size() <= 3, "не помещается: «%s»" % tr(line))
	TranslationServer.set_locale("ru")
	label.free()


## Пока герои говорят, враги стоят.
func test_enemies_wait_for_talk() -> void:
	await _setup_chapter(0, 0)
	_run.start(CoopChapter.find(0), [&"katana", &"katana"])
	await _until(func() -> bool: return _run.phase == CoopRun.Phase.TALK, 100)
	var before := _run.room.get_enemies().map(func(enemy: Enemy) -> Vector2: return enemy.global_position)
	await _ticks(20)
	_check(_run.phase == CoopRun.Phase.TALK, "разговор не начался")
	_check(before == _run.room.get_enemies().map(func(enemy: Enemy) -> Vector2: return enemy.global_position), "враг подошёл во время разговора")
	await _until(func() -> bool: return _run.phase == CoopRun.Phase.PLAY, 1200)
	_check(not _run.is_down(0) and _run.players[0].health.current == CoopRun.HEALTH, "ранен во время разговора")
	await _ticks(60)
	_check(before != _run.room.get_enemies().map(func(enemy: Enemy) -> Vector2: return enemy.global_position), "враги не проснулись")


## Один игрок не должен пройти загадку без второго.
func test_puzzles_need_both() -> void:
	await _setup_chapter(0, 0, false)
	_bots[0].is_idle = false
	_bots[0].goal = Vector2(40.0 * T, 20.0 * T)
	await _ticks(500)
	_check(_run.players[0].global_position.x < 34.5 * T, "решётку прошли в одиночку")
	await _setup_chapter(0, 0, false)
	_run.players[0].place_at(Vector2(94.5 * T, 20.0 * T), 1)
	await _ticks(60)
	_check(_run.room_index == 0, "из комнаты ушёл один")


func test_fallen_partner_is_raised() -> void:
	await _setup_chapter(0, 2)
	var fallen := _run.players[1]
	for boss in _run.get_bosses():
		boss.set_physics_process(false)
	fallen.health.damage(999)
	fallen.combat.state = PlayerCombat.State.DEAD
	_run.players[0].place_at(fallen.global_position + Vector2(-90.0, 0.0), 1)
	await _ticks(CoopRun.RAISE_TICKS + 30)
	_check(_run.is_down(1), "павший встал сам")
	_run.players[0].place_at(fallen.global_position + Vector2(-12.0, 0.0), 1)
	await _ticks(CoopRun.RAISE_TICKS + 20)
	_check(fallen.health.current == roundi(CoopRun.HEALTH * CoopRun.RAISE_PART), "напарник не поднял: %d" % fallen.health.current)
	_check(fallen.combat.state == PlayerCombat.State.FREE, "поднятый не может ходить")
	for player in _run.players:
		player.health.damage(999)
	await _until(func() -> bool: return _run.defeats == 1 and _run.phase == CoopRun.Phase.PLAY, 400)
	_check(_run.defeats == 1 and not _run.is_down(0) and not _run.is_down(1), "после гибели обоих комната не началась заново")


## Между игроками решётка: павший сам вернётся к живому.
func test_unreachable_partner_returns() -> void:
	await _setup_chapter(0, 0, false)
	_run.players[1].place_at(Vector2(50.0 * T, 20.0 * T), 1)
	_run.players[1].health.damage(999)
	await _ticks(CoopRun.RETURN_TICKS + 20)
	_check(not _run.is_down(1), "павший за решёткой не вернулся")
	_check(_run.players[1].global_position.distance_to(_run.players[0].global_position) < 20.0, "вернулся не к напарнику")
	_run.players[0].place_at(Vector2(50.0 * T, 40.0 * T), 1)
	await _ticks(5)
	_check(_run.players[0].global_position.y < 21.0 * T, "упавший не вернулся")


func test_brothers_fall_only_together() -> void:
	await _setup_chapter(0, 2)
	var ember := _run.room.get_node(^"Enemies/BrotherEmber") as GateBrother
	var frost := _run.room.get_node(^"Enemies/BrotherFrost") as GateBrother
	_kill(ember)
	_check(ember.is_kneeling and ember.state != Enemy.State.DEAD, "брат умер один")
	for player in _run.players:
		player.combat.grant_invulnerability(2000)
	await _ticks(GateBrother.KNEEL_TICKS + 5)
	_check(not ember.is_kneeling and ember.health.current > 100, "брат не встал")
	await _ticks(FallenGuardian.ROAR_TICKS + 5)
	_kill(ember)
	_kill(frost)
	_check(ember.state == Enemy.State.DEAD and frost.state == Enemy.State.DEAD, "братья не упали вместе")
	_check(await _until(func() -> bool: return _run.phase == CoopRun.Phase.TALK and _run.is_outro, 400), "глава не закончилась")
	_check(await _until(func() -> bool: return _run.phase == CoopRun.Phase.DONE, 60 * 60), "разговор не закончился")
	_check(CoopChapter.is_done(&"gate") and not CoopChapter.is_done(&"seals"), "пройденная глава не запомнилась")
	DirAccess.remove_absolute(CoopChapter.path)


func _kill(boss: Enemy) -> void:
	var hit := HitInfo.new()
	hit.attack = load("res://resources/attacks/katana/light_1.tres")
	hit.attacker = _run.players[0]
	boss.facing = -1 if _run.players[0].global_position.x > boss.global_position.x else 1 # в спину: спереди щит
	hit.facing = boss.facing
	hit.damage = 9999
	boss.is_roaring = false
	boss._receive_hit(hit)


func test_chain_is_broken_by_partner() -> void:
	await _setup_chapter(1, 2)
	var jailer := _run.room.get_node(^"Enemies/Jailer") as Jailer
	jailer.set_physics_process(false)
	var chain := jailer.chain_scene.instantiate() as SoulChain
	chain.jailer = jailer
	chain.prisoner = _run.players[0]
	jailer.add_sibling(chain)
	await _ticks(20)
	_check(_run.players[0].combat.state == PlayerCombat.State.HURT, "цепь не держит")
	for i in SoulChain.HITS:
		_run.players[1].place_at(Vector2(chain.global_position.x - 24.0, 20.0 * T), 1)
		await _strike(1)
	await _ticks(5)
	_check(not is_instance_valid(chain) or chain.is_queued_for_deletion(), "напарник не разбил цепь")
	_check(jailer.state == Enemy.State.STAGGER, "Тюремщик не открылся")
	_check(_run.players[0].combat.state == PlayerCombat.State.FREE, "пойманный не освободился")


func test_seals_must_break_together() -> void:
	await _setup_chapter(2, 2)
	var keeper := _run.room.get_node(^"Enemies/SealKeeper") as SealKeeper
	for player in _run.players:
		player.combat.grant_invulnerability(4000)
	keeper.seals[0]._on_hit(null)
	await _ticks(SealPost.MEND_TICKS + 5)
	keeper.seals[1]._on_hit(null)
	await _ticks(5)
	_check(not keeper.is_open, "печати сломались порознь")
	keeper.seals[0]._on_hit(null)
	await _ticks(3)
	_check(keeper.is_open and keeper.state == Enemy.State.STAGGER, "Хранитель не открылся")


## Два бота без улучшений должны победить каждого босса.
func test_bots_beat_brothers() -> void:
	await _beat(0)


func test_bots_beat_jailer() -> void:
	await _beat(1)


func test_bots_beat_seal_keeper() -> void:
	await _beat(2)


func _beat(chapter: int) -> void:
	await _setup_chapter(chapter, 2)
	var ticks := 0
	for bot in _bots:
		bot.is_idle = false
	while ticks < 60 * 200 and _run.phase != CoopRun.Phase.TALK and _run.defeats == 0:
		ticks += 1
		await get_tree().physics_frame
	var left := _run.get_bosses().map(func(boss: Boss) -> int: return boss.health.current)
	print("      глава %d: %d с, здоровье %d и %d, у босса %s" % [chapter + 1, ticks / 60,
		_run.players[0].health.current, _run.players[1].health.current, left])
	_check(_run.phase == CoopRun.Phase.TALK, "боты не победили босса главы %d" % (chapter + 1))
