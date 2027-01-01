class_name StoryChain
extends Node
## Разговоры, которые идут один за другим сами, с паузами: длинная сцена из коротких частей.
## Каждый разговор ставит свой флаг, поэтому прерванную сцену игра продолжит с того же места.
@export var starts_with: StringName
@export var dialogues: Array[DialogueData]
@export var pause_ticks: int = 70

var _wait: int = 0
var _asked: DialogueData

@onready var _room := owner as Room


func _ready() -> void:
	_wait = pause_ticks


func get_next() -> DialogueData:
	if not _room.state.has_flag(starts_with):
		return null
	for dialogue in dialogues:
		if not _room.state.has_flag(dialogue.sets):
			return dialogue if dialogue.fits(_room.state) else null
	return null


func _physics_process(_delta: float) -> void:
	var next := get_next()
	if next == null or next == _asked:
		_wait = pause_ticks
		return
	_wait -= 1
	if _wait > 0:
		return
	_asked = next
	_wait = pause_ticks
	_room.dialogue_requested.emit(next)
