class_name CombatEffects
extends Node2D
## Искры, тряска камеры и звуки ударов. Слушает CombatEvents.

const SPARK_POOL := 8
const HEAVY_DAMAGE := 18

@export var camera: RoomCamera
@export var sound_swing_light: AudioStream
@export var sound_swing_heavy: AudioStream
@export var sound_hit_light: AudioStream
@export var sound_hit_heavy: AudioStream
@export var sound_block: AudioStream
@export var sound_parry: AudioStream

var _sparks: Array[CPUParticles2D] = []
var _next_spark: int = 0
var _swing_player := AudioStreamPlayer.new()
var _hit_player := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(_swing_player)
	add_child(_hit_player)
	_swing_player.volume_db = -14.0
	_hit_player.volume_db = -7.0
	_hit_player.max_polyphony = 4
	for i in SPARK_POOL:
		_sparks.append(_create_spark())
	CombatEvents.attack_swung.connect(_on_attack_swung)
	CombatEvents.attack_connected.connect(_on_attack_connected)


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


func _on_attack_swung(attack: AttackData) -> void:
	_swing_player.stream = sound_swing_heavy if attack.damage >= HEAVY_DAMAGE else sound_swing_light
	_swing_player.pitch_scale = randf_range(0.94, 1.06)
	_swing_player.play()


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result, point: Vector2) -> void:
	var heavy := hit.attack.damage >= HEAVY_DAMAGE
	match result:
		HitInfo.Result.PARRIED:
			_burst(point, -hit.facing, 22, 260.0, Color(0.75, 0.92, 1.0))
			_play_hit(sound_parry)
			camera.shake(3.0)
		HitInfo.Result.BLOCKED:
			_burst(point, -hit.facing, 7, 130.0, Color(1.0, 0.82, 0.5))
			_play_hit(sound_block)
			camera.shake(1.0)
		_:
			var amount := clampi(hit.attack.damage, 6, 30)
			_burst(point, hit.facing, amount, 110.0 + hit.attack.damage * 5.0, Color(0.85, 0.16, 0.22))
			_play_hit(sound_hit_heavy if heavy else sound_hit_light)
			camera.shake(hit.attack.shake)


func _play_hit(stream: AudioStream) -> void:
	_hit_player.stream = stream
	_hit_player.pitch_scale = randf_range(0.95, 1.05)
	_hit_player.play()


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
