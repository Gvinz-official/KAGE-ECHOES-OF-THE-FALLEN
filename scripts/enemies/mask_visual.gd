class_name MaskVisual
extends ExecutionerVisual
## Маска слушает, опустив клинок, а потом исчезает в пепле.


func _pick_animation() -> StringName:
	return &"rest" if (enemy as MaskDuelist).is_listening else super()


func _physics_process(delta: float) -> void:
	super(delta)
	var duelist := enemy as MaskDuelist
	if duelist.is_leaving:
		modulate.a = clampf(float(duelist._pause_left) / MaskDuelist.LEAVE_TICKS, 0.0, 1.0)
