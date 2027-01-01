class_name MapView
extends Control
## Рисует карту из WorldGraph и WorldState. Картинки карты не существует:
## новая комната появится здесь сама, как только её добавят в граф мира.

const CELL := 14.0 ## размер клетки карты при масштабе 1
const MIN_ZOOM := 0.6
const MAX_ZOOM := 3.0
const INK := Color(0.72, 0.8, 1.0)

var world: WorldGraph
var state: WorldState
var current_room: StringName
## Положение Рэя внутри комнаты, доли от 0 до 1.
var player_part: Vector2
## Выбор пути между святилищами: куда идём. Пусто — обычная карта.
var destination: StringName

var zoom: float = 1.1
## Точка карты (в клетках), которая сейчас в центре экрана.
var center: Vector2


func center_on_player() -> void:
	center = get_player_point()
	queue_redraw()


func get_player_point() -> Vector2:
	var rect := Rect2(world.get_room(current_room).map_rect)
	return rect.position + rect.size * player_part


## Сдвиг в пикселях экрана.
func pan(offset: Vector2) -> void:
	center -= offset / (CELL * zoom)
	var bounds := _get_known_bounds()
	center = center.clamp(bounds.position, bounds.end)
	queue_redraw()


## Масштаб вокруг точки экрана: она остаётся под пальцем.
func zoom_at(factor: float, point: Vector2) -> void:
	var before := _to_map(point)
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	center += before - _to_map(point)
	pan(Vector2.ZERO)


func center_on_room(room_id: StringName) -> void:
	center = _get_center(room_id)
	queue_redraw()


## Комната под точкой экрана или пусто.
func find_room_at(point: Vector2) -> StringName:
	for data in world.rooms:
		if is_room_visible(data.id) and Rect2(data.map_rect).has_point(_to_map(point)):
			return data.id
	return &""


func is_room_visible(room_id: StringName) -> bool:
	return state.get_room_status(room_id) >= WorldState.RoomStatus.VISITED


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw() # метка Рэя мигает


func _to_screen(point: Vector2) -> Vector2:
	return (size * 0.5 + (point - center) * CELL * zoom).round()


func _to_map(point: Vector2) -> Vector2:
	return center + (point - size * 0.5) / (CELL * zoom)


func _get_known_bounds() -> Rect2:
	var bounds := Rect2(world.get_room(current_room).map_rect)
	for data in world.rooms:
		if is_room_visible(data.id):
			bounds = bounds.merge(Rect2(data.map_rect))
	return bounds


func _draw() -> void:
	if state == null:
		return
	for link in world.connections:
		_draw_link(link)
	for data in world.rooms:
		if is_room_visible(data.id):
			_draw_room(data)
	if state.drop_amount > 0 and is_room_visible(state.drop_room):
		_draw_diamond(_get_center(state.drop_room) + Vector2(0.0, 0.9), 5.0, Color(0.55, 0.85, 1.0))
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.006)
	var here := _to_screen(get_player_point())
	draw_circle(here, 7.0, Color(1.0, 1.0, 1.0, 0.2 * pulse))
	draw_circle(here, 3.0, Color(1.0, 1.0, 1.0, 0.5 + 0.5 * pulse))


func _draw_room(data: RoomData) -> void:
	var rect := Rect2(_to_screen(data.map_rect.position), Vector2(data.map_rect.size) * CELL * zoom)
	var color := world.get_region(data.region_id).map_color
	var mood := RegionMood.read(state, data.region_id)
	if mood == RegionMood.Mood.FLOODED:
		color = color.lerp(Color(0.16, 0.14, 0.42), 0.75)
	elif mood == RegionMood.Mood.DAWN:
		color = color.lerp(Color(1.0, 0.8, 0.55), 0.45)
	var is_current := data.id == current_room
	draw_rect(rect, Color(color, 0.42 if is_current else 0.2))
	draw_rect(rect, color.lightened(0.45) if is_current else color, false, 2.0 if is_current else 1.0)

	var middle := rect.get_center()
	if data.has_checkpoint:
		_draw_shrine(middle + Vector2(0.0, 8.0), data.id in state.shrines)
	if data.id == destination:
		draw_rect(rect.grow(3.0), Color(0.6, 0.9, 1.0), false, 2.0)
	if state.get_room_status(data.id) < WorldState.RoomStatus.VISITED \
			or state.count_room_flags(data.id) < data.secret_count:
		# В комнате осталась находка. Считаем по флагам: в старом сохранении комната
		# могла быть пройдена раньше, чем в ней появилась новая находка.
		_draw_diamond_at(rect.end - Vector2(7.0, 8.0), 4.0, Color(1.0, 0.82, 0.45, 0.85))
	if not data.boss_flag.is_empty():
		if mood == RegionMood.Mood.FLOODED and data.has_tide:
			_draw_ink(middle)
		else:
			_draw_boss(middle, state.has_flag(data.boss_flag))
	if zoom >= 0.9:
		draw_multiline_string(get_theme_default_font(), rect.position + Vector2(4.0, 11.0), tr(data.display_name),
			HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 6.0, 8, 3, Color(INK, 0.9))


