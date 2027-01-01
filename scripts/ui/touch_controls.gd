class_name TouchControls
extends Control
## Сенсорное управление: слева плавающий джойстик, справа кнопки.
## Нажимает обычные действия Input Map, игровая логика о таче не знает.
##
## На ПК скрыто. Чтобы посмотреть: запустить игру с параметром  -- --touch

const JOYSTICK_RADIUS := 44.0
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const INK := Color(0.72, 0.82, 1.0)

## Кнопка: отступ центра от правого нижнего угла и радиус.
## Карта и журнал — исключение: они в правом верхнем углу.
const BUTTONS: Dictionary[StringName, Vector3] = {
	&"jump": Vector3(54.0, 58.0, 30.0),
	&"light_attack": Vector3(126.0, 50.0, 29.0),
	&"dodge": Vector3(192.0, 44.0, 24.0),
	&"heavy_attack": Vector3(112.0, 118.0, 27.0),
	&"block": Vector3(44.0, 126.0, 24.0),
	&"echo": Vector3(174.0, 104.0, 25.0),
	&"echo_record": Vector3(232.0, 92.0, 21.0),
	&"map": Vector3(34.0, 30.0, 19.0),
	&"journal": Vector3(94.0, 30.0, 19.0),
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
	&"journal": "Журнал",
}
const TOP: Array[StringName] = [&"map", &"journal"]

## Режим расстановки в настройках: палец двигает кнопку, а не нажимает.
@export var editing: bool = false
## Задания есть только в основной истории: в играх на двоих журнала нет.
@export var has_journal: bool = false

## Что сейчас нажато пальцами. Отдельно от Input, где действия с геймпада те же.
static var held: Dictionary[StringName, bool] = {}

## Писарь вычеркнул кнопки Эхо: их не видно.
var is_echo_erased: bool = false:
	set(value):
		if value != is_echo_erased:
			is_echo_erased = value
			queue_redraw()

## Кнопка, о которой говорит подсказка; &"move" — джойстик.
var _highlighted: StringName = &""
var _stick_finger: int = -1
var _stick_center: Vector2
var _stick_offset: Vector2
var _button_fingers: Dictionary[int, StringName] = {}
var _settings := GameSettings.get_current()


## Играют пальцами: справа вверху стоит кнопка карты или паузы.
static func is_shown() -> bool:
	return DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()


func _ready() -> void:
	_settings.changed.connect(_apply_settings)
	_apply_settings()
	if editing:
		return
	visible = is_shown()
	set_process_input(visible)


func _notification(what: int) -> void:
	# Свернули игру с пальцем на экране — «отпускания» уже не придёт.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()


func _apply_settings() -> void:
	modulate.a = _settings.button_opacity
	queue_redraw()


func _input(event: InputEvent) -> void:
	if editing:
		if is_visible_in_tree():
			_edit(event)
		return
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


func highlight(action: StringName) -> void:
	if action != _highlighted or not action.is_empty():
		_highlighted = action
		queue_redraw()


func release_all() -> void:
	for finger: int in _button_fingers.keys():
		_finger_up(finger)
	if _stick_finger != -1:
		_finger_up(_stick_finger)


func get_buttons() -> Array[StringName]:
	var list: Array[StringName] = BUTTONS.keys()
	if not has_journal:
		list.erase(&"journal")
	return list


func get_button_center(action: StringName) -> Vector2:
	var offset := Vector2(BUTTONS[action].x, BUTTONS[action].y) * _settings.button_scale
	var right := size.x - SafeArea.get_margins(get_viewport()).y
	var center := Vector2(right - offset.x, offset.y if action in TOP else size.y - offset.y)
	center += _settings.button_shifts.get(action, Vector2.ZERO)
	# На другом экране сдвинутая кнопка не должна оказаться за краем.
	var radius := Vector2.ONE * get_button_radius(action)
	return center.clamp(radius, size - radius)


func get_button_radius(action: StringName) -> float:
	return BUTTONS[action].z * _settings.button_scale


func _get_stick_radius() -> float:
	return JOYSTICK_RADIUS * _settings.button_scale


