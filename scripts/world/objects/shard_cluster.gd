class_name ShardCluster
extends Area2D
## Находка: осколки, которые собираются один раз за игру.

const GOLD := preload("res://assets/objects/shards_gold.png")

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
	draw_shards(self, GOLD, Color(1.0, 0.75, 0.35))


## Общий рисунок для находок и потерянных осколков.
static func draw_shards(canvas: CanvasItem, texture: Texture2D, glow: Color) -> void:
	var time := Time.get_ticks_msec() * 0.003
	Glow.draw(canvas, Vector2(0, -11), 22.0 + 2.0 * sin(time), Color(glow, 0.45))
	canvas.draw_texture(texture, Vector2(-11, -20 + roundf(sin(time) * 1.5)))
