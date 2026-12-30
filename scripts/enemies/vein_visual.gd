class_name VeinVisual
extends Node2D
## Рисует Жилу: голова, кольца и хвост тянутся по следу головы.
## Только картинка: где она и что делает, решают CrystalVein и VeinChaser.

const HEAD := preload("res://assets/objects/vein_head.png")
const SEGMENT := preload("res://assets/objects/vein_segment.png")
const TAIL := preload("res://assets/objects/vein_tail.png")
const LEG := preload("res://assets/objects/vein_leg.png")
const CLIP := preload("res://scripts/enemies/vein_clip.gdshader")

const RINGS := 9
const RING_STEP := 21.0
const HEAD_HEIGHT := 46.0
const DEPTH := 104.0

## Узел с facing и get_pose() -> Vector3.
@export var source: Node2D

var _rings: PackedVector2Array = []
var _time: float = 0.0


func _ready() -> void:
	z_index = 2
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = CLIP
	for i in RINGS:
		_rings.append(source.global_position)


func _physics_process(delta: float) -> void:
	var enemy := source as Enemy
	if enemy == null or not enemy.is_frozen():
		_time += delta
	_follow()
	(material as ShaderMaterial).set_shader_parameter(&"floor_y", source.global_position.y)
	modulate = Color.WHITE
	if enemy != null:
		if enemy.flash_left > 0:
			modulate = Color(4.0, 4.0, 4.0)
		elif enemy.state == Enemy.State.ATTACK:
			modulate = _get_warning(enemy.runner)
	elif source is VeinChaser:
		modulate = _get_warning((source as VeinChaser).runner)
	queue_redraw()


## Та же красная вспышка, что у остальных врагов.
func _get_warning(runner: AttackRunner) -> Color:
	var is_warning := runner.phase == AttackRunner.Phase.STARTUP \
		and runner.attack.startup - runner.phase_tick <= EnemyVisual.WARNING_TICKS
	return Color(2.4, 0.9, 0.9) if is_warning else Color.WHITE


func get_head() -> Vector2:
	var pose: Vector3 = source.call(&"get_pose")
	var facing: int = source.get(&"facing")
	return source.global_position + Vector2(facing * (6.0 + pose.y * 8.0 - pose.z * 16.0),
		-HEAD_HEIGHT - sin(_time * 2.4) * 3.0 - pose.y * 8.0 + pose.z * 14.0 + pose.x * DEPTH)


## Каждое кольцо тянется за предыдущим и оседает к полу дугой.
func _follow() -> void:
	var facing: int = source.get(&"facing")
	var pose: Vector3 = source.call(&"get_pose")
	var ground := source.global_position.y - 14.0
	var last := get_head() + Vector2(-facing * 14.0, 4.0)
	for i in RINGS:
		var hump := maxf(18.0 - absf(i - 5.0) * 7.0, 0.0) + sin(_time * 5.0 + i * 0.9) * 2.5
		var target_y := maxf(ground - hump, last.y) if i < 3 else ground - hump
		target_y += pose.x * DEPTH
		var ring := _rings[i]
		ring.y = move_toward(ring.y, minf(target_y, last.y + 17.0), 9.0)
		var gap := ring - last
		if absf(gap.x) < 4.0:
			gap.x = -facing * 4.0
		ring = last + gap.normalized() * RING_STEP
		_rings[i] = ring
		last = ring


func _draw() -> void:
	var facing: int = source.get(&"facing")
	var pose: Vector3 = source.call(&"get_pose")
	var head := get_head()
	for i in range(RINGS - 1, -1, -1):
		var before := head if i == 0 else _rings[i - 1]
		var ring := _rings[i]
		var angle := (before - ring).angle()
		var side := 1.0 if before.x >= ring.x else -1.0
		if i == RINGS - 1:
			_paint(TAIL, ring, angle, side)
			continue
		var step := sin(_time * 9.0 + i * 1.3) * 0.35
		_paint(LEG, ring + Vector2(-6.0, 16.0), step, -1.0)
		_paint(LEG, ring + Vector2(7.0, 16.0), -step, 1.0)
		_paint(SEGMENT, ring, angle, side)
	var tilt := (-0.28 * pose.y + 0.35 * pose.z + sin(_time * 2.4) * 0.05) * facing
	Glow.draw(self, to_local(head), 60.0, Color(0.5, 0.36, 1.0, 0.35 + 0.25 * pose.y))
	_paint(HEAD, head, tilt if facing > 0 else PI + tilt, facing)


## Картинка смотрит вправо. side = -1 — вверх ногами после поворота, поэтому отражаем.
func _paint(texture: Texture2D, point: Vector2, angle: float, side: float) -> void:
	draw_set_transform(to_local(point).round(), angle, Vector2(1.0, side))
	draw_texture(texture, -texture.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO)
