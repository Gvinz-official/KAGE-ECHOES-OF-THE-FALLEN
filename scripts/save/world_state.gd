class_name WorldState
extends RefCounted
## Весь прогресс игрока. Только это попадает в сохранение.
## Описания мира (комнаты, удары, враги) здесь не хранятся.

signal changed
signal shards_changed(amount: int)
signal ability_unlocked(id: StringName)
signal upgrades_changed
## Найдено новое оружие.
signal weapon_found(id: StringName)
## Сменилось оружие в руках или уровень владения.
signal weapon_changed
signal relic_found(id: StringName)
## Рэй надел или снял реликвию.
signal relics_changed

## Порядок важен: состояние комнаты только растёт.
## Новая игра из главного меню начинается с обучения.
const TRAINING := &"training/started"

enum RoomStatus { UNKNOWN, DISCOVERED, VISITED, COMPLETED }

## Какая доля осколков теряется при смерти.
const DEATH_LOSS := 0.5
const FIRST_WEAPON := &"katana"
## Сколько реликвий можно надеть сразу и сколько найти ради ещё одного места.
const RELIC_SLOTS := 2
const RELICS_FOR_SLOT := 5

var shards: int = 0
var checkpoint_room: StringName
## Комнаты святилищ, которых Рэй касался: между ними можно перемещаться.
var shrines: Array[StringName] = []
var abilities: Array[StringName] = []
## id улучшения -> купленный уровень.
var upgrades: Dictionary[StringName, int] = {}

## Найденное оружие и то, что в руках.
var weapons: Array[StringName] = [FIRST_WEAPON]
var weapon: StringName = FIRST_WEAPON
## id оружия -> нанесённый им урон.
var mastery: Dictionary[StringName, int] = {}
## Найденные и надетые реликвии.
var relics: Array[StringName] = []
var worn_relics: Array[StringName] = []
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


func get_upgrade_level(id: StringName) -> int:
	return upgrades.get(id, 0)


## false — не хватает осколков или уровень уже последний.
func buy_upgrade(data: UpgradeData) -> bool:
	var level := get_upgrade_level(data.id)
	if level >= data.costs.size() or shards < data.costs[level]:
		return false
	upgrades[data.id] = level + 1
	add_shards(-data.costs[level])
	upgrades_changed.emit()
	return true


## Новое оружие сразу оказывается в руках.
func unlock_weapon(id: StringName) -> void:
	if not id in weapons:
		weapons.append(id)
		weapon_found.emit(id)
	equip_weapon(id)


func equip_weapon(id: StringName) -> void:
	if id in weapons and id != weapon:
		weapon = id
		weapon_changed.emit()
		changed.emit()


func get_mastery_level(id: StringName) -> int:
	return WeaponData.get_mastery_level(mastery.get(id, 0))


## Файл пишем только на новом уровне: удары слишком часты.
## Остальное попадёт в сохранение вместе с ближайшим другим событием.
func add_mastery(id: StringName, points: int) -> void:
	var before := get_mastery_level(id)
	mastery[id] = mini(mastery.get(id, 0) + points, WeaponData.MASTERY_STEPS[-1])
	if get_mastery_level(id) > before:
		weapon_changed.emit()
		changed.emit()


func get_relic_slots() -> int:
	return RELIC_SLOTS + (1 if relics.size() >= RELICS_FOR_SLOT else 0)


## Если есть свободное место, находка сразу надевается.
func unlock_relic(id: StringName) -> void:
	if id in relics:
		return
	relics.append(id)
	relic_found.emit(id)
	if not toggle_relic(id):
		changed.emit()


## Надеть или снять. false — не найдена или все места заняты.
func toggle_relic(id: StringName) -> bool:
	if id in worn_relics:
		worn_relics.erase(id)
	elif id in relics and worn_relics.size() < get_relic_slots():
		worn_relics.append(id)
	else:
		return false
	relics_changed.emit()
	changed.emit()
	return true


func set_checkpoint(room_id: StringName) -> void:
	checkpoint_room = room_id
	light_shrine(room_id)
	changed.emit()


func light_shrine(room_id: StringName) -> void:
	if not room_id in shrines:
		shrines.append(room_id)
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
	var levels := {}
	for id in upgrades:
		levels[String(id)] = upgrades[id]
	var skills := {}
	for id in mastery:
		skills[String(id)] = mastery[id]
	return {
		"shards": shards,
		"checkpoint_room": String(checkpoint_room),
		"shrines": shrines.map(func(id: StringName) -> String: return String(id)),
		"abilities": abilities.map(func(id: StringName) -> String: return String(id)),
		"upgrades": levels,
		"weapons": weapons.map(func(id: StringName) -> String: return String(id)),
		"weapon": String(weapon),
		"mastery": skills,
		"relics": relics.map(func(id: StringName) -> String: return String(id)),
		"worn_relics": worn_relics.map(func(id: StringName) -> String: return String(id)),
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
	for id: Variant in _list(data.get("shrines")):
		if id is String and not StringName(id) in state.shrines:
			state.shrines.append(StringName(id))
	for id: Variant in _list(data.get("abilities")):
		if id is String and not StringName(id) in state.abilities:
			state.abilities.append(StringName(id))
	var levels := _dict(data.get("upgrades"))
	for id: Variant in levels:
		state.upgrades[StringName(str(id))] = maxi(_int(levels[id]), 0)
	for id: Variant in _list(data.get("weapons")):
		if id is String and not StringName(id) in state.weapons and _is_known(WeaponData.FOLDER, id):
			state.weapons.append(StringName(id))
	var in_hand := _text(data.get("weapon"))
	state.weapon = in_hand if in_hand in state.weapons else FIRST_WEAPON
	var skills := _dict(data.get("mastery"))
	for id: Variant in skills:
		state.mastery[StringName(str(id))] = maxi(_int(skills[id]), 0)
	for id: Variant in _list(data.get("relics")):
		if id is String and not StringName(id) in state.relics and _is_known(RelicData.FOLDER, id):
			state.relics.append(StringName(id))
	for id: Variant in _list(data.get("worn_relics")):
		if id is String and not StringName(id) in state.worn_relics:
			state.toggle_relic(StringName(id))
	var rooms := _dict(data.get("rooms"))
	for id: Variant in rooms:
		state._rooms[StringName(str(id))] = clampi(_int(rooms[id]), 0, RoomStatus.COMPLETED) as RoomStatus
	for flag: Variant in _list(data.get("flags")):
		if flag is String:
			state._flags[StringName(flag)] = true
	# До версии 0.31 тюрьмы не было: кто погасил лампу Дзина, тот его уже спас.
	if state.has_flag(&"quest_smith/lamp") and not state.has_flag(&"quest_smith/left"):
		state._flags[&"quest_smith/cage"] = true
	var drop := _dict(data.get("drop"))
	state.drop_amount = maxi(_int(drop.get("amount")), 0)
	state.drop_room = _text(drop.get("room")) if state.drop_amount > 0 else &""
	state.drop_position = Vector2(_int(drop.get("x")), _int(drop.get("y")))
	return state


# JSON не различает целые и дробные, а файл мог быть испорчен — проверяем типы.
static func _int(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


## Предмета из испорченного файла может не быть в игре.
static func _is_known(folder: String, id: String) -> bool:
	return id.is_valid_identifier() and ResourceLoader.exists(folder + id + ".tres")


static func _text(value: Variant) -> StringName:
	return StringName(value) if value is String else &""


static func _list(value: Variant) -> Array:
	return value if value is Array else []


static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
