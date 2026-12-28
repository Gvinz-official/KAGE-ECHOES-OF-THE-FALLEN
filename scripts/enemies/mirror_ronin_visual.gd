class_name MirrorRoninVisual
extends EnemyVisual
## Над ронином виден знак удара, который он выучил. Знак горит — бейте иначе.

const MARK := Vector2(0.0, -18.0)
const CALM := Color(0.62, 0.86, 1.0)
const READY := Color(1.0, 0.4, 0.45)


func _pick_animation() -> StringName:
	var ronin := enemy as MirrorRonin
	if ronin.is_roaring:
		return &"roar"
	if not ronin.is_awake or ronin.is_broken:
		return &"rest"
	return super()


func _draw() -> void:
	super()
	var ronin := enemy as MirrorRonin
	if ronin.learned == MirrorRonin.Kind.NONE or ronin.state == Enemy.State.DEAD:
		return
	var color := READY if ronin.is_countering() else CALM
	var pulse := 0.7 + sin(Time.get_ticks_msec() * 0.012) * 0.3
	Glow.draw(self, MARK, 26.0, Color(color, 0.5 * pulse))
	draw_circle(MARK, 11.0, Color(0.05, 0.06, 0.14, 0.85))
	draw_arc(MARK, 11.0, 0.0, TAU, 24, color, 1.0)
	match ronin.learned:
		MirrorRonin.Kind.LIGHT: # тонкий клинок
			draw_line(MARK + Vector2(-5, 5), MARK + Vector2(6, -6), Color.WHITE, 1.0)
		MirrorRonin.Kind.HEAVY: # два тяжёлых клинка накрест
			draw_line(MARK + Vector2(-5, 5), MARK + Vector2(6, -6), Color.WHITE, 3.0)
			draw_line(MARK + Vector2(5, 5), MARK + Vector2(-6, -6), Color.WHITE, 3.0)
		MirrorRonin.Kind.AIR: # стрелка вверх
			draw_line(MARK + Vector2(0, 6), MARK + Vector2(0, -6), Color.WHITE, 2.0)
			draw_line(MARK + Vector2(0, -6), MARK + Vector2(-4, -1), Color.WHITE, 2.0)
			draw_line(MARK + Vector2(0, -6), MARK + Vector2(4, -1), Color.WHITE, 2.0)
	if ronin.is_countering():
		draw_arc(Vector2(ronin.facing * 8.0, 18.0), 26.0, -1.2, 1.2, 16, Color(color, 0.8), 2.0)
