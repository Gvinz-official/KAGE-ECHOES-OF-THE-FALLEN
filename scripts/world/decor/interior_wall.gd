class_name InteriorWall
extends Node2D
## Задняя стена помещения: закрывает фон, а небо видно только в окна.
## Картинка — два пролёта рядом: глухой и с окном. Размер берёт у комнаты.

const BAY := Vector2(160.0, 128.0)

@export var wall: Texture2D:
	set(value):
		wall = value
		queue_redraw()
## Ниже этой высоты окон нет: под водой и под землёй. 0 — окна везде.
@export var windows_until: float = 0.0


func _draw() -> void:
	var room := owner as Room
	if wall == null or room == null:
		return
	for y in ceili(room.size.y / BAY.y):
		for x in ceili(room.size.x / BAY.x):
			var has_window := (x + y) % 2 == 1 and (windows_until <= 0.0 or (y + 1) * BAY.y <= windows_until)
			draw_texture_rect_region(wall, Rect2(Vector2(x, y) * BAY, BAY), Rect2(Vector2(BAY.x if has_window else 0.0, 0.0), BAY))
