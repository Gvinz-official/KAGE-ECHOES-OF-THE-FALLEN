class_name PalaceArcher
extends Enemy
## Дворцовый лучник: держит коридор стрелами. Стрелу можно разрубить,
## заблокировать или парированием вернуть. Подошедшего вплотную отталкивает ногой.

const CLOSE := 40.0
const BOW := Vector2(16.0, -26.0)

@export var kick: AttackData
@export var arrow_scene: PackedScene

var _aim: Vector2


func _choose_attack(to_target: Vector2) -> AttackData:
	return kick if absf(to_target.x) < CLOSE else super(to_target)


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or runner.attack != data.attack:
		return speed
	if runner.phase == AttackRunner.Phase.STARTUP and data.attack.startup - runner.phase_tick >= 8:
		_aim = _target.global_position + Vector2(0.0, -18.0) # прицел замирает чуть раньше выстрела
	elif runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		VoiceOrb.launch(arrow_scene, self, global_position + Vector2(facing * BOW.x, BOW.y), _aim)
	return speed
