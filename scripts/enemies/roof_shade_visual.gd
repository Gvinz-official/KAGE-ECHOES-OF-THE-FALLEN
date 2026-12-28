class_name RoofShadeVisual
extends EnemyVisual
## Пока Тень висит, рисунок перевёрнут: ступни у карниза, на 40 пикселей выше точки узла.

const HANG_OFFSET := 23.0

var _floor_y: float


func _ready() -> void:
	_floor_y = position.y


func _physics_process(delta: float) -> void:
	super(delta)
	position.y = _floor_y + (HANG_OFFSET if (enemy as RoofShade).is_perched else 0.0)


func _pick_animation() -> StringName:
	return &"hang" if (enemy as RoofShade).is_perched else super()
