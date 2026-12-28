class_name ShardDrop
extends Area2D
## Осколки, потерянные при смерти. Появляются сами на месте гибели.

const BLUE := preload("res://assets/objects/shards_blue.png")

var state: WorldState


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(_body: Node2D) -> void:
	state.recover_drop()
	CombatEvents.pickup_collected.emit(global_position + Vector2(0, -10))
	queue_free()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	ShardCluster.draw_shards(self, BLUE, Color(0.4, 0.75, 1.0))
