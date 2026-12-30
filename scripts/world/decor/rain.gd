class_name Rain
extends Node2D
## Дождь: косые капли и брызги на нижнем крае. Только вид.
@export var size: Vector2 = Vector2(640.0, 320.0)
## С этим флагом дождь кончился.
@export var calm_flag: StringName

@onready var _room := owner as Room


func _ready() -> void:
	z_index = 3
	if not calm_flag.is_empty():
		_room.state.changed.connect(_update)
		_update()


func _update() -> void:
	visible = not _room.state.has_flag(calm_flag)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.001
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var from := maxf(view.position.x - global_position.x - 40.0, 0.0)
	var to := minf(view.end.x - global_position.x + 40.0, size.x)
	var top := clampf(view.position.y - global_position.y - 20.0, 0.0, size.y)
	var bottom := clampf(view.end.y - global_position.y + 20.0, 0.0, size.y)
	for i in 110:
		var part := fposmod(i * 0.618 + time * (1.5 + (i % 5) * 0.16), 1.0)
		var x := from + fposmod(i * 0.377, 1.0) * (to - from) - part * 46.0
		var y := top + part * (bottom - top)
		var length := 9.0 + (i % 4) * 3.0
		draw_line(Vector2(x, y), Vector2(x - length * 0.17, y + length), Color(0.62, 0.74, 0.92, 0.2 + (i % 3) * 0.07), 1.0)
	for i in 26: # брызги
		var beat := i * 0.41 + time * 2.6
		var part := fposmod(beat, 1.0)
		var x := from + fposmod(i * 0.529 + floorf(beat) * 0.237, 1.0) * (to - from)
		for side: float in [-3.0, 3.0]:
			draw_rect(Rect2(x + part * side, size.y - 1.0 - part * 4.0, 1.0, 1.0), Color(0.75, 0.86, 1.0, 0.6 * (1.0 - part)))
