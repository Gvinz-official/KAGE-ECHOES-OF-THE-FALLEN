class_name TwinLock
extends Node
## Замок двух голосов: когда все плиты нажаты одновременно, навсегда ставит флаг.
## Дверь с этим флагом (FlagDoor) открывается.

@export var plates: Array[PressurePlate]
@export var flag: StringName

@onready var _room := owner as Room


func _physics_process(_delta: float) -> void:
	if _room.state.has_flag(flag):
		set_physics_process(false)
		return
	for plate in plates:
		if not plate.is_pressed:
			return
	_room.state.set_flag(flag)
	CombatEvents.sound_requested.emit(&"gate", plates[0].global_position)
