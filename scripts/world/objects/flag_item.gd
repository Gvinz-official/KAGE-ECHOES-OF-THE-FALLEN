class_name FlagItem
extends Area2D
## Предмет для задания: Рэй подбирает его касанием, и в прогрессе остаётся флаг.

@export var texture: Texture2D
@export var flag: StringName
## Пока этого флага нет, предмета не видно: о нём ещё никто не рассказал.
@export var needs: StringName

@onready var _room := owner as Room


func _ready() -> void:
	if _room.state.has_flag(flag):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	visible = needs.is_empty() or _room.state.has_flag(needs)
	set_deferred(&"monitoring", visible)


func _on_body_entered(_body: Node2D) -> void:
	if not visible or is_queued_for_deletion():
		return
	queue_free()
	CombatEvents.pickup_collected.emit(global_position + Vector2(0.0, -10.0))
	_room.state.set_flag(flag)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.003
	var size := texture.get_size()
	Glow.draw(self, Vector2(0.0, -size.y * 0.5), 26.0 + 3.0 * sin(time), Color(1.0, 0.78, 0.45, 0.5))
	draw_texture(texture, Vector2(-size.x * 0.5, -size.y))
