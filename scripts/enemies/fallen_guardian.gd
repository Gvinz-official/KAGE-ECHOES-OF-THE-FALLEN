class_name FallenGuardian
extends Boss
## Босс «Падший страж».
##
## Фаза 1: щит закрывает его спереди. Открыт он со спины, во время своих ударов
## и после того, как врежется в стену. Щит он поворачивает к тому, кто его ударил:
## если это Эхо, спина открыта Рэю.
## Фаза 2 (половина здоровья): щит брошен. Серии из двух ударов и удар о землю,
## от которого в обе стороны бегут волны.
##
## Порядок ударов постоянный, случайности нет: бой можно выучить.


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
## Волны рождаются чуть впереди и уже после удара: сначала парировать, потом прыгнуть.
const WAVE_START := 62.0
## Ближе этого Рэй стоит прямо в страже, поворачиваться не к кому.
const TOUCH_DISTANCE := 6.0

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


var _turn_left: int = TURN_TICKS
var _distract_left: int = 0
var _charge_cooldown_left: int = 0
var _step: int = 0


func _start_fight() -> void:
	_cooldown_left = 60
	_charge_cooldown_left = 150


func is_shielded() -> bool:
	return phase == 1 and (state == State.CHASE or state == State.PATROL)


func _update_timers() -> void:
	super()
	_distract_left = maxi(_distract_left - 1, 0)
	_charge_cooldown_left = maxi(_charge_cooldown_left - 1, 0)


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
	if to_target.x * facing < 0.0 and distance > TOUCH_DISTANCE:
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
	if runner.attack == slam:
		if is_active and phase_before == AttackRunner.Phase.STARTUP:
			CombatEvents.impact.emit(global_position + Vector2(facing * 40.0, -2.0), 6.0)
		elif runner.phase == AttackRunner.Phase.RECOVERY and phase_before == AttackRunner.Phase.ACTIVE:
			_spawn_waves() # отбитый удар волн не рождает
	if is_active and runner.attack in [charge, charge_fury] and not _can_walk(facing):
		_crash()
		return 0.0
	return speed


## Разбег закончился в стене: главное окно для атаки.
func _crash() -> void:
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = CRASH_TICKS
	velocity.x = -facing * 80.0
	CombatEvents.impact.emit(global_position + Vector2(facing * 14.0, -26.0), 6.0)


func _spawn_waves() -> void:
	for direction: int in [-1, 1]:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	if hit.get_fighter() is Echo:
		_distract_left = DISTRACT_TICKS
	if is_shielded() and not hit.attack.breaks_guard and (hit.attacker.global_position.x - global_position.x) * facing >= 0.0:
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
	_poise_damage += _get_poise_damage(hit) / 2
	if _poise_damage >= data.poise:
		_stagger(hit, data.stagger_ticks)
	_check_phase()
	return HitInfo.Result.BLOCKED


func _check_phase() -> void:
	if not _is_second_phase_due():
		return
	_roar(ROAR_TICKS)
	_step = 1 # вторая фаза начинается с удара о землю
	_charge_cooldown_left = CHARGE_COOLDOWN
