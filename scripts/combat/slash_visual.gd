class_name SlashVisual
extends Node2D
## Рисует след клинка по данным удара: чем тяжелее удар, тем шире и дольше след.
## Временная замена нарисованным эффектам.

const STEPS := 14

@export var runner: AttackRunner
@export var color_light: Color = Color(0.75, 0.9, 1.0)
@export var color_heavy: Color = Color(0.45, 0.62, 1.0)


func _physics_process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not runner.is_running() or runner.phase == AttackRunner.Phase.STARTUP:
		return
	var fade := 1.0
	var sweep := runner.get_phase_progress()
	if runner.phase == AttackRunner.Phase.RECOVERY:
		fade = 1.0 - runner.get_phase_progress() * 2.5
		sweep = 1.0
	if fade <= 0.0:
		return

	var attack := runner.attack
	var weight := clampf(attack.damage / 36.0, 0.0, 1.0)
	var color := color_light.lerp(color_heavy, weight)
	color.a = fade * lerpf(0.65, 0.95, weight)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(runner.facing, 1.0))
	if attack.animation in [&"thrust", &"charge", &"charge_2"]:
		_draw_thrust(attack.hitbox, sweep, color)
	else:
		_draw_arc(attack, sweep, lerpf(4.0, 13.0, weight), color)


func _draw_arc(attack: AttackData, sweep: float, thickness: float, color: Color) -> void:
	var from := -1.7
	var to := 0.9
	match attack.animation:
		&"slash_up", &"launch":
			from = 1.1
			to = -1.6
		&"air_slam":
			to = 1.5
	var center := Vector2(0.0, attack.hitbox.get_center().y)
	var radius := Vector2(attack.hitbox.end.x, attack.hitbox.size.y * 0.62)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	# Почти полная дуга с первого тика: именно на нём игра замирает при попадании.
	var reach := lerpf(0.82, 1.0, sweep)
	for i in STEPS + 1:
		var part := float(i) / STEPS
		var direction := Vector2.from_angle(lerpf(from, to, part * reach))
		outer.append(center + direction * radius)
		# Серп: в середине толще, к концам сходит на нет.
		inner.append(center + direction * (radius - Vector2.ONE * (thickness * sin(part * PI) + 0.5)))
	inner.reverse()
	draw_colored_polygon(outer + inner, color)


func _draw_thrust(box: Rect2, sweep: float, color: Color) -> void:
	var y := box.get_center().y
	var tip := lerpf(box.end.x - 8.0, box.end.x + 6.0, sweep)
	draw_colored_polygon(PackedVector2Array([
		Vector2(box.position.x, y - 1.0), Vector2(tip - 14.0, y - 4.0), Vector2(tip, y),
		Vector2(tip - 14.0, y + 4.0), Vector2(box.position.x, y + 1.0)]), color)
