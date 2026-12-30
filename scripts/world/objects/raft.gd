class_name Raft
extends AnimatableBody2D
## Плот: поднимается и опускается вместе с приливом. Запрыгнуть можно и снизу.
## Точка узла — палуба, когда плот лежит на дне: там его место в отлив.
const BOAT := preload("res://assets/props/raft.png")
const DRAFT := 5.0 ## насколько борт над водой

@export var sea: SeaWater

var _rest: float


func _ready() -> void:
	_rest = global_position.y
	sync_to_physics = false


func _physics_process(_delta: float) -> void:
	global_position.y = minf(_rest, sea.get_surface() - DRAFT)
	queue_redraw()


func _draw() -> void:
	var sway := 0.0 if global_position.y >= _rest else sin(Time.get_ticks_msec() * 0.0016 + position.x) * 1.4
	draw_texture(BOAT, Vector2(-BOAT.get_width() * 0.5, -10.0 + roundf(sway)))
