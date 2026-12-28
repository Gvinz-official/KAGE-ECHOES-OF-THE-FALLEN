class_name Checkpoint
extends Area2D
## Святилище: запоминает место, лечит и восстанавливает энергию Эхо.
## Сюда Рэй возвращается после смерти и при загрузке игры.

const LIT := preload("res://assets/objects/checkpoint_on.png")
const UNLIT := preload("res://assets/objects/checkpoint_off.png")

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
		CombatEvents.sound_requested.emit(&"checkpoint", global_position)
		queue_redraw()
	_room.state.set_checkpoint(_room.room_id)


func _draw() -> void:
	draw_texture(LIT if _is_active else UNLIT, Vector2(-16, -48))
	if _is_active:
		Glow.draw(self, Vector2(0, -26), 40.0, Color(0.35, 0.7, 1.0, 0.5))
