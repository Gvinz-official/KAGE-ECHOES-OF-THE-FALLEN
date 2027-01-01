class_name Ambush
extends Node2D
## Засада: появился флаг — бумажные звери встают из листов. Все убиты — второй флаг.
## Рэй ушёл посреди боя — при следующем входе всё начнётся заново.

const WAIT_TICKS := 46

@export var starts_with: StringName
@export var done_flag: StringName
## Кто приходит и где встаёт: точки от места узла.
@export var enemies: Array[PackedScene]
@export var points: PackedVector2Array

var _wait: int = -1
var _is_on: bool = false

@onready var _room := owner as Room


func _ready() -> void:
	_room.state.changed.connect(_update)
	_update()


func is_over() -> bool:
	return _room.state.has_flag(done_flag)


func _update() -> void:
	if _wait < 0 and not _is_on and _room.state.has_flag(starts_with) and not is_over():
		_wait = WAIT_TICKS
		CombatEvents.sound_requested.emit(&"paper_rise", global_position)


func _physics_process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		queue_redraw()
		if _wait == 0:
			_rise()
	elif _is_on and not _room.get_enemies().any(func(enemy: Enemy) -> bool: return enemy.state != Enemy.State.DEAD):
		_is_on = false
		_room.state.set_flag(done_flag)


func _rise() -> void:
	_is_on = true
	var home := _room.get_node_or_null(^"Enemies")
	if home == null: # в комнате нет других врагов
		home = Node2D.new()
		home.name = "Enemies"
		_room.add_child(home)
	for i in enemies.size():
		var enemy := enemies[i].instantiate() as Enemy
		enemy.position = position + points[i]
		enemy.defeated.connect(func() -> void: _room.state.add_shards(enemy.data.shards))
		home.add_child(enemy)
		CombatEvents.impact.emit(enemy.global_position + Vector2(0.0, -10.0), 2.0)


## Листы шевелятся там, откуда сейчас встанут враги.
func _draw() -> void:
	if _wait <= 0:
		return
	var part := 1.0 - float(_wait) / WAIT_TICKS
	for point in points:
		Glow.draw(self, point + Vector2(0.0, -6.0), 20.0 + part * 20.0, Color(1.0, 0.5, 0.45, 0.2 + part * 0.5))
		draw_rect(Rect2(point.x - 18.0 * part, point.y - 2.0, 36.0 * part, 2.0), Color(1.0, 0.94, 0.86))
