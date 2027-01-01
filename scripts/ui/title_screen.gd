class_name TitleScreen
extends Control
## Начальный экран: продолжить или начать заново.

@export var save_path: String = SaveManager.DEFAULT_PATH

var _is_confirming: bool = false

@onready var _continue: Button = $Menu/Continue
@onready var _new_game: Button = $Menu/NewGame
@onready var _settings: SettingsScreen = $SettingsScreen
@onready var _about: AboutScreen = $AboutScreen
@onready var _difficulty: DifficultyScreen = $DifficultyScreen


func _ready() -> void:
	_continue.visible = SaveStorage.exists(save_path)
	_continue.pressed.connect(_start)
	($Menu/Settings as Button).pressed.connect(_settings.open)
	($Menu/About as Button).pressed.connect(_about.open)
	($Menu/Multiplayer as Button).pressed.connect(func() -> void:
		get_tree().change_scene_to_file(LanSetup.LOBBY))
	_difficulty.chosen.connect(_start_anew)
	_difficulty.visibility_changed.connect(func() -> void:
		if not _difficulty.visible:
			_new_game.grab_focus())
	_new_game.pressed.connect(_on_new_game_pressed)
	if _continue.visible:
		_continue.grab_focus()
	else:
		_new_game.grab_focus()


func _on_new_game_pressed() -> void:
	if _continue.visible and not _is_confirming:
		_is_confirming = true
		_new_game.text = "Стереть прогресс? Нажмите ещё раз"
		return
	_difficulty.open()


func _start_anew() -> void:
	SaveStorage.delete(save_path)
	var fresh := WorldState.new()
	fresh.set_flag(WorldState.TRAINING)
	SaveStorage.write(save_path, fresh.to_dict())
	_start()


func _start() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _settings.visible and not _about.visible and not _difficulty.visible:
		get_tree().quit()
