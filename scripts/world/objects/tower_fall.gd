class_name TowerFall
extends Node2D
## Верхние ярусы рушатся следом за Рэем. Догнали — комната начинается заново,
## добежал до нижней отметки — обвал застревает. Время считается тиками.
const SPEED := 44.0
const RUSH := 110.0
const FAR := 215.0 ## отстал сильнее — догоняет быстрее
const WAKE_TICKS := 60
const START_GAP := 190.0
const STEP := 24.0

@export var flag: StringName
@export var start_y: float = 120.0
@export var end_y: float = 1600.0

var is_falling: bool = false
var front: float = -200.0
var _tick: int = 0
var _is_caught: bool = false

@onready var _room := owner as Room


func _ready() -> void:
	z_index = 4
	if _room.state.has_flag(flag):
		queue_free()


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or _is_caught:
		return
	var y := player.global_position.y
	if not is_falling:
		if y > start_y and y < end_y:
			is_falling = true
			front = minf(y - START_GAP, start_y - 40.0)
			_rumble(player, 7.0)
		return
	_tick += 1
	if y >= end_y:
		_room.state.set_flag(flag)
		_rumble(player, 8.0)
		queue_free()
		return
	if _tick > WAKE_TICKS:
		front += (RUSH if y - front > FAR else SPEED) * delta
	if _tick % 80 == 0:
		_rumble(player, 2.5)
	if y - 30.0 < front and player.health.current > 0:
		_is_caught = true
		player.set_active(false)
		_rumble(player, 8.0)
		_room.restart_requested.emit()
	queue_redraw()


func _rumble(player: Player, power: float) -> void:
	CombatEvents.sound_requested.emit(&"tower_fall", Vector2(player.global_position.x, front))
	CombatEvents.impact.emit(Vector2(player.global_position.x, front), power)


func _draw() -> void:
	if not is_falling:
		return
	draw_rect(Rect2(0.0, front - 900.0, _room.size.x, 880.0), Color(0.05, 0.05, 0.13))
	for row in 4:
		for i in ceili(_room.size.x / STEP) + 1:
			var wave := sin(i * 2.7 + row * 1.9 + _tick * 0.13) * 7.0
			var at := Vector2(i * STEP + (row % 2) * 11.0, front - row * 17.0 + wave - 10.0)
			var tone := 0.34 - row * 0.07 + 0.1 * absf(sin(i * 5.3 + row))
			var half := 13.0 + absf(sin(i * 3.1 + row)) * 5.0
			var turn := sin(i * 1.3 + row + _tick * 0.05) * 0.5
			draw_set_transform(at, turn)
			draw_rect(Rect2(-half, -10.0, half * 2.0, 20.0), Color(tone * 0.62, tone * 0.64, tone))
			draw_rect(Rect2(-half, -10.0, half * 2.0, 2.0), Color(tone, tone, tone * 1.6))
			if (i + row) % 3 == 0: # на камнях ещё горят имена
				draw_rect(Rect2(-1.0, -6.0, 2.0, 11.0), Color(1.0, 0.72, 0.4))
	draw_set_transform(Vector2.ZERO)
	for i in 16: # щебень сыплется впереди обвала
		var part := fposmod(_tick * 0.021 + i * 0.37, 1.0)
		draw_rect(Rect2(fposmod(i * 97.0, _room.size.x), front + part * 90.0, 3.0, 3.0), Color(0.5, 0.5, 0.72, 1.0 - part))
