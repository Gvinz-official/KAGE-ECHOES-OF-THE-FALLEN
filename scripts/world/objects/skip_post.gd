class_name SkipPost
extends UpPrompt
## Фонарь у входа в учебный двор: кто уже умеет, уходит сразу в додзё.

@export var exit_id: StringName = &"east"

const LANTERN := preload("res://assets/props/stone_lantern.png")


func _draw() -> void:
	Glow.draw(self, Vector2(0, -32), 34.0, Color(0.4, 0.7, 1.0, 0.4))
	draw_texture(LANTERN, Vector2(-12, -48))


func _use() -> void:
	_room.exit_triggered.emit(exit_id)
