class_name MapScreen
extends Control
## Экран карты: пауза, перетаскивание, масштаб двумя пальцами или колесом.
## У святилища он же показывает, куда можно перейти (is_travelling).

const KEY_PAN_SPEED := 260.0
const WHEEL_STEP := 1.15
## Полосы сверху и снизу заняты надписями и кнопками.
const EDGE := 58.0

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var is_travelling: bool = false
## Журнал открыли прямо из игры: закроется он — закроется и карта под ним.
var _is_journal_only: bool = false

var _fingers: Dictionary[int, Vector2] = {}

@onready var view: MapView = $View
@onready var _settings: SettingsScreen = $SettingsScreen
@onready var _moves: MovesScreen = $MovesScreen
@onready var _journal: JournalScreen = $JournalScreen
@onready var _region_label: Label = $Region
@onready var _progress_label: Label = $Progress


func _ready() -> void:
	hide()
	($Buttons/Close as Button).pressed.connect(close)
	($Buttons/Center as Button).pressed.connect(func() -> void: view.center_on_player())
	($Buttons/ZoomIn as Button).pressed.connect(func() -> void: view.zoom_at(1.3, view.size * 0.5))
	($Buttons/ZoomOut as Button).pressed.connect(func() -> void: view.zoom_at(1.0 / 1.3, view.size * 0.5))
	($Buttons/Settings as Button).pressed.connect(_settings.open)
	($Buttons/Moves as Button).pressed.connect(func() -> void: _moves.open(room_manager.state))
	($Buttons/Journal as Button).pressed.connect(func() -> void: _journal.open(room_manager.state))
	_journal.closed.connect(func() -> void:
		if _is_journal_only:
			close())
	($Buttons/Exit as Button).pressed.connect(_exit_to_title)
	($Buttons/Previous as Button).pressed.connect(_step_destination.bind(-1))
	($Buttons/Next as Button).pressed.connect(_step_destination.bind(1))
	($Buttons/Go as Button).pressed.connect(_travel)
	_set_travelling(false)
	room_manager.room_entered.connect(func(_data: RoomData) -> void: _watch_room())
	_watch_room.call_deferred() # первая комната появится чуть позже


func open() -> void:
	if visible or get_tree().paused or room_manager.is_changing() or room_manager.player.health.current == 0:
		return
	touch_controls.release_all()
	view.world = room_manager.world
	view.state = room_manager.state
	view.current_room = room_manager.current_data.id
	view.player_part = (room_manager.player.global_position
		/ Vector2(room_manager.current_room.size)).clamp(Vector2.ZERO, Vector2.ONE)
	_region_label.text = room_manager.world.get_region(room_manager.current_data.region_id).display_name
	_show_progress()
	show()
	view.center_on_player()
	get_tree().paused = true


func _show_progress() -> void:
	_progress_label.text = tr("Исследовано: %d%%") % roundi(
		room_manager.world.get_exploration(room_manager.state) * 100.0)


## Журнал заданий одной кнопкой, без карты.
func open_journal() -> void:
	if not visible:
		open()
		_is_journal_only = visible
	if visible and not is_travelling:
		_journal.open(room_manager.state)


## Открыть карту у святилища, чтобы выбрать другое.
func open_travel() -> void:
	open()
	if not visible:
		return
	_set_travelling(true)
	_step_destination(1)


func _watch_room() -> void:
	var room := room_manager.current_room
	if room != null and not room.travel_requested.is_connected(open_travel):
		room.travel_requested.connect(open_travel)


func _set_travelling(value: bool) -> void:
	is_travelling = value
	for id: String in ["Previous", "Next", "Go"]:
		($Buttons.get_node(id) as Button).visible = value
	for id: String in ["Center", "Journal", "Moves", "Settings", "Exit"]:
		($Buttons.get_node(id) as Button).visible = not value
	if not value:
		view.destination = &""


## Святилища в порядке мира, кроме того, у которого Рэй стоит.
func get_destinations() -> Array[StringName]:
	var result: Array[StringName] = []
	for data in room_manager.world.rooms:
		if data.has_checkpoint and data.id in room_manager.state.shrines and data.id != room_manager.current_data.id:
			result.append(data.id)
	return result


func _step_destination(step: int) -> void:
	var list := get_destinations()
	if list.is_empty():
		return
	var index := list.find(view.destination)
	_choose(list[0] if index < 0 else list[posmod(index + step, list.size())])
	view.center_on_room(view.destination)


func _choose(room_id: StringName) -> void:
	view.destination = room_id
	var data := room_manager.world.get_room(room_id)
	_region_label.text = data.display_name
	_progress_label.text = tr("Куда идти? %s") % tr(room_manager.world.get_region(data.region_id).display_name)


func _pick_room_at(point: Vector2) -> void:
	if not is_travelling or point.y < EDGE or point.y > size.y - EDGE:
		return
	var room_id := view.find_room_at(point)
	if room_id in get_destinations():
		_choose(room_id)


func _travel() -> void:
	var room_id := view.destination
	close()
	CombatEvents.sound_requested.emit(&"checkpoint", room_manager.player.global_position)
	room_manager.travel(room_id)


func close() -> void:
	if not visible:
		return
	_is_journal_only = false
	_set_travelling(false)
	_fingers.clear()
	hide()
	get_tree().paused = false


func _exit_to_title() -> void:
	room_manager.save_manager.save_if_needed()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _is_covered() -> bool:
	return _settings.visible or _moves.visible or _journal.visible


func _process(delta: float) -> void:
	if _is_covered():
		return # клавиши сейчас у открытого экрана
	if visible and (Input.is_action_just_pressed(&"map") or Input.is_action_just_pressed(&"ui_cancel")):
		close()
	elif Input.is_action_just_pressed(&"map"):
		open()
	elif Input.is_action_just_pressed(&"journal"):
		open_journal()
	if visible and is_travelling:
		if Input.is_action_just_pressed(&"move_right"):
			_step_destination(1)
		elif Input.is_action_just_pressed(&"move_left"):
			_step_destination(-1)
		elif Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"light_attack"):
			_travel()
	elif visible:
		var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if direction != Vector2.ZERO:
			view.pan(-direction * KEY_PAN_SPEED * delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and visible:
		_show_progress() # язык меняют в настройках поверх карты
		view.queue_redraw()
	# «Назад» на Android закрывает карту, а не игру.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		open() # игру свернули — после возвращения Рэй не стоит под ударами
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not _is_covered():
		if visible:
			close()
		else:
			open()


func _input(event: InputEvent) -> void:
	if not visible or _is_covered():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_fingers[touch.index] = touch.position
			_pick_room_at(touch.position)
		else:
			_fingers.erase(touch.index)
	elif event is InputEventScreenDrag:
		_drag_finger(event as InputEventScreenDrag)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_handle_mouse(event as InputEventMouse)


func _drag_finger(drag: InputEventScreenDrag) -> void:
	if not _fingers.has(drag.index):
		return
	if _fingers.size() == 1:
		view.pan(drag.relative)
	elif _fingers.size() == 2:
		var other := Vector2.ZERO
		for finger in _fingers:
			if finger != drag.index:
				other = _fingers[finger]
		var before := _fingers[drag.index].distance_to(other)
		if before > 1.0:
			view.zoom_at(drag.position.distance_to(other) / before, (drag.position + other) * 0.5)
		view.pan(drag.relative * 0.5)
	_fingers[drag.index] = drag.position


func _handle_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		view.pan((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and event.pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_pick_room_at(event.position)
		elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
			view.zoom_at(WHEEL_STEP, event.position)
		elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom_at(1.0 / WHEEL_STEP, event.position)
