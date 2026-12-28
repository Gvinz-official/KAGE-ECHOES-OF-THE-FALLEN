class_name FlagLever
extends Hurtbox
## Рычаг: удар клинка (Рэя или Эхо) навсегда открывает дверь с тем же флагом.

@export var flag: StringName

@onready var _room := owner as Room


func _ready() -> void:
	handler = _on_hit


func _on_hit(_hit: HitInfo) -> HitInfo.Result:
	if _room.state.has_flag(flag):
		return HitInfo.Result.IGNORED
	_room.state.set_flag(flag)
	queue_redraw()
	return HitInfo.Result.HIT


func _draw() -> void:
	var is_on := _room.state.has_flag(flag)
	draw_rect(Rect2(-8, -5, 16, 5), Color(0.26, 0.26, 0.42))
	var tip := Vector2(8 if is_on else -8, -22)
	draw_line(Vector2(0, -4), tip, Color(0.46, 0.48, 0.66), 3.0)
	draw_circle(tip, 4.0, Color(0.5, 0.85, 1.0) if is_on else Color(0.75, 0.25, 0.3))
