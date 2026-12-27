class_name RoomTitle
extends Label
## Ненадолго показывает название комнаты при входе.

@export var room_manager: RoomManager

var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	room_manager.room_entered.connect(_show_title)


func _show_title(data: RoomData) -> void:
	text = data.display_name
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.4)
	_tween.tween_interval(1.4)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.8)
