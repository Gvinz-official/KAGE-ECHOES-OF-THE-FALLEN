class_name PaperTiger
extends Enemy
## Тигр-оригами: приседает и прыгает туда, где Рэй стоял в начале, вблизи бьёт лапой.
## Убитый разворачивается в лист, и из листа складывается журавль.

const LEAP_MIN := 74.0
const LEAP_MAX := 190.0

@export var pounce: AttackData
@export var child_scene: PackedScene

var _leap_speed: float = 0.0


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if distance >= LEAP_MIN and distance <= LEAP_MAX:
		_leap_speed = clampf(distance * 1.9, 150.0, 330.0)
		return pounce
	return super(to_target)


func _tick_attack() -> float:
	var speed := super()
	if state == State.ATTACK and runner.is_running() and runner.attack == pounce:
		# В прыжке пола под лапами нет, поэтому скорость задаётся здесь.
		return facing * _leap_speed if runner.phase == AttackRunner.Phase.ACTIVE else 0.0
	return speed


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == pounce and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity.x = speed
	super(speed, delta)


func _die(hit: HitInfo) -> void:
	_fold_again.call_deferred()
	super(hit)


func _fold_again() -> void:
	if child_scene == null or not is_inside_tree():
		return
	var child := child_scene.instantiate() as Enemy
	child.position = position + Vector2(-facing * 20.0, -54.0)
	add_sibling(child)
	CombatEvents.sound_requested.emit(&"paper_rise", global_position)
