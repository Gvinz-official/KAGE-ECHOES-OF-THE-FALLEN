class_name MemoryStone
extends Area2D
## Камень памяти: показывает короткую надпись, когда Рэй рядом.

const STONE := preload("res://assets/objects/memory_stone.png")

@export_multiline var text: String

@onready var _label: Label = $Label

var _tween: Tween


func _ready() -> void:
	_label.text = text
	_label.modulate.a = 0.0
	_label.z_index = 3 # выше света комнаты
	var room := owner as Room
	if room != null: # камень у края комнаты: надпись не должна уйти за экран
		_label.global_position.x = clampf(_label.global_position.x, 8.0, maxf(room.size.x - _label.size.x - 8.0, 8.0))
	body_entered.connect(func(_body: Node2D) -> void: _fade(1.0))
	body_exited.connect(func(_body: Node2D) -> void: _fade(0.0))


func _fade(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, ^"modulate:a", alpha, 0.35)


func _draw() -> void:
	Glow.draw(self, Vector2(0, -14), 22.0, Color(0.4, 0.7, 1.0, 0.35))
	draw_texture(STONE, Vector2(-10, -28))
