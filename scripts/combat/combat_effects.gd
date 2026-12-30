class_name CombatEffects
extends Node2D
## Искры, вспышки, пыль и тряска камеры. Слушает CombatEvents.
## Все частицы создаются один раз и потом используются по кругу.

const SPARK_POOL := 8
const BURST_POOL := 6
const HEAVY_DAMAGE := 18
const ECHO_COLOR := Color(0.5, 0.8, 1.0)
const ASH_COLOR := Color(0.45, 0.38, 0.55)
const FLASH := preload("res://assets/effects/hit_flash.png")
const DUST := preload("res://assets/effects/dust.png")

@export var camera: RoomCamera

var _sparks: Array[CPUParticles2D] = []
var _flashes: Array[FrameBurst] = []
var _dusts: Array[FrameBurst] = []
var _next_spark: int = 0
var _next_flash: int = 0
var _next_dust: int = 0


func _ready() -> void:
	for i in SPARK_POOL:
		_sparks.append(_create_spark())
	for i in BURST_POOL:
		_dusts.append(FrameBurst.new(DUST, 5))
		_flashes.append(FrameBurst.new(FLASH, 4))
		add_child(_dusts[i])
		add_child(_flashes[i])
	CombatEvents.attack_connected.connect(_on_attack_connected)
	CombatEvents.impact.connect(_on_impact)
	CombatEvents.pickup_collected.connect(_on_pickup_collected)
	CombatEvents.fighter_acted.connect(_on_fighter_acted)
	CombatEvents.enemy_died.connect(_on_enemy_died)
	CombatEvents.echo_appeared.connect(_puff)
	CombatEvents.echo_vanished.connect(_puff)
	CombatEvents.echo_swapped.connect(_on_echo_swapped)


func _create_spark() -> CPUParticles2D:
	var spark := CPUParticles2D.new()
	spark.emitting = false
	spark.one_shot = true
	spark.explosiveness = 1.0
	spark.lifetime = 0.35
	spark.spread = 38.0
	spark.gravity = Vector2(0.0, 380.0)
	spark.scale_amount_max = 2.0
	add_child(spark)
	return spark


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result, point: Vector2) -> void:
	match result:
		HitInfo.Result.PARRIED:
			_burst(point, -hit.facing, 22, 260.0, Color(0.75, 0.92, 1.0))
			_flash(point, 1.5, Color(0.7, 0.92, 1.0))
			camera.shake(3.0)
		HitInfo.Result.BLOCKED:
			_burst(point, -hit.facing, 7, 130.0, Color(1.0, 0.82, 0.5))
			_flash(point, 0.75, Color(1.0, 0.85, 0.55))
			camera.shake(1.0)
		_:
			var amount := clampi(hit.attack.damage, 6, 30)
			_burst(point, hit.facing, amount, 110.0 + hit.attack.damage * 5.0, Color(0.85, 0.16, 0.22))
			_flash(point, lerpf(0.8, 1.6, clampf(hit.attack.damage / 36.0, 0.0, 1.0)),
				ECHO_COLOR if hit.get_fighter() is Echo else Color.WHITE)
			camera.shake(hit.attack.shake)


func _on_impact(point: Vector2, strength: float) -> void:
	for side: int in [-1, 1]:
		_burst(point, side, 14, 190.0, Color(0.62, 0.56, 0.52))
		_dust(point + Vector2(side * 14.0, -6.0), 1.6)
	camera.shake(strength)


func _on_pickup_collected(point: Vector2) -> void:
	for side: int in [-1, 1]:
		_burst(point, side, 10, 110.0, Color(1.0, 0.86, 0.55))


func _on_fighter_acted(action: StringName, point: Vector2, _is_echo: bool) -> void:
	match action:
		&"jump":
			_dust(point + Vector2(0.0, -4.0), 0.8)
		&"air_jump": # след тени, от которого Рэй оттолкнулся
			_flash(point + Vector2(0.0, -2.0), 0.7, ECHO_COLOR)
			for side: int in [-1, 1]:
				_burst(point, side, 8, 80.0, ECHO_COLOR)
		&"land":
			_dust(point + Vector2(-8.0, -4.0), 0.8)
			_dust(point + Vector2(8.0, -4.0), 0.8)
		&"dodge":
			_dust(point + Vector2(0.0, -6.0), 1.0)


## Павшие рассыпаются пеплом.
func _on_enemy_died(point: Vector2, is_boss: bool) -> void:
	for side: int in [-1, 1]:
		_burst(point + Vector2(0.0, -16.0), side, 40 if is_boss else 16, 200.0 if is_boss else 90.0, ASH_COLOR)
	if is_boss:
		_flash(point + Vector2(0.0, -30.0), 3.0, Color.WHITE)
		camera.shake(9.0)


func _on_echo_swapped(from: Vector2, to: Vector2) -> void:
	_puff(from)
	_puff(to)
	camera.shake(1.5)


func _puff(point: Vector2) -> void:
	_flash(point + Vector2(0.0, -18.0), 1.0, ECHO_COLOR)
	for side: int in [-1, 1]:
		_burst(point + Vector2(0.0, -18.0), side, 12, 95.0, ECHO_COLOR)


func _flash(point: Vector2, size: float, color: Color) -> void:
	_flashes[_next_flash].modulate = color
	_flashes[_next_flash].play(point, size, _next_flash * 0.7)
	_next_flash = (_next_flash + 1) % BURST_POOL


func _dust(point: Vector2, size: float) -> void:
	_dusts[_next_dust].modulate.a = 0.7
	_dusts[_next_dust].play(point, size)
	_next_dust = (_next_dust + 1) % BURST_POOL


func _burst(point: Vector2, direction: int, amount: int, speed: float, color: Color) -> void:
	var spark := _sparks[_next_spark]
	_next_spark = (_next_spark + 1) % SPARK_POOL
	spark.position = point
	spark.amount = amount
	spark.direction = Vector2(direction, -0.45)
	spark.initial_velocity_min = speed * 0.3
	spark.initial_velocity_max = speed
	spark.color = color
	spark.restart()
