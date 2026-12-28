class_name RoofShade
extends Enemy
## Тень с крыши: висит под карнизом и падает на того, кто прошёл внизу.
## На земле быстрая: рубит вблизи и прыгает издалека — под прыжок можно проскочить.

const DROP_WIDTH := 38.0
const DROP_DEPTH := 230.0
const LEAP_FROM := 74.0
const LEAP_TO := 170.0
const LEAP_COOLDOWN := 130

@export var drop: AttackData
@export var leap: AttackData
## Висит ли в начале. Ставьте узел на 45 пикселей ниже верха карниза.
@export var is_perched: bool = true

var _leap_cooldown: int = 0


func _update_timers() -> void:
	super()
	_leap_cooldown = maxi(_leap_cooldown - 1, 0)


func _tick_patrol() -> float:
	if not is_perched:
		return super()
	var to_target := _target.global_position - global_position
	if _target.health.current > 0 and absf(to_target.x) < DROP_WIDTH and to_target.y > 20.0 and to_target.y < DROP_DEPTH:
		_face(1 if to_target.x >= 0.0 else -1)
		state = State.ATTACK
		runner.start(drop, facing)
	return 0.0


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if distance > LEAP_FROM and distance < LEAP_TO and _leap_cooldown == 0:
		_leap_cooldown = LEAP_COOLDOWN
		return leap
	return super(to_target)


func _tick_attack() -> float:
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or runner.phase != AttackRunner.Phase.ACTIVE:
		return speed
	is_perched = false
	if runner.attack == leap: # в прыжке пола под ногами нет
		velocity.x = facing * leap.lunge_speed
		return velocity.x
	return speed


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	is_perched = false
	return super(hit)


func _move(speed: float, delta: float) -> void:
	if is_perched:
		velocity = Vector2.ZERO
		return
	super(speed, delta)
