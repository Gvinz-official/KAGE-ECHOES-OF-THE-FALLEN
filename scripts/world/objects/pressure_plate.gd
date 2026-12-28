class_name PressurePlate
extends Area2D
## Плита: нажата, пока на ней стоит Рэй или Эхо.

signal changed(is_pressed: bool)

const SIZE := Vector2(32.0, 4.0)

var is_pressed: bool = false


func _physics_process(_delta: float) -> void:
	var pressed_now := has_overlapping_bodies()
	if pressed_now != is_pressed:
		is_pressed = pressed_now
		changed.emit(is_pressed)
		queue_redraw()


func _draw() -> void:
	var height := 2.0 if is_pressed else SIZE.y
	var glow := Color(0.5, 0.8, 1.0) if is_pressed else Color(0.3, 0.36, 0.55)
	draw_rect(Rect2(-SIZE.x * 0.5, -height, SIZE.x, height), Color(0.2, 0.2, 0.32))
	draw_rect(Rect2(-SIZE.x * 0.5, -height, SIZE.x, 1.0), glow)
	draw_rect(Rect2(-4.0, -height, 8.0, 1.0), Color(0.8, 0.95, 1.0) if is_pressed else glow)
