class_name RideCart
extends StaticBody2D
## Вагонетка: трогается, когда на неё встали, и ждёт, если Рэй упал.
## Сама несёт тех, кто на ней: стоят они, прыгают или бьют. Поэтому прыжок
## на ходу не сбрасывает с платформы. Время считается тиками.

const CART := preload("res://assets/objects/ride_cart.png")
const HALF := 40.0
## Прыгнувший всё ещё едет вместе с вагонеткой.
const AIR := 120.0
const START_TICKS := 24
const VIEW := 760.0

@export var speed: float = 165.0
## Куда едет от исходной точки, пикселей вправо.
@export var length: float = 1600.0
## С этим флагом вагонетка возит и обратно.
@export var return_flag: StringName

var is_moving: bool = false

var _held: int = 0
var _heading: int = 1
var _wheel: float = 0.0

@onready var _start: float = position.x
@onready var _room := owner as Room


func _physics_process(delta: float) -> void:
	var riders := _get_riders()
	_held = _held + 1 if not riders.is_empty() else 0
	var goal := _start + length if _heading > 0 else _start
	var is_there := is_equal_approx(position.x, goal)
	if is_there and riders.is_empty() and _room.state.has_flag(return_flag):
		_heading = -_heading # приехали: теперь можно и назад
	var was_moving := is_moving
	is_moving = _held > START_TICKS and not is_there
	if is_moving != was_moving:
		CombatEvents.sound_requested.emit(&"cart" if is_moving else &"cart_stop", global_position)
	if is_moving:
		var step := move_toward(position.x, goal, speed * delta) - position.x
		position.x += step
		_wheel += step
		for rider in riders:
			rider.move_and_collide(Vector2(step, 0.0))
	queue_redraw()


func _get_riders() -> Array[Fighter]:
	var riders: Array[Fighter] = []
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if _carries(player):
			riders.append(player)
		if player.echo.echo.is_present() and _carries(player.echo.echo):
			riders.append(player.echo.echo)
	return riders


func _carries(fighter: Fighter) -> bool:
	var offset := fighter.global_position - global_position
	return absf(offset.x) <= HALF + 6.0 and offset.y < 4.0 and offset.y > -AIR


## Рельсы под вагонеткой: только видимый кусок.
func _draw_rails() -> void:
	var from := maxf(_start - 60.0, position.x - VIEW) - position.x
	var to := minf(_start + length + 60.0, position.x + VIEW) - position.x
	var x := ceilf((from + position.x) / 14.0) * 14.0 - position.x
	while x < to:
		draw_rect(Rect2(x, 28.0, 7.0, 3.0), Color(0.22, 0.15, 0.2))
		x += 14.0
	draw_rect(Rect2(from, 26.0, to - from, 2.0), Color(0.5, 0.52, 0.66))
	draw_rect(Rect2(from, 28.0, to - from, 1.0), Color(0.16, 0.16, 0.26))


func _draw() -> void:
	_draw_rails()
	var bump := 1.0 if is_moving and fposmod(_wheel, 48.0) < 6.0 else 0.0
	Glow.draw(self, Vector2(36.0, 13.0), 40.0, Color(1.0, 0.6, 0.3, 0.35))
	draw_texture(CART, Vector2(-HALF, -4.0 + bump))
	if is_moving: # искры из-под колёс
		for i in 3:
			var part := fposmod(_wheel * 0.03 + i / 3.0, 1.0)
			draw_rect(Rect2(-_heading * (18.0 + part * 26.0), 28.0 - part * 8.0, 2.0, 1.0), Color(1.0, 0.8, 0.4, 1.0 - part))
