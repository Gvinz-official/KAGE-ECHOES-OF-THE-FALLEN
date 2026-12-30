class_name SkyByFlag
extends Node2D
## Меняет фон комнаты, когда в прогрессе появляется флаг: над морем светает.
## Дети — готовые фоны: первый виден всегда, второй проступает поверх него.
const CHANGE_TIME := 5.0

## Второй фон виден, когда есть этот флаг…
@export var flag: StringName
## …и пока нет этого. Пусто — навсегда.
@export var until_flag: StringName

var _part: float = 0.0

@onready var _room := owner as Room


func _ready() -> void:
	_part = 1.0 if is_changed() else 0.0
	_show()


func is_changed() -> bool:
	return _room.state.has_flag(flag) and (until_flag.is_empty() or not _room.state.has_flag(until_flag))


func _process(delta: float) -> void:
	var goal := 1.0 if is_changed() else 0.0
	if _part != goal:
		_part = move_toward(_part, goal, delta / CHANGE_TIME)
		_show()


func _show() -> void:
	var before := get_child(0) as CanvasItem
	var after := get_child(1) as CanvasItem
	before.visible = _part < 1.0
	after.visible = _part > 0.0
	after.modulate.a = _part
