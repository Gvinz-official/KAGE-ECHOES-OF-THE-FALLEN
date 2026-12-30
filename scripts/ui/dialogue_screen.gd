class_name DialogueScreen
extends Control
## Разговор: портрет, имя и строка, которая печатается по буквам. Игра на паузе.
## Нажатие дописывает строку, следующее показывает новую. После последней строки
## может быть выбор: стрелки двигают, прыжок или удар подтверждает.

signal finished(dialogue: DialogueData)

const LETTERS_PER_SECOND := 42.0
## Кнопка, которой начали разговор, не должна пролистнуть первую строку.
const INPUT_DELAY := 0.15
## Перед выбором ждём дольше: его нельзя сделать случайно, пролистывая строки.
const CHOICE_DELAY := 0.5
const NEXT_ACTIONS: Array[StringName] = [&"jump", &"light_attack", &"heavy_attack", &"move_up", &"ui_accept"]

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var data: DialogueData
var index: int = 0
## Выбранный ответ; -1 — выбирать не из чего или ещё рано.
var answer: int = -1

var _letters: float = 0.0
var _since: float = 0.0
var _next_requested: bool = false
var _close_requested: bool = false

@onready var _portrait: TextureRect = $Panel/Portrait
@onready var _name: Label = $Panel/Name
@onready var _line: Label = $Panel/Line
@onready var _arrow: Label = $Panel/Arrow
@onready var _answers: VBoxContainer = $Answers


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
	elif not data.answers.is_empty() and answer < 0:
		_show_answers()
	else:
		_close_requested = true


func is_choosing() -> bool:
	return answer >= 0


func _show_answers() -> void:
	answer = 0
	_since = 0.0
	for text in data.answers:
		var row := Label.new()
		row.text = text
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.custom_minimum_size = Vector2(320.0, 32.0)
		row.add_theme_font_size_override(&"font_size", 16)
		row.add_theme_stylebox_override(&"normal", $Panel.get_theme_stylebox(&"panel"))
		_answers.add_child(row)
	_answers.show()
	_mark_answer()


func _hide_answers() -> void:
	answer = -1
	_answers.hide()
	for row in _answers.get_children():
		row.free()


func choose(new_answer: int) -> void:
	if new_answer != answer:
		answer = posmod(new_answer, data.answers.size())
		CombatEvents.sound_requested.emit(&"ui_move", room_manager.player.global_position)
	_mark_answer()


func _mark_answer() -> void:
	for i in _answers.get_child_count():
		(_answers.get_child(i) as Label).modulate = Color(1.0, 0.86, 0.6) if i == answer else Color(0.55, 0.57, 0.72)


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
	_arrow.visible = not is_typing() and not is_choosing()
	_arrow.modulate.a = 0.6 + 0.4 * sin(_since * 6.0)
	if _next_requested:
		_next_requested = false
		advance()


func _finish() -> void:
	var dialogue := data
	var flag := dialogue.sets
	var next: DialogueData = null
	if is_choosing():
		flag = dialogue.answer_flags[answer]
		next = dialogue.answer_next[answer]
		CombatEvents.sound_requested.emit(&"choice", room_manager.player.global_position)
	_hide_answers()
	data = null
	_close_requested = false
	_next_requested = false
	hide()
	get_tree().paused = false
	if not flag.is_empty() and not room_manager.state.has_flag(flag):
		room_manager.state.set_flag(flag)
		if dialogue.shards > 0:
			room_manager.state.add_shards(dialogue.shards)
			CombatEvents.pickup_collected.emit(room_manager.player.global_position + Vector2(0.0, -20.0))
	finished.emit(dialogue)
	if next != null:
		open(next)


func _input(event: InputEvent) -> void:
	if data == null:
		return
	get_viewport().set_input_as_handled() # ни карта, ни кнопки под разговором
	if is_choosing():
		_choose_by(event)
		return
	if _since < INPUT_DELAY or event.is_echo() or not event.is_pressed():
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION) \
			or NEXT_ACTIONS.any(func(action: StringName) -> bool: return event.is_action_pressed(action)):
		_next_requested = true


func _choose_by(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION):
		for i in _answers.get_child_count():
			if (_answers.get_child(i) as Label).get_global_rect().has_point(event.position):
				choose(i)
				_next_requested = _since > CHOICE_DELAY
		return
	if event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
		choose(answer - 1)
	elif event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
		choose(answer + 1)
	elif _since > CHOICE_DELAY and (event.is_action_pressed(&"jump") or event.is_action_pressed(&"light_attack") \
			or event.is_action_pressed(&"heavy_attack") or event.is_action_pressed(&"ui_accept")):
		_next_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and data != null and not is_choosing():
		_next_requested = true
