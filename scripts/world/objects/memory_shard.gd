class_name MemoryShard
extends Area2D
## Осколок памяти: коснувшись его, Рэй видит прошлое этого места. Один раз за игру.

const SHARD := preload("res://assets/objects/memory_shard.png")

@export var memory: MemoryData
## Пока этого флага нет, осколка не видно.
@export var needs: StringName

@onready var _room := owner as Room


func _ready() -> void:
	if _room.state.has_flag(memory.flag):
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
	_room.state.set_flag(memory.flag)
	_room.memory_requested.emit(memory, global_position)
	queue_free()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.002
	var center := Vector2(0, -20 + roundf(sin(time) * 2.0))
	Glow.draw(self, center, 34.0 + sin(time * 1.6) * 4.0, Color(0.55, 0.6, 1.0, 0.6))
	draw_texture(SHARD, center - Vector2(10, 13))
	for i in 4: # крошки памяти поднимаются вверх
		var part := fposmod(time * 0.35 + i * 0.25, 1.0)
		draw_rect(Rect2((center + Vector2(sin(i * 2.4 + part * 4.0) * 13.0, 14.0 - part * 40.0)).round(), Vector2(2, 2)),
			Color(0.8, 0.92, 1.0, 1.0 - part))
