class_name FestivalHostVisual
extends EnemyVisual
## Маска видна, пока он стоит и ходит: по ней читают следующий приём.

const SUFFIXES: Array[String] = ["", "_anger", "_sorrow", "_empty"]


func _pick_animation() -> StringName:
	var host := enemy as FestivalHost
	if host.is_roaring:
		return &"roar"
	var base := super()
	if base == &"idle" or base == &"walk":
		return StringName(base + SUFFIXES[host.mask])
	return base
