class_name RoomDresser
extends RefCounted
## Украшает комнату при загрузке: камни вместо одинаковых плиток, тень в толще
## стен, траву и мелочи на земле, свет фонарей.
##
## В редакторе комнаты рисуются простыми плитками из tiles.tres, а красота
## добавляется здесь сама. На столкновения это не влияет.
##
## Картинка tiles_detail.png — восемь тем (пепел, додзё, пещера, лес, город, шахты, гора, империя) одна под другой, по 4 ряда:
##   столбцы 0–3   сплошная фактура 4×4;
##   столбцы 4–19  кромки: номер = какие стороны открыты, 3 варианта по рядам;
##   ряд 3         столбцы 4–6 тень, 8–14 мелочи на земле, 15–17 под потолком.

const DETAIL := preload("res://resources/tilesets/tiles_detail.tres")
const LANTERN := preload("res://assets/props/lantern.png")
const STREET_LAMP := preload("res://assets/props/street_lamp.png")
const CRYSTALS := preload("res://assets/props/crystal_cluster.png")
const FURNACE := preload("res://assets/props/furnace.png")
const BRAZIER := preload("res://assets/props/brazier.png")
const TOP := 1
const BOTTOM := 4
const SOLID_COLUMNS := 16 ## дальше в tiles.png идут тонкие платформы
const WOOD_THEME := 1
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func dress(room: Room) -> void:
	var tiles := room.get_node_or_null(^"Tiles") as TileMapLayer
	if tiles != null:
		_dress_tiles(tiles)
	var decor := room.get_node_or_null(^"Decor")
	if decor != null:
		for child in decor.get_children():
			if child is Sprite2D and (child as Sprite2D).texture == LANTERN:
				child.add_child(Glow.create(52.0, Color(1.0, 0.45, 0.22, 0.34)))
			elif child is Sprite2D and (child as Sprite2D).texture == STREET_LAMP:
				var glow := Glow.create(64.0, Color(1.0, 0.42, 0.2, 0.4))
				glow.position = Vector2(0.0, -19.0) # фонарь на верхушке столба
				child.add_child(glow)
			elif child is Sprite2D and (child as Sprite2D).texture == CRYSTALS:
				child.add_child(Glow.create(60.0, Color(0.56, 0.44, 1.0, 0.36)))
			elif child is Sprite2D and (child as Sprite2D).texture == BRAZIER:
				var fire := Glow.create(66.0, Color(1.0, 0.36, 0.26, 0.42))
				fire.position = Vector2(0.0, -12.0)
				child.add_child(fire)
			elif child is Sprite2D and (child as Sprite2D).texture == FURNACE:
				var heat := Glow.create(92.0, Color(1.0, 0.45, 0.2, 0.42))
				heat.position = Vector2(0.0, 22.0)
				child.add_child(heat)


static func _dress_tiles(tiles: TileMapLayer) -> void:
	var solid: Dictionary[Vector2i, Vector2i] = {}
	for cell in tiles.get_used_cells():
		var tile := tiles.get_cell_atlas_coords(cell)
		if tile.x < SOLID_COLUMNS:
			solid[cell] = tile
	var texture := _add_layer(tiles, "Texture")
	var details := _add_layer(tiles, "Details")
	var depths := _measure_depths(solid)
	for cell in solid:
		var mask := solid[cell].x
		var theme := solid[cell].y
		texture.set_cell(cell, 0, Vector2i(posmod(cell.x, 4), theme * 4 + posmod(cell.y, 4)))
		if mask > 0:
			details.set_cell(cell, 0, Vector2i(4 + mask, theme * 4 + _hash(cell) % 3))
		elif depths[cell] >= 2:
			details.set_cell(cell, 0, Vector2i(4 + mini(depths[cell] - 2, 2), theme * 4 + 3))
		if theme != WOOD_THEME:
			_add_small_thing(tiles, details, cell, mask, theme)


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


static func _add_small_thing(tiles: TileMapLayer, details: TileMapLayer, cell: Vector2i, mask: int, theme: int) -> void:
	var roll := _hash(cell + Vector2i(71, 13)) % 100
	if mask & TOP and tiles.get_cell_source_id(cell + Vector2i.UP) == -1:
		# 0–2 обычные, 3–4 реже, 5–6 (клинок, череп, кристалл) совсем редко.
		var kind := roll % 3 if roll < 34 else 3 + roll % 2 if roll < 42 else 5 + roll % 2 if roll < 47 else -1
		if kind >= 0:
			details.set_cell(cell + Vector2i.UP, 0, Vector2i(8 + kind, theme * 4 + 3))
	elif mask & BOTTOM and roll < 26 and tiles.get_cell_source_id(cell + Vector2i.DOWN) == -1:
		details.set_cell(cell + Vector2i.DOWN, 0, Vector2i(15 + roll % 3, theme * 4 + 3))


## Одинаковое «случайное» число для клетки: комната всегда выглядит одинаково.
static func _hash(cell: Vector2i) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (cell.x * cell.y * 83492791)) / 7
