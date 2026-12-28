class_name MemoryStone
extends Area2D
## Камень памяти: показывает короткую надпись, когда Рэй рядом.

@export_multiline var text: String

@onready var _label: Label = $Label

var _tween: Tween


func _ready() -> void:
	_label.text = text
	_label.modulate.a = 0.0
	body_entered.connect(func(_body: Node2D) -> void: _fade(1.0))
	body_exited.connect(func(_body: Node2D) -> void: _fade(0.0))


func _fade(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, ^"modulate:a", alpha, 0.35)


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(-7, -20), Vector2(-3, -25),
		Vector2(4, -24), Vector2(7, -18), Vector2(8, 0)]), Color(0.21, 0.22, 0.34))
	draw_line(Vector2(-7, -20), Vector2(-3, -25), Color(0.42, 0.46, 0.68), 1.0)
	for i in 3:
		draw_rect(Rect2(-3 + i % 2, -18 + i * 5, 5 - i, 1), Color(0.5, 0.78, 1.0))
