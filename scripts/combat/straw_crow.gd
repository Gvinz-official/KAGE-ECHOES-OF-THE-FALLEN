class_name StrawCrow
extends VoiceOrb
## Ворона из соломы Матери урожая. Летит прямо, её можно срубить или отбить назад.


func _draw() -> void:
	var flap := sin(Time.get_ticks_msec() * 0.03)
	var side := 1.0 if _heading.x >= 0.0 else -1.0
	var ink := Color(0.12, 0.07, 0.13)
	Glow.draw(self, Vector2.ZERO, 22.0, Color(0.4, 0.8, 1.0, 0.5) if is_returned else Color(1.0, 0.4, 0.25, 0.5))
	draw_colored_polygon(PackedVector2Array([Vector2(-9.0 * side, 1.0), Vector2(0.0, -4.0), Vector2(8.0 * side, -1.0), Vector2(0.0, 4.0)]), ink)
	draw_colored_polygon(PackedVector2Array([Vector2(8.0 * side, -2.0), Vector2(13.0 * side, 0.0), Vector2(8.0 * side, 1.0)]), Color(0.86, 0.62, 0.3))
	for x: float in [-3.0, 2.0]: # крылья
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3.0, -1.0), Vector2(x + 4.0, -1.0), Vector2(x - 5.0 * side, -12.0 * flap)]), Color(0.24, 0.14, 0.22))
	draw_rect(Rect2(5.0 * side - 0.5, -2.0, 1.0, 1.0), Color(1.0, 0.35, 0.25))
