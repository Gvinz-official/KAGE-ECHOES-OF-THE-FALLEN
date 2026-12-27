class_name PlayerVisual
extends AnimatedSprite2D
## Выбирает анимацию по состоянию движения. На игровую логику не влияет.

@export var player: Player

var _was_on_floor: bool = true
var _landing: bool = false


func _ready() -> void:
	animation_finished.connect(func() -> void: _landing = false)


func _physics_process(_delta: float) -> void:
	flip_h = player.movement.facing < 0
	var on_floor := player.is_on_floor()
	if on_floor and not _was_on_floor:
		_landing = true
	_was_on_floor = on_floor

	var next := _pick_animation(on_floor)
	if next != &"land":
		_landing = false
	if animation != next:
		play(next)


func _pick_animation(on_floor: bool) -> StringName:
	if player.movement.is_dodging():
		return &"dodge"
	if not on_floor:
		return &"jump" if player.velocity.y < 0.0 else &"fall"
	if absf(player.velocity.x) > 10.0:
		return &"run"
	return &"land" if _landing else &"idle"
