class_name MemoryScene
extends Control
## Показывает воспоминание поверх комнаты. Игра в это время на паузе.
## Первое нажатие показывает подсказку, второе — пропускает: случайно не пропустишь.

signal finished(memory: MemoryData)

const GHOST := preload("res://resources/memories/ghost.gdshader")
const FADE := 0.7
## Кнопки, зажатые в бою, не должны закрыть сцену сразу.
const INPUT_DELAY := 0.6
const FLOOR_RANGE := Vector2(120.0, 258.0)
const SIDE_MARGIN := 80.0

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var data: MemoryData
var time: float = 0.0

var _pending: MemoryData
var _pending_point: Vector2
var _ghosts: Array[Sprite2D] = []
var _origin: Vector2
var _backdrop: Array[Node2D] = []
var _skip_requested: bool = false

@onready var _stage: Node2D = $Stage
@onready var _title: Label = $Title
@onready var _count: Label = $Count
@onready var _line: Label = $Line
@onready var _hint: Label = $Hint


func _ready() -> void:
	hide()
	room_manager.room_entered.connect(func(_data: RoomData) -> void: _watch_room())
	_watch_room()


## Сразу, без ожидания: сцена после последних слов, когда игра уже на паузе.
func play_now(memory: MemoryData) -> void:
	_pending = memory
	_pending_point = Vector2.ZERO
	_start()


## point — место на полу комнаты, вокруг которого появятся силуэты.
func play(memory: MemoryData, point: Vector2) -> void:
	_pending = memory
	_pending_point = point


func is_playing() -> bool:
	return data != null


func _watch_room() -> void:
	if room_manager.current_room != null:
		room_manager.current_room.memory_requested.connect(play)


func _process(delta: float) -> void:
	if data == null:
		# Ждём, пока закончится переход и закроются другие экраны.
		if _pending != null and not get_tree().paused and not room_manager.is_changing() \
				and room_manager.player.health.current > 0:
			_start()
		return
	time += delta
	if _skip_requested or time >= data.get_duration():
		_finish()
		return
	_update()


func _start() -> void:
	data = _pending
	_pending = null
	time = 0.0
	_skip_requested = false
	touch_controls.release_all()
	get_tree().paused = true
	var on_screen := get_viewport().get_canvas_transform() * _pending_point
	_origin = Vector2(clampf(on_screen.x, SIDE_MARGIN, maxf(size.x - SIDE_MARGIN, SIDE_MARGIN)),
		clampf(on_screen.y, FLOOR_RANGE.x, FLOOR_RANGE.y)).round()
	var is_now := not data.backdrop.is_empty()
	if is_now:
		_origin = Vector2(roundf(size.x * 0.5), 250.0)
		_build_backdrop()
	for actor in data.actors:
		var ghost := Sprite2D.new()
		if not is_now:
			ghost.material = ShaderMaterial.new()
			(ghost.material as ShaderMaterial).shader = GHOST
		ghost.visible = actor.needs.is_empty() or room_manager.state.has_flag(actor.needs)
		_stage.add_child(ghost)
		_ghosts.append(ghost)
	_title.text = data.title
	_count.text = tr("Воспоминания: %d из %d") % [
		room_manager.world.count_memories(room_manager.state), room_manager.world.memories.size()]
	_count.visible = not data.flag.is_empty() # сцена концовки — не воспоминание
	_hint.hide()
	show()
	_update()
	CombatEvents.sound_requested.emit(&"memory", _pending_point)


## Задник шире экрана: на длинных телефонах видно больше по бокам.
func _build_backdrop() -> void:
	for i in data.backdrop.size():
		var texture := data.backdrop[i]
		for side: int in [-1, 0, 1]:
			var part := Sprite2D.new()
			part.texture = texture
			part.centered = false
			part.position = Vector2(_origin.x + (side - 0.5) * texture.get_width(), data.backdrop_y[i]).round()
			_stage.add_child(part)
			_backdrop.append(part)
	var ground := Polygon2D.new()
	ground.polygon = PackedVector2Array([Vector2(-200.0, _origin.y), Vector2(size.x + 200.0, _origin.y), Vector2(size.x + 200.0, size.y), Vector2(-200.0, size.y)])
	ground.color = data.ground
	_stage.add_child(ground)
	_backdrop.append(ground)
	if data.prop != null:
		var thing := Sprite2D.new()
		thing.texture = data.prop
		thing.position = (_origin - Vector2(0.0, data.prop.get_height() * 0.5)).round()
		_stage.add_child(thing)
		_backdrop.append(thing)


func _finish() -> void:
	for ghost in _ghosts:
		ghost.queue_free()
	_ghosts.clear()
	for item in _backdrop:
		item.queue_free()
	_backdrop.clear()
	var memory := data
	data = null
	hide()
	get_tree().paused = false
	finished.emit(memory)


func _update() -> void:
	modulate.a = minf(minf(time, data.get_duration() - time) / FADE, 1.0)
	for i in _ghosts.size():
		var actor := data.actors[i]
		var ghost := _ghosts[i]
		ghost.texture = actor.get_texture(time)
		ghost.flip_h = actor.looks_left if not actor.is_walking(time) else actor.walk_to < actor.x
		ghost.modulate.a = actor.get_alpha(time)
		var bob := sin(time * 2.0 + i * 1.7) * 3.0 if actor.lift > 0.0 else 0.0
		ghost.position = (_origin + Vector2(actor.get_x(time),
			1.0 - ghost.texture.get_height() * 0.5 - actor.lift + bob)).round()
	var index := data.get_line_index(time)
	_line.text = data.lines[index] if index >= 0 else ""
	var since := time - MemoryData.FIRST_LINE - index * MemoryData.LINE_TIME
	_line.modulate.a = clampf(minf(since, MemoryData.LINE_TIME + 0.2 - since) / 0.5, 0.0, 1.0) \
		if index < data.lines.size() - 1 else clampf(since / 0.5, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if data == null:
		return
	# Ни одно нажатие не должно дойти до карты и кнопок под сценой.
	get_viewport().set_input_as_handled()
	var is_press := event.is_pressed() and not event.is_echo() and (event is InputEventKey
		or event is InputEventJoypadButton or event is InputEventScreenTouch
		or (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION))
	if is_press:
		_request_skip()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and data != null:
		_request_skip()


func _request_skip() -> void:
	if time < INPUT_DELAY:
		return
	if _hint.visible:
		_skip_requested = true
	_hint.show()
