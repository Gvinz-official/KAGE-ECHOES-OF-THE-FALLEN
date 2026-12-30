class_name SwingDeck
extends AnimatableBody2D
## Качающаяся палуба: доски ходят вверх-вниз или в стороны и везут того, кто стоит.
## Запрыгнуть можно и снизу. Время считается тиками, поэтому ход всегда одинаков.
##
## Точка узла — середина верхнего края, когда доски в среднем положении.
const HEIGHT := 8.0
const SINK_RATE := 0.45 ## пикселей за тик
const RISE_RATE := 0.8

@export var width: float = 96.0
## Размах от середины: x — в стороны, y — вверх-вниз.
@export var sway: Vector2 = Vector2(0.0, 12.0)
## За сколько тиков доски проходят полный круг.
@export var period: int = 240
## Сдвиг, тики: соседние доски качаются не вместе.
@export var shift: int = 0
## На сколько пикселей доски уходят вниз под тем, кто на них стоит.
@export var sinks: float = 0.0
## Верёвки, на которых висят доски. 0 — лежат на воде.
@export var ropes: float = 0.0

var _tick: int = 0
var _sunk: float = 0.0
var _rest: Vector2


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	sync_to_physics = false
	_rest = position
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(width, HEIGHT)
	shape.shape = box
	shape.one_way_collision = true
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
	position = _rest + get_offset(shift)


func _physics_process(_delta: float) -> void:
	_tick += 1
	if sinks > 0.0:
		_sunk = move_toward(_sunk, sinks if _is_loaded() else 0.0, SINK_RATE if _is_loaded() else RISE_RATE)
	position = _rest + get_offset(_tick + shift) + Vector2(0.0, _sunk)
	queue_redraw()


func get_offset(tick: int) -> Vector2:
	return sway * sin(float(tick % period) / period * TAU)


func _is_loaded() -> bool:
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if _holds(player) or (player.echo.echo.is_present() and _holds(player.echo.echo)):
			return true
	return false


func _holds(fighter: Fighter) -> bool:
	var offset := fighter.global_position - global_position
	return absf(offset.x) <= width * 0.5 + 6.0 and absf(offset.y) < 6.0 and fighter.is_on_floor()


func _draw() -> void:
	var half := width * 0.5
	if ropes > 0.0:
		for side: float in [-1.0, 1.0]:
			var top := _rest - position + Vector2(side * (half - 8.0), -ropes)
			draw_line(top, Vector2(side * (half - 5.0), 1.0), Color(0.16, 0.12, 0.13), 3.0)
			draw_line(top, Vector2(side * (half - 5.0), 1.0), Color(0.62, 0.5, 0.36), 1.0)
	draw_rect(Rect2(-half, 0.0, width, HEIGHT), Color(0.1, 0.08, 0.11))
	var x := -half + 1.0
	var index := 0
	while x < half - 1.0: # доски разной длины и цвета
		var length := minf(13.0 + index * 5 % 7, half - 1.0 - x)
		var tone := 0.86 + (index * 3 % 4) * 0.06
		draw_rect(Rect2(x, 1.0, length, HEIGHT - 3.0), Color(0.42 * tone, 0.31 * tone, 0.26 * tone))
		draw_rect(Rect2(x, 0.0, length, 2.0), Color(0.72 * tone, 0.57 * tone, 0.42 * tone))
		draw_rect(Rect2(x + length - 1.0, 1.0, 1.0, HEIGHT - 3.0), Color(0.18, 0.13, 0.14))
		x += length
		index += 1
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * (half - 5.0) - 2.0, -1.0, 4.0, HEIGHT + 1.0), Color(0.32, 0.36, 0.42))
