extends TestSuite
## Игра по сети: поиск, вход, одинаковый бой на двух устройствах.
## Второе устройство здесь — отдельный процесс игры (tests/net_partner.gd).

const L := InputFrame.Btn.LIGHT
const H := InputFrame.Btn.HEAVY
const TIME_LIMIT := 60000 ## миллисекунд


func test_input_survives_packing() -> void:
	for x in [-1, 0, 1]:
		for buttons in [0, L, L | H | J, 127]:
			var frame := InputFrame.new()
			frame.move_x = x
			frame.move_y = -x
			frame.pressed = buttons
			frame.held = 127 - buttons
			var copy := NetSession.unpack(NetSession.pack(frame))
			_check(copy.move_x == x and copy.move_y == -x and copy.pressed == buttons and copy.held == 127 - buttons,
				"кнопки исказились: %d %d" % [x, buttons])


## Присланному по сети верить нельзя: чужие значения приводятся к допустимым.
func test_bad_setup_is_cleaned() -> void:
	var setup := LanSetup.from_dict({"mode": 99, "chapter": -5, "arena": 1000, "wins": 0, "weapons": ["нет такого", 7]})
	_check(setup.chapter == 0 and setup.arena == VersusConfig.ARENAS.size() - 1 and setup.wins == 1, "плохие числа прошли")
	_check(setup.weapons == [&"katana", &"katana"], "несуществующее оружие прошло: %s" % [setup.weapons])
	_check(LanSetup.from_dict("мусор").chapter == 0, "мусор вместо настроек")
	var good := LanSetup.new()
	good.weapons[1] = &"nodachi"
	good.chapter = 2
	var copy := LanSetup.from_dict(good.to_dict())
	_check(copy.weapons[1] == &"nodachi" and copy.chapter == 2, "хорошие настройки не дошли")


func test_game_is_found() -> void:
	var host := LanFinder.new()
	var guest := LanFinder.new()
	add_child(host)
	add_child(guest)
	host.announce(47801, "Проверка", LanSetup.Mode.VERSUS)
	guest.search()
	await _wait_for(func() -> bool: return not guest.games.is_empty(), 3000)
	_check(not guest.games.is_empty(), "игра не нашлась")
	if not guest.games.is_empty():
		_check(guest.games.any(func(game: LanFinder.Game) -> bool: return game.port == 47801 and game.title == "Проверка" and game.mode == LanSetup.Mode.VERSUS), "нашлась не та игра")
	host.stop()
	host.free()
	guest.free()


## Комната ожидания открывается с начального экрана, создаётся и закрывается.
func test_lobby_opens() -> void:
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	add_child(title)
	_check(title.get_node_or_null(^"Menu/Multiplayer") is Button, "на начальном экране нет мультиплеера")
	title.free()
	var lobby := (load(LanSetup.LOBBY) as PackedScene).instantiate() as LanLobby
	add_child(lobby)
	await _ticks(3)
	_check((lobby.get_node(^"Choice") as Control).visible, "не спросили, во что играть")
	(lobby.get_node(^"Choice/Cards/Duel/Button") as Button).pressed.emit()
	_check(lobby._setup.mode == LanSetup.Mode.VERSUS and (lobby.get_node(^"Search/OneDevice") as Button).visible, "PvP не выбрался")
	lobby.go_back()
	(lobby.get_node(^"Choice/Cards/Story/Button") as Button).pressed.emit()
	_check(lobby._setup.mode == LanSetup.Mode.CHAPTERS and not (lobby.get_node(^"Search/OneDevice") as Button).visible, "сюжет не выбрался")
	(lobby.get_node(^"Search/Create") as Button).pressed.emit()
	_check((lobby.get_node(^"Room") as Control).visible, "игра не создалась")
	_check((lobby.get_node(^"Room/Start") as Button).disabled, "начать можно без второго игрока")
	var before := lobby._setup.chapter
	(lobby.get_node(^"Room/Place") as Button).pressed.emit()
	_check(lobby._setup.chapter != before, "глава не сменилась")
	lobby.go_back()
	_check((lobby.get_node(^"Search") as Control).visible and not LanLink.current.is_open(), "игра не закрылась")
	lobby.free()
	LanLink.current.free()
	LanSetup.last = LanSetup.new()


func test_chapter_is_same_on_both() -> void:
	var reports := await _play_pair({"mode": 0, "chapter": 1, "room": 2, "ticks": 1500, "loss": 0.2, "break_at": 0})
	_check_same(reports)
	_check(reports[1].get("corrections", -1) == 0, "миры разошлись: %s" % [reports[1]])


func test_duel_is_same_on_both() -> void:
	var reports := await _play_pair({"mode": 1, "chapter": 0, "room": 0, "ticks": 1800, "loss": 0.1, "break_at": 0})
	_check_same(reports)
	_check(reports[1].get("corrections", -1) == 0, "миры разошлись: %s" % [reports[1]])


## Мир гостя нарочно испорчен, а посреди боя была общая пауза.
func test_difference_is_repaired() -> void:
	var reports := await _play_pair({"mode": 0, "chapter": 0, "room": 2, "ticks": 900, "loss": 0.0, "break_at": 400, "hold_at": 200})
	_check_same(reports)
	_check(int(reports[1].get("corrections", 0)) in [1, 2], "расхождение не исправилось: %s" % [reports[1]])
	# Считаем новости, а не кадры: занятый компьютер может проскочить паузу за кадр.
	_check(reports[1].get("hold_news", 0) == 2, "пауза не дошла до второго: %s" % [reports[1]])


func _check_same(reports: Array[Dictionary]) -> void:
	for report in reports:
		_check(not report.is_empty(), "процесс не ответил")
	_check(reports[0].get("tick", 0) == reports[1].get("tick", -1), "остановились на разных тиках: %s" % [reports])
	_check(reports[0].get("health", 0) == reports[1].get("health", -1), "здоровье разное: %s" % [reports])


func _play_pair(options: Dictionary) -> Array[Dictionary]:
	options.port = 48100 + (OS.get_process_id() * 7 + Time.get_ticks_msec()) % 9000
	var paths: Array[String] = []
	var pids: Array[int] = []
	for side in 2:
		options.side = side
		options.report = ProjectSettings.globalize_path("user://net_%d_%d.json" % [options.port, side])
		paths.append(options.report)
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--fixed-fps", "60",
			"--path", ProjectSettings.globalize_path("res://"), "res://tests/net_partner.tscn", "--", JSON.stringify(options)]))
	await _wait_for(func() -> bool: return pids.all(func(pid: int) -> bool: return not OS.is_process_running(pid)), TIME_LIMIT)
	var reports: Array[Dictionary] = []
	for side in 2:
		if OS.is_process_running(pids[side]):
			OS.kill(pids[side])
		var text := FileAccess.get_file_as_string(paths[side])
		reports.append(JSON.parse_string(text) if not text.is_empty() else {})
		DirAccess.remove_absolute(paths[side])
	return reports


## Ждёт по часам: сеть и другой процесс не ускоряются вместе с тестами.
func _wait_for(condition: Callable, milliseconds: int) -> void:
	var until := Time.get_ticks_msec() + milliseconds
	while not condition.call() and Time.get_ticks_msec() < until:
		OS.delay_msec(4)
		await get_tree().process_frame
