class_name BossArena
extends Area2D
## Когда Рэй входит в зону, будит босса и закрывает решётки до его поражения.
## Если Рэй погиб, комната загрузится заново и бой начнётся сначала.

@export var boss: Boss
@export var gates: Array[ArenaGate]


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	# Побеждённого босса RoomManager уже убрал из комнаты.
	if not body is Player or not is_instance_valid(boss) or boss.is_awake:
		return
	# В первый тик комнаты физика ещё помнит, где Рэй стоял в прошлой.
	if not _covers(body.global_position):
		return
	boss.wake()
	boss.defeated.connect(_set_closed.bind(false))
	_set_closed(true)
	CombatEvents.boss_woke.emit(boss)


func _covers(point: Vector2) -> bool:
	for child in get_children():
		var zone := child as CollisionShape2D
		if zone != null and zone.shape.get_rect().grow(16.0).has_point(zone.to_local(point)):
			return true
	return false


func _set_closed(closed: bool) -> void:
	for gate in gates:
		gate.is_closed = closed
