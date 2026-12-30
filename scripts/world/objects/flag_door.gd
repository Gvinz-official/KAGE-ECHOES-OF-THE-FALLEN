class_name FlagDoor
extends StaticBody2D
## Люк или дверь: исчезает навсегда, когда в прогрессе появился флаг.
## Один и тот же флаг может открывать двери в разных комнатах.

const PLANKS := preload("res://assets/objects/door_planks.png")
const SEAL := preload("res://assets/objects/door_seal.png")

@export var flag: StringName
## Второй флаг, который тоже её открывает.
@export var other_flag: StringName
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
	var is_open := _room.state.has_flag(flag) or (not other_flag.is_empty() and _room.state.has_flag(other_flag))
	visible = not is_open
	_shape.set_deferred(&"disabled", is_open)


## Точка узла — середина верхней кромки.
func _draw() -> void:
	var rect := Rect2(-size.x * 0.5, 0.0, size.x, size.y)
	draw_texture_rect(PLANKS, rect, true)
	draw_rect(rect, Color(0.09, 0.06, 0.1), false, 1.0)
	# Железные полосы и печать, по которой видно, что путь заперт.
	for y: float in [3.0, size.y - 5.0]:
		if size.y > 12.0:
			draw_rect(Rect2(rect.position.x, y, size.x, 2.0), Color(0.3, 0.32, 0.46))
	draw_texture(SEAL, Vector2(-7.0, size.y * 0.5 - 7.0))
