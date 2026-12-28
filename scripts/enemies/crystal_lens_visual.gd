class_name CrystalLensVisual
extends EnemyVisual
## Рисует прицельную линию и сам луч.


func _draw() -> void:
	super()
	var lens := enemy as CrystalLens
	var runner := lens.runner
	if lens.state != Enemy.State.ATTACK or runner.phase == AttackRunner.Phase.RECOVERY or not runner.is_running():
		return
	var from := Vector2(lens.facing * 8.0, -CrystalLens.BEAM_HEIGHT - position.y)
	var to := Vector2(lens.facing * lens.get_beam_length(), from.y)
	if runner.phase == AttackRunner.Phase.STARTUP:
		var part := runner.get_phase_progress()
		draw_line(from, to, Color(1.0, 0.4, 0.62, 0.15 + part * 0.5), 1.0)
		Glow.draw(self, from, 8.0 + part * 14.0, Color(1.0, 0.5, 0.75, part))
		return
	var fade := 1.0 - runner.get_phase_progress() * 0.5
	draw_line(from, to, Color(0.72, 0.42, 1.0, 0.4 * fade), 11.0)
	draw_line(from, to, Color(0.95, 0.7, 1.0, 0.8 * fade), 6.0)
	draw_line(from, to, Color(1.0, 1.0, 1.0, fade), 2.0)
	Glow.draw(self, to, 24.0, Color(0.9, 0.6, 1.0, fade))
