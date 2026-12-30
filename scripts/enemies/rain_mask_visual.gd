class_name RainMaskVisual
extends MaskVisual
## Пока Рэй висит над улицей, Маска стоит на колене и держит его.


func _pick_animation() -> StringName:
	var roof := get_tree().get_first_node_in_group(RoofFall.GROUP) as RoofFall
	if roof != null and roof.step in [RoofFall.Step.HOLD, RoofFall.Step.TALK]:
		return &"reach"
	return super()
