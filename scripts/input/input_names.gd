class_name InputNames
extends RefCounted
## Как назвать кнопку игроку: надпись на экране, клавиша или кнопка геймпада.
## В текстах кнопка пишется в фигурных скобках: «Прыжок — {jump}».

enum Device { KEYBOARD, GAMEPAD, TOUCH }

const PAD_NAMES: Dictionary[StringName, String] = {
	&"jump": "A", &"dodge": "B", &"light_attack": "X", &"heavy_attack": "Y",
	&"block": "RB", &"echo": "LB", &"echo_record": "LT", &"map": "Back",
}
const MOVE_NAMES: Dictionary[Device, String] = {
	Device.KEYBOARD: "A и D", Device.GAMEPAD: "левый стик", Device.TOUCH: "джойстик слева"}
const UP_NAMES: Dictionary[Device, String] = {
	Device.KEYBOARD: "W", Device.GAMEPAD: "стик вверх", Device.TOUCH: "джойстик вверх"}
const DOWN_NAMES: Dictionary[Device, String] = {
	Device.KEYBOARD: "S", Device.GAMEPAD: "стик вниз", Device.TOUCH: "джойстик вниз"}

## Чем играют сейчас. Меняется, как только игрок взялся за другое.
static var device: Device = Device.KEYBOARD


static func notice(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		device = Device.TOUCH
	elif event is InputEventKey:
		device = Device.KEYBOARD
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		device = Device.GAMEPAD


static func _translate(text: String) -> String:
	return TranslationServer.translate(text)


## Подставляет кнопки в текст и переводит его на выбранный язык.
static func fill(text: String) -> String:
	text = _translate(text).replace("{move}", _translate(MOVE_NAMES[device])) \
		.replace("{up}", _translate(UP_NAMES[device])).replace("{down}", _translate(DOWN_NAMES[device]))
	for action: StringName in TouchControls.BUTTONS:
		text = text.replace("{%s}" % action, get_name_of(action))
	return text


static func get_name_of(action: StringName) -> String:
	match device:
		Device.TOUCH:
			return _translate("«%s»") % _translate(TouchControls.LABELS[action])
		Device.GAMEPAD:
			return PAD_NAMES[action]
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code := (event as InputEventKey).physical_keycode
			return _translate("Пробел") if code == KEY_SPACE else OS.get_keycode_string(code)
	return String(action)
