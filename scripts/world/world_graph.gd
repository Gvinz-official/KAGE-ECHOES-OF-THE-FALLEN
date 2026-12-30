class_name WorldGraph
extends Resource
## Весь мир как данные: комнаты и связи. Из этого же позже строится карта.

@export var start_room: StringName
## Учебная комната: с неё начинается новая игра, если игрок не ушёл дальше.
@export var intro_room: StringName
@export var regions: Array[RegionData]
@export var rooms: Array[RoomData]
@export var connections: Array[ConnectionData]
## В порядке истории.
@export var memories: Array[MemoryData]


func get_room(id: StringName) -> RoomData:
	for room in rooms:
		if room.id == id:
			return room
	return null


func get_region(id: StringName) -> RegionData:
	for region in regions:
		if region.id == id:
			return region
	return null


func get_links(room_id: StringName) -> Array[ConnectionData]:
	return connections.filter(func(link: ConnectionData) -> bool:
		return link.room_a == room_id or link.room_b == room_id)


## Доля исследованного от 0 до 1: посещённые комнаты и найденные находки.
func get_exploration(state: WorldState) -> float:
	var total := 0
	var found := 0
	for room in rooms:
		total += 1 + room.secret_count
		if state.get_room_status(room.id) >= WorldState.RoomStatus.VISITED:
			found += 1
		found += mini(state.count_room_flags(room.id), room.secret_count)
	return float(found) / total


func count_memories(state: WorldState) -> int:
	return memories.filter(func(memory: MemoryData) -> bool: return state.has_flag(memory.flag)).size()


func has_all_memories(state: WorldState) -> bool:
	return count_memories(state) == memories.size()


## Куда ведёт выход: [id комнаты, id выхода] или пустой массив, если никуда.
func get_destination(room_id: StringName, exit_id: StringName) -> Array[StringName]:
	for link in connections:
		if link.room_a == room_id and link.exit_a == exit_id:
			return [link.room_b, link.exit_b]
		if link.room_b == room_id and link.exit_b == exit_id:
			return [link.room_a, link.exit_a]
	return []
