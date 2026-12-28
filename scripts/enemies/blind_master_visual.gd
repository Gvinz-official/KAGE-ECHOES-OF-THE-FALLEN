class_name BlindMasterVisual
extends EnemyVisual
## Показывает, что мастер услышал: от места звука расходятся круги.

const RIPPLE_TICKS := 34.0


func _pick_animation() -> StringName:
	var master := enemy as BlindMaster
	if master.is_roaring:
		return &"roar"
	if not master.is_awake:
		return &"rest"
	return super()


func _draw() -> void:
	super()
	var master := enemy as BlindMaster
	if not master.is_awake or master.state == Enemy.State.DEAD:
		return
	if master.silence < RIPPLE_TICKS:
		var part := master.silence / RIPPLE_TICKS
		var color := Color(0.4, 0.75, 1.0) if master.heard_echo else Color(1.0, 0.85, 0.6)
		var point := master.heard + Vector2(0.0, -16.0) - global_position
		for i in 2:
			draw_arc(point, 8.0 + part * 26.0 - i * 7.0, 0.0, TAU, 24, Color(color, (1.0 - part) * (0.6 - i * 0.25)), 1.0)
	if master.runner.is_running() and master.runner.attack == master.tap \
			and master.runner.phase != AttackRunner.Phase.STARTUP:
		var wave := (master.runner.phase_tick + 1) * 16.0
		draw_arc(Vector2(0.0, 30.0), wave, PI, TAU, 40, Color(0.8, 0.7, 1.0, clampf(1.0 - wave / 340.0, 0.0, 0.8)), 2.0)
