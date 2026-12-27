class_name RoomExit
extends Area2D
## Выход из комнаты. Куда он ведёт, решает WorldGraph, а не сама комната.
## Дочерний Marker2D «Arrival» — где игрок появится, придя через этот выход.

signal triggered(exit_id: StringName)

@export var exit_id: StringName
## Куда смотреть при появлении: 1 вправо, -1 влево, 0 — не менять.
@export_range(-1, 1) var arrival_facing: int = 0

@onready var arrival: Marker2D = $Arrival


func _ready() -> void:
	body_entered.connect(func(_body: Node2D) -> void: triggered.emit(exit_id))
