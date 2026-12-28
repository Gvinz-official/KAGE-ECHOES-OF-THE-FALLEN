class_name TouchControls
extends Control
## Сенсорное управление: слева плавающий джойстик, справа кнопки.
## Нажимает обычные действия Input Map, игровая логика о таче не знает.
##
## На ПК скрыто. Чтобы посмотреть: запустить игру с параметром  -- --touch

const JOYSTICK_RADIUS := 44.0
const DEADZONE := 0.35
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const INK := Color(0.72, 0.82, 1.0)

## Кнопка: отступ центра от правого нижнего угла и радиус.
## Карта — исключение: она в правом верхнем углу.
const BUTTONS: Dictionary[StringName, Vector3] = {
	&"jump": Vector3(54.0, 58.0, 30.0),
	&"light_attack": Vector3(126.0, 50.0, 29.0),
	&"dodge": Vector3(192.0, 44.0, 24.0),
	&"heavy_attack": Vector3(112.0, 118.0, 27.0),
	&"block": Vector3(44.0, 126.0, 24.0),
	&"echo": Vector3(174.0, 104.0, 25.0),
	&"echo_record": Vector3(232.0, 92.0, 21.0),
	&"map": Vector3(34.0, 30.0, 19.0),
}
const LABELS: Dictionary[StringName, String] = {
	&"jump": "Прыжок",
	&"light_attack": "Удар",
	&"dodge": "Рывок",
	&"heavy_attack": "Сила",
	&"block": "Блок",
	&"echo": "Эхо",
	&"echo_record": "Запись",
	&"map": "Карта",
}

var _stick_finger: int = -1
var _stick_center: Vector2
var _stick_offset: Vector2
var _button_fingers: Dictionary[int, StringName] = {}


func _ready() -> void:
	visible = DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	set_process_input(visible)


func _notification(what: int) -> void:
	# Свернули игру с пальцем на экране — «отпускания» уже не придёт.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and not touch.canceled:
			_finger_down(touch.index, touch.position)
		else:
			_finger_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_finger:
			_move_stick(drag.position)


func release_all() -> void:
	for finger: int in _button_fingers.keys():
		_finger_up(finger)
	if _stick_finger != -1:
		_finger_up(_stick_finger)


func get_button_center(action: StringName) -> Vector2:
	if action == &"map":
		return Vector2(size.x - BUTTONS[action].x, BUTTONS[action].y)
	return size - Vector2(BUTTONS[action].x, BUTTONS[action].y)


func _finger_down(finger: int, point: Vector2) -> void:
	if point.x < size.x * 0.5:
		if _stick_finger == -1:
			_stick_finger = finger
			_stick_center = point
			_move_stick(point)
		return
	var action := _find_button(point)
	if not action.is_empty():
		_button_fingers[finger] = action
		Input.action_press(action)
		queue_redraw()


## Ближайшая кнопка. Зона нажатия больше рисунка: пальцу не нужно целиться.
func _find_button(point: Vector2) -> StringName:
	var best: StringName = &""
	var best_distance := 1.3
	for action in BUTTONS:
		var distance := point.distance_to(get_button_center(action)) / BUTTONS[action].z
		if distance < best_distance:
			best = action
			best_distance = distance
	return best


func _finger_up(finger: int) -> void:
	if finger == _stick_finger:
		_stick_finger = -1
		_stick_offset = Vector2.ZERO
		for action in MOVE_ACTIONS:
			Input.action_release(action)
	elif _button_fingers.has(finger):
		var action := _button_fingers[finger]
		_button_fingers.erase(finger)
		if not action in _button_fingers.values():
			Input.action_release(action)
	queue_redraw()


func _move_stick(point: Vector2) -> void:
	_stick_offset = (point - _stick_center).limit_length(JOYSTICK_RADIUS)
	var tilt := _stick_offset / JOYSTICK_RADIUS
	_set_axis(&"move_left", &"move_right", tilt.x)
	# По вертикали порог выше, чтобы не приседать случайно на бегу.
	_set_axis(&"move_up", &"move_down", tilt.y if absf(tilt.y) > 0.6 else 0.0)
	queue_redraw()


func _set_axis(negative: StringName, positive: StringName, value: float) -> void:
	_set_action(negative, value < -DEADZONE)
	_set_action(positive, value > DEADZONE)


func _set_action(action: StringName, active: bool) -> void:
	if active:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _draw() -> void:
	var resting := Vector2(84.0, size.y - 74.0)
	var center := _stick_center if _stick_finger != -1 else resting
	draw_circle(center, JOYSTICK_RADIUS, Color(INK, 0.08))
	draw_arc(center, JOYSTICK_RADIUS, 0.0, TAU, 40, Color(INK, 0.35), 1.0)
	draw_circle(center + _stick_offset, 17.0, Color(INK, 0.4))

	var font := get_theme_default_font()
	for action in BUTTONS:
		var radius := BUTTONS[action].z
		var point := get_button_center(action)
		var down := action in _button_fingers.values()
		draw_circle(point, radius, Color(INK, 0.4 if down else 0.12))
		draw_arc(point, radius, 0.0, TAU, 40, Color(INK, 0.45), 1.0)
		draw_string(font, point + Vector2(-radius, 3.0), LABELS[action],
			HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 9, Color(INK, 0.9))
