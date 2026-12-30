class_name Harpoon
extends VoiceOrb
## Гарпун на верёвке. Его можно срубить, заблокировать или отбить назад.


func _draw() -> void:
	var color := Color(0.4, 0.8, 1.0) if is_returned else Color(1.0, 0.42, 0.34)
	var side := _heading.orthogonal()
	Glow.draw(self, Vector2.ZERO, 20.0, Color(color, 0.4))
	var points := PackedVector2Array()
	for i in 9: # верёвка вьётся следом
		points.append(-_heading * (12.0 + i * 6.0) + side * sin(i * 1.3 + Time.get_ticks_msec() * 0.02) * i * 0.5)
	draw_polyline(points, Color(0.62, 0.52, 0.42, 0.8), 1.0)
	draw_line(-_heading * 13.0, _heading * 7.0, Color(0.36, 0.24, 0.22), 2.0)
	draw_colored_polygon(PackedVector2Array([_heading * 14.0, _heading * 5.0 + side * 4.0, _heading * 7.0, _heading * 5.0 - side * 4.0]), Color(0.86, 0.92, 0.96))
	draw_line(_heading * 5.0, _heading * 13.0, color, 1.0)
