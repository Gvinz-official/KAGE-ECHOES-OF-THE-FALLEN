class_name RoomDresser
extends RefCounted
## Украшает комнату при загрузке: камни вместо одинаковых плиток, трава и мелочи
## на земле, опоры (Supports), ворота и сваи (Masonry) и свет (RoomLight).
##
## В редакторе комнаты рисуются простыми плитками из tiles.tres, а красота
## добавляется здесь сама. На столкновения это не влияет.
##
## Картинка tiles_detail.png — десять тем (пепел, додзё, пещера, лес, город, шахты, гора, империя, поля, гавань) одна под другой, по 8 рядов:
##   столбцы 0–7   сплошная фактура 8×8;
##   столбцы 8–23  кромки: номер = какие стороны открыты, 5 вариантов (ряды 0–4);
##   ряд 5         столбцы 8–10 тень, 11–13 трава перед героем;
##   ряды 6–7      столбцы 8–14 мелочи на земле, 15–17 под потолком.

const DETAIL := preload("res://resources/tilesets/tiles_detail.tres")
const LANTERN := preload("res://assets/props/lantern.png")
const STREET_LAMP := preload("res://assets/props/street_lamp.png")
const CRYSTALS := preload("res://assets/props/crystal_cluster.png")
const FURNACE := preload("res://assets/props/furnace.png")
const BRAZIER := preload("res://assets/props/brazier.png")
const GARLAND := preload("res://assets/props/lantern_garland.png")
const CANDLES := preload("res://assets/props/votive_candles.png")
const WARM_HOUSE := preload("res://assets/props/warm_house.png")
const FORGE := preload("res://assets/props/forge.png")
const TOP := 1
const BOTTOM := 4
const ROWS := 8 ## рядов на тему
const EDGE_COLUMN := 8
const FRONT_COLUMN := 11
const SOLID_COLUMNS := 16 ## дальше в tiles.png идут тонкие платформы
const WOOD_THEME := 1
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


## Лампы: насколько светят (клеток), каким цветом и где на картинке огонь.
static var LAMPS: Dictionary[Texture2D, Array] = {
	LANTERN: [8.0, Color(1.0, 0.5, 0.24, 0.34), Vector2.ZERO],
	STREET_LAMP: [9.0, Color(1.0, 0.46, 0.22, 0.36), Vector2(0.0, -19.0)],
	CRYSTALS: [7.0, Color(0.5, 0.42, 1.0, 0.36), Vector2(0.0, 8.0)],
	BRAZIER: [9.0, Color(1.0, 0.4, 0.24, 0.38), Vector2(0.0, -12.0)],
	GARLAND: [9.0, Color(1.0, 0.5, 0.26, 0.3), Vector2(0.0, 2.0)],
	CANDLES: [6.0, Color(1.0, 0.62, 0.3, 0.34), Vector2(0.0, -4.0)],
	WARM_HOUSE: [8.0, Color(1.0, 0.6, 0.32, 0.24), Vector2(0.0, 30.0)],
	FORGE: [11.0, Color(1.0, 0.46, 0.2, 0.42), Vector2(-12.0, 18.0)],
	FURNACE: [12.0, Color(1.0, 0.46, 0.2, 0.42), Vector2(0.0, 22.0)],
}
const SHRINE_LIGHT := Color(0.34, 0.62, 1.0, 0.28)
## Сколько света без ламп: под небом светит луна, под землёй темно.
const OPEN_AMBIENT := 1.0
const CLOSED_AMBIENT := 0.78
const CLOSED: Array[String] = ["cave", "mines", "dojo", "palace", "well"]


static func dress(room: Room) -> void:
	var lamps: Array[RoomLight.Lamp] = []
	var hanging: Array[Rect2] = []
	var spans: Array[Rect2] = []
	var decor := room.get_node_or_null(^"Decor")
	if decor != null:
		for child in decor.get_children():
			var sprite := child as Sprite2D
			if sprite == null or not sprite.visible or not LAMPS.has(sprite.texture):
				continue
			var lamp: Array = LAMPS[sprite.texture]
			var middle := sprite.get_rect().get_center()
			var fire: Vector2 = middle + lamp[2]
			lamps.append(RoomLight.Lamp.new(sprite.position + fire, lamp[1], lamp[0]))
			var glow := Glow.create(26.0, Color(lamp[1], 0.4)) # сам огонь
			glow.position = fire
			glow.z_index = 2
			sprite.add_child(glow)
			if sprite.texture == LANTERN:
				hanging.append(Rect2(sprite.position + sprite.get_rect().position, sprite.get_rect().size))
			elif sprite.texture == GARLAND: # верёвка начинается чуть ниже края картинки
				spans.append(Rect2(sprite.position + sprite.get_rect().position + Vector2(0.0, 3.0), sprite.get_rect().size))
	for node in room.find_children("*", "Area2D", true, true):
		if node is Checkpoint or node is AbilityShrine:
			lamps.append(RoomLight.Lamp.new((node as Node2D).position + Vector2(0.0, -30.0), SHRINE_LIGHT, 7.0))
	for node in room.find_children("*", "StaticBody2D", true, true):
		var hatch := node as FlagDoor
		if hatch != null and hatch.size.x > hatch.size.y: # люк в небе держится на столбах
			spans.append(Rect2(hatch.position - Vector2(hatch.size.x * 0.5 - 2.0, 0.0), hatch.size - Vector2(4.0, 0.0)))
	var tiles := room.get_node_or_null(^"Tiles") as TileMapLayer
	if tiles == null:
		return
	var all: Dictionary[Vector2i, Vector2i] = {}
	var solid: Dictionary[Vector2i, Vector2i] = {}
	for cell in tiles.get_used_cells():
		var kind := tiles.get_cell_atlas_coords(cell)
		if kind.x < 0:
			continue # стёртая клетка: пусто, а не камень
		all[cell] = kind
		if all[cell].x < SOLID_COLUMNS:
			solid[cell] = all[cell]
	_dress_tiles(tiles, solid)
	var supports := Supports.create(all, SOLID_COLUMNS, hanging, spans)
	supports.use_parent_material = decor != null
	(decor if decor != null else room).add_child(supports)
	if decor != null:
		decor.move_child(supports, 0)
	var masonry := Masonry.create(solid, room.size)
	masonry.use_parent_material = true
	room.add_child(masonry)
	room.move_child(masonry, tiles.get_index() + 1) # поверх плиток, но под героем
	var tops: Array[Vector2] = []
	for cell in solid:
		if solid[cell].x & TOP and not all.has(cell + Vector2i.UP):
			tops.append(Vector2(cell.x * 16 + 8, cell.y * 16))
	MoodView.apply(room, tops)
	# На рассвете лампы в шахтах гаснут: людям пора спать.
	if RegionMood.get_region(room) == &"mines" and RegionMood.of(room) == RegionMood.Mood.DAWN:
		lamps = lamps.filter(func(lamp: RoomLight.Lamp) -> bool: return lamp.color == SHRINE_LIGHT)
	room.add_child(RoomLight.create(room.size, _measure_depths(solid), lamps, _get_ambient(room)))


