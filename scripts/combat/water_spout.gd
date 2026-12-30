class_name WaterSpout
extends ThreadStrike
## Столб воды: пузыри показывают место, потом море бьёт снизу вверх.


func _draw() -> void:
	if not _runner.is_running():
		return
	var time := Time.get_ticks_msec() * 0.001
	var part := _runner.get_phase_progress()
	var top := attack.hitbox.position.y
	match _runner.phase:
		AttackRunner.Phase.STARTUP:
			Glow.draw(self, Vector2(0.0, -4.0), 22.0 + part * 14.0, Color(0.5, 0.9, 1.0, 0.25 + part * 0.45))
			for i in 9:
				var rise := fposmod(time * 1.6 + i * 0.37, 1.0)
				draw_circle(Vector2(sin(i * 2.4) * 12.0, 4.0 - rise * (8.0 + part * 16.0)), 1.0 + part * 1.6, Color(0.8, 0.97, 1.0, 0.9 - rise * 0.6))
			draw_line(Vector2(-14.0, 0.0), Vector2(14.0, 0.0), Color(0.75, 0.95, 1.0, 0.4 + part * 0.5), 2.0)
		AttackRunner.Phase.ACTIVE:
			_draw_column(top, 14.0, 0.95, time)
		_:
			_draw_column(top * (1.0 - part), 14.0 * (1.0 - part * 0.6), 0.8 * (1.0 - part), time)


func _draw_column(top: float, half: float, alpha: float, time: float) -> void:
	Glow.draw(self, Vector2(0.0, top * 0.5), 50.0, Color(0.4, 0.8, 1.0, 0.4 * alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(-half, 6.0), Vector2(half, 6.0), Vector2(half * 0.6, top - 1.0), Vector2(-half * 0.6, top - 1.0)]), Color(0.22, 0.52, 0.66, 0.85 * alpha))
	for i in 4:
		var x := (i - 1.5) * half * 0.42 + sin(time * 20.0 + i * 2.0)
		draw_line(Vector2(x, 4.0), Vector2(x * 0.7, top + (i % 2) * 7.0), Color(0.82, 0.97, 1.0, 0.8 * alpha), 2.0)
	for i in 6:
		draw_circle(Vector2(sin(i * 1.9 + time * 9.0) * half, top + cos(i * 2.3) * 5.0), 3.0, Color(0.9, 0.99, 1.0, 0.7 * alpha))
