class_name Room
extends Node2D
## Корень сцены комнаты. Левый верхний угол комнаты всегда в точке (0, 0).

signal exit_triggered(exit_id: StringName)

## Размер комнаты в пикселях — границы камеры.
@export var size: Vector2i = Vector2i(896, 384)


func _ready() -> void:
	for room_exit in get_exits():
		room_exit.triggered.connect(exit_triggered.emit)


func get_exits() -> Array[RoomExit]:
	var result: Array[RoomExit] = []
	for child in $Exits.get_children():
		if child is RoomExit:
			result.append(child)
	return result


func find_exit(exit_id: StringName) -> RoomExit:
	for room_exit in get_exits():
		if room_exit.exit_id == exit_id:
			return room_exit
	return null
