class_name JournalScreen
extends Control
## Журнал заданий, открывается с карты.

const ACTIVE := Color(1.0, 0.86, 0.6)
const DONE := Color(0.5, 0.54, 0.7)

var _close_requested: bool = false

@onready var _rows: VBoxContainer = $Panel/List/Rows
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)


func open(state: WorldState) -> void:
	for child in _rows.get_children():
		child.free()
	# Сначала то, что ещё не закончено.
	for wants_done: bool in [false, true]:
		for id in QuestData.ORDER:
			var quest := QuestData.find(id)
			if quest.get_progress(state) > 0 and quest.is_done(state) == wants_done:
				_add_quest(quest, state)
	if _rows.get_child_count() == 0:
		_add_label("Пока никто ни о чём не просил", 8, DONE)
	show()
	_close.grab_focus()


func close() -> void:
	hide()


func _add_quest(quest: QuestData, state: WorldState) -> void:
	var is_done := quest.is_done(state)
	_add_label(quest.title, 16, DONE if is_done else ACTIVE)
	_add_label(quest.giver, 8, Color(0.55, 0.62, 0.85))
	_add_label(quest.get_task(state), 8, DONE if is_done else Color(0.92, 0.93, 1.0))


func _add_label(text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 440.0
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	_rows.add_child(label)


## В конце кадра, после карты: иначе та же кнопка закроет сразу оба экрана.
func _process(_delta: float) -> void:
	if _close_requested:
		_close_requested = false
		close()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"map") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close_requested = visible
