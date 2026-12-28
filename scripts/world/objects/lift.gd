class_name Lift
extends AnimatableBody2D
## Подъёмник: сам ходит между двумя точками и ждёт на каждой.
## Сквозь него можно запрыгнуть снизу и спрыгнуть вниз, как с тонкой платформы.
## Время считает тиками, поэтому его ход всегда одинаков.

const PLATFORM := preload("res://assets/objects/lift.png")

## Куда едет от исходной точки (пиксели). Точка узла — середина верхней кромки.
@export var travel: Vector2 = Vector2(0.0, -320.0)
@export var speed: float = 80.0
@export var wait_ticks: int = 80

var _tick: int = 0

@onready var _start: Vector2 = position


func _physics_process(_delta: float) -> void:
	_tick += 1
	position = _start + travel * get_part(_tick)
	queue_redraw()


## Где подъёмник на этом тике: 0 — начало пути, 1 — конец.
func get_part(tick: int) -> float:
	var ride := maxi(roundi(travel.length() / speed * Engine.physics_ticks_per_second), 1)
	var moment := tick % ((ride + wait_ticks) * 2)
	if moment >= ride + wait_ticks:
		return 1.0 - _ease(float(moment - ride - wait_ticks) / ride)
	return _ease(float(moment) / ride)


## Плавно трогается и останавливается; дальше 1 — стоянка.
func _ease(part: float) -> float:
	return smoothstep(0.0, 1.0, minf(part, 1.0))


func _draw() -> void:
	var top := minf(_start.y, _start.y + travel.y) - position.y - 40.0
	for x: float in [-27.0, 26.0]: # цепи
		draw_line(Vector2(x, top), Vector2(x, 0.0), Color(0.2, 0.18, 0.3), 1.0)
		var y := fposmod(-position.y, 8.0) - 8.0
		while y > top:
			draw_rect(Rect2(x - 1.0, y, 2.0, 4.0), Color(0.36, 0.34, 0.5))
			y -= 8.0
	draw_texture(PLATFORM, Vector2(-32.0, 0.0))
