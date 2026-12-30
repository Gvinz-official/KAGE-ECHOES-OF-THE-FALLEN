class_name PaperWing
extends Node2D
## Бумажные крылья за спиной: раскрываются, пока боец парит. Только вид.

const WING := preload("res://assets/objects/paper_wing.png")
const OPEN_TIME := 0.14

@export var fighter: Fighter

var _open: float = 0.0


func _process(delta: float) -> void:
	var goal := 1.0 if fighter.movement.is_winging() else 0.0
	if _open == 0.0 and goal == 0.0:
		return
	if _open == 0.0:
		CombatEvents.sound_requested.emit(&"wing_open", global_position)
	_open = move_toward(_open, goal, delta / OPEN_TIME)
	queue_redraw()


func _draw() -> void:
	if _open <= 0.0:
		return
	var time := Time.get_ticks_msec() * 0.006
	var root := Vector2(-fighter.movement.facing * 3.0, -22.0)
	var size := WING.get_size()
	for side: float in [-1.0, 1.0]:
		var turn := side * (0.9 * (1.0 - _open) + sin(time) * 0.07)
		draw_set_transform(root, turn, Vector2(side * _open, 0.6 + 0.4 * _open))
		draw_texture(WING, Vector2(0.0, -size.y + 6.0), Color(1.0, 1.0, 1.0, 0.95) if side == fighter.movement.facing else Color(0.82, 0.86, 0.96, 0.95))
	draw_set_transform(Vector2.ZERO)
