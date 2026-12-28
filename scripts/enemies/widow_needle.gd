class_name WidowNeedle
extends VoiceOrb
## Игла Красной вдовы: ведёт себя как крик духа, но летит быстрее.


func _draw() -> void:
	var color := Color(0.4, 0.8, 1.0) if is_returned else Color(1.0, 0.24, 0.32)
	Glow.draw(self, Vector2.ZERO, 20.0, Color(color, 0.45))
	draw_line(-_heading * 34.0, -_heading * 8.0, Color(color, 0.5), 1.0) # нить за иглой
	draw_line(-_heading * 9.0, _heading * 9.0, color, 3.0)
	draw_line(-_heading * 7.0, _heading * 10.0, Color(1.0, 0.94, 0.86), 1.0)
