class_name HunterKnife
extends VoiceOrb
## Метательный нож Хаяо: летит прямо, отбитый возвращается.


func _draw() -> void:
	var color := Color(0.4, 0.8, 1.0) if is_returned else Color(1.0, 0.78, 0.45)
	Glow.draw(self, Vector2.ZERO, 16.0, Color(color, 0.35))
	draw_line(-_heading * 26.0, -_heading * 6.0, Color(color, 0.35), 1.0)
	draw_line(-_heading * 7.0, _heading * 8.0, Color(0.12, 0.12, 0.18), 4.0)
	draw_line(-_heading * 1.0, _heading * 9.0, Color(0.95, 0.97, 1.0), 2.0)
	draw_line(-_heading * 7.0, -_heading * 2.0, Color(0.7, 0.34, 0.22), 2.0)
