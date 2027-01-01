class_name CrumpleWall
extends Node2D
## Город сминается: стена мятой бумаги идёт за Рэем через всю улицу.
## Догнала — комната начинается заново. Добежал до конца — погони больше нет.
## Время считается тиками.

const SPEED := 106.0
const RUSH := 215.0
const FAR := 270.0 ## отстала сильнее — догоняет быстрее
const WAKE_TICKS := 50
const MERCY := 170.0
const STEP := 26.0

@export var flag: StringName
@export var start_x: float = 200.0
@export var end_x: float = 2000.0

var is_chasing: bool = false
var front: float = -60.0

var _tick: int = 0
var _is_caught: bool = false
var _last_x: float = 0.0

@onready var _room := owner as Room


func _ready() -> void:
	z_index = 4
	if _room.state.has_flag(flag):
		queue_free()


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or _is_caught:
		return
	var x := player.global_position.x
	if not is_chasing:
		if x > start_x and x < end_x:
			is_chasing = true
			_last_x = x
			front = maxf(x - 330.0, -40.0)
			CombatEvents.sound_requested.emit(&"crumple_roar", player.global_position)
			CombatEvents.impact.emit(player.global_position, 6.0)
		return
	_tick += 1
	if x < _last_x - 30.0: # тушь вернула Рэя назад: бумага даёт ему подняться
		front = minf(front, x - MERCY)
	_last_x = x
	if x >= end_x:
		_room.state.set_flag(flag)
		CombatEvents.sound_requested.emit(&"crumple_roar", player.global_position)
		queue_free()
		return
	if _tick > WAKE_TICKS:
		front += (RUSH if x - front > FAR else SPEED) * delta
	if _tick % 90 == 0:
		CombatEvents.sound_requested.emit(&"paper_rise", Vector2(front, player.global_position.y))
		CombatEvents.impact.emit(Vector2(front, player.global_position.y), 2.0)
	if x < front + 4.0 and player.health.current > 0:
		_is_caught = true
		player.set_active(false)
		CombatEvents.sound_requested.emit(&"crumple_roar", player.global_position)
		_room.restart_requested.emit()
	queue_redraw()


func _get_edge(i: int) -> float:
	return front + sin(i * 2.3 + _tick * 0.11) * 11.0 + sin(i * 5.1 - _tick * 0.07) * 8.0


func _draw() -> void:
	if not is_chasing:
		return
	var rows := ceili(_room.size.y / STEP)
	var from := front - 420.0
	for i in rows:
		var y := i * STEP
		var a := _get_edge(i)
		var b := _get_edge(i + 1)
		var tone := 0.62 + 0.26 * absf(sin(i * 1.9 + floorf(_tick * 0.06)))
		draw_colored_polygon(PackedVector2Array([Vector2(from, y), Vector2(a, y), Vector2(b, y + STEP), Vector2(from, y + STEP)]),
			Color(tone, tone * 0.94, tone * 0.88))
		# Складки: светлая грань у края, тени и обрывки строк внутри.
		draw_line(Vector2(a, y), Vector2(b, y + STEP), Color(1.0, 0.98, 0.94), 3.0)
		for k in 4:
			var inner := a - 34.0 - k * 92.0 - absf(sin(i * 3.7 + k)) * 40.0
			draw_line(Vector2(a - k * 92.0 - 8.0, y + 3.0), Vector2(inner, y + STEP), Color(0.42, 0.36, 0.46), 2.0)
			for q in 3:
				draw_rect(Rect2(inner - q * 6.0, y + 6.0, 2.0, 9.0 + q * 2.0), Color(0.16, 0.12, 0.28, 0.7))
