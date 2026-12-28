class_name AbilityShrine
extends Area2D
## Алтарь, который один раз даёт новую способность.

const PEDESTAL := preload("res://assets/objects/ability_pedestal.png")
const ORB := preload("res://assets/objects/orb.png")

@export var ability: AbilityData

@onready var _room := owner as Room


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func is_taken() -> bool:
	return _room.state.has_flag(_room.get_key(self))


func _on_body_entered(_body: Node2D) -> void:
	if is_taken():
		return
	_room.state.set_flag(_room.get_key(self))
	_room.state.unlock_ability(ability.id)
	CombatEvents.sound_requested.emit(&"ability", global_position)
	CombatEvents.pickup_collected.emit(global_position + Vector2(0, -34))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_texture(PEDESTAL, Vector2(-20, -22))
	if is_taken():
		return
	var time := Time.get_ticks_msec() * 0.002
	var center := Vector2(0, -38 + roundf(sin(time) * 3.0))
	Glow.draw(self, center, 34.0 + sin(time * 1.7) * 3.0, Color(0.45, 0.45, 1.0, 0.55))
	draw_texture(ORB, center - Vector2(10, 10))
	for i in 3:
		var spark := center + Vector2.from_angle(time + i * TAU / 3.0) * Vector2(16.0, 6.0)
		draw_rect(Rect2(spark.round(), Vector2(2, 2)), Color(0.8, 0.9, 1.0))
