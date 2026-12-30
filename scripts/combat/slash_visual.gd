class_name SlashVisual
extends Node2D
## Рисует след клинка по данным удара: чем тяжелее удар, тем шире и дольше след.
## Край следа светлый и плотный, внутрь он растворяется.

const STEPS := 14

@export var runner: AttackRunner
@export var color_light: Color = Color(0.75, 0.9, 1.0)
@export var color_heavy: Color = Color(0.45, 0.62, 1.0)


func _physics_process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not runner.is_running() or runner.phase == AttackRunner.Phase.STARTUP or runner.attack.hitbox.size.x < 6.0 \
			or runner.attack.trail == AttackData.Trail.NONE:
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
	if attack.trail == AttackData.Trail.CHAIN:
		_draw_chain(attack, sweep, color)
	elif attack.trail == AttackData.Trail.CHAIN_RING:
		_draw_ring(attack, sweep, color)
	elif attack.animation in [&"thrust", &"charge", &"charge_2", &"iai"]:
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
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var edge := PackedVector2Array()
	var edge_colors := PackedColorArray()
	# Почти полная дуга с первого тика: именно на нём игра замирает при попадании.
	var reach := lerpf(0.82, 1.0, sweep)
	for i in STEPS + 1:
		var part := float(i) / STEPS
		var outer := center + Vector2.from_angle(lerpf(from, to, part * reach)) * radius
		# Хвост дуги прозрачный, у клинка она яркая и самая широкая.
		var strength := pow(part, 0.8)
		edge.append(outer)
		edge_colors.append(Color(color.lerp(Color.WHITE, 0.75), color.a * strength))
		points.append(outer)
		colors.append(Color(color, color.a * strength * 0.8))
	for i in range(STEPS, -1, -1):
		var part := float(i) / STEPS
		var direction := Vector2.from_angle(lerpf(from, to, part * reach))
		points.append(center + direction * (radius - Vector2.ONE * (thickness * 1.7 * sin(pow(part, 1.4) * PI) + 0.5)))
		colors.append(Color(color, 0.0))
	draw_polygon(points, colors)
	draw_polyline_colors(edge, edge_colors, 1.0 if thickness < 8.0 else 2.0)


func _draw_thrust(box: Rect2, sweep: float, color: Color) -> void:
	var y := box.get_center().y
	var tip := lerpf(box.end.x - 8.0, box.end.x + 6.0, sweep)
	var clear := Color(color, 0.0)
	draw_polygon(PackedVector2Array([Vector2(box.position.x, y), Vector2(tip - 14.0, y - 5.0),
		Vector2(tip, y), Vector2(tip - 14.0, y + 5.0)]), PackedColorArray([clear, color, color, color]))
	draw_polyline_colors(PackedVector2Array([Vector2(box.position.x + 6.0, y), Vector2(tip, y)]),
		PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, color.a)]), 2.0)


## Цепь летит вперёд и возвращается: грузик всегда на краю зоны удара.
func _draw_chain(attack: AttackData, sweep: float, color: Color) -> void:
	var box := attack.hitbox
	var hand := Vector2(8.0, -20.0)
	var tip := Vector2(box.end.x - 3.0, clampf(hand.y, box.position.y + 6.0, box.end.y - 4.0))
	if attack.animation == &"launch":
		tip = Vector2(box.end.x - 14.0, box.position.y + 5.0)
	elif attack.animation == &"heavy": # падает сверху
		tip.y = lerpf(box.position.y + 6.0, box.end.y - 5.0, sweep)
	if runner.phase == AttackRunner.Phase.RECOVERY:
		tip = hand.lerp(tip, color.a)
	_draw_links(hand, tip, 5.0 * (1.0 - sweep))
	_draw_weight(tip, color)


## Грузик обходит Рэя: спереди, над плечом и за спиной.
func _draw_ring(attack: AttackData, sweep: float, color: Color) -> void:
	var box := attack.hitbox
	var center := box.get_center()
	var radius := Vector2(box.size.x * 0.5 - 3.0, box.size.y * 0.32)
	var angle := sweep * TAU
	for i in STEPS:
		var from := angle - i * 0.32
		draw_line(center + Vector2.from_angle(from) * radius, center + Vector2.from_angle(from - 0.32) * radius,
			Color(color, color.a * (1.0 - float(i) / STEPS) * 0.7), 2.0)
	var tip := center + Vector2.from_angle(angle) * radius
	_draw_links(Vector2(4.0, -20.0), tip, 0.0)
	_draw_weight(tip, color)


func _draw_links(from: Vector2, to: Vector2, sag: float) -> void:
	var count := maxi(int(from.distance_to(to) / 4.0), 1)
	for i in count:
		var part := float(i) / count
		var point := (from.lerp(to, part) + Vector2(0.0, sin(part * PI) * sag)).round()
		draw_rect(Rect2(point, Vector2(3, 2) if i % 2 == 0 else Vector2(2, 1)),
			Color(0.78, 0.84, 0.96) if i % 2 == 0 else Color(0.45, 0.5, 0.66))


func _draw_weight(point: Vector2, color: Color) -> void:
	Glow.draw(self, point, 14.0, Color(color, color.a * 0.6))
	draw_circle(point, 4.0, Color(0.1, 0.1, 0.18))
	draw_circle(point, 3.0, Color(0.72, 0.8, 0.94))
