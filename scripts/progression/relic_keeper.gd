class_name RelicKeeper
extends Node
## Надевает на Рэя выбранные реликвии и следит за чётками паломника:
## они награждают за комнату, пройденную без единой раны.

const ORDER: Array[StringName] = [RelicData.TSUBA, RelicData.ASH, RelicData.BELL, RelicData.THREAD,
	RelicData.CUP, RelicData.FEATHER, RelicData.BEADS, RelicData.MASK, RelicData.GRAIN, RelicData.LETTER, RelicData.REEL,
	RelicData.SEAT]

@export var room_manager: RoomManager
@export var player: Player

var _was_hurt: bool = false
var _health: int = 0
var _enemies_left: int = 0
var _shards: int = 0


func _ready() -> void:
	room_manager.state.relics_changed.connect(_apply)
	_apply()
	_health = player.health.current
	player.health.changed.connect(_on_health_changed)
	room_manager.room_entered.connect(func(_data: RoomData) -> void: _watch_room())
	_watch_room()


func _apply() -> void:
	var worn: Array[RelicData] = []
	for id in room_manager.state.worn_relics:
		worn.append(RelicData.find(id))
	if worn != player.combat.relics:
		player.echo.interrupt() # в одной записи — один набор
	player.combat.relics = worn


func _on_health_changed(current: int, _maximum: int) -> void:
	_was_hurt = _was_hurt or current < _health
	_health = current


func _watch_room() -> void:
	_was_hurt = false
	_enemies_left = 0
	_shards = 0
	if room_manager.current_room == null:
		return
	for enemy in room_manager.current_room.get_enemies():
		if not enemy.data.immortal and not enemy.data.unique:
			_enemies_left += 1
			_shards += enemy.data.shards
			enemy.defeated.connect(_on_enemy_defeated)


func _on_enemy_defeated() -> void:
	_enemies_left -= 1
	var beads := player.combat.get_relic(RelicData.BEADS)
	if _enemies_left > 0 or _was_hurt or beads == null:
		return
	room_manager.state.add_shards(ceili(_shards * beads.value))
	CombatEvents.pickup_collected.emit(player.global_position + Vector2(0.0, -34.0))
