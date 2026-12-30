class_name WidowSpool
extends Hurtbox
## Катушка, которая держит Красную вдову в воздухе. Перерубленная нить
## через несколько секунд наматывается заново.

const WHOLE := preload("res://assets/objects/spool.png")
const CUT := preload("res://assets/objects/spool_cut.png")
const REWIND_TICKS := 180

var widow: RedWidow
## В первый подъём вдовы над катушкой прыгает стрелка.
var is_marked: bool = false
var _cut_left: int = 0


func _ready() -> void:
	handler = _on_hit


func is_cut() -> bool:
	return _cut_left > 0


func _physics_process(_delta: float) -> void:
	if _cut_left > 0:
		_cut_left -= 1
		if _cut_left == 0:
			CombatEvents.sound_requested.emit(&"thread", global_position)
	queue_redraw()


func _on_hit(_hit: HitInfo) -> HitInfo.Result:
	if is_cut() or is_queued_for_deletion():
		return HitInfo.Result.IGNORED
	_cut_left = REWIND_TICKS
	CombatEvents.sound_requested.emit(&"thread_snap", global_position)
	return HitInfo.Result.HIT


func _draw() -> void:
	draw_texture(CUT if is_cut() else WHOLE, Vector2(-12, -40))
	if is_cut(): # сколько осталось до новой нити
		var part := 1.0 - float(_cut_left) / REWIND_TICKS
		draw_arc(Vector2(0, -52), 6.0, -PI * 0.5, -PI * 0.5 + TAU * part, 20, Color(1.0, 0.35, 0.4), 2.0)
		return
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	Glow.draw(self, Vector2(0, -20), 28.0 + beat * 8.0, Color(1.0, 0.2, 0.3, 0.35 + beat * 0.25))
	if is_marked:
		var tip := Vector2(0.0, -46.0 - roundf(beat * 5.0))
		draw_colored_polygon([tip, tip + Vector2(-7, -9), tip + Vector2(7, -9)], Color(1.0, 0.9, 0.75))
	if is_instance_valid(widow):
		var to := widow.global_position + Vector2(0, -34) - global_position
		draw_line(Vector2(0, -36), to, Color(1.0, 0.2, 0.3, 0.95), 2.0)
