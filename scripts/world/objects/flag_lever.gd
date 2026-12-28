class_name FlagLever
extends Hurtbox
## Рычаг: удар клинка (Рэя или Эхо) навсегда открывает дверь с тем же флагом.

const ON := preload("res://assets/objects/lever_on.png")
const OFF := preload("res://assets/objects/lever_off.png")

@export var flag: StringName

@onready var _room := owner as Room


func _ready() -> void:
	handler = _on_hit


func _on_hit(_hit: HitInfo) -> HitInfo.Result:
	if _room.state.has_flag(flag):
		return HitInfo.Result.IGNORED
	_room.state.set_flag(flag)
	CombatEvents.sound_requested.emit(&"lever", global_position)
	queue_redraw()
	return HitInfo.Result.HIT


func _draw() -> void:
	var is_on := _room.state.has_flag(flag)
	draw_texture(ON if is_on else OFF, Vector2(-12, -30))
	Glow.draw(self, Vector2(7 if is_on else -7, -23), 12.0, Color(0.4, 0.8, 1.0, 0.5) if is_on else Color(1.0, 0.25, 0.25, 0.4))
