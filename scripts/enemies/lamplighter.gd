class_name Lamplighter
extends Enemy
## Фонарщик: забрасывает улицу огнём издалека, вблизи отмахивается шестом.
## Он не гонится за Рэем, а отнимает место: гасите огонь клинком и подходите.

const CLOSE := 54.0

@export var sweep: AttackData
@export var lantern_scene: PackedScene


func _choose_attack(to_target: Vector2) -> AttackData:
	return sweep if absf(to_target.x) < CLOSE else super(to_target)


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if runner.attack == data.attack and runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		FireLantern.launch(lantern_scene, self, global_position + Vector2(facing * 18.0, -34.0), _target.global_position)
	return speed
