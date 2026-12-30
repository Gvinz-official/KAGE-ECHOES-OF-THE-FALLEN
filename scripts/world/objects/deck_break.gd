class_name DeckBreak
extends Node2D
## Середина палубы в бою с морем: на второй фазе доски проламываются, а Маска рубит
## канаты, и реи мачт падают вниз ступенями к лицу волны.
##
## Точка узла — левый верхний угол куска палубы. Всё по тикам. Когда море названо,
## палуба остаётся сломанной, реи — на месте.
const CRACK_TICKS := 80
const DROP_TICKS := 26
const YARD := Vector2(80.0, 8.0)

@export var boss: Umibozu
@export var size: Vector2 = Vector2(160.0, 32.0)
## Флаг победы над морем.
@export var flag: StringName
## Где повиснут реи: середина верхнего края каждой, от точки узла.
@export var yards: PackedVector2Array
## Маска стоит здесь и рубит канат.
@export var frames: SpriteFrames
@export var cutter: Vector2

var is_open: bool = false

var _left: int = 0
var _fall: int = 0
var _body: StaticBody2D
var _sprite: AnimatedSprite2D

@onready var _room := owner as Room


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position = cutter - Vector2(0.0, frames.get_frame_texture(&"idle", 0).get_size().y * 0.5)
	add_child(_sprite)
	_sprite.play(&"idle")
	if _room.state.has_flag(flag):
		_sprite.hide() # после боя здесь стоит она сама: с ней говорят
		is_open = true
		_fall = DROP_TICKS
		_add_yards()
		return
	_body = StaticBody2D.new()
	_body.collision_mask = 0
	_body.add_child(_box(size, size * 0.5, false))
	add_child(_body)
	if boss != null:
		boss.phase_changed.connect(_begin)


func _begin() -> void:
	_left = CRACK_TICKS
	_sprite.play(&"slash_wide")
	CombatEvents.sound_requested.emit(&"roof_crack", global_position + size * 0.5)


func _physics_process(_delta: float) -> void:
	queue_redraw()
	if _left > 0:
		_left -= 1
		if _left == 0:
			_break()
	elif is_open and _fall < DROP_TICKS:
		_fall += 1


func _break() -> void:
	is_open = true
	_body.queue_free()
	_add_yards()
	_sprite.play(&"idle")
	CombatEvents.impact.emit(global_position + size * 0.5, 8.0)
	CombatEvents.sound_requested.emit(&"roof_break", global_position + size * 0.5)


func _add_yards() -> void:
	for yard in yards:
		var body := StaticBody2D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		body.add_child(_box(YARD, yard + Vector2(0.0, YARD.y * 0.5), true))
		add_child(body)


func _box(box_size: Vector2, at: Vector2, one_way: bool) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = box_size
	shape.shape = box
	shape.position = at
	shape.one_way_collision = one_way
	return shape


func _draw() -> void:
	if not is_open:
		var shake := sin(_left * 2.1) * 1.5 if _left > 0 else 0.0
		_draw_planks(Rect2(shake, 0.0, size.x, size.y))
		if _left > 0:
			for i in 5:
				var x := size.x * (i + 0.5) / 5.0
				var part := 1.0 - float(_left) / CRACK_TICKS
				draw_polyline([Vector2(x, 0.0), Vector2(x + 7.0, size.y * 0.4 * part), Vector2(x - 4.0, size.y * part)], Color(0.02, 0.03, 0.06), 2.0)
	else:
		for side: float in [0.0, size.x]: # обломки по краям пролома
			var way := 1.0 if side == 0.0 else -1.0
			for i in 3:
				draw_line(Vector2(side, 4.0 + i * 10.0), Vector2(side + way * (14.0 - i * 4.0), 7.0 + i * 10.0), Color(0.36, 0.26, 0.23), 4.0)
		var part := float(_fall) / DROP_TICKS
		for yard in yards:
			_draw_yard(yard - Vector2(0.0, (1.0 - part * part) * 120.0))


func _draw_planks(rect: Rect2) -> void:
	draw_rect(rect, Color(0.13, 0.1, 0.13))
	for row in int(rect.size.y / 8.0):
		var x := -(row * 9.0)
		while x < rect.size.x:
			var from := maxf(x, 0.0)
			var width := minf(x + 27.0, rect.size.x) - from
			if width > 0.0:
				draw_rect(Rect2(rect.position + Vector2(from, row * 8.0), Vector2(width, 7.0)), Color(0.36, 0.27, 0.24).darkened(row * 0.17))
				if row == 0:
					draw_rect(Rect2(rect.position + Vector2(from, 0.0), Vector2(width, 2.0)), Color(0.64, 0.51, 0.4))
			x += 28.0


func _draw_yard(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		draw_line(at + Vector2(side * 34.0, 0.0), at + Vector2(side * 22.0, -46.0), Color(0.5, 0.42, 0.34), 1.0)
	draw_rect(Rect2(at.x - YARD.x * 0.5, at.y, YARD.x, YARD.y), Color(0.12, 0.09, 0.12))
	draw_rect(Rect2(at.x - YARD.x * 0.5 + 1.0, at.y, YARD.x - 2.0, 5.0), Color(0.46, 0.34, 0.27))
	draw_rect(Rect2(at.x - YARD.x * 0.5 + 1.0, at.y, YARD.x - 2.0, 2.0), Color(0.76, 0.6, 0.44))
