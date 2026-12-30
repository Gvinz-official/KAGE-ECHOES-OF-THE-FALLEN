class_name VoiceOrb
extends CharacterBody2D
## Крик духа: летит прямо. Удар клинка его гасит, парирование отправляет назад.

const RADIUS := 7.0

@export var attack: AttackData
## Чем бьёт отражённый крик.
@export var returned_attack: AttackData
@export var speed: float = 125.0
@export var return_speed: float = 300.0
@export var cast_sound: StringName = &"voice"
@export var burst_sound: StringName = &"voice_burst"

var is_returned: bool = false
var _source: Node2D
var _heading: Vector2 = Vector2.RIGHT

@onready var _runner: AttackRunner = $AttackRunner
@onready var _hurtbox: Hurtbox = $Hurtbox


static func launch(scene: PackedScene, source: Node2D, from: Vector2, to: Vector2) -> VoiceOrb:
	var orb := scene.instantiate() as VoiceOrb
	orb._source = source
	orb._heading = (to - from).normalized()
	source.add_sibling(orb)
	orb.global_position = from
	return orb


func _ready() -> void:
	_runner.connected.connect(_on_connected)
	_hurtbox.handler = _on_cut
	_runner.start(attack, 1 if _heading.x >= 0.0 else -1)
	CombatEvents.sound_requested.emit(cast_sound, global_position)


func _physics_process(_delta: float) -> void:
	if is_returned and is_instance_valid(_source):
		_heading = global_position.direction_to(_source.global_position + Vector2(0.0, -22.0))
	velocity = _heading * (return_speed if is_returned else speed)
	move_and_slide()
	_runner.tick(self)
	if get_slide_collision_count() > 0 or not _runner.is_running():
		_burst()
	queue_redraw()


func _on_connected(_hit: HitInfo, result: HitInfo.Result) -> void:
	if result != HitInfo.Result.PARRIED or is_returned:
		_burst()
		return
	_return()


func _return() -> void:
	is_returned = true
	_heading = -_heading
	_hurtbox.queue_free()
	_runner.target_mask = 32 # enemy_hurtbox
	_runner.start(returned_attack, 1 if _heading.x >= 0.0 else -1)


func _on_cut(hit: HitInfo) -> HitInfo.Result:
	if is_queued_for_deletion() or is_returned:
		return HitInfo.Result.IGNORED
	if hit.attack.returns_shots:
		_return.call_deferred()
		CombatEvents.sound_requested.emit(&"parry", global_position)
		return HitInfo.Result.HIT
	_burst()
	return HitInfo.Result.HIT


func _burst() -> void:
	if is_queued_for_deletion():
		return
	CombatEvents.sound_requested.emit(burst_sound, global_position)
	queue_free()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.008
	var color := Color(0.4, 0.8, 1.0) if is_returned else Color(0.72, 0.4, 1.0)
	Glow.draw(self, Vector2.ZERO, 26.0, Color(color, 0.55))
	for i in 3: # кольца звука бегут назад
		var part := fposmod(time * 0.35 + i / 3.0, 1.0)
		draw_arc(-_heading * part * 16.0, RADIUS * (1.0 - part * 0.55), 0.0, TAU, 14, Color(color, 0.8 - part * 0.7), 1.0)
	draw_circle(Vector2.ZERO, RADIUS - 3.0 + sin(time) * 0.8, Color(0.96, 0.92, 1.0))
