class_name ScarecrowVisual
extends EnemyVisual
## Пока пугало ждёт, его не отличить от настоящего, разве что по наклону головы.


func _pick_animation() -> StringName:
	return &"rest" if (enemy as Scarecrow).is_still else super()
