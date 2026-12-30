class_name PrisonCage
extends Node2D
## Клетка в тюрьме. Прутья спереди, поэтому тот, кто внутри, стоит за ними.
## Точка узла — середина пола клетки.

const SIZE := Vector2(76.0, 58.0)
const IRON := Color(0.3, 0.33, 0.45)

## С любым из этих флагов решётка сдвинута.
@export var open_with: Array[StringName]

@onready var _room := owner as Room


func _ready() -> void:
	z_index = 2
	_room.state.changed.connect(queue_redraw)


func _draw() -> void:
	var is_open := open_with.any(_room.state.has_flag)
	var top := -SIZE.y
	draw_rect(Rect2(-SIZE.x * 0.5 - 4.0, top - 6.0, SIZE.x + 8.0, 7.0), Color(0.2, 0.22, 0.32))
	draw_rect(Rect2(-SIZE.x * 0.5 - 4.0, top - 6.0, SIZE.x + 8.0, 1.0), Color(0.5, 0.55, 0.7))
	draw_rect(Rect2(-SIZE.x * 0.5 - 4.0, -4.0, SIZE.x + 8.0, 4.0), Color(0.2, 0.22, 0.32))
	for i in 8:
		var x := -SIZE.x * 0.5 + i * SIZE.x / 7.0
		if is_open and i > 1 and i < 7: # дверца сдвинута к левому краю
			x = -SIZE.x * 0.5 + 2.0 + i * 3.0
		draw_rect(Rect2(x - 1.0, top, 3.0, SIZE.y - 3.0), Color(0.07, 0.07, 0.13))
		draw_rect(Rect2(x - 1.0, top, 2.0, SIZE.y - 3.0), IRON)
		draw_rect(Rect2(x - 1.0, top, 1.0, SIZE.y - 3.0), IRON.lightened(0.3))
	if not is_open:
		draw_rect(Rect2(6.0, -30.0, 8.0, 9.0), Color(0.62, 0.46, 0.26))
		draw_rect(Rect2(9.0, -27.0, 2.0, 4.0), Color(0.1, 0.07, 0.1))
