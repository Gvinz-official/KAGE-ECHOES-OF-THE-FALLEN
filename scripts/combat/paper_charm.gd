class_name PaperCharm
extends VoiceOrb
## Бумажный оберег О-Сэй: лист с именем, летит прямо. Отбитый возвращается.


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.012
	var tint := Color(0.4, 0.8, 1.0) if is_returned else Color(1.0, 0.86, 0.6)
	Glow.draw(self, Vector2.ZERO, 18.0, Color(tint, 0.4))
	var way := _heading
	var side := way.orthogonal() * (2.6 + sin(time) * 1.6)
	draw_colored_polygon(PackedVector2Array([-way * 8.0 - side, way * 8.0 - side, way * 8.0 + side, -way * 8.0 + side]), Color(0.99, 0.97, 0.9))
	draw_line(-way * 5.0, way * 5.0, Color(0.78, 0.18, 0.2), 2.0)
	draw_line(-way * 20.0, -way * 10.0, Color(tint, 0.4), 1.0)
