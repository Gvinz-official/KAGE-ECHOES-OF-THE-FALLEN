class_name IceLedge
extends StaticBody2D
## Ледяной карниз: трескается под ногами, падает и потом намерзает снова.
## Точка узла — середина верхней кромки.

const ICE := preload("res://assets/objects/ice_ledge.png")
const HALF_WIDTH := 24.0

@export var crack_ticks: int = 34
@export var return_ticks: int = 150

var _cracking: int = 0
var _gone: int = 0

@onready var _shape: CollisionShape2D = $Shape


func is_gone() -> bool:
	return _gone > 0


func _physics_process(_delta: float) -> void:
	if _gone > 0:
		_gone -= 1
		if _gone == 0:
			_shape.disabled = false
		queue_redraw()
		return
	if _cracking == 0:
		if not _is_stood_on():
			return
		CombatEvents.sound_requested.emit(&"wall_crack", global_position)
	_cracking += 1
	if _cracking >= crack_ticks:
		_cracking = 0
		_gone = return_ticks
		_shape.disabled = true
		CombatEvents.sound_requested.emit(&"ice_break", global_position)
		CombatEvents.impact.emit(global_position + Vector2(0.0, 6.0), 1.0)
	queue_redraw()


## Лёд держит одинаково и Рэя, и Эхо.
func _is_stood_on() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return false
	return _carries(player) or (player.echo.echo.is_present() and _carries(player.echo.echo))


func _carries(fighter: Fighter) -> bool:
	var offset := fighter.global_position - global_position
	return fighter.is_on_floor() and absf(offset.y) < 3.0 and absf(offset.x) < HALF_WIDTH + 6.0


func _draw() -> void:
	if _gone > 0: # перед возвращением проступает иней
		draw_texture(ICE, Vector2(-HALF_WIDTH, 0.0), Color(1.0, 1.0, 1.0, clampf(1.0 - _gone / 40.0, 0.0, 1.0) * 0.45))
		return
	var shake := 0.0 if _cracking == 0 else (1.0 if _cracking % 6 < 3 else -1.0)
	draw_texture(ICE, Vector2(-HALF_WIDTH + shake, 0.0))
	if _cracking > 0:
		var part := float(_cracking) / crack_ticks
		for i in int(part * 5.0) + 1:
			var x := -18.0 + i * 8.0 + shake
			draw_line(Vector2(x, 0.0), Vector2(x + 4.0, 6.0), Color(0.2, 0.32, 0.55), 1.0)
