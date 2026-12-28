class_name CrystalLens
extends Enemy
## Осколок-линза: парит на высоте Рэя и бьёт прямым лучом.
## Перед ударом останавливается и целится: от луча уходят прыжком или спрыгивают вниз.

const KEEP_DISTANCE := 130.0
const DRIFT := 300.0
const BEAM_HEIGHT := 18.0 ## луч выше точки узла
## На сколько линза может промахнуться по высоте, чтобы всё же ударить.
const AIM_ERROR := 7.0

var _age: int = 0
var _home: Vector2
var _wanted: Vector2


func _ready() -> void:
	super()
	_home = position


## Докуда летит луч: стена его останавливает.
func get_beam_length() -> float:
	var from := global_position + Vector2(0.0, -BEAM_HEIGHT)
	var length := data.attack.hitbox.end.x
	var ray := PhysicsRayQueryParameters2D.create(from, from + Vector2(facing * length, 0.0), 1)
	var found := get_world_2d().direct_space_state.intersect_ray(ray)
	return length if found.is_empty() else absf(found.position.x - from.x)


func _tick_patrol() -> float:
	_wanted = (_home + Vector2(sin(_age * 0.012) * 30.0, 0.0) - position).limit_length(data.patrol_speed)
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
	_wanted = Vector2(to_target.x - facing * KEEP_DISTANCE, to_target.y).limit_length(data.chase_speed)
	if _cooldown_left == 0 and _flinch_left == 0 and absf(to_target.y) < AIM_ERROR and _sees_target():
		state = State.ATTACK
		runner.start(data.attack, facing)
	return 0.0


func _tick_attack() -> float:
	_wanted = Vector2.ZERO
	var before := runner.phase
	super()
	if runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		CombatEvents.sound_requested.emit(&"beam", global_position)
	return 0.0


func _move(_speed: float, delta: float) -> void:
	_age += 1
	if state == State.STAGGER or state == State.DEAD:
		_wanted = Vector2.ZERO
	var bob := Vector2(0.0, sin(_age * 0.05) * 6.0) if state == State.PATROL else Vector2.ZERO
	velocity = velocity.move_toward(_wanted + bob, DRIFT * delta)
	move_and_slide()


func _can_recover() -> bool:
	return true
