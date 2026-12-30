class_name HayaoVisual
extends EnemyVisual
## Хаяо теряет меч: клинок крутится в воздухе и втыкается в доски.
const SWORD_TIME := 1.1

var _sword_time: float = -1.0
var _sword_side: int = 1


func _pick_animation() -> StringName:
	var hunter := enemy as Hayao
	if hunter.is_kneeling:
		return &"kneel"
	if hunter.is_disarmed_now():
		return &"disarm"
	if hunter.is_armed() or enemy.state != Enemy.State.CHASE:
		return super()
	return &"walk_short" if absf(enemy.velocity.x) > 8.0 else &"idle_short"


func _process(delta: float) -> void:
	var hunter := enemy as Hayao
	if hunter.is_disarmed_now() and _sword_time < 0.0:
		_sword_time = 0.0
		_sword_side = -enemy.facing
	elif _sword_time >= 0.0:
		_sword_time += delta


func _draw() -> void:
	super()
	if _sword_time < 0.0 or _sword_time > 6.0:
		return
	var part := minf(_sword_time / SWORD_TIME, 1.0)
	var ground := sprite_frames.get_frame_texture(animation, 0).get_size().y * 0.5
	var at := Vector2(part * 70.0 * _sword_side * (-1.0 if flip_h else 1.0) * (-1.0 if flip_h else 1.0), ground - 30.0 - sin(part * PI) * 70.0 + part * 16.0)
	var angle := part * TAU * 2.5 + PI * 0.5
	var way := Vector2.from_angle(angle) * 13.0
	var alpha := clampf(6.0 - _sword_time, 0.0, 1.0)
	draw_line(at - way, at + way, Color(0.1, 0.1, 0.16, alpha), 4.0)
	draw_line(at - way * 0.4, at + way, Color(0.92, 0.96, 1.0, alpha), 2.0)
	draw_line(at - way, at - way * 0.4, Color(0.62, 0.3, 0.2, alpha), 3.0)
