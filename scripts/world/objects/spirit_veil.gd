class_name SpiritVeil
extends StaticBody2D
## Завеса духов: Эхо проходит, Рэй — нет. Пройти можно обменом местами.
## Работает за счёт слоя «spirit_veil»: он есть в маске Рэя, но не Эхо.

const WIDTH := 12.0

@export var height: float = 64.0

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-WIDTH * 0.5, -height, WIDTH, height), Color(0.35, 0.3, 0.85, 0.22))
	for i in 5:
		var x := -WIDTH * 0.5 + 1.0 + i * 2.5
		var points := PackedVector2Array()
		var y := 0.0
		while y <= height:
			points.append(Vector2(x + sin(_time * 2.2 + y * 0.12 + i) * 1.6, -y).round())
			y += 4.0
		draw_polyline(points, Color(0.55, 0.6, 1.0, 0.35 + 0.2 * sin(_time * 1.7 + i * 2.0)), 1.0)
