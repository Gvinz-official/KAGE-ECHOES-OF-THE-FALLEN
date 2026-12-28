class_name MirrorReflection
extends CharacterBody2D
## Отражение Зеркального ронина: стоит там, где он начал удар, и повторяет его.
## Разбивается от парирования или когда удар закончен.

const GRAVITY := 1100.0
const FADE := 0.6

var _attack: AttackData
var _facing: int = 1
var _leap_speed: float = 0.0
var _delay: int = 0

@onready var _runner: AttackRunner = $AttackRunner
@onready var _visual: AnimatedSprite2D = $Visual


static func launch(scene: PackedScene, source: Node2D, attack: AttackData, facing: int, leap_speed: float, delay: int) -> MirrorReflection:
	var reflection := scene.instantiate() as MirrorReflection
	reflection._attack = attack
	reflection._facing = facing
	reflection._leap_speed = leap_speed
	reflection._delay = delay
	reflection.position = source.position
	source.add_sibling(reflection)
	return reflection


func _ready() -> void:
	_visual.flip_h = _facing < 0
	_visual.play(&"idle")
	_runner.damage_scale = FADE
	_runner.connected.connect(func(_hit: HitInfo, result: HitInfo.Result) -> void:
		if result == HitInfo.Result.PARRIED:
			_vanish())


func _physics_process(delta: float) -> void:
	if _delay > 0:
		_delay -= 1
		_visual.modulate.a = 0.35
		if _delay == 0:
			_runner.start(_attack, _facing)
		return
	_runner.tick(self)
	if not _runner.is_running():
		_vanish()
		return
	var speed := 0.0
	if _runner.phase == AttackRunner.Phase.ACTIVE:
		speed = _leap_speed if _attack.active_until_land else _attack.lunge_speed
	velocity.x = _facing * speed
	velocity.y = minf(velocity.y + GRAVITY * delta, 420.0)
	move_and_slide()
	_visual.animation = _attack.animation
	_visual.frame = _runner.get_frame(_visual.sprite_frames.get_frame_count(_attack.animation))
	# Перед ударом отражение вспыхивает, как и сам ронин.
	var is_warning := _runner.phase == AttackRunner.Phase.STARTUP \
		and _attack.startup - _runner.phase_tick <= EnemyVisual.WARNING_TICKS
	_visual.modulate = Color(2.2, 0.9, 1.0, 0.9) if is_warning else Color(1.0, 1.0, 1.0, 0.7)


func _vanish() -> void:
	if is_queued_for_deletion():
		return
	CombatEvents.sound_requested.emit(&"echo_vanish", global_position)
	queue_free()
