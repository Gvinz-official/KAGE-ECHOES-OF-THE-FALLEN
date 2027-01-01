class_name RoomManager
extends Node
## Держит в памяти одну текущую комнату и выполняет переходы между ними.

signal room_entered(data: RoomData)
signal boss_defeated(data: EnemyData)

const DROP_SCENE := preload("res://scenes/world/objects/shard_drop.tscn")
const FADE_TIME := 0.16
const LIMBO := Vector2(-4000.0, -4000.0) ## далеко от любой комнаты
## Насколько ниже комнаты нужно упасть, чтобы вернуться к последнему входу.
const FALL_MARGIN := 96.0
## Сколько секунд видна смерть, прежде чем Рэй вернётся к святилищу.
const DEATH_PAUSE := 1.1

@export var world: WorldGraph
@export var save_manager: SaveManager
@export var player: Player
@export var camera: RoomCamera
@export var room_container: Node2D
@export var fader: ScreenFader

var current_room: Room
var current_data: RoomData
var state: WorldState

## Пусто — Рэй появился у святилища или в начальной точке.
var _last_exit_id: StringName
var _is_changing: bool = false
## Где Рэй последний раз стоял на земле: сюда упадут осколки.
var _last_ground: Vector2


func _ready() -> void:
	state = save_manager.state
	_light_old_shrines()
	player.died.connect(_on_player_died)
	_load_room(_get_respawn_room())
	_respawn()


func _physics_process(_delta: float) -> void:
	if _is_changing:
		return
	if player.is_on_floor():
		_last_ground = player.global_position
	if player.global_position.y > current_room.size.y + FALL_MARGIN:
		_respawn()


func is_changing() -> bool:
	return _is_changing


## Пустой exit_id — появиться у святилища или в точке PlayerStart.
func change_room(room_id: StringName, exit_id: StringName) -> void:
	if _is_changing:
		return
	_is_changing = true
	await _switch_room(room_id, exit_id)


## Перейти от святилища к святилищу. Новое становится местом возрождения.
func travel(room_id: StringName) -> void:
	if _is_changing or room_id == current_data.id or not room_id in state.shrines:
		return
	_update_discovery()
	state.set_checkpoint(room_id)
	await change_room(room_id, &"")


## В сохранениях до версии 0.13 святилища не отмечались: считаем зажжёнными
## все, в чьих комнатах Рэй уже был.
func _light_old_shrines() -> void:
	if not state.shrines.is_empty() or state.checkpoint_room.is_empty():
		return
	for data in world.rooms:
		if data.has_checkpoint and state.get_room_status(data.id) >= WorldState.RoomStatus.VISITED:
			state.light_shrine(data.id)


func _switch_room(room_id: StringName, exit_id: StringName) -> void:
	player.set_active(false)
	await fader.fade_out(FADE_TIME)
	# Физика узнаёт о переносе только на следующем тике. Без этой паузы Рэй на миг
	# оказался бы в новой комнате на старом месте и взял бы находку, лежащую там.
	player.place_at(LIMBO, 0)
	for i in 2:
		await get_tree().physics_frame
	# А комнату загружаем в обычном кадре: до первого тика у неё должен появиться пол.
	await get_tree().process_frame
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
	current_room.room_id = data.id
	current_room.state = state
	current_room.world = world
	current_room.exit_triggered.connect(_on_exit_triggered)
	current_room.restart_requested.connect(func() -> void:
		change_room.call_deferred(current_data.id, _last_exit_id))
	room_container.add_child(current_room)
	_prepare_enemies()
	_place_drop()
	_update_discovery()
	room_entered.emit(data)


func _prepare_enemies() -> void:
	# Рассвело: старые воины уснули, в регионе больше никого не нужно бить.
	var is_dawn := RegionMood.of(current_room) == RegionMood.Mood.DAWN
	for enemy in current_room.get_enemies():
		var key := current_room.get_key(enemy)
		if enemy.data.unique and state.has_flag(key) and enemy.linger(state):
			continue
		if enemy.data.unique and state.has_flag(key) or is_dawn and not enemy.data.unique:
			enemy.free()
			continue
		enemy.defeated.connect(_on_enemy_defeated.bind(enemy, key))


func _place_drop() -> void:
	if state.drop_amount == 0 or state.drop_room != current_data.id:
		return
	var drop: ShardDrop = DROP_SCENE.instantiate()
	drop.state = state
	drop.position = state.drop_position
	current_room.add_child(drop)


## Отметить комнату посещённой, соседей за открытыми проходами — замеченными.
func _update_discovery() -> void:
	state.raise_room_status(current_data.id, WorldState.RoomStatus.VISITED)
	for link in world.get_links(current_data.id):
		if link.is_open(state):
			state.raise_room_status(link.get_other(current_data.id), WorldState.RoomStatus.DISCOVERED)
	if state.count_room_flags(current_data.id) >= current_data.secret_count:
		state.raise_room_status(current_data.id, WorldState.RoomStatus.COMPLETED)


## Комната последнего святилища. Если в новой версии игры его убрали — начало.
func _get_respawn_room() -> StringName:
	var data := world.get_room(state.checkpoint_room)
	if data != null and data.has_checkpoint:
		return data.id
	# Новичок остаётся в учебном дворе, пока не дошёл до додзё.
	if state.has_flag(WorldState.TRAINING) and state.get_room_status(world.start_room) < WorldState.RoomStatus.VISITED:
		return world.intro_room
	return world.start_room
func _place_player(point: Vector2, facing: int) -> void:
	player.place_at(point, facing)
	_last_ground = point
	camera.set_room_bounds(Rect2(Vector2.ZERO, current_room.size))
	camera.snap_to_target()


func _respawn() -> void:
	if not _last_exit_id.is_empty():
		var room_exit := current_room.find_exit(_last_exit_id)
		assert(room_exit != null, "В комнате %s нет выхода %s" % [current_data.id, _last_exit_id])
		_place_player(room_exit.arrival.global_position, room_exit.arrival_facing)
		return
	var checkpoint := current_room.find_checkpoint()
	if checkpoint != null and state.checkpoint_room == current_data.id:
		_place_player(checkpoint.global_position, 1)
	else:
		_place_player((current_room.get_node(^"PlayerStart") as Marker2D).global_position, 1)


func _on_enemy_defeated(enemy: Enemy, key: StringName) -> void:
	state.add_shards(enemy.data.shards)
	if enemy.data.unique:
		state.set_flag(key)
		boss_defeated.emit(enemy.data)


## Половина осколков остаётся на месте гибели, Рэй возвращается к святилищу.
## Комната загружается заново, поэтому обычные враги тоже возвращаются.
func _on_player_died() -> void:
	if _is_changing:
		return
	_is_changing = true
	state.lose_shards_at(current_data.id, _last_ground)
	await get_tree().create_timer(DEATH_PAUSE, false).timeout
	player.revive()
	await _switch_room(_get_respawn_room(), &"")


func _on_exit_triggered(exit_id: StringName) -> void:
	var destination := world.get_destination(current_data.id, exit_id)
	if destination.is_empty():
		push_warning("Выход никуда не ведёт: %s/%s" % [current_data.id, exit_id])
		return
	# Находки комнаты могли измениться, пока Рэй был внутри.
	_update_discovery()
	# Сигнал приходит во время расчёта физики, менять сцену сразу нельзя.
	change_room.call_deferred(destination[0], destination[1])
