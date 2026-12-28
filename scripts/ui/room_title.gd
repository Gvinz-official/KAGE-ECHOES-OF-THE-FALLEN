class_name RoomTitle
extends Label
## Ненадолго показывает название комнаты или новую способность.

@export var room_manager: RoomManager

var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	room_manager.room_entered.connect(func(data: RoomData) -> void: show_text(data.display_name, 1.4))
	room_manager.save_manager.state.ability_unlocked.connect(_show_ability)


func _show_ability(id: StringName) -> void:
	var ability := AbilityData.find(id)
	show_text("%s\n%s" % [ability.display_name, ability.description], 5.0)


func show_text(message: String, seconds: float) -> void:
	text = message
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.4)
	_tween.tween_interval(seconds)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.8)
