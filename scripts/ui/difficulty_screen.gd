class_name DifficultyScreen
extends Control
## Выбор сложности перед новой игрой.

signal chosen

@onready var _buttons: Array[Button] = [$Panel/List/Easy, $Panel/List/Normal, $Panel/List/Hard]


func _ready() -> void:
	hide()
	for level in _buttons.size():
		_buttons[level].text = Difficulty.NAMES[level]
		_buttons[level].pressed.connect(_choose.bind(level))
	($Panel/List/Back as Button).pressed.connect(hide)


func open() -> void:
	show()
	_buttons[Difficulty.Level.NORMAL].grab_focus()


func _choose(level: int) -> void:
	var settings := GameSettings.get_current()
	settings.difficulty = level
	settings.save()
	hide()
	chosen.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		hide.call_deferred() # после начального экрана, иначе он закроет игру
