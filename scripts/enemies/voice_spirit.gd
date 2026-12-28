class_name VoiceSpirit
extends Enemy
## Голос: дух, который парит в стороне и бросает крик — медленный шар.
## Шар можно разрубить, заблокировать или парированием вернуть хозяину.

const KEEP_DISTANCE := 118.0
const HOVER_HEIGHT := 34.0
const DRIFT := 260.0
const BOB_SPEED := 0.05

@export var orb_scene: PackedScene

var _age: int = 0
var _home: Vector2
var _wanted: Vector2


func _ready() -> void:
	super()
	_home = position


func _tick_patrol() -> float:
	_wanted = (_home + Vector2(sin(_age * 0.012) * 36.0, 0.0) - position).limit_length(data.patrol_speed)
	if absf(_wanted.x) > 4.0:
		facing = 1 if _wanted.x > 0.0 else -1
	if _sees_target():
		state = State.CHASE
		_cooldown_left = 40
	return 0.0


func _tick_chase() -> float:
	var to_target := _target.global_position - global_position
	if _target.health.current == 0 or to_target.length() > data.lose_distance:
		state = State.PATROL
		return 0.0
	_face(1 if to_target.x > 0.0 else -1)
	var place := Vector2(to_target.x - facing * KEEP_DISTANCE, to_target.y - HOVER_HEIGHT)
	_wanted = place.limit_length(data.chase_speed)
	if _cooldown_left == 0 and _flinch_left == 0 and _sees_target():
		state = State.ATTACK
		runner.start(data.attack, facing)
	return 0.0


func _tick_attack() -> float:
	_wanted = Vector2.ZERO
	var before := runner.phase
	super()
	if runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		VoiceOrb.launch(orb_scene, self, global_position + Vector2(facing * 12.0, -24.0),
			_target.global_position + Vector2(0.0, -18.0))
	return 0.0


func _move(_speed: float, delta: float) -> void:
	_age += 1
	if state == State.STAGGER or state == State.DEAD:
		_wanted = Vector2.ZERO
	var bob := Vector2(0.0, sin(_age * BOB_SPEED) * 9.0)
	velocity = velocity.move_toward(_wanted + bob, DRIFT * delta)
	move_and_slide()


func _can_recover() -> bool:
	return true
