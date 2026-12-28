class_name PalaceArrow
extends VoiceOrb
## Стрела дворцового лучника: как крик духа, но быстрая и видна по красному следу.


func _draw() -> void:
	var color := Color(0.4, 0.8, 1.0) if is_returned else Color(1.0, 0.3, 0.32)
	Glow.draw(self, Vector2.ZERO, 18.0, Color(color, 0.4))
	draw_line(-_heading * 30.0, -_heading * 10.0, Color(color, 0.35), 1.0)
	draw_line(-_heading * 12.0, _heading * 8.0, Color(0.24, 0.12, 0.18), 2.0)
	draw_line(_heading * 4.0, _heading * 11.0, color, 3.0)
	var side := _heading.orthogonal() * 3.0
	draw_line(-_heading * 13.0 + side, -_heading * 9.0, color, 1.0)
	draw_line(-_heading * 13.0 - side, -_heading * 9.0, color, 1.0)
