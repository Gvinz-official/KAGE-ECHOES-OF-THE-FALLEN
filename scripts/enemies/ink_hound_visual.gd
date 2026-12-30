class_name InkHoundVisual
extends EnemyVisual
## Пёс воет — от него бежит тушь, пора бить тяжёлым. В нырке по полу ползёт лужа.


func _pick_animation() -> StringName:
	var hound := enemy as InkHound
	if hound.is_roaring:
		return &"roar"
	return &"run" if enemy.state == Enemy.State.CHASE and absf(enemy.velocity.x) > 100.0 else super()


func _draw() -> void:
	super()
	var hound := enemy as InkHound
	var foot := Vector2(0.0, sprite_frames.get_frame_texture(animation, 0).get_size().y * 0.5)
	if hound.is_howling():
		var part := hound.runner.get_phase_progress()
		for i in 3:
			var ring := fposmod(part * 2.0 + i / 3.0, 1.0)
			draw_arc(foot + Vector2(hound.facing * 38.0, -70.0), 8.0 + ring * 46.0, 0.0, TAU, 24, Color(0.7, 0.68, 1.0, 0.75 * (1.0 - ring)), 2.0)
	elif hound.is_in_puddle():
		var is_ready := hound.runner.attack == hound.erupt
		var width := 34.0 + sin(Time.get_ticks_msec() * 0.02) * 4.0 + (hound.runner.get_phase_progress() * 14.0 if is_ready else 0.0)
		draw_rect(Rect2(foot + Vector2(-width, -4.0), Vector2(width * 2.0, 4.0)), Color(0.05, 0.04, 0.12))
		draw_rect(Rect2(foot + Vector2(-width, -5.0), Vector2(width * 2.0, 1.0)), Color(0.75, 0.72, 1.0) if not is_ready else Color(1.0, 0.35, 0.4))
