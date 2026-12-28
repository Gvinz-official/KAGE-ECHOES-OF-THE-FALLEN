class_name SnowRaven
extends Enemy
## Снежный ворон: кружит над головой, отлетает назад и бросается по прямой.
## Бросок идёт туда, где Рэй был в начале, поэтому от него легко уйти.
## Промахнувшись, ворон втыкается в снег и лежит — время бить.

const KEEP_DISTANCE := 92.0
const HOVER_HEIGHT := 74.0
const DRIFT := 420.0
const DIVE_SPEED := 330.0
const STUCK_TICKS := 80

var _age: int = 0
var _home: Vector2
var _wanted: Vector2
var _heading: Vector2


func _ready() -> void:
	super()
	_home = position


func _tick_patrol() -> float:
	_wanted = (_home + Vector2(sin(_age * 0.014) * 46.0, 0.0) - position).limit_length(data.patrol_speed)
	if absf(_wanted.x) > 4.0:
		facing = 1 if _wanted.x > 0.0 else -1
	if _sees_target():
		state = State.CHASE
		_cooldown_left = 40
		CombatEvents.sound_requested.emit(&"raven", global_position)
	return 0.0


func _tick_chase() -> float:
	var to_target := _target.global_position - global_position
	if _target.health.current == 0 or to_target.length() > data.lose_distance:
		state = State.PATROL
		return 0.0
	_face(1 if to_target.x > 0.0 else -1)
	_wanted = (to_target - Vector2(facing * KEEP_DISTANCE, HOVER_HEIGHT)).limit_length(data.chase_speed)
	if _cooldown_left == 0 and _flinch_left == 0 and to_target.y > 20.0 and _sees_target():
		state = State.ATTACK
		_heading = (to_target + Vector2(0.0, 6.0)).normalized()
		runner.start(data.attack, facing)
		CombatEvents.sound_requested.emit(&"raven", global_position)
	return 0.0


func _tick_attack() -> float:
	super()
	_wanted = Vector2.ZERO
	if state != State.ATTACK or not runner.is_running():
		return 0.0
	match runner.phase:
		AttackRunner.Phase.STARTUP: # отлетает назад — это и есть предупреждение
			_wanted = -_heading * 46.0
		AttackRunner.Phase.ACTIVE:
			if is_on_wall():
				_get_stuck()
		AttackRunner.Phase.RECOVERY:
			if is_on_floor():
				_get_stuck()
	return 0.0


func _get_stuck() -> void:
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = STUCK_TICKS
	velocity = Vector2.ZERO
	_cooldown_left = data.attack_cooldown_ticks


func _move(_speed: float, delta: float) -> void:
	_age += 1
	if state == State.STAGGER or state == State.DEAD: # раненый падает
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		velocity.y = minf(velocity.y + GRAVITY * delta, 420.0)
	elif state == State.ATTACK and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity = _heading * DIVE_SPEED
	else:
		velocity = velocity.move_toward(_wanted + Vector2(0.0, sin(_age * 0.08) * 10.0), DRIFT * delta)
	move_and_slide()


func _can_recover() -> bool:
	return true
