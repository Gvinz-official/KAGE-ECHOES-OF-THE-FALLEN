class_name FlagDecor
extends Sprite2D
## Украшение, которое появляется, когда в прогрессе есть флаг: например, горн Дзина в додзё.

@export var flag: StringName
## Свет от огня. Прозрачный — не светит.
@export var glow: Color = Color(1.0, 0.5, 0.25, 0.0)
@export var glow_point: Vector2 = Vector2.ZERO

@onready var _room := owner as Room


func _ready() -> void:
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	visible = _room.state.has_flag(flag)


func _process(_delta: float) -> void:
	if glow.a > 0.0 and visible:
		queue_redraw()


func _draw() -> void:
	if glow.a > 0.0:
		var flicker := 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.011)
		Glow.draw(self, glow_point, 64.0 * flicker, glow)
