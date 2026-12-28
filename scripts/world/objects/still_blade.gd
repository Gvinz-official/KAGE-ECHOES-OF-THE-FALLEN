class_name StillBlade
extends MemoryStone
## Катана в додзё после настоящего финала. До него здесь ничего нет.

const BLADE := preload("res://assets/objects/still_blade.png")

@export var flag: StringName


func _ready() -> void:
	super()
	visible = (owner as Room).state.has_flag(flag)


func _draw() -> void:
	draw_texture(BLADE, Vector2(-24.0, -32.0))
