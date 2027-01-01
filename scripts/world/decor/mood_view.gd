class_name MoodView
extends Node2D
## Как выглядит регион под чернилами и на рассвете: небо, оттенок далей, лужи туши
## или трава между камнями. Только вид: на столкновения и врагов не влияет.

const CHANGE_TIME := 2.6
const INK_TINT := Color(0.42, 0.42, 0.68)
const DAWN_SKY := preload("res://assets/backgrounds/dawn_sky.png")
const PUDDLES := preload("res://assets/props/ink_puddles.png")
const GROWTH := preload("res://assets/props/dawn_growth.png")
const CUT := Vector2(32.0, 24.0) ## одна картинка в полоске из четырёх
## Оттенок далей на рассвете: свой у каждого региона.
const DAWN_TINTS: Dictionary[StringName, Color] = {
	&"ash_village": Color(1.3, 1.02, 0.98), &"forest": Color(1.32, 1.12, 0.94), &"city": Color(1.28, 1.02, 1.06),
	&"mines": Color(1.16, 0.98, 0.86), &"mountain": Color(1.1, 0.96, 0.94)}
## В каком ряду растение: трава, цветы, подснежники. В шахтах ничего не растёт.
const ROWS: Dictionary[StringName, int] = {&"ash_village": 0, &"forest": 1, &"city": 0, &"mountain": 2}
const BIRDS := 3

var mood: RegionMood.Mood = RegionMood.Mood.OLD
var _room: Room
var _region: StringName
var _spots: Array[Vector2] = [] ## верхние края камня
var _dawn: float = 0.0 ## 0 — чернила, 1 — рассвет
var _layers: Dictionary[CanvasItem, Color] = {}
var _sky: Sprite2D
var _new_sky: Sprite2D
var _time: float = 0.0


static func apply(room: Room, tops: Array[Vector2]) -> void:
	if RegionMood.of(room) == RegionMood.Mood.OLD:
		return
	var view := MoodView.new()
	view.name = "MoodView"
	view._room = room
	view._spots = tops
	view.z_index = 1
	room.add_child(view)


func _ready() -> void:
	_region = RegionMood.get_region(_room)
	mood = RegionMood.of(_room)
	_dawn = 1.0 if mood == RegionMood.Mood.DAWN else 0.0
	var background := _room.get_node_or_null(^"Background")
	if background != null:
		for node in background.get_children():
			var layer := node as CanvasItem
			if layer != null and layer.name != &"Sky":
				_layers[layer] = layer.modulate
		_sky = background.get_node_or_null(^"Sky/Sprite") as Sprite2D
	if _sky != null:
		_new_sky = Sprite2D.new()
		_new_sky.texture = DAWN_SKY
		_new_sky.centered = false
		_sky.add_sibling(_new_sky)
	_room.state.changed.connect(_on_state_changed)
	_show()


func _on_state_changed() -> void:
	mood = RegionMood.of(_room)


func _process(delta: float) -> void:
	_time += delta
	var goal := 1.0 if mood == RegionMood.Mood.DAWN else 0.0
	if _dawn != goal:
		_dawn = move_toward(_dawn, goal, delta / CHANGE_TIME)
		_show()
	queue_redraw()


func _show() -> void:
	var tint := INK_TINT.lerp(DAWN_TINTS[_region], _dawn)
	for layer in _layers:
		layer.modulate = _layers[layer] * Color(tint.r, tint.g, tint.b, 1.0)
	if _sky != null:
		_sky.self_modulate = INK_TINT
		_new_sky.modulate.a = _dawn


## Клетка к клетке один и тот же рисунок: случайности здесь нет.
static func _roll(spot: Vector2, salt: int) -> int:
	return absi(hash(Vector3i(int(spot.x), int(spot.y), salt))) % 100


func _draw() -> void:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	view = view.grow(40.0)
	for spot in _spots:
		if not view.has_point(spot):
			continue
		var roll := _roll(spot, 7)
		if _dawn < 1.0 and roll < 34:
			_draw_piece(PUDDLES, spot + Vector2(0.0, 6.0), 0, roll % 4, 1.0 - _dawn)
		if _dawn > 0.0 and roll < 62 and ROWS.has(_region):
			_draw_piece(GROWTH, spot, ROWS[_region], roll % 4, _dawn)
	if _dawn < 1.0:
		_draw_ink_rain(view)
	if _dawn > 0.0 and _region != &"mines":
		_draw_birds(view)


func _draw_piece(sheet: Texture2D, spot: Vector2, row: int, index: int, alpha: float) -> void:
	draw_texture_rect_region(sheet, Rect2(spot - Vector2(CUT.x * 0.5, CUT.y), CUT),
		Rect2(Vector2(index, row) * CUT, CUT), Color(1.0, 1.0, 1.0, alpha))


## Редкие капли туши: падают сверху, внизу разбиваются.
func _draw_ink_rain(view: Rect2) -> void:
	for i in 26:
		var part := fposmod(_time * (0.5 + (i % 5) * 0.06) + i * 0.381, 1.0)
		var x := view.position.x + fposmod(i * 97.0 + floorf(_time * 0.5 + i * 0.381) * 53.0, view.size.x)
		var at := Vector2(x, view.position.y + part * view.size.y).round()
		draw_rect(Rect2(at, Vector2(2.0, 9.0)), Color(0.07, 0.06, 0.2, 0.75 * (1.0 - _dawn)))


## Птицы вдалеке: в лесу их не слышали двадцать лет.
func _draw_birds(view: Rect2) -> void:
	for i in BIRDS:
		var x := view.end.x - fposmod(_time * (22.0 + i * 5.0) + i * 210.0, view.size.x + 120.0)
		var y := view.position.y + 62.0 + i * 24.0 + sin(_time * 0.9 + i * 2.0) * 8.0
		var flap := sin(_time * 9.0 + i) * 4.0
		var color := Color(0.16, 0.1, 0.2, 0.85 * _dawn)
		draw_line(Vector2(x - 6.0, y - flap), Vector2(x, y), color, 2.0)
		draw_line(Vector2(x, y), Vector2(x + 6.0, y - flap), color, 2.0)
