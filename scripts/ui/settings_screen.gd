class_name SettingsScreen
extends Control
## Настройки. Одна и та же сцена на начальном экране и в карте.
## «Расположить кнопки» включает режим, где кнопки перетаскивают пальцем.

var _close_requested: bool = false

@onready var _panel: Control = $Panel
@onready var _editor: Control = $Editor
@onready var _scale: Slider = $Panel/List/Grid/Scale
@onready var _opacity: Slider = $Panel/List/Grid/Opacity
@onready var _sensitivity: Slider = $Panel/List/Grid/Sensitivity
@onready var _volume: Slider = $Panel/List/Grid/Volume
@onready var _music: Slider = $Panel/List/Grid/Music
@onready var _vibration: CheckButton = $Panel/List/Checks/Vibration
@onready var _language: Button = $Panel/List/Grid/Language
@onready var _fine: CheckButton = $Panel/List/Picture/Fine
@onready var _fullscreen: CheckButton = $Panel/List/Picture/Fullscreen
@onready var _difficulty: Button = $Panel/List/Grid/Difficulty
@onready var _keys: KeysScreen = $KeysScreen
@onready var _fps: CheckButton = $Panel/List/Checks/Fps


func _ready() -> void:
	hide()
	var settings := GameSettings.get_current()
	_scale.value_changed.connect(func(value: float) -> void: settings.button_scale = value)
	_opacity.value_changed.connect(func(value: float) -> void: settings.button_opacity = value)
	_sensitivity.value_changed.connect(func(value: float) -> void: settings.stick_sensitivity = value)
	_volume.value_changed.connect(func(value: float) -> void: settings.volume = value)
	_music.value_changed.connect(func(value: float) -> void: settings.music_volume = value)
	_vibration.toggled.connect(func(on: bool) -> void: settings.vibration = on)
	_fine.toggled.connect(func(on: bool) -> void: settings.fine_art = on)
	_fps.toggled.connect(func(on: bool) -> void: settings.show_fps = on)
	_language.pressed.connect(func() -> void:
		settings.next_language()
		_show_language())
	_fullscreen.visible = WindowKeys.is_supported()
	_fullscreen.toggled.connect(func(on: bool) -> void: settings.fullscreen = on)
	settings.changed.connect(_show_fullscreen) # его меняет и F11
	_difficulty.pressed.connect(func() -> void:
		settings.difficulty = (settings.difficulty + 1) % Difficulty.NAMES.size()
		_show_difficulty())
	($Panel/List/Buttons/Keys as Button).pressed.connect(_keys.open)
	($Panel/List/Buttons/Layout as Button).pressed.connect(_show_editor.bind(true))
	($Panel/List/Buttons/Close as Button).pressed.connect(close)
	($Editor/Bar/Reset as Button).pressed.connect(settings.reset_buttons)
	($Editor/Bar/Done as Button).pressed.connect(_show_editor.bind(false))


func open() -> void:
	var settings := GameSettings.get_current()
	_scale.set_value_no_signal(settings.button_scale)
	_opacity.set_value_no_signal(settings.button_opacity)
	_sensitivity.set_value_no_signal(settings.stick_sensitivity)
	_volume.set_value_no_signal(settings.volume)
	_music.set_value_no_signal(settings.music_volume)
	_vibration.set_pressed_no_signal(settings.vibration)
	_fine.set_pressed_no_signal(settings.fine_art)
	_fps.set_pressed_no_signal(settings.show_fps)
	_show_language()
	_show_difficulty()
	_show_fullscreen()
	_keys.hide()
	_show_editor(false)
	# На телефоне клавиш нет, но геймпад могли подключить только что.
	($Panel/List/Buttons/Keys as Button).visible = not OS.has_feature("mobile") or not Input.get_connected_joypads().is_empty()
	show()
	_scale.grab_focus()


func close() -> void:
	GameSettings.get_current().save()
	hide()


func _show_language() -> void:
	var settings := GameSettings.get_current()
	_language.text = GameSettings.LANGUAGES[settings.language]


func _show_difficulty() -> void:
	_difficulty.text = Difficulty.NAMES[GameSettings.get_current().difficulty]


func _show_fullscreen() -> void:
	_fullscreen.set_pressed_no_signal(GameSettings.get_current().fullscreen)


## Шаг назад: из расстановки кнопок — в настройки, из настроек — наружу.
func go_back() -> void:
	if _keys.visible:
		_keys.close()
		($Panel/List/Buttons/Keys as Button).grab_focus()
	elif _editor.visible:
		_show_editor(false)
	else:
		close()


func _show_editor(on: bool) -> void:
	_editor.visible = on
	_panel.visible = not on
	if not on:
		GameSettings.get_current().save()


## В конце кадра, после карты: иначе та же кнопка закроет сразу оба экрана.
func _process(_delta: float) -> void:
	if _close_requested:
		_close_requested = false
		go_back()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"map") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close_requested = visible
