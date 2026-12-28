class_name Glow
extends RefCounted
## Мягкое пиксельное свечение. Обычная картинка, поэтому для телефона дешевле,
## чем настоящие источники света Godot.

const TEXTURE := preload("res://assets/effects/glow.png")


static func draw(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_texture_rect(TEXTURE, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## Свечение отдельным узлом — для фонарей.
static func create(radius: float, color: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.scale = Vector2.ONE * radius * 2.0 / TEXTURE.get_width()
	sprite.modulate = color
	return sprite
