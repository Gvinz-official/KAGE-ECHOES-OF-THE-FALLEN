class_name VersusGame
extends Node
## Бой двух игроков на одном устройстве: выбор → бой → итог.
## Сохранение прогресса не читает и не меняет.

const TITLE := "res://scenes/title.tscn"

var _config: VersusConfig
var _arena: Room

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


func _ready() -> void:
	_menu.start_requested.connect(start)
	_menu.exit_requested.connect(_go_to_title)
	_match.match_ended.connect(_on_match_ended)
	_resume.pressed.connect(_set_paused.bind(false))
	_again.pressed.connect(func() -> void: start(_config))
	($UI/Panel/Center/List/Change as Button).pressed.connect(open_menu)
	($UI/Panel/Center/List/Exit as Button).pressed.connect(_go_to_title)
	open_menu()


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
	get_tree().paused = false
	_menu.hide()
	_panel.hide()
	get_viewport().gui_release_focus()
	var arena := VersusConfig.ARENAS[config.arena]
	_show_arena(arena)
	for side in 2:
		var source := _match.players[side].input_source as VersusInputSource
		if source != null: # в тестах команды даёт сценарий
			source.scheme = config.schemes[side]
	var has_touch := VersusInputSource.Scheme.TOUCH in config.schemes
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
	if _menu.visible:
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
			if is_node_ready() and _match.phase != VersusMatch.Phase.IDLE \
					and _match.phase != VersusMatch.Phase.DONE and not get_tree().paused:
				_set_paused(true)
