class_name LeavingSoul
extends Node2D
## Сломанный клинок и душа, которая из него уходит. Видны, когда есть флаг.
const FLIGHT := 5.0

@export var flag: StringName

var _since: float = 0.0
var _is_new: bool = false

@onready var _room := owner as Room


func _ready() -> void:
	visible = _room.state.has_flag(flag)
	_room.state.changed.connect(func() -> void:
		if not visible and _room.state.has_flag(flag):
			visible = true
			_is_new = true)


func _process(delta: float) -> void:
	if visible:
		_since += delta
		queue_redraw()


func _draw() -> void:
	draw_line(Vector2(-13.0, -1.0), Vector2(-3.0, -2.0), Color(0.78, 0.82, 0.92), 2.0)
	draw_line(Vector2(4.0, -1.0), Vector2(12.0, -3.0), Color(0.78, 0.82, 0.92), 2.0)
	draw_line(Vector2(12.0, -3.0), Vector2(17.0, -4.0), Color(0.45, 0.2, 0.22), 3.0)
	if not _is_new or _since > FLIGHT:
		return
	var part := _since / FLIGHT
	var at := Vector2(sin(_since * 2.4) * 14.0, -12.0 - part * part * 210.0)
	Glow.draw(self, at, 40.0, Color(0.6, 0.86, 1.0, 0.8 * (1.0 - part)))
	draw_circle(at, 3.0, Color(0.95, 1.0, 1.0, 1.0 - part))
