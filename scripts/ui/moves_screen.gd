class_name MovesScreen
extends Control
## Список приёмов, открывается с карты. Способности, которых ещё нет, скрыты.

## Название, как выполнить, нужная способность.
const MOVES: Array[Array] = [
	["Серия", "{light_attack} несколько раз, затем {heavy_attack}", &""],
	["Тяжёлый удар", "{heavy_attack}", &""],
	["Подбросить", "{up} + {heavy_attack}", &""],
	["Приём", "{down} + {heavy_attack}, тратит концентрацию", &""],
	["Удар вниз", "в прыжке {heavy_attack}", &""],
	["Рывок", "{dodge}, сквозь удары", &""],
	["Выпад", "{dodge}, затем {heavy_attack}", &""],
	["Блок", "держать {block}", &""],
	["Парирование", "{block} в миг удара", &""],
	["Контратака", "после парирования {heavy_attack}", &""],
	["Спрыгнуть", "{down} + {jump} на тонкой платформе", &""],
	["Записать Эхо", "{echo_record}, действия, {echo_record}", &""],
	["Вызвать Эхо", "{echo}", &""],
	["Обмен местами", "{echo}, пока Эхо рядом", &""],
	["Теневой рывок", "{dodge} в воздухе", &"shadow_dash"],
	["Хватка стены", "прижаться к стене, затем {jump}", &"wall_cling"],
	["Разлом души", "ударить вместе с Эхо", &"soul_break"],
	["Призрачная стража", "записать {block}, встать рядом с Эхо", &"phantom_guard"],
	["Шаг тени", "{jump} ещё раз в воздухе", &"shadow_step"],
	["Нырнуть", "{down} в воде, {jump} — гребок", &"deep_breath"],
	["Бумажное крыло", "{jump} в воздухе и держать", &"paper_wing"],
]

var _close_requested: bool = false

@onready var _grid: GridContainer = $Panel/List/Grid
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)


func open(state: WorldState) -> void:
	for child in _grid.get_children():
		child.free()
	for move in MOVES:
		var ability: StringName = move[2]
		var is_known := ability.is_empty() or state.has_ability(ability)
		_add_label(move[0] if is_known else "???", Color(0.6, 0.8, 1.0) if is_known else Color(0.4, 0.42, 0.55))
		_add_label(InputNames.fill(move[1]) if is_known else "ещё не найдено",
			Color(0.9, 0.9, 0.95) if is_known else Color(0.4, 0.42, 0.55))
	show()
	_close.grab_focus()


func close() -> void:
	hide()


func _add_label(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	_grid.add_child(label)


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
