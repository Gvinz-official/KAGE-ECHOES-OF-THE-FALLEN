class_name FallenGuardian
extends Enemy
## Босс «Падший страж».
##
## Фаза 1: щит закрывает его спереди. Открыт он со спины, во время своих ударов
## и после того, как врежется в стену. Щит он поворачивает к тому, кто его ударил:
## если это Эхо, спина открыта Рэю.
## Фаза 2 (половина здоровья): щит брошен. Серии из двух ударов и удар о землю,
## от которого в обе стороны бегут волны.
##
## Порядок ударов постоянный, случайности нет: бой можно выучить.

signal phase_changed

const SHIELD_DAMAGE := 0.25
## Сколько тиков страж разворачивается. За это время можно ударить в спину.
const TURN_TICKS := 18
const ROAR_TICKS := 80
const CRASH_TICKS := 100
## Сколько тиков страж занят Эхо после его удара.
const DISTRACT_TICKS := 110
const CHARGE_DISTANCE := 130.0
const CHARGE_COOLDOWN := 260
const SLAM_DISTANCE := 150.0
const FURY_COOLDOWN := 26

@export_group("Фаза 1")
@export var sweep: AttackData
@export var bash: AttackData
@export var charge: AttackData
@export_group("Фаза 2")
@export var cleave: AttackData
@export var cleave_up: AttackData
@export var slam: AttackData
@export var charge_fury: AttackData
@export var wave_scene: PackedScene

var is_awake: bool = false
var is_roaring: bool = false
var phase: int = 1

var _turn_left: int = TURN_TICKS
var _distract_left: int = 0
var _charge_cooldown_left: int = 0
var _step: int = 0


## Вызывает BossArena, когда Рэй вошёл.
func wake() -> void:
	if is_awake:
		return
	is_awake = true
	_cooldown_left = 60
	_charge_cooldown_left = 150
	state = State.CHASE


func is_shielded() -> bool:
	return phase == 1 and (state == State.CHASE or state == State.PATROL)


func _update_timers() -> void:
	super()
	_distract_left = maxi(_distract_left - 1, 0)
	_charge_cooldown_left = maxi(_charge_cooldown_left - 1, 0)


func _sees_target() -> bool:
	return is_awake and _player.health.current > 0


func _select_target() -> Fighter:
	if _distract_left > 0 and _player.echo.echo.is_present():
		return _player.echo.echo
	return _player


func _face(direction: int) -> void:
	if direction == facing:
		_turn_left = TURN_TICKS
		return
	_turn_left -= 1
	if _turn_left <= 0:
		facing = direction
		_turn_left = TURN_TICKS


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if to_target.x * facing < 0.0:
		return null # сначала повернуться
	if distance > CHARGE_DISTANCE and _charge_cooldown_left == 0:
		_charge_cooldown_left = CHARGE_COOLDOWN
		return charge if phase == 1 else charge_fury
	if phase == 2 and _step % 2 == 1 and distance <= SLAM_DISTANCE:
		_step += 1
		return slam
	if distance > data.attack_range:
		return null
	_step += 1
	if phase == 2:
		return cleave
	return bash if _step % 3 == 0 else sweep


func _get_follow_up(attack: AttackData) -> AttackData:
	return cleave_up if attack == cleave else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var phase_before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	var is_active := runner.phase == AttackRunner.Phase.ACTIVE
	if is_active and runner.attack == slam and phase_before == AttackRunner.Phase.STARTUP:
		_spawn_waves()
	if is_active and runner.attack in [charge, charge_fury] and not _can_walk(facing):
		_crash()
		return 0.0
	return speed


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		is_roaring = false


## Разбег закончился в стене: главное окно для атаки.
func _crash() -> void:
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = CRASH_TICKS
	velocity.x = -facing * 80.0
	CombatEvents.impact.emit(global_position + Vector2(facing * 14.0, -26.0), 6.0)


func _spawn_waves() -> void:
	CombatEvents.impact.emit(global_position + Vector2(facing * 40.0, -2.0), 6.0)
	for direction: int in [-1, 1]:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * 26.0, 0.0)
		add_sibling(wave)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	if hit.attacker is Echo:
		_distract_left = DISTRACT_TICKS
	if is_shielded() and (hit.attacker.global_position.x - global_position.x) * facing >= 0.0:
		return _block(hit)
	var result := super(hit)
	_flinch_left = 0 # страж слишком тяжёл, чтобы вздрагивать
	_check_phase()
	return result


func _block(hit: HitInfo) -> HitInfo.Result:
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop / 2)
	_since_hit = 0
	health.damage(mini(maxi(roundi(hit.damage * SHIELD_DAMAGE), 1), health.current - 1))
	# Тяжёлые удары постепенно пробивают и щит.
	_poise_damage += hit.attack.poise_damage / 2
	if _poise_damage >= data.poise:
		_stagger(hit, data.stagger_ticks)
	_check_phase()
	return HitInfo.Result.BLOCKED


func _check_phase() -> void:
	if phase == 2 or health.current == 0 or health.current * 2 > health.maximum:
		return
	phase = 2
	is_roaring = true
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = ROAR_TICKS
	_step = 1 # вторая фаза начинается с удара о землю
	_charge_cooldown_left = CHARGE_COOLDOWN
	velocity = Vector2.ZERO
	CombatEvents.impact.emit(global_position + Vector2(0.0, -30.0), 7.0)
	CombatEvents.sound_requested.emit(&"boss_roar", global_position)
	phase_changed.emit()
