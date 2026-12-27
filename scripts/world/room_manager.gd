class_name RoomManager
extends Node
## Держит в памяти одну текущую комнату и выполняет переходы между ними.

signal room_entered(data: RoomData)

const FADE_TIME := 0.16
## Насколько ниже комнаты нужно упасть, чтобы вернуться к последнему входу.
const FALL_MARGIN := 96.0
## Сколько секунд видна смерть, прежде чем Рэй вернётся ко входу.
const DEATH_PAUSE := 1.1

@export var world: WorldGraph
@export var player: Player
@export var camera: RoomCamera
@export var room_container: Node2D
@export var fader: ScreenFader

var current_room: Room
var current_data: RoomData

var _last_exit_id: StringName
var _is_changing: bool = false


func _ready() -> void:
	_load_room(world.start_room)
	var start := current_room.get_node("PlayerStart") as Marker2D
	_place_player(start.global_position, 1)
	player.died.connect(_on_player_died)


func _physics_process(_delta: float) -> void:
	if not _is_changing and player.global_position.y > current_room.size.y + FALL_MARGIN:
		_respawn()


func is_changing() -> bool:
	return _is_changing


## Пустой exit_id — появиться в точке PlayerStart.
func change_room(room_id: StringName, exit_id: StringName) -> void:
	if _is_changing:
		return
	_is_changing = true
	await _switch_room(room_id, exit_id)


func _switch_room(room_id: StringName, exit_id: StringName) -> void:
	player.set_active(false)
	await fader.fade_out(FADE_TIME)

	_load_room(room_id)
	_last_exit_id = exit_id
	_respawn()

	player.set_active(true)
	_is_changing = false
	fader.fade_in(FADE_TIME)


func _load_room(room_id: StringName) -> void:
	var data := world.get_room(room_id)
	assert(data != null, "Комнаты нет в WorldGraph: %s" % room_id)
	if current_room != null:
		room_container.remove_child(current_room)
		current_room.queue_free()
	current_data = data
	current_room = (load(data.scene_path) as PackedScene).instantiate() as Room
	current_room.exit_triggered.connect(_on_exit_triggered)
	room_container.add_child(current_room)
	room_entered.emit(data)


func _place_at_exit(exit_id: StringName) -> void:
	_last_exit_id = exit_id
	var room_exit := current_room.find_exit(exit_id)
	assert(room_exit != null, "В комнате %s нет выхода %s" % [current_data.id, exit_id])
	_place_player(room_exit.arrival.global_position, room_exit.arrival_facing)


func _place_player(point: Vector2, facing: int) -> void:
	player.place_at(point, facing)
	camera.set_room_bounds(Rect2(Vector2.ZERO, current_room.size))
	camera.snap_to_target()


func _respawn() -> void:
	if _last_exit_id.is_empty():
		_place_player((current_room.get_node("PlayerStart") as Marker2D).global_position, 1)
	else:
		_place_at_exit(_last_exit_id)


## Комната загружается заново, поэтому обычные враги возвращаются.
## Полноценные контрольные точки появятся в блоке 4.
func _on_player_died() -> void:
	if _is_changing:
		return
	_is_changing = true
	await get_tree().create_timer(DEATH_PAUSE).timeout
	player.revive()
	await _switch_room(current_data.id, _last_exit_id)


func _on_exit_triggered(exit_id: StringName) -> void:
	var destination := world.get_destination(current_data.id, exit_id)
	if destination.is_empty():
		push_warning("Выход никуда не ведёт: %s/%s" % [current_data.id, exit_id])
		return
	# Сигнал приходит во время расчёта физики, менять сцену сразу нельзя.
	change_room.call_deferred(destination[0], destination[1])
