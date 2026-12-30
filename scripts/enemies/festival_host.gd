class_name FestivalHost
extends Boss
## Босс «Распорядитель праздника».
##
## Маска говорит, что он сделает дальше:
## - радость (три удара барабана) — кружится с шестом, быстрая серия;
## - гнев (два удара) — бьёт сверху, от удара бежит волна;
## - печаль (один) — отходит и бросает фонари.
## Меняя маску, он открыт. Фаза 2: под масками пусто, порядок теряется,
## и приёмы идут подряд без смены масок.
##
## Порядок ударов постоянный, случайности нет.

enum Mask { JOY, ANGER, SORROW, EMPTY }

const BEATS: Dictionary[Mask, int] = {Mask.JOY: 3, Mask.ANGER: 2, Mask.SORROW: 1, Mask.EMPTY: 3}
const BEAT_TICKS := 9
## Сколько приёмов он делает в одной маске.
const SERIES := 2
const ROAR_TICKS := 80
const FURY_COOLDOWN := 26
const LEAP_DISTANCE := 100.0
const THROW_DISTANCE := 400.0
const LANTERN_STEP := 58.0
const HAND := Vector2(30.0, -54.0)
const WAVE_START := 62.0

@export var spin: AttackData
@export var spin_up: AttackData
@export var slam: AttackData
@export var leap: AttackData
@export var throw: AttackData
@export var swap: AttackData
@export var wave_scene: PackedScene
@export var lantern_scene: PackedScene

var mask: Mask = Mask.JOY

var _done: int = 0 ## приёмов в этой маске
var _step: int = 0
var _leap_speed: float = 0.0


func _start_fight() -> void:
	_cooldown_left = 60


## Чем он сейчас дерётся. Пустая маска перебирает всё подряд.
func _get_mood() -> Mask:
	return (_step % 3) as Mask if mask == Mask.EMPTY else mask


func _choose_attack(to_target: Vector2) -> AttackData:
	if mask != Mask.EMPTY and _done >= SERIES:
		_done = 0
		return swap
	var distance := absf(to_target.x)
	var attack: AttackData = null
	match _get_mood():
		Mask.JOY:
			attack = spin if distance <= data.attack_range + 34.0 else null
		Mask.ANGER:
			attack = leap if distance > LEAP_DISTANCE else slam if distance <= data.attack_range else null
		Mask.SORROW:
			attack = throw if distance <= THROW_DISTANCE else null
	if attack != null:
		_done += 1
		_step += 1
		_leap_speed = clampf(distance * 1.4, 110.0, 320.0)
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return spin_up if attack == spin else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	var attack := runner.attack
	var has_begun := runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP
	var has_landed := runner.phase == AttackRunner.Phase.RECOVERY and before == AttackRunner.Phase.ACTIVE
	if attack == swap:
		_beat_drum()
		if has_begun:
			mask = ((mask + 1) % 3) as Mask
	elif attack == throw and has_begun:
		for i in 3:
			var x := _player.global_position.x + (i - 1) * LANTERN_STEP
			FireLantern.launch(lantern_scene, self, global_position + Vector2(HAND.x * facing, HAND.y), Vector2(x, global_position.y))
	elif attack == leap:
		if has_landed:
			_pound(0.0, [-1, 1])
		# В полёте пол под ногами не нужен, поэтому скорость задаётся здесь.
		return facing * _leap_speed if runner.phase == AttackRunner.Phase.ACTIVE else 0.0
	elif attack == slam and has_landed: # отбитый удар волны не рождает
		_pound(40.0, [facing] if phase == 1 else [-1, 1])
	return speed


## Барабан выдаёт следующую маску раньше, чем её видно.
func _beat_drum() -> void:
	var beats := BEATS[((mask + 1) % 3) as Mask]
	if runner.phase == AttackRunner.Phase.STARTUP and runner.phase_tick % BEAT_TICKS == 1 \
			and floori(float(runner.phase_tick) / BEAT_TICKS) < beats:
		CombatEvents.sound_requested.emit(&"drum", global_position)


func _pound(ahead: float, directions: Array) -> void:
	CombatEvents.impact.emit(global_position + Vector2(facing * ahead, -2.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	for direction: int in directions:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == leap and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity.x = speed
	super(speed, delta)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var result := super(hit)
	if state != State.DEAD and _is_second_phase_due():
		mask = Mask.EMPTY
		_step = 0
		_roar(ROAR_TICKS)
	return result
