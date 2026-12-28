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
	Glow.draw(self, Vector2(0, -height * 0.5), height * 0.62, Color(0.4, 0.35, 1.0, 0.35))
	draw_rect(Rect2(-WIDTH * 0.5, -height, WIDTH, height), Color(0.35, 0.3, 0.85, 0.2))
	for i in 7:
		var points := PackedVector2Array()
		var x := -WIDTH * 0.5 + i * 2.0
		var y := 0.0
		while y <= height:
			points.append(Vector2(x + sin(_time * 2.2 + y * 0.12 + i) * 2.2, -y).round())
			y += 4.0
		draw_polyline(points, Color(0.6, 0.62, 1.0, 0.3 + 0.25 * sin(_time * 1.7 + i * 2.0)), 1.0)
	# Искры медленно поднимаются вдоль завесы.
	for i in 6:
		var rise := fmod(_time * (9.0 + i * 2.0) + i * 23.0, height)
		draw_rect(Rect2(Vector2(sin(_time + i * 2.3) * 7.0, -rise).round(), Vector2(1, 2)), Color(0.85, 0.9, 1.0, 1.0 - rise / height))
