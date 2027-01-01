class_name PaperPiece
extends StaticBody2D
## Кусок Бумажного города: тонкий помост из листа. Туша его стирает.
##
## - без имени: капли падают на него по расписанию, потом лист дописывают снова;
## - с именем (word): он есть, только пока прочитано это имя (NamePlate).
## Точка узла — левый конец верхней кромки. Время считается тиками.

const GROUP := &"paper_pieces"
const WARN_TICKS := 62
const GONE_TICKS := 130
const WRITE_TICKS := 24
const DROP_HEIGHT := 190.0
const PAPER := Color(0.93, 0.88, 0.78)
const SHADE := Color(0.66, 0.58, 0.58)
const INK := Color(0.1, 0.08, 0.22)

@export var width: float = 80.0
## Имя, которым записан этот кусок. Пусто — стирается и возвращается сам.
@export var word: String
## Раз в сколько тиков падает капля. 0 — никогда.
@export var period: int = 0
@export var shift: int = 0

var is_written: bool = true

var _age: int = 0
var _change: int = 0 ## сколько ещё проступать или исчезать строке

@onready var _shape: CollisionShape2D = $Shape


func _ready() -> void:
	add_to_group(GROUP)
	var box := RectangleShape2D.new()
	box.size = Vector2(width, 8.0)
	_shape.shape = box
	_shape.position = Vector2(width * 0.5, 4.0)
	_age = shift
	if not word.is_empty():
		is_written = false
		_shape.disabled = true


## Прочитано имя: свои куски проступают, чужие стираются.
func read(new_word: String) -> void:
	if word.is_empty() or is_written == (word == new_word):
		return
	is_written = word == new_word
	_change = WRITE_TICKS
	_shape.set_deferred(&"disabled", not is_written)


## Сколько капля уже летит: 0 — ещё нет, 1 — упала.
func get_drop() -> float:
	if period == 0:
		return 0.0
	return clampf(float(_age % period) / WARN_TICKS, 0.0, 1.0)


func _physics_process(_delta: float) -> void:
	_change = maxi(_change - 1, 0)
	if period > 0:
		_age += 1
		var now := _age % period
		var has_sheet := now < WARN_TICKS or now >= WARN_TICKS + GONE_TICKS
		if has_sheet != is_written:
			is_written = has_sheet
			_change = WRITE_TICKS
			_shape.disabled = not has_sheet
			if not has_sheet:
				CombatEvents.sound_requested.emit(&"ink_drop", global_position + Vector2(width * 0.5, 0.0))
	queue_redraw()


func _draw() -> void:
	var part := 1.0 - float(_change) / WRITE_TICKS
	if not is_written:
		_draw_trace(part)
		return
	var shown := width * part
	draw_rect(Rect2(0.0, 0.0, shown, 8.0), SHADE)
	draw_rect(Rect2(0.0, 0.0, shown, 5.0), PAPER)
	draw_rect(Rect2(0.0, 0.0, shown, 1.0), Color.WHITE)
	draw_rect(Rect2(0.0, 7.0, shown, 1.0), INK)
	for i in int(shown / 7.0): # строчка письма
		if (i * 5 + int(width)) % 4 != 0:
			draw_rect(Rect2(3.0 + i * 7.0, 2.0, 4.0, 2.0), Color(INK, 0.75))
	var drop := get_drop()
	if drop > 0.0 and drop < 1.0:
		_draw_rain(drop)


## Пятно на месте листа: видно, куда он вернётся.
func _draw_trace(part: float) -> void:
	var color := Color(INK, 0.35 + 0.4 * (1.0 - part))
	var at := 0.0
	while at < width:
		draw_rect(Rect2(at, 3.0, minf(7.0, width - at), 2.0), color)
		at += 11.0


## Капля летит, а лист под ней темнеет от середины к краям.
func _draw_rain(drop: float) -> void:
	var middle := width * 0.5
	draw_rect(Rect2(middle - middle * drop, 0.0, width * drop, 2.0), Color(0.95, 0.3, 0.36, 0.35 + drop * 0.5))
	var y := -DROP_HEIGHT * (1.0 - drop * drop)
	draw_colored_polygon(PackedVector2Array([Vector2(middle, y - 16.0), Vector2(middle + 5.0, y - 3.0),
		Vector2(middle, y + 2.0), Vector2(middle - 5.0, y - 3.0)]), INK)
	draw_rect(Rect2(middle - 2.0, y - 7.0, 1.0, 4.0), Color(0.66, 0.64, 1.0))
