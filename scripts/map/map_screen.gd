class_name MapScreen
extends Control
## Экран карты: пауза, перетаскивание, масштаб двумя пальцами или колесом.

const KEY_PAN_SPEED := 260.0
const WHEEL_STEP := 1.15

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var _fingers: Dictionary[int, Vector2] = {}

@onready var view: MapView = $View
@onready var _settings: SettingsScreen = $SettingsScreen
@onready var _region_label: Label = $Region
@onready var _progress_label: Label = $Progress


func _ready() -> void:
	hide()
	($Buttons/Close as Button).pressed.connect(close)
	($Buttons/Center as Button).pressed.connect(func() -> void: view.center_on_player())
	($Buttons/ZoomIn as Button).pressed.connect(func() -> void: view.zoom_at(1.3, view.size * 0.5))
	($Buttons/ZoomOut as Button).pressed.connect(func() -> void: view.zoom_at(1.0 / 1.3, view.size * 0.5))
	($Buttons/Settings as Button).pressed.connect(_settings.open)
	($Buttons/Exit as Button).pressed.connect(_exit_to_title)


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
	_progress_label.text = "Исследовано: %d%%" % roundi(
		room_manager.world.get_exploration(room_manager.state) * 100.0)
	show()
	view.center_on_player()
	get_tree().paused = true


func close() -> void:
	if not visible:
		return
	_fingers.clear()
	hide()
	get_tree().paused = false


func _exit_to_title() -> void:
	room_manager.save_manager.save_if_needed()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _process(delta: float) -> void:
	if _settings.visible:
		return # клавиши сейчас у настроек
	if Input.is_action_just_pressed(&"map"):
		if visible:
			close()
		else:
			open()
	if visible:
		var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if direction != Vector2.ZERO:
			view.pan(-direction * KEY_PAN_SPEED * delta)


func _notification(what: int) -> void:
	# «Назад» на Android закрывает карту, а не игру.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		open() # игру свернули — после возвращения Рэй не стоит под ударами
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not _settings.visible:
		if visible:
			close()
		else:
			open()


func _input(event: InputEvent) -> void:
	if not visible or _settings.visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_fingers[touch.index] = touch.position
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
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
			view.zoom_at(WHEEL_STEP, event.position)
		elif (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom_at(1.0 / WHEEL_STEP, event.position)
