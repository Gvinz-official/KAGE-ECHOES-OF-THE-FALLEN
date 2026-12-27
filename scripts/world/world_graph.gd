class_name WorldGraph
extends Resource
## Весь мир как данные: комнаты и связи. Из этого же позже строится карта.

@export var start_room: StringName
@export var rooms: Array[RoomData]
@export var connections: Array[ConnectionData]


func get_room(id: StringName) -> RoomData:
	for room in rooms:
		if room.id == id:
			return room
	return null


## Куда ведёт выход: [id комнаты, id выхода] или пустой массив, если никуда.
func get_destination(room_id: StringName, exit_id: StringName) -> Array[StringName]:
	for link in connections:
		if link.room_a == room_id and link.exit_a == exit_id:
			return [link.room_b, link.exit_b]
		if link.room_b == room_id and link.exit_b == exit_id:
			return [link.room_a, link.exit_a]
	return []
