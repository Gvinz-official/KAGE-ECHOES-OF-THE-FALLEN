class_name SealPost
extends Hurtbox
## Печать Хранителя. Разбитая, она срастается за полторы секунды:
## за это время нужно разбить и вторую.

const MEND_TICKS := 90
const RISE := 64.0
const RISE_SPEED := 1.0

@export var tint: Color = Color(1.0, 0.72, 0.3)

var is_awake: bool = false

var _cut_left: int = 0
var _rise_left: float = 0.0


func _ready() -> void:
	handler = _on_hit


func is_cut() -> bool:
	return _cut_left > 0


func hold_open(ticks: int) -> void:
	_cut_left = ticks


func mend() -> void:
	_cut_left = 0


## Во второй фазе до печати нужно допрыгнуть.
func rise() -> void:
	_rise_left = RISE


func _physics_process(_delta: float) -> void:
	_cut_left = maxi(_cut_left - 1, 0)
	if _rise_left > 0.0:
		_rise_left -= RISE_SPEED
		position.y -= RISE_SPEED
	queue_redraw()


func _on_hit(_hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_cut():
		return HitInfo.Result.IGNORED
	_cut_left = MEND_TICKS
	CombatEvents.sound_requested.emit(&"thread_snap", global_position)
	return HitInfo.Result.HIT


func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var center := Vector2(0.0, -24.0)
	if not is_cut():
		Glow.draw(self, center, 40.0 + beat * 8.0, Color(tint, 0.5))
	var color := Color(tint, 0.35) if is_cut() else tint
	draw_circle(center, 15.0, Color(0.05, 0.04, 0.09, 0.9))
	draw_arc(center, 14.0, 0.0, TAU, 32, color, 2.0)
	for i in 4: # знак печати: крест из скоб
		var side := Vector2.RIGHT.rotated(i * PI * 0.5 + PI * 0.25)
		var shift := side * (5.0 if is_cut() else 1.0)
		draw_line(center + shift + side * 2.0, center + shift + side * 9.0, color, 3.0)
	if is_cut(): # сколько осталось, чтобы разбить вторую
		draw_arc(center, 19.0, -PI * 0.5, -PI * 0.5 + TAU * minf(float(_cut_left) / MEND_TICKS, 1.0), 32, Color(1.0, 0.95, 0.8), 2.0)
	elif is_awake:
		var tip := center + Vector2(0.0, -24.0 - roundf(beat * 4.0))
		draw_colored_polygon([tip, tip + Vector2(-6, -8), tip + Vector2(6, -8)], Color(1.0, 0.92, 0.78))
