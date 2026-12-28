class_name AbilityShrine
extends Area2D
## Алтарь, который один раз даёт новую способность.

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
	CombatEvents.pickup_collected.emit(global_position + Vector2(0, -34))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-18, -5, 36, 5), Color(0.2, 0.2, 0.32))
	draw_rect(Rect2(-13, -12, 26, 7), Color(0.26, 0.26, 0.42))
	draw_rect(Rect2(-18, -5, 36, 1), Color(0.42, 0.46, 0.68))
	if is_taken():
		return
	var time := Time.get_ticks_msec() * 0.002
	var center := Vector2(0, -34 + roundf(sin(time) * 3.0))
	draw_circle(center, 18.0, Color(0.5, 0.45, 1.0, 0.14))
	draw_circle(center, 11.0, Color(0.55, 0.6, 1.0, 0.25))
	for i in 3:
		var tip := center + Vector2.from_angle(time + i * TAU / 3.0) * 9.0
		draw_line(center, tip, Color(0.75, 0.9, 1.0), 2.0)
	draw_circle(center, 3.0, Color.WHITE)
