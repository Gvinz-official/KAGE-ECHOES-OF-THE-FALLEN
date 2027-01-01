class_name EndingScreen
extends Control
## Конец игры: сцена выбора, последние слова на чёрном экране и возвращение в меню.
## Прогресс сохраняется, поэтому потом можно продолжить и выбрать иначе.

const LINE_TIME := 4.6
const FADE := 0.8
const INPUT_DELAY := 1.0

@export var room_manager: RoomManager
@export var memory_scene: MemoryScene
@export var touch_controls: TouchControls
@export var music_player: MusicPlayer
@export var music: AudioStream

var ending: EndingData

var _time: float = -1.0
var _waits_epilogue: bool = false

@onready var _line: Label = $Line
@onready var _final: Control = $Final
@onready var _title: Label = $Final/Title
@onready var _summary: Label = $Final/Summary


func _ready() -> void:
	hide()
	room_manager.room_entered.connect(func(_data: RoomData) -> void: _watch_room())
	memory_scene.finished.connect(_on_scene_finished)
	_watch_room()


func _watch_room() -> void:
	if room_manager.current_room != null:
		room_manager.current_room.ending_requested.connect(play)


func play(new_ending: EndingData, point: Vector2) -> void:
	ending = new_ending
	music_player.play(music, 3.0)
	if ending.scene == null: # у конца части своей сцены нет, сразу титры
		_show_titles()
		return
	memory_scene.play(ending.scene, point)


func is_final() -> bool:
	return visible and _final.visible


func _on_scene_finished(memory: MemoryData) -> void:
	if ending == null:
		return
	if memory == ending.scene:
		_show_titles()
	elif memory == ending.epilogue: # дальше — название концовки
		get_tree().paused = true
		_time = ending.words.size() * LINE_TIME
		_line.text = ""
		show()


func _show_titles() -> void:
	touch_controls.release_all()
	get_tree().paused = true
	_time = 0.0
	_waits_epilogue = ending.epilogue != null
	_final.hide()
	_line.text = ""
	show()
	var state := room_manager.state
	_title.text = ending.title
	if not ending.summary.is_empty():
		_summary.text = ending.summary
		return
	_summary.text = "%s\n%s" % [tr("Воспоминания: %d из %d") % [
		room_manager.world.count_memories(state), room_manager.world.memories.size()], tr("Спасибо, что прошли этот путь")]
	# Имя, которое Рэй дал переписчику, не смывает даже конец игры.
	var names := {&"quest_name/as_sota": "Сота", &"quest_name/as_gen": "Гэн", &"quest_name/as_own": "Хару"}
	for flag: StringName in names:
		if state.has_flag(flag) and state.has_flag(&"quest_name/done"):
			_summary.text += "\n" + tr("Переписал набело: %s") % tr(names[flag] as String)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var index := int(_time / LINE_TIME)
	if index < ending.words.size():
		var part := _time - index * LINE_TIME
		_line.text = ending.words[index]
		_line.modulate.a = clampf(minf(part, LINE_TIME - part) / FADE, 0.0, 1.0)
		return
	if _waits_epilogue:
		_waits_epilogue = false
		hide()
		memory_scene.play_now(ending.epilogue)
		return
	if not _final.visible:
		_line.text = ""
		_final.show()
	_final.modulate.a = clampf((_time - ending.words.size() * LINE_TIME) / FADE, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	var is_press := event.is_pressed() and not event.is_echo() and (event is InputEventKey
		or event is InputEventJoypadButton or event is InputEventScreenTouch
		or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION))
	if is_press:
		_advance()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		_advance()


## Нажатие листает строки, а в конце возвращает в меню.
func _advance() -> void:
	var end := ending.words.size() * LINE_TIME
	if _time < end:
		_time = (int(_time / LINE_TIME) + 1) * LINE_TIME
	elif _time > end + INPUT_DELAY:
		room_manager.save_manager.save_if_needed()
		get_tree().paused = false
		if not ending.leaves_by.is_empty():
			_go_on()
			return
		get_tree().change_scene_to_file("res://scenes/title.tscn")


func _go_on() -> void:
	var exit_id := ending.leaves_by
	ending = null
	_time = -1.0
	hide()
	room_manager.current_room.exit_triggered.emit(exit_id)
