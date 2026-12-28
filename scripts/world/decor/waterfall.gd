class_name Waterfall
extends Node2D
## Водопад: только картинка. Точка узла — левый верхний угол.

@export var size: Vector2 = Vector2(48.0, 320.0)

const STREAKS := 22


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.001
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.26, 0.42, 0.55))
	draw_rect(Rect2(size.x * 0.2, 0.0, size.x * 0.55, size.y), Color(0.3, 0.45, 0.66, 0.35))
	for i in STREAKS:
		var x := roundf(fposmod(i * 0.618, 1.0) * (size.x - 2.0))
		var length := 26.0 + fposmod(i * 0.37, 1.0) * 60.0
		var y := fposmod(time * (190.0 + i % 5 * 34.0) + i * 97.0, size.y + length) - length
		var top := maxf(y, 0.0)
		var bottom := minf(y + length, size.y)
		if bottom > top:
			draw_rect(Rect2(x, roundf(top), 1.0 + i % 2, roundf(bottom - top)), Color(0.72, 0.84, 0.98, 0.3 + i % 3 * 0.12))
	for i in 9: # пена внизу
		var part := fposmod(time * 0.9 + i * 0.29, 1.0)
		draw_circle(Vector2(size.x * (i + 0.5) / 9.0, size.y - part * 9.0), 4.0 * (1.0 - part) + 1.0, Color(0.8, 0.9, 1.0, 0.5 * (1.0 - part)))