## Проход между двумя посещёнными комнатами — линия. Если посещена одна,
## рисуется короткий хвостик: там что-то есть. Закрытый проход — красный замок.
func _draw_link(link: ConnectionData) -> void:
	var sees_a := is_room_visible(link.room_a)
	var sees_b := is_room_visible(link.room_b)
	if not sees_a and not sees_b:
		return
	var points := _get_link_points(world.get_room(link.room_a).map_rect, world.get_room(link.room_b).map_rect)
	if not sees_a:
		points.reverse()
	var from := _to_screen(points[0])
	var to := _to_screen(points[1])
	var is_open := link.is_open(state)
	var color := Color(INK, 0.75) if is_open else Color(0.9, 0.3, 0.34)
	if not (sees_a and sees_b):
		to = from + (to - from).normalized() * 12.0
		if is_open:
			draw_string(get_theme_default_font(), to + Vector2(-3.0, 4.0) + (to - from).normalized() * 7.0,
				"?", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(INK, 0.8))
	draw_line(from, to, color, 3.0)
	if not is_open:
		var lock := to if not (sees_a and sees_b) else (from + to) * 0.5
		draw_arc(lock + Vector2(0.0, -3.0), 3.0, PI, TAU, 8, color, 1.5)
		draw_rect(Rect2(lock - Vector2(4.0, 3.0), Vector2(8.0, 7.0)), color)


## Две точки на краях комнат, ближайших друг к другу.
func _get_link_points(a: Rect2i, b: Rect2i) -> PackedVector2Array:
	var overlap_x := Vector2(maxi(a.position.x, b.position.x), mini(a.end.x, b.end.x))
	var overlap_y := Vector2(maxi(a.position.y, b.position.y), mini(a.end.y, b.end.y))
	if overlap_x.x < overlap_x.y: # одна над другой
		var x := (overlap_x.x + overlap_x.y) * 0.5
		return [Vector2(x, a.end.y), Vector2(x, b.position.y)] if a.position.y < b.position.y \
			else [Vector2(x, a.position.y), Vector2(x, b.end.y)]
	var y := (overlap_y.x + overlap_y.y) * 0.5
	return [Vector2(a.end.x, y), Vector2(b.position.x, y)] if a.position.x < b.position.x \
		else [Vector2(a.position.x, y), Vector2(b.end.x, y)]


func _get_center(room_id: StringName) -> Vector2:
	return Rect2(world.get_room(room_id).map_rect).get_center()


func _draw_diamond(point: Vector2, half: float, color: Color) -> void:
	_draw_diamond_at(_to_screen(point), half, color)


func _draw_diamond_at(point: Vector2, half: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([point + Vector2(0, -half - 1), point + Vector2(half * 0.7, 0),
		point + Vector2(0, half + 1), point + Vector2(-half * 0.7, 0)]), color)


## Рогатая маска: красная — босс ждёт, серая — побеждён.
func _draw_boss(point: Vector2, is_defeated: bool) -> void:
	var color := Color(0.5, 0.5, 0.62) if is_defeated else Color(0.95, 0.3, 0.32)
	draw_colored_polygon(PackedVector2Array([point + Vector2(-6, -3), point + Vector2(6, -3),
		point + Vector2(4, 5), point + Vector2(0, 8), point + Vector2(-4, 5)]), color)
	draw_line(point + Vector2(-5, -3), point + Vector2(-9, -9), color, 2.0)
	draw_line(point + Vector2(5, -3), point + Vector2(9, -9), color, 2.0)
	for side: int in [-1, 1]:
		draw_rect(Rect2(point + Vector2(side * 2.5 - 1.0, 0), Vector2(2, 2)), Color(0.05, 0.04, 0.09))


## Капля туши: здесь стоит прилив.
func _draw_ink(point: Vector2) -> void:
	var size_now := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.005)
	draw_circle(point + Vector2(0.0, 2.0), 7.0 * size_now, Color(0.75, 0.72, 1.0))
	draw_circle(point + Vector2(0.0, 2.0), 5.5 * size_now, Color(0.08, 0.06, 0.24))
	draw_colored_polygon(PackedVector2Array([point + Vector2(-4.5, -1.0), point + Vector2(0.0, -10.0), point + Vector2(4.5, -1.0)]), Color(0.08, 0.06, 0.24))


func _draw_shrine(point: Vector2, is_lit: bool) -> void:
	var color := Color(0.6, 0.9, 1.0) if is_lit else Color(0.45, 0.48, 0.6)
	draw_colored_polygon(PackedVector2Array([point + Vector2(-7, 1), point + Vector2(-4, -3),
		point + Vector2(4, -3), point + Vector2(7, 1)]), color)
	draw_rect(Rect2(point + Vector2(-3, 1), Vector2(6, 6)), color)
	draw_rect(Rect2(point + Vector2(-5, 7), Vector2(10, 2)), color)
