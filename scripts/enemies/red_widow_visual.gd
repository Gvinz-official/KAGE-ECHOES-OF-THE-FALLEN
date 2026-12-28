class_name RedWidowVisual
extends EnemyVisual
## Показывает, на чём держится вдова: нить уходит под потолок.


func _pick_animation() -> StringName:
	var widow := enemy as RedWidow
	if widow.is_roaring:
		return &"roar"
	if not widow.is_awake:
		return &"rest"
	if widow.is_aloft:
		return &"hang"
	if widow.is_fallen and widow.state == Enemy.State.STAGGER:
		return &"fallen"
	return super()


func _draw() -> void:
	super()
	if (enemy as RedWidow).is_aloft:
		for x: float in [-10.0, 10.0]:
			draw_line(Vector2(x, -20.0), Vector2(x * 0.4, -260.0), Color(0.9, 0.16, 0.26, 0.7), 1.0)
