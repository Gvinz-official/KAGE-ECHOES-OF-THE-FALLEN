class_name LastExecutioner
extends Executioner
## Босс «Последний Палач»: Рэй, каким его запомнил Писарь, сложенный из бумаги.
##
## Он умеет всё, чему Рэй научился при жизни, и не умеет жалеть. Эхо он не знает:
## удары Эхо проходят сквозь его стойку парирования и ранят сильнее.
## Фаза 2: после удара сверху бегут огни, пауз почти нет.
const ECHO_SCALE := 1.5
const FURY_COOLDOWN := 20
const WAVE_FROM := 64.0

@export var wave_scene: PackedScene


func _check_phase() -> void:
	super()
	if state == State.DEAD:
		velocity = Vector2.ZERO


func _attack_finished() -> void:
	_series.clear()
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


## Эхо у него нет, поэтому и записывать нечего.
func _record(_attack: AttackData) -> void:
	pass


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if phase == 1 or state != State.ATTACK or not runner.is_running() or runner.attack != slam:
		return speed
	if before == AttackRunner.Phase.ACTIVE and runner.phase == AttackRunner.Phase.RECOVERY and is_on_floor():
		for side: int in [-1, 1]:
			var wave := wave_scene.instantiate() as Shockwave
			wave.direction = side
			wave.position = position + Vector2(side * WAVE_FROM, 0.0)
			add_sibling(wave)
	return speed


func _answer(hit: HitInfo) -> HitInfo.Result:
	if not hit.get_fighter() is Echo:
		return super(hit)
	# Того, кто пожалел, он не помнит и не ждёт.
	runner.stop()
	state = State.CHASE
	_cooldown_left = RISE_COOLDOWN
	return _receive_hit(hit)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if hit.get_fighter() is Echo and not is_guarding():
		hit.damage = roundi(hit.damage * ECHO_SCALE)
	return super(hit)
