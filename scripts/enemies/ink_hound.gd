class_name InkHound
extends Boss
## Босс «Чернильный пёс»: зверь из туши, которого Писарь оставил стереть последнего
## свидетеля. Он стирает само додзё.
##
## - укусы: первый можно отбить или уклониться, второй идёт следом снизу вверх;
## - бросок через весь зал: перепрыгнуть. Врезался в стену — оглушён сам;
## - нырок в лужу: вылезает под Рэем, место видно заранее;
## - вой: стирает помост и заливает пол тушью. Тяжёлый удар во время замаха его обрывает.
## Фаза 2: рядом с Рэем встаёт Маска (MaskAlly), пёс злее и воет чаще.
##
## Порядок ударов постоянный, случайности нет.

const ROAR_TICKS := 110
const FURY_COOLDOWN := 26
const RISE_COOLDOWN := 24
const HEAVY_POISE := 28
const BITE_DISTANCE := 92.0
const FAR := 210.0
const DIG_SPEED := 200.0
const DAZED_TICKS := 84
const BROKEN_TICKS := 90
const STAB_TICKS := 96
const STAB_DAMAGE := 14
const POOL_STEP := 74.0

@export var bite: AttackData
@export var bite_up: AttackData
@export var charge: AttackData
@export var dive: AttackData
@export var erupt: AttackData
@export var howl: AttackData
@export var pool_scene: PackedScene
@export var wave_scene: PackedScene

var _step: int = 0
var _erased: int = 0


func _start_fight() -> void:
	_cooldown_left = 60


func is_in_puddle() -> bool:
	if state != State.ATTACK:
		return false
	return (runner.attack == dive and runner.phase != AttackRunner.Phase.STARTUP) \
		or (runner.attack == erupt and runner.phase == AttackRunner.Phase.STARTUP)


func is_howling() -> bool:
	return state == State.ATTACK and runner.attack == howl and runner.phase == AttackRunner.Phase.STARTUP


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	match _step % 5:
		0, 2:
			attack = bite if distance <= BITE_DISTANCE else charge if distance > FAR else null
		1:
			attack = charge if distance > 60.0 else bite
		3:
			attack = dive
		4:
			attack = howl
	if attack != null:
		_step += 1
	return attack


## Рэй на помосте: издалека не достать, поэтому пёс ныряет.
func _tick_chase() -> float:
	if _cooldown_left == 0 and _flinch_left == 0 and _player.is_on_floor() \
			and global_position.y - _player.global_position.y >= 40.0:
		state = State.ATTACK
		runner.start(howl if _step % 2 == 0 else dive, facing)
		_step += 1
		return 0.0
	return super()


func _get_follow_up(attack: AttackData) -> AttackData:
	if attack == dive:
		return erupt
	return bite_up if attack == bite else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var attack := runner.attack
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	if attack == dive and runner.attack == erupt:
		CombatEvents.sound_requested.emit(&"ink", global_position)
	var has_begun := runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP
	match runner.attack:
		dive:
			if has_begun:
				CombatEvents.sound_requested.emit(&"ink", global_position)
			return 0.0
		erupt:
			if has_begun:
				facing = 1 if _player.global_position.x > global_position.x else -1
				CombatEvents.impact.emit(global_position + Vector2(0.0, -4.0), 5.0)
				CombatEvents.sound_requested.emit(&"hound", global_position)
		charge:
			if has_begun:
				CombatEvents.sound_requested.emit(&"hound", global_position)
			if runner.phase == AttackRunner.Phase.ACTIVE and test_move(global_transform, Vector2(facing * 6.0, -1.0)):
				_crash()
				return 0.0
		howl:
			if has_begun:
				_erase()
	return speed


## Влетел в стену сам: лучшее время бить.
func _crash() -> void:
	CombatEvents.impact.emit(global_position + Vector2(facing * 40.0, -30.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	_stun(DAZED_TICKS)


func _stun(ticks: int) -> void:
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = ticks
	velocity.x = 0.0


func _erase() -> void:
	CombatEvents.sound_requested.emit(&"howl", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -50.0), 4.0)
	var planks := get_tree().get_nodes_in_group(InkPlatform.GROUP)
	if not planks.is_empty():
		(planks[_erased % planks.size()] as InkPlatform).erase()
		_erased += 1
	var count := 2 if phase == 1 else 3
	for i in count:
		var pool := pool_scene.instantiate() as InkPool
		pool.position = Vector2(_player.global_position.x + (i - (count - 1) * 0.5) * POOL_STEP, position.y)
		add_sibling(pool)


## В луже он ползёт к Рэю, но место выхода выбирает заранее.
func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == dive and runner.phase == AttackRunner.Phase.ACTIVE:
		var to_player := _player.global_position.x - global_position.x
		var step := clampf(to_player, -DIG_SPEED * delta, DIG_SPEED * delta)
		velocity.x = 0.0
		if not test_move(global_transform, Vector2(step, -1.0)):
			global_position.x += step
	elif state == State.ATTACK and runner.attack == charge and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity.x = speed # разбег без разгона
	super(speed, delta)


## Клинок Маски. false — сейчас пса не достать.
func can_be_stabbed() -> bool:
	return is_awake and phase == 2 and state != State.DEAD and not is_steady() and not is_in_puddle() and not is_roaring


func take_stab() -> void:
	_stun(STAB_TICKS)
	flash_left = 6
	health.damage(mini(STAB_DAMAGE, health.current - 1))
	CombatEvents.impact.emit(global_position + Vector2(0.0, -40.0), 5.0)
	CombatEvents.sound_requested.emit(&"hit_heavy", global_position)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD or is_in_puddle():
		return HitInfo.Result.IGNORED
	var is_broken := is_howling() and hit.attack.poise_damage >= HEAVY_POISE
	var result := super(hit)
	_flinch_left = 0
	if state == State.DEAD:
		return result
	if is_broken:
		_stagger(hit, BROKEN_TICKS)
		CombatEvents.sound_requested.emit(&"iron_crack", global_position)
	if _is_second_phase_due():
		_step = 3
		_roar(ROAR_TICKS)
	return result


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