static func _get_ambient(room: Room) -> float:
	if room.has_node(^"Interior"): # помещение со своими стенами
		return CLOSED_AMBIENT
	var background := room.get_node_or_null(^"Background")
	if background == null:
		return OPEN_AMBIENT
	return CLOSED_AMBIENT if background.scene_file_path.get_file().get_basename() in CLOSED else OPEN_AMBIENT


static func _dress_tiles(tiles: TileMapLayer, solid: Dictionary[Vector2i, Vector2i]) -> void:
	var texture := _add_layer(tiles, "Texture")
	var details := _add_layer(tiles, "Details")
	var front := _add_layer(tiles, "Front") # трава перед героем
	front.z_index = 1
	for cell in solid:
		var mask := solid[cell].x
		var row := solid[cell].y * ROWS
		texture.set_cell(cell, 0, Vector2i(posmod(cell.x, 8), row + posmod(cell.y, 8)))
		if mask > 0:
			details.set_cell(cell, 0, Vector2i(EDGE_COLUMN + mask, row + _hash(cell) % 5))
		if solid[cell].y != WOOD_THEME:
			_add_small_thing(tiles, details, cell, mask, row)
			var roll := _hash(cell + Vector2i(29, 47)) % 100
			if mask & TOP and roll < 30 and tiles.get_cell_source_id(cell + Vector2i.UP) == -1:
				front.set_cell(cell + Vector2i.UP, 0, Vector2i(FRONT_COLUMN + roll % 3, row + 5))


static func _add_layer(tiles: TileMapLayer, layer_name: String) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = DETAIL
	layer.collision_enabled = false
	layer.use_parent_material = true # например, серый зал Палача
	tiles.add_child(layer)
	return layer


## Сколько клеток от открытого края: чем глубже, тем темнее.
static func _measure_depths(solid: Dictionary[Vector2i, Vector2i]) -> Dictionary[Vector2i, int]:
	var depths: Dictionary[Vector2i, int] = {}
	var queue: Array[Vector2i] = []
	for cell in solid:
		if solid[cell].x > 0:
			depths[cell] = 0
			queue.append(cell)
	var next := 0
	while next < queue.size():
		var cell := queue[next]
		next += 1
		for side in SIDES:
			var other := cell + side
			if solid.has(other) and not depths.has(other):
				depths[other] = depths[cell] + 1
				queue.append(other)
	for cell in solid:
		if not depths.has(cell):
			depths[cell] = 9
	return depths


static func _add_small_thing(tiles: TileMapLayer, details: TileMapLayer, cell: Vector2i, mask: int, row: int) -> void:
	var roll := _hash(cell + Vector2i(71, 13)) % 100
	var line := row + 6 + _hash(cell + Vector2i(5, 3)) % 2
	if mask & TOP and tiles.get_cell_source_id(cell + Vector2i.UP) == -1:
		# 0–2 обычные, 3–4 реже, 5–6 (клинок, череп, кристалл) совсем редко.
		var kind := roll % 3 if roll < 34 else 3 + roll % 2 if roll < 42 else 5 + roll % 2 if roll < 47 else -1
		if kind >= 0:
			details.set_cell(cell + Vector2i.UP, 0, Vector2i(8 + kind, line))
	elif mask & BOTTOM and roll < 26 and tiles.get_cell_source_id(cell + Vector2i.DOWN) == -1:
		details.set_cell(cell + Vector2i.DOWN, 0, Vector2i(15 + roll % 3, line))


## Одинаковое «случайное» число для клетки: комната всегда выглядит одинаково.
static func _hash(cell: Vector2i) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (cell.x * cell.y * 83492791)) / 7
