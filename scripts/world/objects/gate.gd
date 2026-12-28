class_name Gate
extends StaticBody2D
## Решётка: открыта, пока нажата хотя бы одна из плит.
## Не закроется, пока кто-то стоит в проёме, поэтому никого не раздавит.

const BARS := preload("res://assets/objects/gate.png") ## 64 px, как обычный проём
const SPEED := 5.0 ## долей проёма в секунду

@export var plates: Array[PressurePlate]
## Высота проёма в пикселях. Точка узла — на полу посередине проёма.
@export var height: float = 64.0

var openness: float = 0.0

@onready var _shape: CollisionShape2D = $Shape
@onready var _doorway: Area2D = $Doorway


func _physics_process(delta: float) -> void:
	var open := _wants_open() or (_doorway.has_overlapping_bodies() and openness > 0.0)
	var target := 1.0 if open else 0.0
	if openness == target:
		return
	if openness == 0.0 or openness == 1.0:
		CombatEvents.sound_requested.emit(&"gate", global_position)
	openness = move_toward(openness, target, SPEED * delta)
	# Проход свободен сразу, как решётка пошла вверх.
	_shape.disabled = openness > 0.0
	queue_redraw()


func _wants_open() -> bool:
	for plate in plates:
		if plate.is_pressed:
			return true
	return false


func is_open() -> bool:
	return _shape.disabled


func _draw() -> void:
	# Решётка уходит вверх: видна только та её часть, что осталась в проёме.
	var shown := roundf(height * (1.0 - openness * 0.92))
	draw_texture_rect_region(BARS, Rect2(-8.0, -height, 16.0, shown),
		Rect2(0.0, BARS.get_height() - shown, 16.0, shown))
