class_name SeaHands
extends ThreadStrike
## Руки из воды: сначала пузыри и бледный свет, потом они хватают всё, что над ними.


func _draw() -> void:
	if not _runner.is_running():
		return
	var time := Time.get_ticks_msec() * 0.001
	var part := _runner.get_phase_progress()
	var height := -attack.hitbox.position.y
	match _runner.phase:
		AttackRunner.Phase.STARTUP:
			Glow.draw(self, Vector2(0.0, -4.0), 24.0 + part * 14.0, Color(0.55, 0.95, 0.85, 0.2 + part * 0.45))
			for i in 8:
				var rise := fposmod(time * 1.5 + i * 0.37, 1.0)
				draw_circle(Vector2(sin(i * 2.4) * 16.0, 4.0 - rise * (6.0 + part * 14.0)), 1.0 + part * 1.4, Color(0.8, 1.0, 0.95, 0.9 - rise * 0.6))
			_draw_hands(8.0 + part * 10.0, 0.7, time) # пальцы уже видны
		AttackRunner.Phase.ACTIVE:
			_draw_hands(lerpf(18.0, height, minf(part * 4.0, 1.0)), 1.0, time)
		_:
			_draw_hands(height * (1.0 - part), 1.0 - part * 0.6, time)


func _draw_hands(height: float, alpha: float, time: float) -> void:
	for i in 5:
		var side := i - 2.0
		var tall := height * (1.0 - absf(side) * 0.13 - (i % 2) * 0.08)
		var base := Vector2(side * 9.0, 6.0)
		var elbow := Vector2(side * 8.0 + sin(time * 3.0 + i) * 3.0, -tall * 0.5)
		var wrist := Vector2(side * 6.0 + sin(time * 4.0 + i * 1.7) * 4.0, -tall * 0.82)
		var dark := Color(0.1, 0.2, 0.26, alpha)
		var skin := Color(0.56, 0.74, 0.74, alpha)
		draw_polyline([base, elbow, wrist], dark, 6.0)
		draw_polyline([base, elbow, wrist], Color(0.32, 0.5, 0.54, alpha), 4.0)
		draw_line(elbow + Vector2(1.0, 0.0), wrist + Vector2(1.0, 0.0), skin, 1.0)
		for finger in 4:
			var way := Vector2.from_angle(-PI * 0.5 + (finger - 1.5) * 0.42 + sin(time * 6.0 + i) * 0.15)
			draw_line(wrist, wrist + way * minf(tall * 0.24, 9.0), dark, 3.0)
			draw_line(wrist, wrist + way * minf(tall * 0.24, 9.0), skin, 1.5)
