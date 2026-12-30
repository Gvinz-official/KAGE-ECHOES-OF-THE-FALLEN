class_name InkPlatform
extends StaticBody2D
## Помост в горящем додзё. Чернильный пёс стирает его воем; потом доски проступают снова.
## Точка узла — левый конец верхней кромки.

const GROUP := &"ink_platforms"
const PLANKS := preload("res://assets/objects/door_planks.png")
const WARN_TICKS := 44
const GONE_TICKS := 420

@export var width: float = 96.0

var _left: int = 0

@onready var _shape: CollisionShape2D = $Shape


func _ready() -> void:
	add_to_group(GROUP)
	var box := RectangleShape2D.new()
	box.size = Vector2(width, 8.0)
	_shape.shape = box
	_shape.position = Vector2(width * 0.5, 4.0)


func is_gone() -> bool:
	return _left > 0 and _left <= GONE_TICKS


func erase() -> void:
	if _left == 0:
		_left = GONE_TICKS + WARN_TICKS


func _physics_process(_delta: float) -> void:
	if _left == 0:
		return
	_left -= 1
	_shape.disabled = is_gone()
	if _left == GONE_TICKS:
		CombatEvents.sound_requested.emit(&"ink", global_position + Vector2(width * 0.5, 0.0))
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(0.0, 0.0, width, 8.0)
	if is_gone(): # мазок туши на месте досок
		draw_rect(Rect2(6.0, 2.0, width - 12.0, 3.0), Color(0.08, 0.06, 0.18, 0.75))
		draw_rect(Rect2(width * 0.3, 5.0, width * 0.5, 2.0), Color(0.08, 0.06, 0.18, 0.5))
		return
	draw_texture_rect(PLANKS, rect, true)
	draw_rect(Rect2(0.0, 0.0, width, 1.0), Color(0.7, 0.5, 0.36))
	draw_rect(rect, Color(0.09, 0.06, 0.1), false, 1.0)
	if _left > GONE_TICKS: # тушь расползается по доскам
		var part := 1.0 - float(_left - GONE_TICKS) / WARN_TICKS
		draw_rect(Rect2(width * 0.5 * (1.0 - part), 0.0, width * part, 8.0), Color(0.06, 0.05, 0.15, 0.85))
