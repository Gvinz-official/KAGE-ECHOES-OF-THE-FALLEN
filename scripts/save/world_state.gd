class_name WorldState
extends RefCounted
## Весь прогресс игрока. Только это попадает в сохранение.
## Описания мира (комнаты, удары, враги) здесь не хранятся.

signal changed
signal shards_changed(amount: int)
signal ability_unlocked(id: StringName)

## Порядок важен: состояние комнаты только растёт.
enum RoomStatus { UNKNOWN, DISCOVERED, VISITED, COMPLETED }

## Какая доля осколков теряется при смерти.
const DEATH_LOSS := 0.5

var shards: int = 0
var checkpoint_room: StringName
var abilities: Array[StringName] = []

## Осколки на месте гибели. Пустая комната — ничего не потеряно.
var drop_room: StringName
var drop_position: Vector2
var drop_amount: int = 0

var _rooms: Dictionary[StringName, RoomStatus] = {}
## Открытые двери, собранные находки, побеждённые уникальные враги.
var _flags: Dictionary[StringName, bool] = {}


func get_room_status(room_id: StringName) -> RoomStatus:
	return _rooms.get(room_id, RoomStatus.UNKNOWN)


## Состояние не понижается: посещённая комната не станет просто замеченной.
func raise_room_status(room_id: StringName, status: RoomStatus) -> void:
	if status > get_room_status(room_id):
		_rooms[room_id] = status
		changed.emit()


func has_flag(flag: StringName) -> bool:
	return _flags.has(flag)


func set_flag(flag: StringName) -> void:
	if not has_flag(flag):
		_flags[flag] = true
		changed.emit()


## Сколько флагов начинается с «комната/» — находки этой комнаты.
func count_room_flags(room_id: StringName) -> int:
	var count := 0
	for flag in _flags:
		if flag.begins_with(room_id + "/"):
			count += 1
	return count


func has_ability(id: StringName) -> bool:
	return id in abilities


func unlock_ability(id: StringName) -> void:
	if not has_ability(id):
		abilities.append(id)
		ability_unlocked.emit(id)
		changed.emit()


func set_checkpoint(room_id: StringName) -> void:
	checkpoint_room = room_id
	changed.emit()


func add_shards(amount: int) -> void:
	shards = maxi(shards + amount, 0)
	shards_changed.emit(shards)
	changed.emit()


## Смерть: половина осколков остаётся на месте гибели.
## Прошлые потерянные осколки, если их не подобрали, пропадают.
func lose_shards_at(room_id: StringName, point: Vector2) -> void:
	drop_amount = ceili(shards * DEATH_LOSS)
	drop_room = room_id if drop_amount > 0 else &""
	drop_position = point
	add_shards(-drop_amount)


func recover_drop() -> void:
	var amount := drop_amount
	drop_amount = 0
	drop_room = &""
	add_shards(amount)


func to_dict() -> Dictionary:
	var rooms := {}
	for id in _rooms:
		rooms[String(id)] = int(_rooms[id])
	return {
		"shards": shards,
		"checkpoint_room": String(checkpoint_room),
		"abilities": abilities.map(func(id: StringName) -> String: return String(id)),
		"rooms": rooms,
		"flags": _flags.keys().map(func(id: StringName) -> String: return String(id)),
		"drop": {"room": String(drop_room), "x": drop_position.x, "y": drop_position.y, "amount": drop_amount},
	}


## Отсутствующие и испорченные поля получают значения новой игры, поэтому
## сохранения старых версий открываются, даже если в игре появились новые поля.
static func from_dict(data: Dictionary) -> WorldState:
	var state := WorldState.new()
	state.shards = maxi(_int(data.get("shards")), 0)
	state.checkpoint_room = _text(data.get("checkpoint_room"))
	for id: Variant in _list(data.get("abilities")):
		if id is String and not StringName(id) in state.abilities:
			state.abilities.append(StringName(id))
	var rooms := _dict(data.get("rooms"))
	for id: Variant in rooms:
		state._rooms[StringName(str(id))] = clampi(_int(rooms[id]), 0, RoomStatus.COMPLETED) as RoomStatus
	for flag: Variant in _list(data.get("flags")):
		if flag is String:
			state._flags[StringName(flag)] = true
	var drop := _dict(data.get("drop"))
	state.drop_amount = maxi(_int(drop.get("amount")), 0)
	state.drop_room = _text(drop.get("room")) if state.drop_amount > 0 else &""
	state.drop_position = Vector2(_int(drop.get("x")), _int(drop.get("y")))
	return state


# JSON не различает целые и дробные, а файл мог быть испорчен — проверяем типы.
static func _int(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


static func _text(value: Variant) -> StringName:
	return StringName(value) if value is String else &""


static func _list(value: Variant) -> Array:
	return value if value is Array else []


static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
