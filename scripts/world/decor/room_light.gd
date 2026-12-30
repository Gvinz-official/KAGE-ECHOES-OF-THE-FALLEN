class_name RoomLight
extends Sprite2D
## Освещение комнаты. Считается один раз при загрузке: по точке на клетку,
## а видеокарта сглаживает переходы. На экране это одна картинка поверх
## комнаты, поэтому для телефона намного дешевле настоящих источников света.
##
## Свет расходится от ламп по воздуху и огибает стены, внутрь камня почти не
## проходит. Чем глубже в стене, тем темнее.

const MATERIAL := preload("res://resources/world/room_light.tres")
const CELL := 16
## Рамка вокруг комнаты: без неё край картинки мылился бы внутрь.
const PAD := 1
const STONE_COST := 2.6
## Яркость камня по глубине от открытого края.
const DEPTH: Array[float] = [1.0, 0.84, 0.6, 0.4, 0.26, 0.16, 0.1]
const STEPS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT,
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]


## Источник света: где, цвет и на сколько клеток достаёт.
class Lamp:
	var point: Vector2
	var color: Color
	var reach: float

	func _init(at: Vector2, tint: Color, cells: float) -> void:
		point = at
		color = tint
		reach = cells


var _size: Vector2i
var _depths: Dictionary[Vector2i, int]


## ambient — сколько света в воздухе без ламп: 1 под открытым небом.
static func create(size: Vector2i, depths: Dictionary[Vector2i, int], lamps: Array[Lamp], ambient: float) -> RoomLight:
	var light := RoomLight.new()
	light.name = "Light"
	light._size = Vector2i(ceili(size.x / float(CELL)), ceili(size.y / float(CELL)))
	light._depths = depths
	light.centered = false
	light.position = Vector2(-PAD * CELL, -PAD * CELL)
	light.scale = Vector2(CELL, CELL)
	light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	light.z_index = 1 # поверх Рэя и врагов: лампы освещают и их
	light.material = MATERIAL
	light.texture = ImageTexture.create_from_image(light._bake(lamps, ambient))
	return light


func _bake(lamps: Array[Lamp], ambient: float) -> Image:
	var lit: Dictionary[Vector2i, Color] = {}
	for lamp in lamps:
		_spread(lamp, lit)
	var image := Image.create(_size.x + PAD * 2, _size.y + PAD * 2, false, Image.FORMAT_RGBA8)
	for y in range(-PAD, _size.y + PAD):
		for x in range(-PAD, _size.x + PAD):
			var cell := Vector2i(x, y).clamp(Vector2i.ZERO, _size - Vector2i.ONE)
			var glow: Color = lit.get(cell, Color(0, 0, 0, 0))
			var depth: int = _depths.get(cell, -1)
			var base := ambient if depth < 0 else ambient * DEPTH[mini(depth, DEPTH.size() - 1)]
			var bright := minf(base + glow.a, 1.0)
			# rgb прибавляется к картинке, alpha её затемняет.
			image.set_pixel(x + PAD, y + PAD, Color(glow.r, glow.g, glow.b, 1.0 - bright))
	return image


func _spread(lamp: Lamp, lit: Dictionary[Vector2i, Color]) -> void:
	# Огонь редко стоит ровно в середине клетки. Начинаем с четырёх ближайших
	# клеток и настоящего расстояния до них, иначе пятно света съедет вбок.
	var place := lamp.point / CELL - Vector2(0.5, 0.5)
	var corner := Vector2i(place.floor())
	var far: Dictionary[Vector2i, float] = {}
	var queue: Array[Vector2i] = []
	for shift: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		var cell := corner + shift
		far[cell] = place.distance_to(cell) + (STONE_COST if _depths.has(cell) else 0.0)
		queue.append(cell)
	var next := 0
	while next < queue.size():
		var cell := queue[next]
		next += 1
		for step in STEPS:
			var other := cell + step
			var way := far[cell] + (1.0 if step.x == 0 or step.y == 0 else 1.42)
			if _depths.has(other):
				way += STONE_COST
			if way < lamp.reach and way < far.get(other, INF):
				far[other] = way
				queue.append(other)
	for cell in far:
		var power := 1.0 - far[cell] / lamp.reach
		power *= power
		var old: Color = lit.get(cell, Color(0, 0, 0, 0))
		var tint := lamp.color * (power * lamp.color.a)
		lit[cell] = Color(old.r + tint.r, old.g + tint.g, old.b + tint.b, old.a + power * 0.75)
