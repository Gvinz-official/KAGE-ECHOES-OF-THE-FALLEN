class_name DialogueScreen
extends Control
## Разговор: портрет, имя и строка, которая печатается по буквам. Игра на паузе.
## Нажатие дописывает строку, следующее показывает новую.

signal finished(dialogue: DialogueData)

const LETTERS_PER_SECOND := 42.0
## Кнопка, которой начали разговор, не должна пролистнуть первую строку.
const INPUT_DELAY := 0.15
const NEXT_ACTIONS: Array[StringName] = [&"jump", &"light_attack", &"heavy_attack", &"move_up", &"ui_accept"]

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var data: DialogueData
var index: int = 0

var _letters: float = 0.0
var _since: float = 0.0
var _next_requested: bool = false
var _close_requested: bool = false

@onready var _portrait: TextureRect = $Panel/Portrait
@onready var _name: Label = $Panel/Name
@onready var _line: Label = $Panel/Line
@onready var _arrow: Label = $Panel/Arrow


func _ready() -> void:
	hide()
	room_manager.room_entered.connect(func(_data: RoomData) -> void: _watch_room())
	_watch_room()


func _watch_room() -> void:
	if room_manager.current_room != null:
		room_manager.current_room.dialogue_requested.connect(open)


func open(dialogue: DialogueData) -> void:
	if data != null or get_tree().paused or room_manager.is_changing():
		return
	data = dialogue
	touch_controls.release_all()
	get_tree().paused = true
	show()
	_show_line(0)


func is_typing() -> bool:
	return _line.visible_characters >= 0 and _line.visible_characters < _line.text.length()


## Дописать строку, перейти к следующей или закончить.
func advance() -> void:
	if data == null:
		return
	if is_typing():
		_letters = INF
		_line.visible_characters = -1
	elif index + 1 < data.lines.size():
		_show_line(index + 1)
	else:
		_close_requested = true


func _show_line(new_index: int) -> void:
	index = new_index
	_letters = 0.0
	_since = 0.0
	var speaker := data.get_speaker(index)
	_portrait.texture = speaker.portrait
	_name.text = tr(speaker.display_name)
	_line.text = tr(data.lines[index])
	_line.visible_characters = 0
	CombatEvents.sound_requested.emit(&"ui_move", room_manager.player.global_position)


func _process(delta: float) -> void:
	if data == null:
		return
	if _close_requested: # кадром позже нажатия: иначе Рэй подпрыгнет
		_finish()
		return
	_since += delta
	_letters += delta * LETTERS_PER_SECOND
	if is_typing():
		_line.visible_characters = mini(int(_letters), _line.text.length())
	_arrow.visible = not is_typing()
	_arrow.modulate.a = 0.6 + 0.4 * sin(_since * 6.0)
	if _next_requested:
		_next_requested = false
		advance()


func _finish() -> void:
	var dialogue := data
	data = null
	_close_requested = false
	_next_requested = false
	hide()
	get_tree().paused = false
	if not dialogue.sets.is_empty():
		room_manager.state.set_flag(dialogue.sets)
	finished.emit(dialogue)


func _input(event: InputEvent) -> void:
	if data == null:
		return
	get_viewport().set_input_as_handled() # ни карта, ни кнопки под разговором
	if _since < INPUT_DELAY or event.is_echo() or not event.is_pressed():
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION) \
			or NEXT_ACTIONS.any(func(action: StringName) -> bool: return event.is_action_pressed(action)):
		_next_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and data != null:
		_next_requested = true
