extends Node
## Один из двух игроков для проверки сети: отдельный процесс игры с ботом.
## Запускает его tests/test_net.gd. Настройки приходят словарём JSON:
## side, port, mode, chapter, room, ticks, loss, break_at, report.

var _options: Dictionary = {}
var _link: LanLink
var _game: Node
var _bots_ready: bool = false
var _frames: int = 0
var _is_broken: bool = false
var _holds: int = 0
var _hold_news: int = 0 ## сколько раз узнали о паузе: началась, кончилась
var _traced: int = -1
var _log: FileAccess


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_options = JSON.parse_string(OS.get_cmdline_user_args()[0])
	CoopChapter.path = "user://test_net_%d.cfg" % OS.get_process_id()
	_link = LanLink.open(get_tree())
	_link.fake_loss = _options.loss
	_link.joined.connect(_on_joined)
	_link.lost.connect(func(reason: String) -> void: _finish(reason))
	if _options.side == 0:
		_host()
	else:
		_link.join.call_deferred("127.0.0.1", int(_options.port))


## Свой порт, чтобы наборы тестов не мешали друг другу.
func _host() -> void:
	_link.is_host = true
	var peer := ENetMultiplayerPeer.new()
	peer.create_server(int(_options.port), 1)
	_link._use(peer)


func _on_joined() -> void:
	var setup := LanSetup.new()
	setup.mode = int(_options.mode) as LanSetup.Mode
	setup.chapter = int(_options.chapter)
	setup.weapons = [&"katana", &"twin_blades"]
	LanSetup.playing = LanSetup.from_dict(setup.to_dict())
	_game = (load(LanSetup.SCENES[setup.mode]) as PackedScene).instantiate()
	_game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_game)
	var session := _get_session()
	session.hold_changed.connect(func() -> void: _hold_news += 1)
	if _game is CoopGame:
		(_game as CoopGame).run.room_index = int(_options.room)
	if _game is CoopGame and not _options.has("random"):
		var run := (_game as CoopGame).run
		var bot := CoopBot.new()
		bot.run = run
		bot.side = int(_options.side)
		session.add_child(bot)
		session.local_source = bot
	else:
		var source := ScriptedInputSource.new()
		var side := int(_options.side)
		var random := RandomNumberGenerator.new()
		random.seed = 7 + side
		var held := {"x": 0, "left": 0}
		source.play(func(_t: int, f: InputFrame) -> void:
			held.left -= 1
			if held.left <= 0:
				held.left = random.randi_range(5, 40)
				held.x = [1, 1, -1, 0][random.randi() % 4] * (1 if side == 0 or _game is CoopGame else -1)
			f.move_x = held.x
			if random.randf() < 0.12:
				f.pressed = 1 << random.randi_range(0, 6)
				f.held = f.pressed)
		session.add_child(source)
		session.local_source = source


func _get_session() -> NetSession:
	return (_game.get_node(^"UI/NetScreen") as NetScreen).session


func _physics_process(_delta: float) -> void:
	_frames += 1
	if Time.get_ticks_msec() > 45000:
		_finish("долго")
	if _game == null:
		return
	var session := _get_session()
	if _options.has("trace") and session.tick != _traced:
		_traced = session.tick
		_trace(session)
	if session.is_held():
		_holds += 1
		if _options.side == 0 and _holds == 60:
			session.set_hold(false)
	elif _options.has("hold_at") and _options.side == 0 and session.tick == int(_options.hold_at) and _holds == 0:
		session.set_hold(true)
	# Портим мир гостя: сверка должна это заметить и исправить.
	if _options.side == 1 and not _is_broken and _options.break_at > 0 and session.tick >= _options.break_at:
		_is_broken = true
		var players := get_tree().get_nodes_in_group(&"player")
		(players[0] as Player).global_position.x += 40.0
		(players[1] as Player).health.damage(7)
		for enemy in get_tree().get_nodes_in_group(&"enemies"):
			(enemy as Enemy).health.damage(25)
	if session.tick >= _options.ticks:
		_finish("")


## Для поиска расхождений: всё состояние мира на каждом тике.
func _trace(session: NetSession) -> void:
	if _log == null:
		_log = FileAccess.open(_options.report + ".trace", FileAccess.WRITE)
	_log.store_line(JSON.stringify([session.tick, session._frames, session.simulation.save()]))


func _finish(problem: String) -> void:
	set_physics_process(false)
	var session := _get_session() if _game != null else null
	var report := {"problem": problem}
	if session != null:
		report.merge({"tick": session.tick, "corrections": session.corrections, "stalls": session.stalls,
			"delay": session.delay, "hold_news": _hold_news, "frames": _frames})
		if _game is CoopGame:
			report.room = (_game as CoopGame).run.room_index
			report.phase = (_game as CoopGame).run.phase
		report.health = get_tree().get_nodes_in_group(&"player").map(func(p: Player) -> int: return p.health.current)
	var file := FileAccess.open(_options.report, FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	if FileAccess.file_exists(CoopChapter.path):
		DirAccess.remove_absolute(CoopChapter.path)
	# Второму нужно успеть получить последние команды.
	if problem.is_empty():
		for i in 60:
			if session != null:
				session._send_inputs()
			_link.poll()
			OS.delay_msec(10)
	get_tree().quit()
