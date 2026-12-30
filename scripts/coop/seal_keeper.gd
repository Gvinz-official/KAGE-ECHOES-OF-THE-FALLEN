class_name SealKeeper
extends Boss
## Последний босс глав на двоих: Хранитель печатей.
##
## Пока целы печати, его почти не ранить. Печати стоят в разных концах зала,
## и разбить их нужно почти одновременно: одна сразу начинает срастаться.
## Обе разбиты — Хранитель падает и открыт для ударов.
## Фаза 2 (половина здоровья): печати поднимаются выше, прибавляются нити.

const ROAR_TICKS := 100
const OPEN_TICKS := 300
const SHIELD_DAMAGE := 0.12
const SLAM_DISTANCE := 96.0
const FAR := 170.0
const APPROACH_TICKS := 120
const WAVE_START := 66.0
const THREAD_STEP := 62.0
const RISE_COOLDOWN := 40

@export var sweep: AttackData
@export var sweep_back: AttackData
@export var slam: AttackData
@export var command: AttackData
@export var thread_scene: PackedScene
@export var wave_scene: PackedScene
@export var seals: Array[SealPost]

var is_open: bool = false

var _step: int = 0
var _approach: int = 0
var _home_y: float = 0.0


func _ready() -> void:
	super()
	_home_y = global_position.y


func _start_fight() -> void:
	_cooldown_left = 80
	for seal in seals:
		seal.is_awake = true


func _physics_process(delta: float) -> void:
	super(delta)
	if is_awake and not is_open and not is_roaring and state != State.DEAD \
			and seals.all(func(seal: SealPost) -> bool: return seal.is_cut()):
		_open_up()


func _open_up() -> void:
	is_open = true
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = OPEN_TICKS
	velocity.x = 0.0
	for seal in seals:
		seal.hold_open(OPEN_TICKS)
	CombatEvents.sound_requested.emit(&"iron_crack", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -34.0), 7.0)


func _tick_chase() -> float:
	_approach += 1
	return super()


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	if distance > FAR or _approach > APPROACH_TICKS:
		attack = command
	elif distance <= data.attack_range:
		attack = [sweep, slam, sweep, command][_step % 4]
	elif distance <= SLAM_DISTANCE and _step % 4 == 1:
		attack = slam
	if attack != null:
		_step += 1
		_approach = 0
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return sweep_back if attack == sweep else null


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	if runner.attack == slam and runner.phase == AttackRunner.Phase.RECOVERY and before == AttackRunner.Phase.ACTIVE:
		CombatEvents.impact.emit(global_position + Vector2(facing * 50.0, -2.0), 6.0)
		for side: int in ([facing] if phase == 1 else [-1, 1]):
			var wave := wave_scene.instantiate() as Shockwave
			wave.direction = side
			wave.position = Vector2(position.x + side * WAVE_START, _home_y)
			add_sibling(wave)
	elif runner.attack == command and runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		_drop_threads()
	return speed


## Нити падают на каждого живого игрока: стоять вместе безопаснее не станет.
func _drop_threads() -> void:
	CombatEvents.sound_requested.emit(&"toll", global_position)
	for player in _players:
		if player.health.current == 0:
			continue
		for i: int in ([0] if phase == 1 else [-1, 0, 1]):
			var thread := thread_scene.instantiate() as ThreadStrike
			add_sibling(thread)
			thread.global_position = Vector2(player.global_position.x + i * THREAD_STEP, _home_y)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	if not is_open:
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop / 2)
		_since_hit = 0
		health.damage(mini(maxi(roundi(hit.damage * SHIELD_DAMAGE), 1), health.current - 1))
		_check_phase()
		return HitInfo.Result.BLOCKED
	var stun := _stun_left
	var result := super(hit)
	_flinch_left = 0
	if state != State.DEAD:
		state = State.STAGGER # удары не должны поднимать его раньше срока
		_stun_left = stun
		_check_phase()
	return result


func _check_phase() -> void:
	if not _is_second_phase_due():
		return
	is_open = false
	_step = 3
	for seal in seals:
		seal.mend()
		seal.rise()
	_roar(ROAR_TICKS)


func _tick_stun() -> void:
	super()
	if state != State.STAGGER and state != State.DEAD:
		if is_open:
			is_open = false
			for seal in seals:
				seal.mend()
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
