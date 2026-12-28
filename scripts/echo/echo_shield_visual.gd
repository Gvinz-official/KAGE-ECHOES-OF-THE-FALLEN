class_name EchoShieldVisual
extends Node2D
## Рисует купол «Призрачной стражи». На защиту не влияет.

@export var echo: Echo

var _strength: float = 0.0


func _process(delta: float) -> void:
	var is_on := echo.is_shielding()
	if is_on and _strength == 0.0:
		CombatEvents.sound_requested.emit(&"shield", echo.global_position)
	_strength = move_toward(_strength, 1.0 if is_on else 0.0, delta * 7.0)
	visible = _strength > 0.0
	queue_redraw()


func _draw() -> void:
	var center := Vector2(0.0, -18.0)
	var time := Time.get_ticks_msec() * 0.001
	var radius := echo.shield_radius * (0.8 + 0.2 * _strength)
	Glow.draw(self, center, radius * 1.25, Color(0.4, 0.7, 1.0, 0.3 * _strength))
	# Купол собран из граней, как кристалл: по ним бежит блик.
	for i in 12:
		var from := center + Vector2.from_angle(i * TAU / 12.0) * radius
		var to := center + Vector2.from_angle((i + 1) * TAU / 12.0) * radius
		var shine := pow(maxf(sin(time * 3.0 - i * TAU / 12.0), 0.0), 3.0)
		draw_line(from, to, Color(0.6 + shine * 0.4, 0.88, 1.0, (0.55 + shine * 0.45) * _strength), 2.0)
		draw_line(from, center.lerp(from, 0.82), Color(0.6, 0.85, 1.0, 0.35 * _strength), 1.0)
