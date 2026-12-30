class_name Room
extends Node2D
## Корень сцены комнаты. Левый верхний угол комнаты всегда в точке (0, 0).
## Объекты комнаты берут прогресс игрока отсюда:  (owner as Room).state

## Насколько толст невидимый потолок над комнатой.
const LID := 64.0

signal exit_triggered(exit_id: StringName)
## Рэя поймали: комната начинается заново с того же входа.
signal restart_requested
## Рэй у алтаря в додзё попросил улучшения.
signal upgrades_requested
## Рэй у стойки в додзё хочет сменить оружие.
signal weapons_requested
## Рэй у полки в додзё хочет сменить реликвии.
signal relics_requested
## Рэй у святилища хочет перейти к другому.
signal travel_requested
## Рэй заговорил с человеком.
signal dialogue_requested(dialogue: DialogueData)
## Рэй коснулся осколка памяти или открыл свиток: point — место на полу.
signal memory_requested(memory: MemoryData, point: Vector2)
## Рэй выбрал концовку в Сердце клинков.
signal ending_requested(ending: EndingData, point: Vector2)

## Размер комнаты в пикселях — границы камеры.
@export var size: Vector2i = Vector2i(896, 384)

## Заполняет RoomManager до появления комнаты на сцене.
var room_id: StringName
var state: WorldState = WorldState.new()
var world: WorldGraph


func _ready() -> void:
	RoomDresser.dress(self)
	_add_lid()
	for room_exit in get_exits():
		room_exit.triggered.connect(exit_triggered.emit)


## Невидимый потолок: по стенам нельзя вылезти за верхний край комнаты.
## Над выходами наверх он разорван.
func _add_lid() -> void:
	var lid := StaticBody2D.new()
	lid.name = "Lid"
	lid.collision_mask = 0
	var from := 0.0
	var gaps: Array[Vector2] = []
	for room_exit in get_exits():
		if room_exit.position.y < 0.0:
			gaps.append(Vector2(room_exit.position.x - 64.0, room_exit.position.x + 64.0))
	gaps.sort()
	gaps.append(Vector2(size.x, size.x))
	for gap in gaps:
		if gap.x > from:
			var shape := CollisionShape2D.new()
			var box := RectangleShape2D.new()
			box.size = Vector2(gap.x - from, LID)
			shape.shape = box
			shape.position = Vector2((from + gap.x) * 0.5, -LID * 0.5)
			lid.add_child(shape)
		from = gap.y
	add_child(lid)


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
