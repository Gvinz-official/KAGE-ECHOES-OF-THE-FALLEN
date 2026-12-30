class_name HideSpot
extends Area2D
## Тёмная ниша. Рэй, который стоит в ней неподвижно и не бьёт, стражам не виден.
##
## Точка узла — середина нижнего края.

const GROUP := &"hide_spots"
const STILL_SPEED := 12.0
const SIZE := Vector2(48.0, 52.0)

var _cover: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 3


static func is_hidden(player: Player) -> bool:
	if absf(player.velocity.x) > STILL_SPEED or not player.is_on_floor() or player.combat.state != PlayerCombat.State.FREE:
		return false
	return player.get_tree().get_nodes_in_group(GROUP).any(func(spot: HideSpot) -> bool: return spot.covers(player))


func covers(player: Player) -> bool:
	var offset := player.global_position - global_position
	return absf(offset.x) < SIZE.x * 0.5 and offset.y > -SIZE.y and offset.y < 6.0


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	_cover = move_toward(_cover, 1.0 if player != null and covers(player) and is_hidden(player) else 0.0, delta * 5.0)
	queue_redraw()


## Проём с облезлыми досками; когда Рэй спрятался, тень накрывает его.
func _draw() -> void:
	var rect := Rect2(-SIZE.x * 0.5, -SIZE.y, SIZE.x, SIZE.y)
	draw_rect(rect, Color(0.02, 0.02, 0.05, 0.42 + _cover * 0.34))
	for i in 5:
		var x := rect.position.x + i * 12.0
		draw_rect(Rect2(x - 1.0, rect.position.y, 2.0, 10.0 + (i * 7 % 5) * 3.0), Color(0.2, 0.15, 0.17))
	draw_rect(Rect2(rect.position.x - 3.0, rect.position.y - 4.0, SIZE.x + 6.0, 5.0), Color(0.24, 0.18, 0.2))
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * SIZE.x * 0.5 - 2.0, rect.position.y, 4.0, SIZE.y), Color(0.19, 0.14, 0.17))
	if _cover > 0.0:
		draw_rect(rect, Color(0.5, 0.7, 1.0, 0.25 * _cover), false, 1.0)
