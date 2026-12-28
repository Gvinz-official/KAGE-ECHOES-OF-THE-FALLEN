class_name ExecutionerVisual
extends EnemyVisual
## Красная точка над Палачом — он записывает серию для Эхо. Щит — парирует.

const MARK := Vector2(0.0, -16.0)
const RECORD := Color(1.0, 0.25, 0.25)
const GUARD := Color(1.0, 0.86, 0.82)


func _ready() -> void:
	_was_dead = true # Палач не рассыпается пеплом


func _pick_animation() -> StringName:
	var boss := enemy as Executioner
	if boss.is_roaring:
		return &"roar"
	if boss.state == Enemy.State.DEAD or boss.is_broken:
		return &"rest"
	return super()


func _draw() -> void:
	super()
	var boss := enemy as Executioner
	if boss.is_guarding():
		var middle := 0.0 if boss.facing > 0 else PI
		draw_arc(Vector2(boss.facing * 8.0, 18.0), 26.0, middle - 1.2, middle + 1.2, 16, GUARD, 2.0)
	elif boss.is_recording():
		var pulse := 0.6 + sin(Time.get_ticks_msec() * 0.015) * 0.4
		Glow.draw(self, MARK, 20.0, Color(RECORD, 0.6 * pulse))
		draw_circle(MARK, 4.0, Color(RECORD, 0.5 + 0.5 * pulse))
