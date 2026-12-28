class_name ShardCluster
extends Area2D
## Находка: осколки, которые собираются один раз за игру.

@export var amount: int = 10

@onready var _room := owner as Room


func _ready() -> void:
	if _room.state.has_flag(_room.get_key(self)):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _on_body_entered(_body: Node2D) -> void:
	_room.state.set_flag(_room.get_key(self))
	_room.state.add_shards(amount)
	CombatEvents.pickup_collected.emit(global_position + Vector2(0, -10))
	queue_free()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_shards(self, Color(1.0, 0.82, 0.45))


## Общий рисунок для находок и потерянных осколков.
static func draw_shards(canvas: CanvasItem, color: Color) -> void:
	var time := Time.get_ticks_msec() * 0.003
	canvas.draw_circle(Vector2(0, -10), 13.0, Color(color, 0.1 + 0.05 * sin(time)))
	for i in 3:
		var center := Vector2((i - 1) * 7.0, -9.0 - (3.0 if i == 1 else 0.0) + sin(time + i * 2.0) * 1.5).round()
		var half := 5.0 if i == 1 else 3.0
		canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -half - 2),
			center + Vector2(half * 0.6, 0), center + Vector2(0, half + 1), center + Vector2(-half * 0.6, 0)]), color)
