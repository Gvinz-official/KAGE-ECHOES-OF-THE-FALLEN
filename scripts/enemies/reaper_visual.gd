class_name ReaperVisual
extends EnemyVisual


func _pick_animation() -> StringName:
	return &"rest" if (enemy as Reaper).is_working() else super()
