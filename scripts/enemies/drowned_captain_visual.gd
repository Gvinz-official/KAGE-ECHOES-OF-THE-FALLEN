class_name DrownedCaptainVisual
extends EnemyVisual
## Капитан звонит в колокол: от него расходятся кольца. Пора бить тяжёлым.


func _pick_animation() -> StringName:
	return &"roar" if (enemy as DrownedCaptain).is_roaring else super()


func _draw() -> void:
	super()
	var captain := enemy as DrownedCaptain
	if not captain.is_ringing():
		return
	var part := captain.runner.get_phase_progress()
	var center := Vector2(captain.facing * 14.0, -20.0)
	Glow.draw(self, center, 26.0 + part * 20.0, Color(0.5, 0.95, 0.9, 0.3 + part * 0.5))
	for i in 3:
		var ring := fposmod(part * 2.0 + i / 3.0, 1.0)
		draw_arc(center, 8.0 + ring * 40.0, 0.0, TAU, 24, Color(0.7, 1.0, 0.95, 0.7 * (1.0 - ring)), 1.0)
