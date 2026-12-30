class_name SeaWater
extends Node2D
## Море в Гавани. Рэй держится на поверхности, плывёт и выпрыгивает из воды;
## с «Дыханием глубины» — ныряет. Эхо плавает так же. Врагам вода не мешает.
##
## Прилив: поверхность ходит между уровнем узла (полная вода) и `drop` ниже.
## Время считается тиками. Точка узла — левый верхний угол полной воды.
enum Mode { STILL, TIDE, CALLED, LED } ## стоит, ходит сама, поднимается по зову, уходит вниз по именам

const HOLD_TICKS := 300
const MOVE_TICKS := 170
const CALL_RATE := 1.0 / 80.0
const LEAD_RATE := 1.0 / 420.0
const SPLASH_SPEED := 90.0
const GROUP := &"sea"

@export var size: Vector2 = Vector2(320.0, 64.0)
@export var mode: Mode = Mode.STILL
## На сколько вода уходит в отлив.
@export var drop: float = 0.0
## Сдвиг прилива, тики: с какого места он начинается.
@export var shift: int = 0
## С этим флагом вода уже ушла (Mode.LED).
@export var calm_flag: StringName

var _tick: int = 0
var _called_left: int = 0
var _led: float = 0.0
var _ebb: float = 0.0 ## 0 — полная вода, 1 — отлив
var _wet: Dictionary[Fighter, bool] = {}


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 2 # перед бойцами и поверх света комнаты
	_tick = shift
	_ebb = 1.0 if mode == Mode.CALLED else 0.0
	if mode == Mode.LED and owner is Room and (owner as Room).state.has_flag(calm_flag):
		_led = 1.0
		_ebb = 1.0
	_update_level()


## Высота поверхности в координатах мира.
func get_surface() -> float:
	return global_position.y + drop * _ebb


## Колокол Капитана: вода придёт и простоит столько тиков.
func call_tide(ticks: int) -> void:
	_called_left = ticks
	CombatEvents.sound_requested.emit(&"tide", global_position + Vector2(size.x * 0.5, 0.0))


## Море уходит вниз: 0 — полная вода, 1 — самый низ.
func lead(part: float) -> void:
	_led = part
	CombatEvents.sound_requested.emit(&"tide", global_position + Vector2(size.x * 0.5, 0.0))


func is_called() -> bool:
	return _called_left > 0


## На сколько точка ниже поверхности. 0 — она не в воде.
func get_depth(point: Vector2) -> float:
	var local := point - global_position
	if local.x < 0.0 or local.x > size.x or local.y > size.y + 4.0:
		return 0.0
	return maxf(point.y - get_surface(), 0.0)


func _physics_process(_delta: float) -> void:
	_tick += 1
	_called_left = maxi(_called_left - 1, 0)
	_update_level()
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		_check(player)
		if player.echo.echo.is_present():
			_check(player.echo.echo)
	queue_redraw()


func _update_level() -> void:
	match mode:
		Mode.TIDE:
			var before := _ebb
			_ebb = _get_tide(_tick % (2 * (HOLD_TICKS + MOVE_TICKS)))
			if before == 1.0 and _ebb < 1.0:
				CombatEvents.sound_requested.emit(&"tide", global_position + Vector2(size.x * 0.5, 0.0))
		Mode.CALLED:
			_ebb = move_toward(_ebb, 0.0 if _called_left > 0 else 1.0, CALL_RATE)
		Mode.LED:
			_ebb = move_toward(_ebb, _led, LEAD_RATE)


func _get_tide(at: int) -> float:
	if at < HOLD_TICKS:
		return 0.0
	at -= HOLD_TICKS
	if at < MOVE_TICKS:
		return smoothstep(0.0, 1.0, float(at) / MOVE_TICKS)
	at -= MOVE_TICKS
	if at < HOLD_TICKS:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, float(at - HOLD_TICKS) / MOVE_TICKS)


func _check(fighter: Fighter) -> void:
	var depth := get_depth(fighter.global_position)
	var is_in := depth > 4.0
	if is_in != _wet.get(fighter, false) and absf(fighter.velocity.y) > SPLASH_SPEED:
		CombatEvents.sound_requested.emit(&"splash", fighter.global_position)
	_wet[fighter] = is_in
	if depth <= 0.0:
		return
	# Два бассейна могут соприкасаться: считается тот, что глубже.
	fighter.movement.water_depth = maxf(fighter.movement.water_depth, depth)
	if is_in:
		fighter.movement.wade = 0.82


## Холодная вода: светлая кромка, лунные блики, глубина темнее.
func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.001
	var top := drop * _ebb
	var height := size.y - top
	if height < 1.0:
		return
	var light := Color(0.2, 0.46, 0.56, 0.42)
	var dark := Color(0.03, 0.09, 0.19, 0.74)
	var middle := top + minf(height, 90.0)
	var low := light.lerp(dark, minf(height, 90.0) / 90.0)
	draw_polygon([Vector2(0.0, top), Vector2(size.x, top), Vector2(size.x, middle), Vector2(0.0, middle)], [light, light, low, low])
	if middle < size.y:
		draw_rect(Rect2(0.0, middle, size.x, size.y - middle), dark)
	var x := 0.0
	while x < size.x:
		var wave := sin(x * 0.06 + time * 1.5) + sin(x * 0.029 - time * 0.9)
		var width := minf(6.0, size.x - x)
		draw_rect(Rect2(x, top + roundf(wave * 1.2) - 1.0, width, 2.0), Color(0.62, 0.88, 0.92, 0.5 + wave * 0.1))
		draw_rect(Rect2(x, top + roundf(wave * 1.2) + 1.0, width, 2.0), Color(0.3, 0.62, 0.7, 0.3))
		x += 6.0
	for i in int(size.x / 26.0): # блики под поверхностью
		var part := fposmod(i * 0.618 + time * 0.012, 1.0)
		var y := top + 6.0 + fposmod(i * 0.37, 1.0) * maxf(minf(height, 70.0) - 10.0, 1.0)
		var length := 6.0 + 9.0 * absf(sin(time * 0.9 + i))
		draw_rect(Rect2(minf(part * size.x, size.x - length), y, length, 1.0), Color(0.6, 0.86, 0.95, 0.2))
	for i in int(size.x * height / 9000.0): # пузыри
		var rise := fposmod(i * 0.381 + time * (0.09 + (i % 3) * 0.03), 1.0)
		var at := Vector2(fposmod(i * 0.754, 1.0) * size.x + sin(time * 2.0 + i) * 3.0, size.y - rise * height)
		draw_rect(Rect2(at, Vector2(2.0, 2.0)), Color(0.7, 0.92, 1.0, 0.35 * (1.0 - rise)))
