class_name Masonry
extends Node2D
## Чтобы камень не висел в воздухе. Столб над проходом превращается в башню
## ворот: крыша сверху, косяки и навес над проёмом. Остальной камень, который
## ни на чём не держится, получает сваи.
## Только картинка, на столкновения не влияет.

const ROOF := preload("res://assets/tilesets/gate_roof.png")
const CAP := 24.0 ## край крыши, середина повторяется
const CELL := 16
const MAX_TOWER := 8 ## клеток в ширину
const MAX_PILE := 14 ## клеток до земли
const PILE_STEP := 4
const LIGHT := Color(0.86, 0.5, 0.26)
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var _solid: Dictionary[Vector2i, Vector2i] = {}
var _width: int ## комната в клетках
var _height: int
var _color: Color
var _theme: int = 0
var _blocks: Array[Rect2i] = [] ## куски камня, не связанные с краями комнаты
var _bottoms: Array[Dictionary] = [] ## столбец -> нижняя клетка


static func create(solid: Dictionary[Vector2i, Vector2i], room_size: Vector2i) -> Masonry:
	var masonry := Masonry.new()
	masonry.name = "Masonry"
	masonry._solid = solid
	masonry._width = room_size.x / CELL
	masonry._height = room_size.y / CELL
	if not solid.is_empty():
		masonry._theme = solid.values()[0].y
		masonry._color = Supports.POST_COLORS[masonry._theme % Supports.POST_COLORS.size()]
	masonry._find_blocks()
	return masonry


## Башни ворот: узкий камень под самым верхом комнаты.
func get_towers() -> Array[Rect2i]:
	return _blocks.filter(func(block: Rect2i) -> bool: return _is_tower(block))


func get_blocks() -> Array[Rect2i]:
	return _blocks


func _is_tower(block: Rect2i) -> bool:
	return block.position.y <= 1 and block.size.x <= MAX_TOWER


func _find_blocks() -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for start in _solid:
		if seen.has(start):
			continue
		var queue: Array[Vector2i] = [start]
		seen[start] = true
		var block := Rect2i(start, Vector2i.ONE)
		var bottoms: Dictionary[int, int] = {}
		var next := 0
		while next < queue.size():
			var cell := queue[next]
			next += 1
			block = block.merge(Rect2i(cell, Vector2i.ONE))
			bottoms[cell.x] = maxi(bottoms.get(cell.x, cell.y), cell.y)
			for side in SIDES:
				var other := cell + side
				if _solid.has(other) and not seen.has(other):
					seen[other] = true
					queue.append(other)
		if block.position.x > 0 and block.end.x < _width and block.end.y < _height:
			_blocks.append(block)
			_bottoms.append(bottoms)


func _draw() -> void:
	for i in _blocks.size():
		if _is_tower(_blocks[i]):
			_draw_tower(_blocks[i])
		else:
			_draw_piles(_blocks[i], _bottoms[i])


## Первый камень под клеткой. -1 — далеко или пропасть.
func _find_ground(cell: Vector2i) -> int:
	for y in range(cell.y + 1, mini(cell.y + MAX_PILE, _height)):
		if _solid.has(Vector2i(cell.x, y)):
			return y
	return -1


func _draw_tower(block: Rect2i) -> void:
	var left := block.position.x * CELL
	var right := block.end.x * CELL
	var bottom := block.end.y * CELL
	for x: int in [left - 8, right - 4]:
		var ground := _find_ground(Vector2i(clampi(x / CELL, block.position.x, block.end.x - 1), block.end.y - 1))
		if ground > 0:
			_draw_jamb(Rect2(x, bottom - 4.0, 12.0, ground * CELL - bottom + 4.0))
	for y in range(block.position.y + 4, block.end.y - 3, 5):
		_draw_window(Vector2((left + right) * 0.5, y * CELL))
	_draw_beam(Rect2(left - 5.0, bottom - 5.0, right - left + 10.0, 6.0))
	_draw_roof(left - 14.0, right + 14.0, bottom - 30.0)
	_draw_roof(left - 20.0, right + 20.0, maxf(block.position.y * CELL - 20.0, 0.0))


