class_name VersusInputSource
extends InputSource
## Команды одного из двух игроков: каждый слушает только своё устройство.
## Геймпад и «Клавиатура» берут кнопки из Input Map, половины клавиатуры — отсюда.

enum Scheme { KEYBOARD, KEYS_LEFT, KEYS_RIGHT, PAD_1, PAD_2, TOUCH }

const NAMES: Dictionary[Scheme, String] = {
	Scheme.KEYBOARD: "Вся клавиатура",
	Scheme.KEYS_LEFT: "Клавиши слева",
	Scheme.KEYS_RIGHT: "Клавиши справа",
	Scheme.PAD_1: "Геймпад 1",
	Scheme.PAD_2: "Геймпад 2",
	Scheme.TOUCH: "Экран",
}
## Половины клавиатуры постоянны, остальное игрок мог сменить: см. get_hint().
const HINTS: Dictionary[Scheme, String] = {
	Scheme.KEYS_LEFT: "Ход WASD, прыжок Пробел\nУдар F, сила G, блок H\nРывок Shift\nЗапись R, Эхо T",
	Scheme.KEYS_RIGHT: "Ход стрелками, прыжок M\nУдар K, сила L, блок ;\nРывок J\nЗапись O, Эхо P",
	Scheme.TOUCH: "Кнопки на экране",
}
## Клавиши подобраны так, чтобы руки двух игроков не встретились.
const LEFT_KEYS: Dictionary[StringName, Key] = {
	&"move_left": KEY_A, &"move_right": KEY_D, &"move_up": KEY_W, &"move_down": KEY_S,
	&"jump": KEY_SPACE, &"dodge": KEY_SHIFT, &"light_attack": KEY_F, &"heavy_attack": KEY_G,
	&"block": KEY_H, &"echo_record": KEY_R, &"echo": KEY_T,
}
const RIGHT_KEYS: Dictionary[StringName, Key] = {
	&"move_left": KEY_LEFT, &"move_right": KEY_RIGHT, &"move_up": KEY_UP, &"move_down": KEY_DOWN,
	&"jump": KEY_M, &"dodge": KEY_J, &"light_attack": KEY_K, &"heavy_attack": KEY_L,
	&"block": KEY_SEMICOLON, &"echo_record": KEY_O, &"echo": KEY_P,
}
const STICK := 0.35

var scheme: Scheme = Scheme.KEYBOARD:
	set(value):
		scheme = value
		_bind()

var _keys: Dictionary[StringName, Array] = {}
var _pad: int = -1
var _held: int = 0
## Клавишу могли нажать и отпустить между тиками: такое нажатие не теряем.
var _tapped: int = 0


func _ready() -> void:
	_bind()


## Хватит ли устройств, чтобы играть по этой схеме.
static func is_available(wanted: Scheme) -> bool:
	match wanted:
		Scheme.PAD_1: return Input.get_connected_joypads().size() >= 1
		Scheme.PAD_2: return Input.get_connected_joypads().size() >= 2
		Scheme.TOUCH: return DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	return not OS.has_feature("mobile")


static func get_hint(wanted: Scheme) -> String:
	if HINTS.has(wanted):
		return TranslationServer.translate(HINTS[wanted])
	var kind := KeyBindings.Kind.KEY if wanted == Scheme.KEYBOARD else KeyBindings.Kind.PAD
	var names: Array[String] = []
	if kind == KeyBindings.Kind.PAD:
		names.append(TranslationServer.translate("стик"))
	else:
		var moves: Array[String] = []
		for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
			moves.append(KeyBindings.get_key_name(KeyBindings.get_current(action, kind)))
		names.append("".join(moves) if moves.all(func(text: String) -> bool: return text.length() == 1) else " ".join(moves))
	for action: StringName in [&"jump", &"light_attack", &"heavy_attack", &"block", &"dodge", &"echo_record", &"echo"]:
		names.append(KeyBindings.get_code_name(KeyBindings.get_current(action, kind), kind))
	return TranslationServer.translate("Ход %s, прыжок %s\nУдар %s, сила %s, блок %s\nРывок %s\nЗапись %s, Эхо %s") % names


## Двоим нельзя брать одно устройство; вся клавиатура занимает обе половины.
static func is_conflict(one: Scheme, two: Scheme) -> bool:
	var keyboards := [Scheme.KEYBOARD, Scheme.KEYS_LEFT, Scheme.KEYS_RIGHT]
	return one == two or (one in keyboards and two in keyboards and Scheme.KEYBOARD in [one, two])


func next_frame() -> InputFrame:
	var frame := InputFrame.new()
	frame.move_x = _get_axis(&"move_left", &"move_right")
	frame.move_y = _get_axis(&"move_up", &"move_down")
	for button: InputFrame.Btn in LiveInputSource.BUTTON_ACTIONS:
		if _is_down(LiveInputSource.BUTTON_ACTIONS[button]):
			frame.held |= button
	frame.pressed = (frame.held | _tapped) & ~_held
	_held = frame.held
	_tapped = 0
	return frame


func _bind() -> void:
	_keys.clear()
	_held = 0
	_tapped = 0
	_pad = -1
	match scheme:
		Scheme.KEYBOARD:
			for action in RIGHT_KEYS:
				_keys[action] = InputMap.action_get_events(action) \
					.filter(func(event: InputEvent) -> bool: return event is InputEventKey) \
					.map(func(event: InputEventKey) -> Key: return event.physical_keycode)
		Scheme.KEYS_LEFT:
			for action in LEFT_KEYS:
				_keys[action] = [LEFT_KEYS[action]]
		Scheme.KEYS_RIGHT:
			for action in RIGHT_KEYS:
				_keys[action] = [RIGHT_KEYS[action]]
		Scheme.PAD_1, Scheme.PAD_2:
			var pads := Input.get_connected_joypads()
			var index := scheme - Scheme.PAD_1
			_pad = pads[index] if index < pads.size() else index


func _get_axis(negative: StringName, positive: StringName) -> int:
	return int(_is_down(positive)) - int(_is_down(negative))


func _is_down(action: StringName) -> bool:
	if scheme == Scheme.TOUCH:
		return TouchControls.held.has(action)
	if _pad >= 0:
		return InputMap.action_get_events(action).any(_is_pad_event_down)
	return _keys[action].any(func(key: Key) -> bool: return Input.is_physical_key_pressed(key))


func _is_pad_event_down(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return Input.is_joy_button_pressed(_pad, (event as InputEventJoypadButton).button_index)
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return Input.get_joy_axis(_pad, motion.axis) * signf(motion.axis_value) > STICK
	return false


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _keys.is_empty():
		return
	for button: InputFrame.Btn in LiveInputSource.BUTTON_ACTIONS:
		if key.physical_keycode in _keys[LiveInputSource.BUTTON_ACTIONS[button]]:
			_tapped |= button
