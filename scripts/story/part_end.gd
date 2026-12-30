class_name PartEnd
extends Node
## Когда последний разговор части закончен, начинается её финал: титры на чёрном.

@export var flag: StringName
@export var ending: EndingData
@export var point: Marker2D

var _is_done: bool = false

@onready var _room := owner as Room


func _ready() -> void:
	_is_done = _room.state.has_flag(ending.flag)
	_room.state.changed.connect(_check)
	_check() # игру могли закрыть между разговором и титрами


func _check() -> void:
	if _is_done or not _room.state.has_flag(flag):
		return
	_is_done = true
	_play.call_deferred()


func _play() -> void:
	_room.state.set_flag(ending.flag)
	_room.ending_requested.emit(ending, point.global_position)
