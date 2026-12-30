class_name QuestKeeper
extends Node
## Следит за заданиями и сообщает, когда одно из них сдвинулось.

## is_done — это была последняя запись.
signal advanced(quest: QuestData, task: String, is_new: bool, is_done: bool)

@export var save_manager: SaveManager

## Последняя запись каждого задания: пусто — ещё не взято.
var _tasks: Dictionary[StringName, String] = {}


func _ready() -> void:
	for id in QuestData.ORDER:
		_tasks[id] = _get_task(QuestData.find(id))
	save_manager.state.changed.connect(_check)


func _check() -> void:
	for id in QuestData.ORDER:
		var quest := QuestData.find(id)
		var task := _get_task(quest)
		if task != _tasks[id]:
			var is_new := _tasks[id].is_empty()
			_tasks[id] = task
			advanced.emit(quest, task, is_new, quest.is_done(save_manager.state))


func _get_task(quest: QuestData) -> String:
	return quest.get_task(save_manager.state) if quest.get_progress(save_manager.state) > 0 else ""
