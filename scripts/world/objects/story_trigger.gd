class_name StoryTrigger
extends Node
## Ставит флаг, когда Рэй входит в комнату и всё нужное уже случилось.

@export var requires: Array[StringName]
@export var sets: StringName


func _ready() -> void:
	var state := (owner as Room).state
	if requires.all(state.has_flag):
		state.set_flag.call_deferred(sets)
