class_name ScribeVisual
extends EnemyVisual
func _pick_animation() -> StringName:
	var boss := enemy as ScribeBoss
	if boss.is_kneeling:
		return &"kneel"
	return &"roar" if boss.is_roaring else super()
