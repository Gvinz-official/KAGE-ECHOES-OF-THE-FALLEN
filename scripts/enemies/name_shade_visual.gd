class_name NameShadeVisual
extends EnemyVisual
## Имя над тенью. Незнакомое — клякса: прочесть её нельзя.
const FONT := preload("res://resources/ui/font.tres")


func _physics_process(delta: float) -> void:
	var shade := enemy as NameShade
	if shade.is_bowing:
		_was_dead = true # она уходит сама, а не рассыпается
	super(delta)
	if shade.is_bowing:
		modulate.a = clampf(float(shade._stun_left) / 40.0, 0.0, 1.0)


func _pick_animation() -> StringName:
	return &"bow" if (enemy as NameShade).is_bowing else super()


func _draw() -> void:
	super()
	var shade := enemy as NameShade
	if shade.state == Enemy.State.DEAD and not shade.is_bowing:
		return
	if shade.is_known():
		_text(tr(shade.word), -32.0, Color(1.0, 0.86, 0.6))
		if shade.can_be_called():
			_text(tr("Вверх — назвать имя"), -44.0, Color(1.0, 0.97, 0.9))
	else:
		for i in 3:
			draw_rect(Rect2(-9.0 + i * 7.0, -38.0, 4.0, 4.0), Color(0.1, 0.08, 0.2, 0.9))


func _text(text: String, y: float, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var from := Vector2(-width * 0.5, y).round()
	draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 4, Color(0.03, 0.03, 0.09))
	draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