## Каменный косяк из той же кладки, что и башня.
func _draw_jamb(rect: Rect2) -> void:
	var stone := (RoomDresser.DETAIL.get_source(0) as TileSetAtlasSource).texture
	draw_rect(rect.grow_individual(1.0, 0.0, 1.0, 0.0), Supports.EDGE)
	draw_texture_rect_region(stone, rect, Rect2(Vector2(20.0, _theme * RoomDresser.ROWS * CELL + 8.0), rect.size))
	draw_rect(Rect2(rect.position, Vector2(1.0, rect.size.y)), Color(1.0, 1.0, 1.0, 0.16))
	draw_rect(Rect2(rect.end - Vector2(2.0, rect.size.y), Vector2(2.0, rect.size.y)), Color(0.0, 0.0, 0.0, 0.3))
	draw_rect(Rect2(rect.position.x - 3.0, rect.end.y - 5.0, rect.size.x + 6.0, 5.0), Supports.EDGE)
	draw_rect(Rect2(rect.position.x - 2.0, rect.end.y - 4.0, rect.size.x + 4.0, 2.0), Supports.CHAIN.darkened(0.25))


## Окошко: по нему видно, что внутри башни кто-то живёт.
func _draw_window(middle: Vector2) -> void:
	draw_rect(Rect2(middle - Vector2(6.0, 9.0), Vector2(12.0, 18.0)), Supports.EDGE)
	draw_rect(Rect2(middle - Vector2(5.0, 8.0), Vector2(10.0, 16.0)), _color)
	draw_rect(Rect2(middle - Vector2(3.0, 6.0), Vector2(6.0, 12.0)), LIGHT)
	draw_rect(Rect2(middle - Vector2(0.5, 6.0), Vector2(1.0, 12.0)), _color.darkened(0.4))
	draw_rect(Rect2(middle - Vector2(3.0, 0.5), Vector2(6.0, 1.0)), _color.darkened(0.4))


func _draw_piles(block: Rect2i, bottoms: Dictionary) -> void:
	var columns: Array = range(block.position.x, block.end.x - 1, PILE_STEP)
	columns.append(block.end.x - 1)
	for x: int in columns:
		if not bottoms.has(x):
			continue
		var ground := _find_ground(Vector2i(x, bottoms[x]))
		var top: int = (bottoms[x] + 1) * CELL
		if ground < 0 or ground * CELL <= top:
			continue
		_draw_beam(Rect2(x * CELL + 4.0, top, 8.0, ground * CELL - top))
		_draw_beam(Rect2(x * CELL - 1.0, top, 18.0, 5.0))


func _draw_beam(rect: Rect2) -> void:
	draw_rect(rect, Supports.EDGE)
	draw_rect(rect.grow(-1.0), _color)
	if rect.size.x > rect.size.y:
		draw_rect(Rect2(rect.position + Vector2.ONE, Vector2(rect.size.x - 2.0, 1.0)), _color.lightened(0.25))
	else:
		draw_rect(Rect2(rect.position + Vector2(1.0, 0.0), Vector2(1.0, rect.size.y)), _color.lightened(0.25))


func _draw_roof(left: float, right: float, top: float) -> void:
	var high := float(ROOF.get_height())
	var middle := ROOF.get_width() - CAP * 2.0
	draw_texture_rect_region(ROOF, Rect2(left, top, CAP, high), Rect2(0.0, 0.0, CAP, high))
	var x := left + CAP
	while x < right - CAP:
		var part := minf(middle, right - CAP - x)
		draw_texture_rect_region(ROOF, Rect2(x, top, part, high), Rect2(CAP, 0.0, part, high))
		x += part
	draw_texture_rect_region(ROOF, Rect2(right - CAP, top, CAP, high), Rect2(CAP + middle, 0.0, CAP, high))
