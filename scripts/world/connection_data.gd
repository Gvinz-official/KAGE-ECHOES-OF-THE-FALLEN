class_name ConnectionData
extends Resource
## Двусторонний проход: выход A одной комнаты <-> выход B другой.

@export var room_a: StringName
@export var exit_a: StringName
@export var room_b: StringName
@export var exit_b: StringName

@export_group("Требования")
## Флаг, без которого проход закрыт (дверь, люк). Пусто — открыт.
## Сам проход закрывает объект в комнате, здесь — то, что знает о нём карта.
@export var required_flag: StringName


func is_open(state: WorldState) -> bool:
	return required_flag.is_empty() or state.has_flag(required_flag)


func get_other(room_id: StringName) -> StringName:
	return room_b if room_id == room_a else room_a
