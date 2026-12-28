class_name SaveManager
extends Node
## Держит WorldState и сохраняет его после каждого изменения.
## Несколько изменений за один кадр дают одну запись.

const DEFAULT_PATH := "user://save_1.json"

@export var save_path: String = DEFAULT_PATH

var state: WorldState

var _is_dirty: bool = false


func _ready() -> void:
	state = WorldState.from_dict(SaveStorage.read(save_path))
	state.changed.connect(func() -> void: _is_dirty = true)


func _process(_delta: float) -> void:
	save_if_needed()


func save_if_needed() -> void:
	if _is_dirty:
		_is_dirty = false
		SaveStorage.write(save_path, state.to_dict())


func _notification(what: int) -> void:
	# Android может закрыть свёрнутую игру без предупреждения.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST,
			NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE] and state != null:
		save_if_needed()
