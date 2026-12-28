class_name FrozenNoviceVisual
extends EnemyVisual
## Пока послушник ждёт удара, перед ним мерцает ледяной круг.


func _draw() -> void:
	super()
	if not (enemy as FrozenNovice).is_waiting():
		return
	var time := Time.get_ticks_msec() * 0.006
	var center := Vector2(enemy.facing * 12.0, 20.0)
	Glow.draw(self, center, 30.0, Color(0.5, 0.85, 1.0, 0.4 + sin(time) * 0.08))
	for i in 6:
		var spoke := Vector2.from_angle(time * 0.15 + i * TAU / 6.0)
		draw_line(center + spoke * 5.0, center + spoke * 15.0, Color(0.8, 0.96, 1.0, 0.8), 1.0)
		draw_line(center + spoke * 11.0, center + spoke.rotated(0.35) * 14.0, Color(0.7, 0.92, 1.0, 0.6), 1.0)