## Расстановка кнопок: пальцем на телефоне, мышью на компьютере.
func _edit(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_edit_press(touch.index, touch.position, touch.pressed)
	elif event is InputEventScreenDrag:
		_edit_drag(event.index, event.relative)
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return # тот же палец, повторённый как мышь
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_edit_press(0, event.position, event.pressed)
	elif event is InputEventMouseMotion:
		_edit_drag(0, event.relative)


func _edit_press(finger: int, point: Vector2, pressed: bool) -> void:
	var action := _find_button(point) if pressed else &""
	if action.is_empty():
		_button_fingers.erase(finger)
	else:
		_button_fingers[finger] = action
	queue_redraw()


func _edit_drag(finger: int, relative: Vector2) -> void:
	if not _button_fingers.has(finger):
		return
	var action := _button_fingers[finger]
	var before := get_button_center(action)
	var radius := Vector2.ONE * get_button_radius(action)
	var after := (before + relative).clamp(radius, size - radius)
	var shift: Vector2 = _settings.button_shifts.get(action, Vector2.ZERO)
	_settings.shift_button(action, shift + after - before)


func _finger_down(finger: int, point: Vector2) -> void:
	# Сначала кнопки: игрок мог перенести их и на левую половину.
	var action := _find_button(point)
	if not action.is_empty():
		_button_fingers[finger] = action
		_press(action)
		queue_redraw()
	elif point.x < size.x * 0.5 and _stick_finger == -1:
		_stick_finger = finger
		_stick_center = point
		_move_stick(point)


## Ближайшая кнопка. Зона нажатия больше рисунка: пальцу не нужно целиться.
func _find_button(point: Vector2) -> StringName:
	var best: StringName = &""
	var best_distance := 1.3
	for action in get_buttons():
		var distance := point.distance_to(get_button_center(action)) / get_button_radius(action)
		if distance < best_distance:
			best = action
			best_distance = distance
	return best


func _finger_up(finger: int) -> void:
	if finger == _stick_finger:
		_stick_finger = -1
		_stick_offset = Vector2.ZERO
		for action in MOVE_ACTIONS:
			_release(action)
	elif _button_fingers.has(finger):
		var action := _button_fingers[finger]
		_button_fingers.erase(finger)
		if not action in _button_fingers.values():
			_release(action)
	queue_redraw()


func _move_stick(point: Vector2) -> void:
	_stick_offset = (point - _stick_center).limit_length(_get_stick_radius())
	var tilt := _stick_offset / _get_stick_radius()
	_set_axis(&"move_left", &"move_right", tilt.x)
	# По вертикали порог выше, чтобы не приседать случайно на бегу.
	_set_axis(&"move_up", &"move_down", tilt.y if absf(tilt.y) > 0.6 else 0.0)
	queue_redraw()


func _set_axis(negative: StringName, positive: StringName, value: float) -> void:
	var threshold := lerpf(0.6, 0.15, _settings.stick_sensitivity)
	_set_action(negative, value < -threshold)
	_set_action(positive, value > threshold)


func _set_action(action: StringName, active: bool) -> void:
	if active:
		_press(action)
	else:
		_release(action)


func _press(action: StringName) -> void:
	held[action] = true
	Input.action_press(action)


func _release(action: StringName) -> void:
	held.erase(action)
	Input.action_release(action)


func _draw() -> void:
	var stick := _get_stick_radius()
	var resting := Vector2(40.0 + stick, size.y - 30.0 - stick)
	var center := _stick_center if _stick_finger != -1 else resting
	draw_circle(center, stick, Color(INK, 0.12))
	draw_arc(center, stick, 0.0, TAU, 40, Color(INK, 0.5), 1.0)
	draw_circle(center + _stick_offset, stick * 0.38, Color(INK, 0.4))
	if _highlighted == &"move":
		_draw_pulse(center, stick)

	var font := get_theme_default_font()
	for action in get_buttons():
		var radius := get_button_radius(action)
		var point := get_button_center(action)
		if is_echo_erased and action in [&"echo", &"echo_record"]:
			draw_line(point + Vector2(-radius, 5.0), point + Vector2(radius, -5.0), Color(0.07, 0.05, 0.17), radius * 0.7)
			continue
		var down := action in _button_fingers.values()
		draw_circle(point, radius, Color(INK, 0.55 if down else 0.17))
		draw_arc(point, radius, 0.0, TAU, 40, Color(INK, 0.65), 1.0)
		if action == _highlighted:
			_draw_pulse(point, radius)
		# Ширину не ограничиваем: длинная надпись на маленькой кнопке обрезалась.
		var label := tr(LABELS[action])
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(font, (point + Vector2(-width * 0.5, 3.0)).round(), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(INK, 1.0))


func _draw_pulse(point: Vector2, radius: float) -> void:
	var part := fmod(Time.get_ticks_msec() * 0.001, 1.0)
	draw_circle(point, radius, Color(1.0, 0.85, 0.5, 0.3))
	draw_arc(point, radius + 12.0 * part, 0.0, TAU, 40, Color(1.0, 0.85, 0.5, 1.0 - part), 2.0)
