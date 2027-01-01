class_name KeyBindings
extends RefCounted
## Свои клавиши и кнопки геймпада для действий игры.
##
## У действия есть главная клавиша (её меняет игрок) и запасные: стрелки, Esc.
## Выбор хранит GameSettings, здесь он только накладывается на Input Map.

enum Kind { KEY, PAD }

const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dodge",
	&"light_attack", &"heavy_attack", &"block", &"echo", &"echo_record", &"map", &"journal"]
## Курок — это ось, а не кнопка. Его код — номер оси плюс сдвиг.
const AXIS := 100
## Что можно назначить на геймпаде. Стик и крестовина заняты ходьбой.
const PAD_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	AXIS + JOY_AXIS_TRIGGER_LEFT: "LT", AXIS + JOY_AXIS_TRIGGER_RIGHT: "RT",
}
## Esc всегда закрывает окна, F11 меняет полный экран.
const RESERVED: Array[Key] = [KEY_ESCAPE, KEY_F11]
const TRIGGER_PRESSED := 0.6

## Input Map из настроек проекта, до правок игрока.
static var _defaults: Dictionary[StringName, Array] = {}


static func can_change(action: StringName, kind: Kind) -> bool:
	return kind == Kind.KEY or not action in MOVES


## Код клавиши или кнопки. 0 для клавиши и -1 для геймпада — не подходит.
static func get_code(event: InputEvent, kind: Kind) -> int:
	if kind == Kind.KEY:
		return (event as InputEventKey).physical_keycode if event is InputEventKey else KEY_NONE
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis_value > 0.0:
		return AXIS + (event as InputEventJoypadMotion).axis
	return -1


static func is_allowed(code: int, kind: Kind) -> bool:
	if kind == Kind.KEY:
		return code > 0 and not code in RESERVED and not OS.get_keycode_string(code).is_empty()
	return PAD_NAMES.has(code)


static func get_default(action: StringName, kind: Kind) -> int:
	_remember_defaults()
	for event: InputEvent in _defaults[action]:
		var code := get_code(event, kind)
		if is_allowed(code, kind):
			return code
	return -1


static func get_current(action: StringName, kind: Kind) -> int:
	return _get_chosen(kind).get(action, get_default(action, kind))


## Назначить. Если кнопка занята другим действием, они меняются местами:
## так ни одно действие не останется без кнопки.
static func assign(action: StringName, code: int, kind: Kind) -> void:
	if not can_change(action, kind) or not is_allowed(code, kind):
		return
	var chosen := _get_chosen(kind)
	var old := get_current(action, kind)
	for other in ACTIONS:
		if other != action and can_change(other, kind) and get_current(other, kind) == code:
			chosen[other] = old
	chosen[action] = code
	apply()


static func reset() -> void:
	var settings := GameSettings.get_current()
	settings.keys.clear()
	settings.pads.clear()
	apply()


static func get_key_name(code: int) -> String:
	return TranslationServer.translate("Пробел") if code == KEY_SPACE else OS.get_keycode_string(code)


static func get_code_name(code: int, kind: Kind) -> String:
	return get_key_name(code) if kind == Kind.KEY else PAD_NAMES.get(code, "?")


## Собирает Input Map заново: главная клавиша первой, за ней запасные, если их не заняли.
static func apply() -> void:
	_remember_defaults()
	for kind: Kind in Kind.values():
		_drop_broken(kind)
	for action in ACTIONS:
		InputMap.action_erase_events(action)
		for kind: Kind in Kind.values():
			var main := -1
			if can_change(action, kind):
				main = get_current(action, kind)
				InputMap.action_add_event(action, _make_event(main, kind))
			for event: InputEvent in _defaults[action]:
				if not _is_of_kind(event, kind):
					continue
				var code := get_code(event, kind)
				if can_change(action, kind) and (code == main or code == get_default(action, kind)):
					continue # главную уже поставили, а от прежней игрок отказался
				if _is_taken(code, action, kind):
					continue
				InputMap.action_add_event(action, event)


static func _get_chosen(kind: Kind) -> Dictionary[StringName, int]:
	var settings := GameSettings.get_current()
	return settings.keys if kind == Kind.KEY else settings.pads


static func _remember_defaults() -> void:
	if _defaults.is_empty():
		for action in ACTIONS:
			_defaults[action] = InputMap.action_get_events(action)


## Файл настроек могли испортить: две одинаковые кнопки — значит, вернуть обычные.
## А если обычную кнопку нового действия игрок раньше отдал другому, берём свободную.
static func _drop_broken(kind: Kind) -> void:
	var chosen := _get_chosen(kind)
	for action: StringName in chosen.keys():
		if not action in ACTIONS or not can_change(action, kind) or not is_allowed(chosen[action], kind):
			chosen.erase(action)
	var seen: Array[int] = []
	for action: StringName in chosen:
		if chosen[action] in seen:
			chosen.clear()
			return
		seen.append(chosen[action])
	var rest := ACTIONS.filter(func(action: StringName) -> bool: return can_change(action, kind) and not chosen.has(action))
	for action: StringName in rest:
		if not get_default(action, kind) in seen:
			seen.append(get_default(action, kind))
			rest = rest.filter(func(other: StringName) -> bool: return other != action)
	for action: StringName in rest:
		for other in ACTIONS:
			var free := get_default(other, kind)
			if can_change(other, kind) and not free in seen:
				chosen[action] = free
				seen.append(free)
				break


static func _is_taken(code: int, action: StringName, kind: Kind) -> bool:
	for other in ACTIONS:
		if other != action and can_change(other, kind) and get_current(other, kind) == code:
			return true
	return false


static func _is_of_kind(event: InputEvent, kind: Kind) -> bool:
	return (event is InputEventKey) == (kind == Kind.KEY)


static func _make_event(code: int, kind: Kind) -> InputEvent:
	if kind == Kind.KEY:
		var key := InputEventKey.new()
		key.device = -1
		key.physical_keycode = code as Key
		return key
	if code >= AXIS:
		var motion := InputEventJoypadMotion.new()
		motion.device = -1
		motion.axis = (code - AXIS) as JoyAxis
		motion.axis_value = 1.0
		return motion
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = code as JoyButton
	return button
