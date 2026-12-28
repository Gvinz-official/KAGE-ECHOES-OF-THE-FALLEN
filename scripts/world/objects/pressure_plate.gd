class_name PressurePlate
extends Area2D
## Плита: нажата, пока на ней стоит Рэй или Эхо.

signal changed(is_pressed: bool)

const UP := preload("res://assets/objects/plate_up.png")
const DOWN := preload("res://assets/objects/plate_down.png")

var is_pressed: bool = false


func _physics_process(_delta: float) -> void:
	var pressed_now := has_overlapping_bodies()
	if pressed_now != is_pressed:
		is_pressed = pressed_now
		changed.emit(is_pressed)
		CombatEvents.sound_requested.emit(&"plate", global_position)
		queue_redraw()


func _draw() -> void:
	draw_texture(DOWN if is_pressed else UP, Vector2(-17, -8))
	if is_pressed:
		Glow.draw(self, Vector2(0, -4), 26.0, Color(0.4, 0.75, 1.0, 0.45))
