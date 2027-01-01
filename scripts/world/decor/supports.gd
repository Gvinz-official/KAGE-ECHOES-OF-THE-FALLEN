class_name Supports
extends Node2D
## Опоры: чтобы ничего не парило в воздухе. Фонарю — цепь к потолку или столб,
## тонкому помосту — столбы вниз, цепи вверх или подкосы у стены.
## Только картинка, на столкновения не влияет.

const CELL := 16
const MAX_CHAIN := 14 ## клеток
const POST_COLORS: Array[Color] = [Color(0.27, 0.19, 0.2), Color(0.34, 0.2, 0.15), Color(0.21, 0.2, 0.29), Color(0.2, 0.26, 0.2),
	Color(0.3, 0.16, 0.18), Color(0.27, 0.2, 0.2), Color(0.26, 0.22, 0.25), Color(0.29, 0.17, 0.16), Color(0.33, 0.23, 0.19), Color(0.2, 0.24, 0.29),
	Color(0.3, 0.22, 0.21), Color(0.46, 0.32, 0.26), Color(0.5, 0.35, 0.24), Color(0.6, 0.26, 0.28), Color(0.44, 0.36, 0.46)]
const EDGE := Color(0.07, 0.05, 0.09)
const CHAIN := Color(0.36, 0.35, 0.45)

## Все плитки комнаты: клетка -> координаты в тайлсете.
var _tiles: Dictionary[Vector2i, Vector2i] = {}
var _solid_columns: int
var _lamps: Array[Rect2] = [] ## занятое картинкой место
var _spans: Array[Rect2] = [] ## гирлянды и люки: держатся за оба верхних угла
var _theme: int = 0


static func create(tiles: Dictionary[Vector2i, Vector2i], solid_columns: int, lamps: Array[Rect2], spans: Array[Rect2] = []) -> Supports:
	var supports := Supports.new()
	supports.name = "Supports"
	supports._tiles = tiles
	supports._solid_columns = solid_columns
	supports._lamps = lamps
	supports._spans = spans
	if not tiles.is_empty():
		supports._theme = tiles.values()[0].y
	return supports


func _is_solid(cell: Vector2i) -> bool:
	return _tiles.has(cell) and _tiles[cell].x < _solid_columns


## Первая плитка вверх или вниз от клетки, саму её не считая. null — пусто.
func _find(cell: Vector2i, step: int, limit: int) -> Variant:
	for i in range(1, limit + 1):
		if _tiles.has(cell + Vector2i(0, step * i)):
			return cell.y + step * i
	return null


func _draw() -> void:
	for lamp in _lamps:
		_hold_lamp(lamp)
	for span in _spans:
		_hold_end(span.position)
		_hold_end(Vector2(span.end.x, span.position.y))
	for cell in _tiles:
		if not _is_solid(cell) and (not _tiles.has(cell + Vector2i.LEFT) or _is_solid(cell + Vector2i.LEFT)):
			_hold_ledge(cell)


func _hold_lamp(lamp: Rect2) -> void:
	var x := roundf(lamp.get_center().x)
	var cell := Vector2i(floori(x / CELL), roundi(lamp.position.y / CELL))
	if _tiles.has(cell):
		return
	var above: Variant = _find(cell, -1, MAX_CHAIN)
	if above != null:
		_draw_chain(x, (above + 1) * CELL if _is_solid(Vector2i(cell.x, above)) else above * CELL + 6, lamp.position.y + 1.0)
		return
	var below: Variant = _find(cell, 1, 60)
	if below != null: # под открытым небом фонарь висит на столбе
		var side := x + 9.0
		_draw_post(side, lamp.position.y - 5.0, below * CELL)
		draw_rect(Rect2(x - 2.0, lamp.position.y - 4.0, 14.0, 3.0), EDGE)
		draw_rect(Rect2(x - 1.0, lamp.position.y - 4.0, 12.0, 1.0), _get_color().lightened(0.25))


