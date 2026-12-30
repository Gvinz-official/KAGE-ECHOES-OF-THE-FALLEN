class_name Scarecrow
extends Enemy
## Живое пугало. Стоит среди настоящих, пока на него смотрят: оно ждёт, когда Рэй
## повернётся спиной или пройдёт мимо. Тогда поворачивает голову и прыгает.
## Ударить можно и первым.
const NOTICE := Vector2(104.0, 60.0)
const NEAR := 34.0
const LEAP_FROM := 58.0

@export var wake: AttackData
@export var pounce: AttackData

var is_still: bool = true
var _side: int = 0 ## с какой стороны подошёл Рэй
var _leap_speed: float = 0.0


func _tick_patrol() -> float:
	if not is_still:
		if _sees_target():
			return super()
		is_still = true # потерял Рэя — снова пугало
		_side = 0
		return 0.0
	var offset := _target.global_position - global_position
	if absf(offset.x) > NOTICE.x or absf(offset.y) > NOTICE.y or _target.health.current == 0:
		_side = 0
		return 0.0
	var side := 1 if offset.x > 0.0 else -1
	if _side == 0:
		_side = side
	var looks_away := _target.movement.facing == side
	if (side != _side or looks_away) and absf(offset.x) > NEAR and _sees_target():
		_wake(side)
	return 0.0


func _wake(side: int) -> void:
	is_still = false
	_face(side)
	state = State.ATTACK
	runner.start(wake, facing)
	CombatEvents.sound_requested.emit(&"straw", global_position)


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if distance <= data.attack_range:
		return data.attack
	if distance < LEAP_FROM or distance > data.sight.x:
		return null
	_leap_speed = clampf(distance * 1.7, 90.0, 260.0)
	return pounce


func _get_follow_up(attack: AttackData) -> AttackData:
	if attack != wake:
		return null
	var distance := absf(_target.global_position.x - global_position.x)
	_leap_speed = clampf(distance * 1.7, 90.0, 260.0)
	return pounce


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == pounce and runner.phase == AttackRunner.Phase.ACTIVE:
		speed = facing * _leap_speed
		velocity.x = speed
	super(speed, delta)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if is_still:
		is_still = false
		CombatEvents.sound_requested.emit(&"straw", global_position)
	return super(hit)
