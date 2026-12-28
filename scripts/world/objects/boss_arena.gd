class_name BossArena
extends Area2D
## Когда Рэй входит в зону, будит босса и закрывает решётки до его поражения.
## Если Рэй погиб, комната загрузится заново и бой начнётся сначала.

@export var boss: FallenGuardian
@export var gates: Array[ArenaGate]


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	# Побеждённого босса RoomManager уже убрал из комнаты.
	if not body is Player or not is_instance_valid(boss) or boss.is_awake:
		return
	boss.wake()
	boss.defeated.connect(_set_closed.bind(false))
	_set_closed(true)
	CombatEvents.boss_woke.emit(boss)


func _set_closed(closed: bool) -> void:
	for gate in gates:
		gate.is_closed = closed
