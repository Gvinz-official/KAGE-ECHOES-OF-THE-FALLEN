class_name JournalScreen
extends Control
## Журнал заданий, открывается своей кнопкой или с карты. Длинный список прокручивается вверх и вниз.
## В конце первой части журнал оказывается списком Писаря: заголовок другой,
## а выполненные задания зачёркнуты.

signal closed

const ACTIVE := Color(1.0, 0.86, 0.6)
const DONE := Color(0.5, 0.54, 0.7)
## Пройденные шаги: бледнее нынешнего.
const PAST := Color(0.5, 0.54, 0.7)
const STRUCK := Color(0.72, 0.16, 0.2)
const LIST_FLAG := &"part_one/list"
const WIDTH := 440.0
const HEIGHT := 232.0
const SCROLL_SPEED := 240.0

var _close_requested: bool = false
var _scrolled: float = 0.0

@onready var _heading: Label = $Panel/List/Heading
@onready var _note: Label = $Panel/List/Note
@onready var _scroll: ScrollContainer = $Panel/List/Scroll
@onready var _rows: VBoxContainer = $Panel/List/Scroll/Rows
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)


func open(state: WorldState) -> void:
	for child in _rows.get_children():
		child.free()
	var is_list := state.has_flag(LIST_FLAG)
	_heading.text = "СПИСОК" if is_list else "Журнал"
	_note.visible = is_list
	# Сначала то, что ещё не закончено.
	for wants_done: bool in [false, true]:
		for id in QuestData.ORDER:
			var quest := QuestData.find(id)
			if quest.get_progress(state) > 0 and quest.is_done(state) == wants_done:
				_add_quest(quest, state, is_list)
	if _rows.get_child_count() == 0:
		_add_label("Пока никто ни о чём не просил", 8, DONE)
	_scrolled = 0.0
	_scroll.scroll_vertical = 0
	_scroll.custom_minimum_size = Vector2(WIDTH + 12.0, minf(_rows.get_combined_minimum_size().y, HEIGHT))
	show()
	_close.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _add_quest(quest: QuestData, state: WorldState, is_list: bool) -> void:
	var is_done := quest.is_done(state)
	var title := _add_label(quest.title, 16, DONE if is_done else ACTIVE)
	if is_done and is_list:
		title.draw.connect(func() -> void:
			var length := title.get_theme_font(&"font").get_string_size(title.tr(title.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			title.draw_line(Vector2(-2.0, 9.0), Vector2(minf(length, WIDTH) + 2.0, 8.0), STRUCK, 2.0))
	_add_label(quest.giver, 8, Color(0.55, 0.62, 0.85))
	for step in quest.get_past_tasks(state):
		_add_label(step, 8, PAST)
	_add_label(quest.get_task(state), 8, DONE if is_done else Color(0.92, 0.93, 1.0))


func _add_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	_rows.add_child(label)
	return label


## В конце кадра, после карты: иначе та же кнопка закроет сразу оба экрана.
func _process(delta: float) -> void:
	if _close_requested:
		_close_requested = false
		close()
	if not visible:
		return
	# Строки переносятся только после показа, поэтому высоту уточняем здесь.
	_scroll.custom_minimum_size.y = minf(_rows.size.y, HEIGHT)
	var axis := Input.get_axis(&"move_up", &"move_down")
	if axis != 0.0:
		_scrolled = clampf(_scrolled + axis * SCROLL_SPEED * delta, 0.0, maxf(_rows.size.y - _scroll.size.y, 0.0))
		_scroll.scroll_vertical = int(_scrolled)
	else:
		_scrolled = _scroll.scroll_vertical


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"map") or event.is_action_pressed(&"journal") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close_requested = visible
