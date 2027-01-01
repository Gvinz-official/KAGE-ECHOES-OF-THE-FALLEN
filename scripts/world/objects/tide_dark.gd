class_name TideDark
extends Node2D
## Темнота в лесу: видно только рядом с Рэем. Учитель стучит посохом, и звук
## на время показывает всех. Красный огонёк замаха виден всегда — иначе нечестно.

const RING_TICKS := 210
const SHOW_TICKS := 84
const LIGHT := 96.0
const SHADE := Color(0.02, 0.02, 0.07, 0.95)

@export var tide: InkTide

var dark: float = 0.0
var _ring: int = 0
var _tick: int = 0


func _ready() -> void:
	z_index = 3
	process_physics_priority = 10


func is_shown() -> bool:
	return _ring > 0


func _physics_process(_delta: float) -> void:
	dark = move_toward(dark, 1.0 if tide.is_on else 0.0, 0.02)
	_ring = maxi(_ring - 1, 0)
	if tide.is_on:
		_tick += 1
		if _tick % RING_TICKS == 60:
			_ring = SHOW_TICKS
			CombatEvents.sound_requested.emit(&"master_tap", tide.ally.global_position)
	queue_redraw()


func _draw() -> void:
	if dark <= 0.0:
		return
	var player := tide.get_player()
	var at := player.global_position - global_position + Vector2(0.0, -16.0)
	# Чем дальше от Рэя, тем темнее: кольца одно в другом, снаружи сплошная тень.
	var shown := sin(float(_ring) / SHOW_TICKS * PI) if _ring > 0 else 0.0
	var alpha := SHADE.a * dark * (1.0 - shown * 0.72)
	for i in 8:
		draw_arc(at, LIGHT + 8.0 + i * 16.0, 0.0, TAU, 48, Color(SHADE, alpha * (i + 1) / 9.0), 16.5)
	draw_arc(at, LIGHT + 128.0 + 700.0, 0.0, TAU, 64, Color(SHADE, alpha), 1400.0)
	if _ring > 0:
		var part := 1.0 - float(_ring) / SHOW_TICKS
		draw_arc(tide.ally.global_position - global_position + Vector2(0.0, -4.0), 20.0 + part * 620.0, 0.0, TAU, 64,
			Color(0.7, 0.86, 1.0, 0.8 * (1.0 - part)), 2.0)
	for enemy in (owner as Room).get_enemies():
		if enemy.state == Enemy.State.ATTACK and enemy.runner.phase == AttackRunner.Phase.STARTUP:
			Glow.draw(self, enemy.global_position - global_position + Vector2(0.0, -28.0), 26.0, Color(1.0, 0.3, 0.3, 0.9 * dark))
