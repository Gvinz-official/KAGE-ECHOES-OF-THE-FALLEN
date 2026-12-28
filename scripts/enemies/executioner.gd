class_name Executioner
extends Boss
## Скрытый босс «Палач» — Рэй, каким он был при жизни.
## У него приёмы Рэя: серия, рывок сквозь врага, второй прыжок и парирование.
##
## Парирование ловит лёгкие удары и отвечает на них. Тяжёлый удар его разбивает.
## Фаза 2 (половина здоровья): он записывает свою серию и вызывает Эхо, которое
## её повторяет. Пока Эхо бьёт, сам Палач выжидает. На последней четверти
## здоровья он уже не ждёт и бьёт вместе с ним.
##
## Мечом он не убит: побеждённый Палач опускается на колено и остаётся в зале.

const HEAVY_POISE := 28
const BREAK_TICKS := 110
const ROAR_TICKS := 80
const CLOSE := 62.0
const FAR := 124.0
const APPROACH_TICKS := 90
const RISE_COOLDOWN := 28
## Прыжок и второй прыжок вместе: за сколько секунд он долетает до Рэя.
const LEAP_TIME := 0.9
const SECOND_LEAP_TIME := 0.55
const SECOND_JUMP := -270.0

@export var slash: AttackData
@export var slash_up: AttackData
@export var slash_wide: AttackData
@export var dash: AttackData
@export var thrust: AttackData
@export var hop: AttackData
@export var slam: AttackData
@export var guard: AttackData
@export var riposte: AttackData
@export var echo_scene: PackedScene

var is_broken: bool = false

var _step: int = 0
var _approach: int = 0
var _leap_speed: float = 0.0
var _series: Array[ExecutionerEcho.Blow] = []
var _echo: ExecutionerEcho


func _start_fight() -> void:
	_cooldown_left = 60


func is_guarding() -> bool:
	return state == State.ATTACK and runner.attack == guard and runner.phase == AttackRunner.Phase.ACTIVE


func is_dashing() -> bool:
	return state == State.ATTACK and runner.attack == dash and runner.phase == AttackRunner.Phase.ACTIVE


## Идёт запись серии: над Палачом горит красная точка.
func is_recording() -> bool:
	return state == State.ATTACK and not _series.is_empty()


func has_echo() -> bool:
	return is_instance_valid(_echo) and not _echo.is_queued_for_deletion()


func _is_desperate() -> bool:
	return health.current * 4 <= health.maximum


func _update_timers() -> void:
	super()
	if has_echo() and not _is_desperate():
		_cooldown_left = maxi(_cooldown_left, 14)


# --- Удары ------------------------------------------------------------------

func _tick_chase() -> float:
	_approach += 1
	return super()


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	if distance > FAR or _approach > APPROACH_TICKS:
		attack = dash if _step % 2 == 0 else hop
	elif distance <= CLOSE:
		attack = [slash, guard, hop, slash, dash][_step % 5]
	if attack == null:
		return null
	_step += 1
	_approach = 0
	if attack == hop:
		_leap_speed = clampf(distance / LEAP_TIME, 40.0, 240.0)
	_series.clear()
	if phase == 2 and attack != guard and not has_echo():
		_record(attack)
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	var next: AttackData = null
	match attack:
		slash: next = slash_up
		slash_up: next = slash_wide
		dash: next = thrust
		hop: next = slam
	if next == null:
		return null
	if attack == dash or attack == hop: # выпад и второй прыжок целятся заново
		var offset := _target.global_position.x - global_position.x
		if absf(offset) > 4.0:
			_face(1 if offset > 0.0 else -1)
		if attack == hop:
			_leap_speed = clampf(absf(offset) / SECOND_LEAP_TIME, 0.0, 240.0)
			velocity.y = SECOND_JUMP
			CombatEvents.sound_requested.emit(&"air_jump", global_position)
	if not _series.is_empty():
		_record(next)
	return next


func _attack_finished() -> void:
	if phase == 2 and not _series.is_empty() and not has_echo():
		_echo = ExecutionerEcho.launch(echo_scene, self, _series.duplicate(), facing)
	_series.clear()


func _record(attack: AttackData) -> void:
	_series.append(ExecutionerEcho.Blow.new(attack, facing, _leap_speed))


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK:
		var forced := get_forced_speed(runner, _leap_speed)
		if forced >= 0.0:
			speed = facing * forced
			velocity.x = speed
	super(speed, delta)


## Скорость рывка и прыжка: они летят ровно, без разгона. -1 — обычное движение.
## Общая для Палача и его Эхо.
static func get_forced_speed(from: AttackRunner, leap_speed: float) -> float:
	var is_active := from.phase == AttackRunner.Phase.ACTIVE
	match from.attack.id:
		&"executioner_dash": return from.attack.lunge_speed if is_active else 0.0
		&"executioner_hop": return leap_speed if is_active else 0.0
		&"executioner_slam": return leap_speed if from.phase != AttackRunner.Phase.RECOVERY else 0.0
	return -1.0


# --- Защита -----------------------------------------------------------------

func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD or is_dashing():
		return HitInfo.Result.IGNORED
	if is_guarding():
		return _answer(hit)
	var was_broken := is_broken
	var stun := _stun_left
	var result := super(hit)
	_check_phase()
	if was_broken and state != State.DEAD and not is_roaring:
		state = State.STAGGER # удары не должны поднимать его раньше срока
		_stun_left = maxi(_stun_left, stun)
	return result


func _answer(hit: HitInfo) -> HitInfo.Result:
	if hit.attack.poise_damage < HEAVY_POISE:
		_face(-hit.facing)
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
		runner.start(riposte, facing)
		CombatEvents.sound_requested.emit(&"parry", global_position)
		return HitInfo.Result.BLOCKED
	var result := super._receive_hit(hit)
	_check_phase()
	if state == State.DEAD or is_roaring:
		return result
	_stagger(hit, BREAK_TICKS)
	is_broken = true
	CombatEvents.sound_requested.emit(&"iron_crack", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -24.0), 5.0)
	return result


func _check_phase() -> void:
	if state == State.DEAD:
		is_broken = false
		if has_echo():
			_echo.vanish()
	elif _is_second_phase_due():
		is_broken = false
		_series.clear()
		_roar(ROAR_TICKS)


func _tick_stun() -> void:
	if state == State.DEAD:
		return
	super()
	if state != State.STAGGER:
		is_broken = false
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
