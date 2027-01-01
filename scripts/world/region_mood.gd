class_name RegionMood
extends RefCounted
## Третья часть: после Тысячи чернила заливают пять старых регионов, а когда
## Рэй их отбивает, там наступает рассвет. Отдельного сохранения нет — только флаги.

enum Mood { OLD, FLOODED, DAWN }

## Чернила хлынули, когда закончилась вторая часть.
const STARTS := &"part_two/done"
## Все пять мест отбиты.
const CLEAR := &"dawn/clear"
const TIDES: Dictionary[StringName, StringName] = {
	&"ash_village": &"tide/village", &"forest": &"tide/forest", &"city": &"tide/city",
	&"mines": &"tide/mines", &"mountain": &"tide/mountain"}


static func read(state: WorldState, region_id: StringName) -> Mood:
	if not TIDES.has(region_id) or not state.has_flag(STARTS):
		return Mood.OLD
	return Mood.DAWN if state.has_flag(TIDES[region_id]) else Mood.FLOODED


static func get_region(room: Room) -> StringName:
	if room.world == null: # главы на двоих и проверки
		return &""
	var data := room.world.get_room(room.room_id)
	return data.region_id if data != null else &""


static func of(room: Room) -> Mood:
	return read(room.state, get_region(room))


static func is_all_clear(state: WorldState) -> bool:
	return TIDES.values().all(state.has_flag)
