class_name VersusGame
extends Node
## Бой двух игроков: выбор → бой → итог. На одном устройстве или по сети:
## тогда выбирают в LanLobby, а пауза и итог — в NetScreen.
## Сохранение прогресса не читает и не меняет.

const TITLE := "res://scenes/title.tscn"

var _config: VersusConfig
var _arena: Room
## null — играют на одном устройстве.
var _session: NetSession

@onready var _match: VersusMatch = $Match
@onready var _holder: Node2D = $ArenaHolder
@onready var _camera: RoomCamera = $RoomCamera
@onready var _menu: VersusMenu = $UI/Menu
@onready var _hud: VersusHud = $UI/Hud
@onready var _touch: TouchControls = $UI/TouchControls
@onready var _panel: Control = $UI/Panel
@onready var _panel_title: Label = $UI/Panel/Center/List/Title
@onready var _resume: Button = $UI/Panel/Center/List/Resume
@onready var _again: Button = $UI/Panel/Center/List/Again
@onready var _music: MusicPlayer = $MusicPlayer
@onready var _net: NetScreen = $UI/NetScreen


func _ready() -> void:
	_menu.start_requested.connect(start)
	_menu.exit_requested.connect(_go_to_title)
	_match.match_ended.connect(_on_match_ended)
	_resume.pressed.connect(_set_paused.bind(false))
	_again.pressed.connect(func() -> void: start(_config))
	($UI/Panel/Center/List/Change as Button).pressed.connect(open_menu)
	($UI/Panel/Center/List/Exit as Button).pressed.connect(_go_to_title)
	if LanSetup.playing != null and is_instance_valid(LanLink.current) and LanLink.current.is_joined:
		_start_by_net(LanSetup.playing)
	else:
		open_menu()


func _start_by_net(setup: LanSetup) -> void:
	var simulation := NetSimulation.new()
	simulation.base = self
	simulation.get_roots = func() -> Array[Node]:
		var roots: Array[Node] = [_match]
		for player in _match.players:
			roots.append(player)
			if player.echo.echo.is_inside_tree():
				roots.append(player.echo.echo)
		return roots
	simulation.get_extra = func() -> Array:
		return [_match.phase, _match.ticks_left, _match.round_number, _match.wins[0], _match.wins[1]]
	_session = _net.open(simulation)
	for side in 2:
		var source := NetInputSource.new()
		source.session = _session
		source.side = side
		_match.players[side].add_child(source)
		_match.players[side].input_source = source
	_music.play(null, 0.1)
	start(setup.to_versus())


func open_menu() -> void:
	get_tree().paused = false
	_match.stop()
	_panel.hide()
	_hud.hide()
	_touch.hide()
	_touch.release_all()
	# За меню видна выбранная арена.
	_show_arena(VersusConfig.ARENAS[VersusConfig.get_last().arena])
	_menu.open()


func start(config: VersusConfig) -> void:
	_config = config
	get_tree().paused = _session != null # по сети первый тик начнут оба вместе
	_menu.hide()
	_panel.hide()
	get_viewport().gui_release_focus()
	var arena := VersusConfig.ARENAS[config.arena]
	_show_arena(arena)
	for side in 2:
		var source := _match.players[side].input_source as VersusInputSource
		if source != null: # в тестах команды даёт сценарий
			source.scheme = config.schemes[side]
	var has_touch := TouchControls.is_shown() if _session != null else VersusInputSource.Scheme.TOUCH in config.schemes
	_touch.visible = has_touch
	_touch.set_process_input(has_touch)
	_hud.has_touch = has_touch
	_hud.wins_needed = config.wins
	_hud.show()
	_music.play(arena.music, 0.6)
	($GameSounds as GameSounds).is_floor_wooden = arena.is_floor_wooden
	_match.start(_arena, config)


func _show_arena(data: ArenaData) -> void:
	if _arena != null:
		_arena.free()
	_arena = data.scene.instantiate()
	_holder.add_child(_arena)
	_camera.set_room_bounds(ArenaData.VIEW)
	_camera.snap_to_target()


func _on_match_ended(winner: int) -> void:
	_touch.release_all()
	_touch.hide()
	if _session != null:
		var is_mine := winner == _session.side
		_net.show_result(tr("Победа!") if is_mine else tr("Поражение"), "%d : %d" % [_match.wins[0], _match.wins[1]], VersusSide.COLORS[winner])
		return
	_open_panel(tr("Победа: %s") % tr(VersusSide.NAMES[winner]), VersusSide.COLORS[winner], false)


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	if on:
		_touch.release_all()
		_hud.show_text("", Color.WHITE, 0.0)
		_open_panel(tr("Пауза"), Color.WHITE, true)
	else:
		_panel.hide()
		get_viewport().gui_release_focus()


func _open_panel(title: String, color: Color, can_resume: bool) -> void:
	_panel_title.text = title
	_panel_title.add_theme_color_override(&"font_color", color)
	_resume.visible = can_resume
	_panel.show()
	(_resume if can_resume else _again).grab_focus()


func _go_to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE)


## Шаг назад: из боя — на паузу, с паузы — в бой, из меню — на начальный экран.
func go_back() -> void:
	if _session != null:
		_net.go_back()
	elif _menu.visible:
		_go_to_title()
	elif _match.phase != VersusMatch.Phase.DONE:
		_set_paused(not get_tree().paused)


## Паузу ставят Esc и Start. Обычная кнопка карты тут не годится:
## её клавиша M — прыжок второго игрока.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var button := event as InputEventJoypadButton
	if (key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE) \
			or (button != null and button.pressed and button.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]):
		get_viewport().set_input_as_handled()
		go_back()


func _process(_delta: float) -> void:
	if _touch.visible and not get_tree().paused and TouchControls.held.has(&"map"):
		go_back()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			go_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if _session != null:
				if what == NOTIFICATION_APPLICATION_PAUSED and _session.is_running:
					_session.set_hold(true)
			elif is_node_ready() and _match.phase != VersusMatch.Phase.IDLE \
					and _match.phase != VersusMatch.Phase.DONE and not get_tree().paused:
				_set_paused(true)
