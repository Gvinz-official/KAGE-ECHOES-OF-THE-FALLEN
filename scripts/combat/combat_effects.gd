class_name CombatEffects
extends Node2D
## Искры, тряска камеры и звуки ударов. Слушает CombatEvents.

const SPARK_POOL := 8
const HEAVY_DAMAGE := 18
const ECHO_COLOR := Color(0.5, 0.8, 1.0)

@export var camera: RoomCamera
@export var sound_swing_light: AudioStream
@export var sound_swing_heavy: AudioStream
@export var sound_hit_light: AudioStream
@export var sound_hit_heavy: AudioStream
@export var sound_block: AudioStream
@export var sound_parry: AudioStream
@export var sound_pickup: AudioStream
@export var sound_echo_record: AudioStream
@export var sound_echo_appear: AudioStream
@export var sound_echo_swap: AudioStream

var _sparks: Array[CPUParticles2D] = []
var _next_spark: int = 0
var _swing_player := AudioStreamPlayer.new()
var _hit_player := AudioStreamPlayer.new()
var _echo_player := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(_swing_player)
	add_child(_hit_player)
	add_child(_echo_player)
	_echo_player.volume_db = -12.0
	_swing_player.volume_db = -14.0
	_hit_player.volume_db = -7.0
	_hit_player.max_polyphony = 4
	for i in SPARK_POOL:
		_sparks.append(_create_spark())
	CombatEvents.attack_swung.connect(_on_attack_swung)
	CombatEvents.attack_connected.connect(_on_attack_connected)
	CombatEvents.impact.connect(_on_impact)
	CombatEvents.pickup_collected.connect(_on_pickup_collected)
	CombatEvents.echo_record_changed.connect(_on_echo_record_changed)
	CombatEvents.echo_appeared.connect(_on_echo_appeared)
	CombatEvents.echo_vanished.connect(_on_echo_vanished)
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


func _on_impact(point: Vector2, strength: float) -> void:
	for side: int in [-1, 1]:
		_burst(point, side, 14, 190.0, Color(0.62, 0.56, 0.52))
	_play_hit(sound_hit_heavy)
	camera.shake(strength)


func _on_pickup_collected(point: Vector2) -> void:
	for side: int in [-1, 1]:
		_burst(point, side, 10, 110.0, Color(1.0, 0.86, 0.55))
	_play_echo(sound_pickup, 1.0)


func _on_echo_record_changed(is_recording: bool) -> void:
	_play_echo(sound_echo_record, 1.25 if is_recording else 0.9)


func _on_echo_appeared(point: Vector2) -> void:
	_puff(point)
	_play_echo(sound_echo_appear, 1.0)


func _on_echo_vanished(point: Vector2) -> void:
	_puff(point)


func _on_echo_swapped(from: Vector2, to: Vector2) -> void:
	_puff(from)
	_puff(to)
	_play_echo(sound_echo_swap, 1.0)
	camera.shake(1.5)


func _puff(point: Vector2) -> void:
	for side: int in [-1, 1]:
		_burst(point + Vector2(0.0, -18.0), side, 12, 95.0, ECHO_COLOR)


func _play_echo(stream: AudioStream, pitch: float) -> void:
	_echo_player.stream = stream
	_echo_player.pitch_scale = pitch
	_echo_player.play()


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
