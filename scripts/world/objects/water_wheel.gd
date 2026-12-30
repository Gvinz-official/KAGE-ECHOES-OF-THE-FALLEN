class_name WaterWheel
extends Node2D
## Водяное колесо: лопасти едут по кругу и везут того, кто на них стоит.
## Сквозь лопасть можно запрыгнуть снизу и спрыгнуть вниз.
## Угол считается по тикам, поэтому ход всегда одинаков.
##
## Точка узла — ось колеса.
const WHEEL := preload("res://assets/props/mill_wheel.png")
const PLANK := Vector2(48.0, 6.0)
const PADDLES := 6
const CREAK_TICKS := 90

@export var radius: float = 72.0
## Сколько тиков занимает оборот.
@export var turn_ticks: int = 560
@export_enum("Против часовой:-1", "По часовой:1") var direction: int = 1

var _tick: int = 0
var _paddles: Array[AnimatableBody2D] = []


func _ready() -> void:
	for i in PADDLES:
		var body := AnimatableBody2D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		body.sync_to_physics = false
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = PLANK
		shape.shape = box
		shape.one_way_collision = true
		shape.position.y = PLANK.y * 0.5
		body.add_child(shape)
		body.position = get_paddle(i, 0)
		add_child(body)
		_paddles.append(body)


func _physics_process(_delta: float) -> void:
	_tick += 1
	for i in PADDLES:
		_paddles[i].position = get_paddle(i, _tick)
	if _tick % CREAK_TICKS == 0:
		CombatEvents.sound_requested.emit(&"water_wheel", global_position)
	queue_redraw()


func get_paddle(index: int, tick: int) -> Vector2:
	var angle := (float(tick % turn_ticks) / turn_ticks * direction + float(index) / PADDLES) * TAU
	return Vector2.from_angle(angle) * radius


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, float(_tick % turn_ticks) / turn_ticks * direction * TAU)
	draw_texture(WHEEL, -WHEEL.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO)
	for i in PADDLES:
		var at := get_paddle(i, _tick)
		draw_line(at * 0.8, at, Color(0.25, 0.14, 0.13), 3.0)
		draw_rect(Rect2(at - Vector2(PLANK.x * 0.5, 0.0), PLANK), Color(0.13, 0.07, 0.1))
		draw_rect(Rect2(at + Vector2(1.0 - PLANK.x * 0.5, 1.0), Vector2(PLANK.x - 2.0, 3.0)), Color(0.5, 0.31, 0.21))
		draw_rect(Rect2(at + Vector2(1.0 - PLANK.x * 0.5, 1.0), Vector2(PLANK.x - 2.0, 1.0)), Color(0.78, 0.53, 0.34))
