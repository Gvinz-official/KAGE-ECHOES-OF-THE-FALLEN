class_name CoopWay
extends Node2D
## Выход из комнаты в главах на двоих: ждёт, пока подойдут оба.
## Точка узла — на полу посередине.

const SIZE := Vector2(72.0, 88.0)

var _here: int = 0


func has_player(player: Player) -> bool:
	return Rect2(global_position - Vector2(SIZE.x * 0.5, SIZE.y), SIZE + Vector2(0.0, 8.0)).has_point(player.global_position)


func _physics_process(_delta: float) -> void:
	_here = 0
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if has_player(player) and player.health.current > 0:
			_here += 1
	queue_redraw()


func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	Glow.draw(self, Vector2(0.0, -30.0), 54.0 + beat * 6.0, Color(0.45, 0.75, 1.0, 0.22 + _here * 0.16))
	for i in 2: # два огонька: сколько игроков уже здесь
		var center := Vector2(-9.0 + i * 18.0, -70.0)
		draw_arc(center, 5.0, 0.0, TAU, 20, Color(0.7, 0.85, 1.0, 0.9), 1.0)
		if i < _here:
			draw_circle(center, 3.0, Color(0.8, 0.95, 1.0))
	for i in 3:
		var x := -10.0 + i * 8.0 + roundf(beat * 3.0)
		draw_polyline([Vector2(x, -38.0), Vector2(x + 5.0, -32.0), Vector2(x, -26.0)], Color(0.7, 0.88, 1.0, 0.35 + i * 0.2), 1.5)
