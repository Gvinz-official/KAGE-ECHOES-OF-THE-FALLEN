class_name QuestKeeper
extends Node
## Следит за заданиями и сообщает, когда одно из них сдвинулось.

signal advanced(quest: QuestData, progress: int)

@export var save_manager: SaveManager

var _progress: Dictionary[StringName, int] = {}


func _ready() -> void:
	for id in QuestData.ORDER:
		_progress[id] = QuestData.find(id).get_progress(save_manager.state)
	save_manager.state.changed.connect(_check)


func _check() -> void:
	for id in QuestData.ORDER:
		var quest := QuestData.find(id)
		var progress := quest.get_progress(save_manager.state)
		if progress != _progress[id]:
			_progress[id] = progress
			advanced.emit(quest, progress)
