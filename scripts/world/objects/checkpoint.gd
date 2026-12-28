class_name Checkpoint
extends Area2D
## Святилище: запоминает место, лечит и восстанавливает энергию Эхо.
## Сюда Рэй возвращается после смерти и при загрузке игры.

var _is_active: bool = false

@onready var _room := owner as Room


func _ready() -> void:
	_is_active = _room.state.checkpoint_room == _room.room_id
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null or player.health.current == 0:
		return
	player.health.restore()
	player.echo.restore_energy()
	if not _is_active:
		_is_active = true
		CombatEvents.pickup_collected.emit(global_position + Vector2(0, -20))
		queue_redraw()
	_room.state.set_checkpoint(_room.room_id)


func _draw() -> void:
	draw_rect(Rect2(-12, -4, 24, 4), Color(0.2, 0.2, 0.32))
	draw_rect(Rect2(-9, -8, 18, 4), Color(0.25, 0.25, 0.4))
	draw_rect(Rect2(-3, -20, 6, 12), Color(0.2, 0.2, 0.32))
	draw_rect(Rect2(-8, -32, 16, 12), Color(0.25, 0.25, 0.4))
	draw_colored_polygon(PackedVector2Array([Vector2(-13, -31), Vector2(-7, -37),
		Vector2(7, -37), Vector2(13, -31)]), Color(0.32, 0.33, 0.52))
	if _is_active:
		draw_circle(Vector2(0, -26), 16.0, Color(0.4, 0.75, 1.0, 0.13))
		draw_rect(Rect2(-4, -30, 8, 8), Color(0.6, 0.9, 1.0))
	else:
		draw_rect(Rect2(-4, -30, 8, 8), Color(0.09, 0.09, 0.17))
