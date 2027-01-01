class_name KeysScreen
extends Control
## Смена клавиш и кнопок геймпада. Открывается из настроек.
## Нажать на кнопку в таблице, затем нажать новую клавишу.

const MOVE_LABELS: Dictionary[StringName, String] = {
	&"move_left": "Влево", &"move_right": "Вправо", &"move_up": "Вверх", &"move_down": "Вниз"}
const ROWS := 7
const IDLE_HINT := "Выберите кнопку, которую хотите сменить"
const KEY_HINT := "Нажмите новую клавишу. Esc — отмена"
const PAD_HINT := "Нажмите кнопку геймпада. Esc — отмена"

## Чего ждём. Пусто — ничего.
var _action: StringName
var _kind: KeyBindings.Kind
var _buttons: Dictionary[String, Button] = {}

@onready var _grid: GridContainer = $Panel/List/Grid
@onready var _hint: Label = $Panel/List/Hint


func _ready() -> void:
	hide()
	($Panel/List/Bar/Reset as Button).pressed.connect(func() -> void:
		KeyBindings.reset()
		_refresh())
	($Panel/List/Bar/Done as Button).pressed.connect(close)
	# Два столбца действий рядом, чтобы таблица поместилась по высоте.
	for row in ROWS:
		for column in 2:
			if row + column * ROWS < KeyBindings.ACTIONS.size():
				_add_row(KeyBindings.ACTIONS[row + column * ROWS])


func open() -> void:
	_stop_waiting()
	_refresh()
	show()
	get_button(&"jump", KeyBindings.Kind.KEY).grab_focus()


func close() -> void:
	_stop_waiting()
	GameSettings.get_current().save()
	hide()


func is_waiting() -> bool:
	return not _action.is_empty()


func get_button(action: StringName, kind: KeyBindings.Kind) -> Button:
	return _buttons["%s/%d" % [action, kind]]


func _add_row(action: StringName) -> void:
	var label := Label.new()
	label.text = MOVE_LABELS[action] if MOVE_LABELS.has(action) else TouchControls.LABELS[action]
	label.custom_minimum_size.x = 62.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(label)
	for kind: KeyBindings.Kind in KeyBindings.Kind.values():
		var button := Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size.x = 104.0 if kind == KeyBindings.Kind.KEY else 64.0
		button.clip_text = true
		button.disabled = not KeyBindings.can_change(action, kind)
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		button.pressed.connect(_wait_for.bind(action, kind))
		_buttons["%s/%d" % [action, kind]] = button
		_grid.add_child(button)


func _refresh() -> void:
	for action in KeyBindings.ACTIONS:
		for kind: KeyBindings.Kind in KeyBindings.Kind.values():
			get_button(action, kind).text = KeyBindings.get_code_name(KeyBindings.get_current(action, kind), kind) \
				if KeyBindings.can_change(action, kind) else tr("стик")


func _wait_for(action: StringName, kind: KeyBindings.Kind) -> void:
	_stop_waiting()
	_action = action
	_kind = kind
	get_button(action, kind).text = "..."
	_hint.text = KEY_HINT if kind == KeyBindings.Kind.KEY else PAD_HINT


func _stop_waiting() -> void:
	_action = &""
	_hint.text = IDLE_HINT


func _input(event: InputEvent) -> void:
	if not visible or not is_waiting():
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed(): # передумал: щелчок сработает как обычно
			_stop_waiting()
			_refresh()
		return
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or not (event.is_pressed() or _is_trigger_pulled(event)):
		return
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_stop_waiting()
		_refresh()
		return
	var code := KeyBindings.get_code(event, _kind)
	if KeyBindings.is_allowed(code, _kind):
		KeyBindings.assign(_action, code, _kind)
		_stop_waiting()
		_refresh()


func _is_trigger_pulled(event: InputEvent) -> bool:
	return event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis_value > KeyBindings.TRIGGER_PRESSED
