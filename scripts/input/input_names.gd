class_name InputNames
extends RefCounted
## Как назвать кнопку игроку: надпись на экране, клавиша или кнопка геймпада.
## В текстах кнопка пишется в фигурных скобках: «Прыжок — {jump}».

enum Device { KEYBOARD, GAMEPAD, TOUCH }

## Для клавиатуры имена берутся из самих клавиш: игрок мог их сменить.
const MOVE_NAMES: Dictionary[Device, String] = {
	Device.GAMEPAD: "левый стик", Device.TOUCH: "джойстик слева"}
const UP_NAMES: Dictionary[Device, String] = {
	Device.GAMEPAD: "стик вверх", Device.TOUCH: "джойстик вверх"}
const DOWN_NAMES: Dictionary[Device, String] = {
	Device.GAMEPAD: "стик вниз", Device.TOUCH: "джойстик вниз"}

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
	text = _translate(text)
	if device == Device.KEYBOARD:
		text = text.replace("{move}", _translate("%s и %s") % [get_name_of(&"move_left"), get_name_of(&"move_right")]) \
			.replace("{up}", get_name_of(&"move_up")).replace("{down}", get_name_of(&"move_down"))
	else:
		text = text.replace("{move}", _translate(MOVE_NAMES[device])) \
			.replace("{up}", _translate(UP_NAMES[device])).replace("{down}", _translate(DOWN_NAMES[device]))
	for action: StringName in TouchControls.BUTTONS:
		text = text.replace("{%s}" % action, get_name_of(action))
	return text


static func get_name_of(action: StringName) -> String:
	if device == Device.TOUCH:
		return _translate("«%s»") % _translate(TouchControls.LABELS[action])
	var kind := KeyBindings.Kind.PAD if device == Device.GAMEPAD else KeyBindings.Kind.KEY
	return KeyBindings.get_code_name(KeyBindings.get_current(action, kind), kind)
