class_name HandsCaller
extends Node2D
## Отсюда из воды раз за разом тянутся руки утонувших. Пузыри предупреждают заранее.
## Точка узла — поверхность воды. Время считается тиками.
const SCENE := preload("res://scenes/combat/sea_hands.tscn")
const HEAR := 460.0 ## дальше от Рэя руки не тянутся

@export var every: int = 190
@export var shift: int = 0
## Флаг, после которого море спокойно.
@export var calm_flag: StringName

var _tick: int = 0

@onready var _room := owner as Room


func _physics_process(_delta: float) -> void:
	_tick += 1
	if (_tick + shift) % every != 0 or (not calm_flag.is_empty() and _room.state.has_flag(calm_flag)):
		return
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if player.global_position.distance_to(global_position) < HEAR:
			var hands := SCENE.instantiate() as SeaHands
			hands.position = position
			add_sibling(hands)
			return
