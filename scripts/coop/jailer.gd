class_name Jailer
extends Boss
## Босс второй главы на двоих: Тюремщик.
##
## Бросает цепь и держит пойманного. Сам пойманный ничего не может:
## цепь разбивает напарник. Разбитая цепь валит Тюремщика — это лучшее
## время для ударов. Не успели — он дёргает цепь, и это больно.
## Фаза 2 (половина здоровья): прыжки, волны и цепь чаще.

const ROAR_TICKS := 90
const CHAIN_FAR := 200.0
const SLAM_DISTANCE := 90.0
const LEAP_DISTANCE := 130.0
const WAVE_START := 62.0
const CHAIN_COOLDOWN := 420
const CHAIN_COOLDOWN_FURY := 300
const BROKEN_TICKS := 170
const RISE_COOLDOWN := 34

@export var swing: AttackData
@export var swing_back: AttackData
@export var slam: AttackData
@export var leap: AttackData
@export var throw: AttackData
@export var wave_scene: PackedScene
@export var chain_scene: PackedScene

var _step: int = 0
var _chain_cooldown: int = 0
var _leap_speed: float = 0.0
var _chain: SoulChain


func _start_fight() -> void:
	_cooldown_left = 70
	_chain_cooldown = 200


func is_holding() -> bool:
	return is_instance_valid(_chain) and not _chain.is_queued_for_deletion()


func _update_timers() -> void:
	super()
	_chain_cooldown = maxi(_chain_cooldown - 1, 0)
	if is_holding():
		_cooldown_left = maxi(_cooldown_left, 20) # пока держит цепь, не бьёт


func _tick_chase() -> float:
	if is_holding():
		return 0.0
	return super()


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if _chain_cooldown == 0 and distance > 40.0 and distance < CHAIN_FAR:
		_chain_cooldown = CHAIN_COOLDOWN if phase == 1 else CHAIN_COOLDOWN_FURY
		return throw
	if phase == 2 and distance > LEAP_DISTANCE:
		_step += 1
		_leap_speed = clampf(distance * 1.45, 120.0, 330.0)
		return leap
	if distance <= SLAM_DISTANCE and _step % 3 == 2:
		_step += 1
		return slam
	if distance > data.attack_range:
		return null
	_step += 1
	return swing


func _get_follow_up(attack: AttackData) -> AttackData:
	return swing_back if attack == swing else null


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	var has_landed := runner.phase == AttackRunner.Phase.RECOVERY and before == AttackRunner.Phase.ACTIVE
	if runner.attack == leap:
		if has_landed:
			_shake()
			_spawn_waves([-1, 1])
		return facing * _leap_speed if runner.phase == AttackRunner.Phase.ACTIVE else 0.0
	if has_landed and runner.attack == slam:
		_shake()
		_spawn_waves([facing] if phase == 1 else [-1, 1])
	return speed


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == leap and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity.x = speed
	super(speed, delta)


func _shake() -> void:
	CombatEvents.impact.emit(global_position + Vector2(facing * 40.0, -2.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)


func _spawn_waves(directions: Array) -> void:
	for direction: int in directions:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	super(hit, result)
	if hit.attack != throw or result != HitInfo.Result.HIT or is_holding():
		return
	var caught := hit.target.get_parent() as Player
	if caught == null or caught.health.current == 0:
		return
	_chain = chain_scene.instantiate() as SoulChain
	_chain.jailer = self
	_chain.prisoner = caught
	add_sibling(_chain)


## Цепь разбили.
func chain_broken() -> void:
	if state == State.DEAD:
		return
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = BROKEN_TICKS
	velocity.x = -facing * 70.0
	CombatEvents.impact.emit(global_position + Vector2(0.0, -30.0), 6.0)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var stun := _stun_left if state == State.STAGGER else 0
	var result := super(hit)
	_flinch_left = 0
	if state == State.STAGGER:
		_stun_left = maxi(_stun_left, stun)
	if state != State.DEAD and _is_second_phase_due():
		_roar(ROAR_TICKS)
	return result


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
