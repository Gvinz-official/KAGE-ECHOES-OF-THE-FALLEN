class_name Gate
extends StaticBody2D
## Решётка: открыта, пока нажата хотя бы одна из плит.
## Не закроется, пока кто-то стоит в проёме, поэтому никого не раздавит.

const WIDTH := 10.0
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
	var bottom := -height * openness * 0.92
	for i in 3:
		var x := (i - 1) * 4.0
		draw_line(Vector2(x, -height), Vector2(x, bottom), Color(0.36, 0.38, 0.56), 2.0)
	var y := -height + 6.0
	while y < bottom:
		draw_rect(Rect2(-WIDTH * 0.5 - 1.0, y, WIDTH + 2.0, 2.0), Color(0.24, 0.25, 0.4))
		y += 14.0
