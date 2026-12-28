class_name ArenaGate
extends Gate
## Решётка арены: открыта, пока BossArena её не закроет.

var is_closed: bool = false


func _ready() -> void:
	openness = 1.0
	_shape.disabled = true


func _wants_open() -> bool:
	return not is_closed
