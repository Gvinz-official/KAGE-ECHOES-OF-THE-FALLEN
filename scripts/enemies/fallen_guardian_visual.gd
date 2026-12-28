class_name FallenGuardianVisual
extends EnemyVisual
## Во второй фазе у стража нет щита — берутся анимации с окончанием _2.


func _pick_animation() -> StringName:
	var guardian := enemy as FallenGuardian
	if guardian.is_roaring:
		return &"roar"
	var picked := super()
	if guardian.phase == 1 or picked == &"death":
		return picked
	return StringName(picked + "_2")
