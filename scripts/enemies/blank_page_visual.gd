class_name BlankPageVisual
extends EnemyVisual
## Чистый лист: пока стоит и ходит, видно чужое тело без лица. По нему читают, как он ударит.

const SUFFIXES: Array[String] = ["", "_smith", "_o_rin", "_bard", "_yukari"]


func _physics_process(delta: float) -> void:
	super(delta)
	visible = not (enemy as BlankPage).is_hidden


func _pick_animation() -> StringName:
	var page := enemy as BlankPage
	if page.state == Enemy.State.DEAD:
		return &"death"
	if page.is_roaring:
		return &"roar"
	if page.is_open:
		return &"hurt"
	if page.is_swapping:
		return &"swap"
	var base := super()
	return StringName(base + SUFFIXES[page.form]) if base == &"idle" or base == &"walk" else base


func _draw() -> void:
	super()
	var page := enemy as BlankPage
	if page.is_open: # сколько ещё он беззащитен
		var part := clampf(float(page._stun_left) / BlankPage.OPEN_TICKS, 0.0, 1.0)
		draw_rect(Rect2(-17.0, -24.0, 34.0, 4.0), Color(0.05, 0.05, 0.1, 0.8))
		draw_rect(Rect2(-16.0, -23.0, 32.0 * part, 2.0), Color(1.0, 0.86, 0.5))
