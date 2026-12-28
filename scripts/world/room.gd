class_name Room
extends Node2D
## Корень сцены комнаты. Левый верхний угол комнаты всегда в точке (0, 0).
## Объекты комнаты берут прогресс игрока отсюда:  (owner as Room).state

signal exit_triggered(exit_id: StringName)
## Рэй у алтаря в додзё попросил улучшения.
signal upgrades_requested

## Размер комнаты в пикселях — границы камеры.
@export var size: Vector2i = Vector2i(896, 384)

## Заполняет RoomManager до появления комнаты на сцене.
var room_id: StringName
var state: WorldState = WorldState.new()


func _ready() -> void:
	RoomDresser.dress(self)
	for room_exit in get_exits():
		room_exit.triggered.connect(exit_triggered.emit)


## Ключ, под которым находка этого узла хранится в сохранении.
## После выпуска игры такие узлы нельзя переименовывать.
func get_key(node: Node) -> StringName:
	return StringName("%s/%s" % [room_id, node.name])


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


func find_checkpoint() -> Checkpoint:
	for node in find_children("*", "Area2D", true, true):
		if node is Checkpoint:
			return node
	return null


func get_enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	var parent := get_node_or_null(^"Enemies")
	if parent != null:
		for child in parent.get_children():
			if child is Enemy:
				result.append(child)
	return result
