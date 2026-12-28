class_name ExecutionerEcho
extends CharacterBody2D
## Эхо Палача: появляется на его месте и повторяет записанную серию — по тем же
## правилам, что и Эхо Рэя. Начинает туда, куда Палач смотрел при вызове.
## Рассеивается от любого удара, от парирования или когда серия закончена.

const GRAVITY := 1100.0
const DELAY := 34
const DAMAGE := 0.7

## Один удар серии.
class Blow:
	var attack: AttackData
	var facing: int
	var leap_speed: float

	func _init(new_attack: AttackData, new_facing: int, new_speed: float) -> void:
		attack = new_attack
		facing = new_facing
		leap_speed = new_speed

var _blows: Array[Blow] = []
var _index: int = 0
## -1, если Эхо повторяет серию в другую сторону.
var _mirror: int = 1
var _facing: int = 1
var _delay: int = DELAY

@onready var _runner: AttackRunner = $AttackRunner
@onready var _visual: AnimatedSprite2D = $Visual
@onready var _hurtbox: Hurtbox = $Hurtbox


static func launch(scene: PackedScene, source: Node2D, blows: Array[Blow], facing: int) -> ExecutionerEcho:
	var echo := scene.instantiate() as ExecutionerEcho
	echo._blows = blows
	echo._facing = facing
	echo._mirror = facing * blows[0].facing
	echo.position = source.position
	source.add_sibling(echo)
	return echo


func _ready() -> void:
	_hurtbox.handler = _receive_hit
	_visual.flip_h = _facing < 0
	_visual.play(&"idle")
	_runner.damage_scale = DAMAGE
	_runner.connected.connect(func(_hit: HitInfo, result: HitInfo.Result) -> void:
		if result == HitInfo.Result.PARRIED:
			vanish())
	CombatEvents.sound_requested.emit(&"echo_appear", global_position)


func is_fighting() -> bool:
	return _delay == 0 and _runner.is_running()


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _delay > 0:
		_delay -= 1
		_visual.modulate.a = 0.35
		if _delay == 0:
			_start_blow()
		return
	_runner.tick(self)
	if is_queued_for_deletion():
		return # этот удар парировали
	if _index + 1 < _blows.size() and _runner.can_chain():
		_index += 1
		_start_blow()
	elif not _runner.is_running():
		vanish()
		return
	var speed := Executioner.get_forced_speed(_runner, _blows[_index].leap_speed)
	if speed < 0.0:
		speed = _runner.attack.lunge_speed if _runner.phase == AttackRunner.Phase.ACTIVE else 0.0
	velocity.x = _facing * speed
	velocity.y = minf(velocity.y + GRAVITY * delta, 420.0)
	move_and_slide()
	_draw_blow()


func _start_blow() -> void:
	var blow := _blows[_index]
	_facing = blow.facing * _mirror
	if _index > 0 and blow.attack.id == &"executioner_slam":
		velocity.y = Executioner.SECOND_JUMP
	_runner.start(blow.attack, _facing)


func _draw_blow() -> void:
	var attack := _runner.attack
	_visual.flip_h = _facing < 0
	_visual.animation = attack.animation
	_visual.frame = _runner.get_frame(_visual.sprite_frames.get_frame_count(attack.animation))
	# Перед ударом Эхо вспыхивает, как и сам Палач.
	var is_warning := _runner.phase == AttackRunner.Phase.STARTUP \
		and attack.startup - _runner.phase_tick <= EnemyVisual.WARNING_TICKS
	_visual.modulate = Color(2.2, 1.6, 1.6, 0.95) if is_warning else Color(1.0, 1.0, 1.0, 0.75)


## Пока Эхо только проявляется, его ещё нельзя задеть.
func _receive_hit(_hit: HitInfo) -> HitInfo.Result:
	if _delay > 0 or is_queued_for_deletion():
		return HitInfo.Result.IGNORED
	vanish()
	return HitInfo.Result.HIT


func vanish() -> void:
	if is_queued_for_deletion():
		return
	CombatEvents.sound_requested.emit(&"echo_vanish", global_position)
	queue_free()