## Конец гирлянды или люка: цепь к потолку, если он близко, иначе столб.
func _hold_end(point: Vector2) -> void:
	var cell := Vector2i((point / CELL).floor())
	if _tiles.has(cell) or _is_solid(cell + Vector2i.LEFT) or _is_solid(cell + Vector2i.RIGHT):
		return
	var above: Variant = _find(cell, -1, MAX_CHAIN)
	if above != null and _is_solid(Vector2i(cell.x, above)):
		_draw_chain(point.x, (above + 1) * CELL, point.y)
		return
	var below: Variant = _find(cell, 1, 60)
	if below != null:
		_draw_post(point.x, point.y - 3.0, below * CELL)


func _hold_ledge(cell: Vector2i) -> void:
	var last := cell
	while _tiles.has(last + Vector2i.RIGHT) and not _is_solid(last + Vector2i.RIGHT):
		last.x += 1
	var top := cell.y * CELL + 6.0
	var is_held := false
	if _is_solid(cell + Vector2i.LEFT):
		_draw_brace(cell.x * CELL, top, 1.0)
		is_held = true
	if _is_solid(last + Vector2i.RIGHT):
		_draw_brace((last.x + 1) * CELL, top, -1.0)
		is_held = true
	if is_held or cell.x == 0:
		return
	var ends: Array[Vector2i] = [cell, last]
	for i in 2:
		var x := cell.x * CELL + 4.0 if i == 0 else (last.x + 1) * CELL - 4.0
		var above: Variant = _find(ends[i], -1, 60)
		var below: Variant = _find(ends[i], 1, 60)
		if above != null and _is_solid(Vector2i(ends[i].x, above)) and (below == null or cell.y - above < below - cell.y):
			_draw_chain(x, (above + 1) * CELL, cell.y * CELL + 1.0)
		elif below != null:
			_draw_post(x, top, below * CELL)
			var arm := -1.0 if i == 1 else 1.0
			_draw_slope(Vector2(x, top + 12.0), Vector2(x + arm * 11.0, top))


func _get_color() -> Color:
	return POST_COLORS[_theme % POST_COLORS.size()]


func _draw_post(x: float, top: float, bottom: float) -> void:
	draw_rect(Rect2(x - 2.0, top, 5.0, bottom - top), EDGE)
	draw_rect(Rect2(x - 1.0, top, 3.0, bottom - top), _get_color())
	draw_rect(Rect2(x - 1.0, top, 1.0, bottom - top), _get_color().lightened(0.2))
	draw_rect(Rect2(x - 4.0, bottom - 4.0, 9.0, 4.0), EDGE) # камень под столбом
	draw_rect(Rect2(x - 3.0, bottom - 4.0, 7.0, 2.0), CHAIN.darkened(0.25))


func _draw_chain(x: float, top: float, bottom: float) -> void:
	draw_rect(Rect2(x - 1.0, top, 3.0, bottom - top), EDGE)
	var y := top
	while y < bottom:
		draw_rect(Rect2(x, y, 1.0, minf(3.0, bottom - y)), CHAIN)
		y += 5.0


func _draw_brace(x: float, top: float, side: float) -> void:
	_draw_slope(Vector2(x, top + 14.0), Vector2(x + side * 14.0, top))


## Наклонный брус из квадратиков: ровная линия была бы размыта.
func _draw_slope(from: Vector2, to: Vector2) -> void:
	var steps := int(absf(to.y - from.y))
	for i in steps:
		var point := from.lerp(to, float(i) / steps).round()
		draw_rect(Rect2(point - Vector2(2.0, 1.0), Vector2(5.0, 3.0)), EDGE)
	for i in steps:
		var point := from.lerp(to, float(i) / steps).round()
		draw_rect(Rect2(point - Vector2(1.0, 0.0), Vector2(3.0, 1.0)), _get_color().lightened(0.1))
