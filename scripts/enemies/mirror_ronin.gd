class_name MirrorRonin
extends Boss
## Босс «Зеркальный ронин»: дерётся ударами Рэя и запоминает его привычки.
##
## Если четыре из последних шести ударов были одного вида (лёгкие, тяжёлые или
## в воздухе), он выучил этот вид: показывает его знак и встаёт в стойку.
## Удар выученного вида он поймает и ответит. Любой другой разобьёт стойку.
## Он смотрит только на прошлые удары и никогда не читает нажатые кнопки.
##
## Фаза 2 (половина здоровья): его отражение повторяет каждый удар следом.

enum Kind { NONE, LIGHT, HEAVY, AIR, OTHER }

const HISTORY := 6
const LEARN_COUNT := 4
const HEAVY_POISE := 28
const BREAK_TICKS := 110
const ROAR_TICKS := 80
const CLOSE := 58.0
const FAR := 118.0
const APPROACH_TICKS := 90
const REFLECTION_DELAY := 38
const RISE_COOLDOWN := 28

@export var slash: AttackData
@export var slash_up: AttackData
@export var heavy: AttackData
@export var iai: AttackData
@export var leap: AttackData
@export var stance: AttackData
@export var riposte: AttackData
@export var reflection_scene: PackedScene

## Какой вид удара он сейчас ждёт.
var learned: Kind = Kind.NONE
var is_broken: bool = false

var _history: Array[Kind] = []
var _step: int = 0
var _approach: int = 0
var _leap_speed: float = 0.0
var _reflection: MirrorReflection


func _start_fight() -> void:
	_cooldown_left = 60


func is_countering() -> bool:
	return state == State.ATTACK and runner.attack == stance and runner.phase == AttackRunner.Phase.ACTIVE


func _tick_chase() -> float:
	_approach += 1
	return super()


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	if learned != Kind.NONE:
		attack = stance if distance < FAR else null
	elif distance > FAR or _approach > APPROACH_TICKS:
		attack = iai if _step % 2 == 0 else leap
	elif distance <= CLOSE:
		attack = [slash, slash, leap, slash, iai][_step % 5]
	if attack == null:
		return null
	_step += 1
	_approach = 0
	if attack == leap:
		_leap_speed = clampf(distance * 1.5, 60.0, 300.0)
	if phase == 2 and attack != stance:
		_reflect(attack)
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	if attack == slash:
		return slash_up
	return heavy if attack == slash_up else null


func _attack_finished() -> void:
	if runner.attack == stance: # не дождался: привычка забыта
		_forget()
	if phase == 2:
		_cooldown_left += 12 # отражение тоже бьёт, Рэю нужно время


## Прыжок летит по прямой, даже если впереди обрыв или Рэй.
func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == leap and runner.phase == AttackRunner.Phase.ACTIVE:
		speed = facing * _leap_speed
		velocity.x = speed
	super(speed, delta)


func _reflect(attack: AttackData) -> void:
	if is_instance_valid(_reflection):
		return
	_reflection = MirrorReflection.launch(reflection_scene, self, attack, facing, _leap_speed, REFLECTION_DELAY)


# --- Память -----------------------------------------------------------------

static func get_kind(hit: HitInfo) -> Kind:
	var fighter := hit.get_fighter()
	if fighter == null:
		return Kind.OTHER
	if not fighter.is_on_floor():
		return Kind.AIR
	return Kind.HEAVY if hit.attack.poise_damage >= HEAVY_POISE else Kind.LIGHT


func _remember(kind: Kind) -> void:
	_history.append(kind)
	if _history.size() > HISTORY:
		_history.pop_front()
	if learned != Kind.NONE or kind == Kind.OTHER or _history.count(kind) < LEARN_COUNT:
		return
	learned = kind
	CombatEvents.sound_requested.emit(&"mirror_learn", global_position)
	if state == State.CHASE: # иначе лёгкими ударами его можно было бы держать вечно
		_flinch_left = 0
		_cooldown_left = 0


func _forget() -> void:
	learned = Kind.NONE
	_history.clear()


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var kind := get_kind(hit)
	if is_countering():
		return _answer(hit, kind)
	var was_broken := is_broken
	var stun := _stun_left
	var result := super(hit)
	if state == State.DEAD:
		return result
	if _is_second_phase_due():
		_forget()
		is_broken = false
		_roar(ROAR_TICKS)
		return result
	if was_broken: # удары не должны поднимать его раньше срока
		state = State.STAGGER
		_stun_left = maxi(_stun_left, stun)
	else:
		_remember(kind)
	return result


func _answer(hit: HitInfo, kind: Kind) -> HitInfo.Result:
	if kind == learned:
		_face(-hit.facing)
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
		runner.start(riposte, facing)
		_forget()
		CombatEvents.sound_requested.emit(&"parry", global_position)
		return HitInfo.Result.BLOCKED
	_forget()
	var result := super._receive_hit(hit)
	if state == State.DEAD:
		return result
	if _is_second_phase_due():
		_roar(ROAR_TICKS)
		return result
	_stagger(hit, BREAK_TICKS)
	is_broken = true
	CombatEvents.sound_requested.emit(&"ice_break", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -24.0), 5.0)
	return result


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		is_broken = false
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
