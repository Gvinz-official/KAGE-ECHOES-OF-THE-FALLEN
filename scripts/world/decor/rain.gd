class_name Rain
extends Node2D
## Дождь над крышами: косые капли и брызги. Только вид.
@export var size: Vector2 = Vector2(640.0, 320.0)


func _ready() -> void:
	z_index = 3


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.001
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var from := maxf(view.position.x - global_position.x - 40.0, 0.0)
	var to := minf(view.end.x - global_position.x + 40.0, size.x)
	for i in 110:
		var part := fposmod(i * 0.618 + time * (1.5 + (i % 5) * 0.16), 1.0)
		var x := from + fposmod(i * 0.377, 1.0) * (to - from) - part * 46.0
		var y := part * size.y
		var length := 9.0 + (i % 4) * 3.0
		draw_line(Vector2(x, y), Vector2(x - length * 0.17, y + length), Color(0.62, 0.74, 0.92, 0.2 + (i % 3) * 0.07), 1.0)
	for i in 26: # брызги
		var beat := i * 0.41 + time * 2.6
		var part := fposmod(beat, 1.0)
		var x := from + fposmod(i * 0.529 + floorf(beat) * 0.237, 1.0) * (to - from)
		for side: float in [-3.0, 3.0]:
			draw_rect(Rect2(x + part * side, size.y - 1.0 - part * 4.0, 1.0, 1.0), Color(0.75, 0.86, 1.0, 0.6 * (1.0 - part)))
