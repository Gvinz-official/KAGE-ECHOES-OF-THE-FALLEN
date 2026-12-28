class_name FlagDoor
extends StaticBody2D
## Люк или дверь: исчезает навсегда, когда в прогрессе появился флаг.
## Один и тот же флаг может открывать двери в разных комнатах.

@export var flag: StringName
@export var size: Vector2 = Vector2(64.0, 8.0)

@onready var _room := owner as Room
@onready var _shape: CollisionShape2D = $Shape


func _ready() -> void:
	var box := RectangleShape2D.new()
	box.size = size
	_shape.shape = box
	_shape.position = Vector2(0.0, size.y * 0.5)
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	var is_open := _room.state.has_flag(flag)
	visible = not is_open
	_shape.set_deferred(&"disabled", is_open)


## Точка узла — середина верхней кромки.
func _draw() -> void:
	draw_rect(Rect2(-size.x * 0.5, 0.0, size.x, size.y), Color(0.29, 0.2, 0.22))
	draw_rect(Rect2(-size.x * 0.5, 0.0, size.x, 1.0), Color(0.55, 0.4, 0.34))
	var x := -size.x * 0.5 + 8.0
	while x < size.x * 0.5:
		draw_rect(Rect2(x, 1.0, 1.0, size.y - 1.0), Color(0.16, 0.11, 0.14))
		x += 8.0
	draw_rect(Rect2(-5.0, 2.0, 10.0, 4.0), Color(0.75, 0.25, 0.3))
