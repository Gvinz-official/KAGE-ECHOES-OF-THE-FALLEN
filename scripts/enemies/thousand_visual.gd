class_name ThousandVisual
extends Node2D
## Рисует дракона из свитков: тело тянется по следу головы. Только картинка.
const HEAD := preload("res://assets/objects/dragon_head.png")
const JAW := preload("res://assets/objects/dragon_jaw.png")
const BODY := preload("res://assets/objects/dragon_body.png")
const TAIL := preload("res://assets/objects/dragon_tail.png")
const EYE := preload("res://assets/objects/dragon_eye.png")
const SPACING := 7.0
const POINTS := 120
const NECK := Vector2(58.0, 54.0) ## где на картинке головы начинается шея
const LIFT := 34.0
const REACH := 48.0 ## шея позади точки узла: зубы касаются земли, а не уходят в неё

@export var boss: Thousand

var _trail: PackedVector2Array
var _body: Line2D
var _time: float = 0.0
var _fade: float = 1.0
var _gape: float = 0.0


func _ready() -> void:
	top_level = true
	_body = Line2D.new()
	_body.texture = BODY
	_body.texture_mode = Line2D.LINE_TEXTURE_TILE
	_body.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_body.joint_mode = Line2D.LINE_JOINT_ROUND
	_body.width = 46.0
	var shape := Curve.new()
	shape.add_point(Vector2(0.0, 0.9))
	shape.add_point(Vector2(0.2, 1.0))
	shape.add_point(Vector2(1.0, 0.3))
	_body.width_curve = shape
	_body.show_behind_parent = true
	add_child(_body)


func _get_neck() -> Vector2:
	return boss.global_position + Vector2(0.0, -LIFT) - boss.heading * REACH


func _physics_process(_delta: float) -> void:
	var at := _get_neck()
	if _trail.is_empty(): # до боя он свёрнут кольцами за облаками
		for i in POINTS:
			_trail.append(at + Vector2(i * 4.0, -i * 2.4 + sin(i * 0.2) * 20.0))
	if at.distance_to(_trail[0]) >= SPACING:
		var steps := int(at.distance_to(_trail[0]) / SPACING)
		var last := _trail[0]
		for i in steps:
			_trail.insert(0, last.lerp(at, float(i + 1) / steps))
		_trail.resize(POINTS)


func _process(delta: float) -> void:
	_time += delta
	visible = boss.is_awake
	var room := boss.owner as Room
	if boss.is_over() and room != null and room.state.has_flag(boss.end_flag):
		_fade = move_toward(_fade, 0.0, delta * 0.5)
	modulate.a = _fade
	var is_open: bool = boss.step in [Thousand.Step.AIM, Thousand.Step.DIVE, Thousand.Step.SWEEP] or boss.is_roaring
	if boss.is_lying():
		is_open = false
	_gape = move_toward(_gape, (0.3 if boss.step == Thousand.Step.SWEEP else 1.0) if is_open else 0.12 + 0.08 * sin(_time * 2.0), delta * 4.0)
	var points := PackedVector2Array([_get_neck()])
	for i in range(1, _trail.size(), 3): # тело дышит волной
		var side := Vector2.UP
		if i + 1 < _trail.size():
			side = _trail[i].direction_to(_trail[i - 1]).orthogonal()
		points.append(_trail[i] + side * sin(_time * 3.0 - i * 0.14) * minf(i * 0.16, 9.0))
	_body.points = points
	queue_redraw()


func _draw() -> void:
	if boss.step == Thousand.Step.AIM:
		_draw_warning()
	var points := _body.points
	if points.size() > 2: # хвост
		var end := points[points.size() - 1]
		draw_set_transform(end, points[points.size() - 2].angle_to_point(end), Vector2(0.5, 0.5))
		draw_texture(TAIL, Vector2(0.0, -TAIL.get_height() * 0.5), Color(0.8, 0.76, 0.84))
	var way := boss.heading
	var turn := 1.0 if way.x >= 0.0 else -1.0
	var tone := Color(2.6, 2.6, 2.6) if boss.flash_left > 0 else Color.WHITE
	if boss.step == Thousand.Step.AIM and boss.get_progress() > 0.74:
		tone = Color(2.2, 0.9, 0.9)
	var at := _get_neck()
	draw_set_transform(at, way.angle(), Vector2(0.72, 0.72 * turn))
	draw_set_transform_matrix(get_transform_for(at, way.angle(), turn, _gape * 0.5, Vector2(-14.0, 20.0)))
	draw_texture(JAW, Vector2(0.0, -4.0), tone)
	draw_set_transform(at, way.angle(), Vector2(0.72, 0.72 * turn))
	draw_texture(HEAD, -NECK, tone)
	Glow.draw(self, Vector2(38.0, -12.0), 20.0 + sin(_time * 5.0) * 3.0, Color(1.0, 0.3, 0.24, 0.8))
	draw_texture(EYE, Vector2(27.0, -19.0))
	draw_set_transform(Vector2.ZERO)
	if boss.is_holding:
		_draw_hold()
	if boss.is_over() and not points.is_empty(): # листы сыплются с него
		for i in 26:
			var part := fposmod(_time * 0.4 + i * 0.17, 1.0)
			var from := points[(i * 3) % points.size()]
			draw_rect(Rect2(from + Vector2(sin(i + _time) * 20.0, part * 90.0), Vector2(5.0, 3.0)), Color(1.0, 0.95, 0.86, 1.0 - part))


## Челюсть поворачивается вокруг своего угла, а не вокруг шеи.
static func get_transform_for(at: Vector2, angle: float, turn: float, gape: float, hinge: Vector2) -> Transform2D:
	return Transform2D(angle, Vector2(0.72, 0.72 * turn), 0.0, at) * Transform2D(gape, hinge)


## Куда он сейчас ударит.
func _draw_warning() -> void:
	var part := boss.get_progress()
	if boss.runner.attack == boss.sweep:
		var y := boss.get_target().y
		for i in 14:
			var x := lerpf(boss.ground.x, boss.ground.y, fposmod(i / 14.0 + _time * 0.3 * boss.facing, 1.0))
			draw_rect(Rect2(x - 12.0, y - 3.0, 24.0, 2.0), Color(1.0, 0.4, 0.4, 0.25 + part * 0.6))
		return
	var to := boss.get_target()
	var half := 46.0 - part * 16.0
	draw_rect(Rect2(to.x - half, to.y - 3.0, half * 2.0, 3.0), Color(1.0, 0.34, 0.36, 0.3 + part * 0.6))
	draw_line(_get_neck(), to, Color(1.0, 0.4, 0.4, part * 0.35), 2.0)


## Сколько ещё бить, чтобы он отпустил Юкари.
func _draw_hold() -> void:
	var from := boss.global_position + Vector2(-30.0, -86.0)
	draw_rect(Rect2(from, Vector2(60.0, 5.0)).grow(1.0), Color(0.05, 0.03, 0.1, 0.9))
	draw_rect(Rect2(from, Vector2(60.0 * clampf(float(boss.hold_health) / Thousand.HOLD_HEALTH, 0.0, 1.0), 5.0)), Color(1.0, 0.72, 0.42))
