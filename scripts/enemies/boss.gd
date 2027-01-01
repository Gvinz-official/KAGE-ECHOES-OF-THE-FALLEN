class_name Boss
extends Enemy
## Общее у всех боссов: спит до входа Рэя, на половине здоровья меняет фазу.
##
## Одной кнопкой босса не победить:
## - оглушённого нельзя оглушить ещё раз, а встав, он какое-то время твёрд;
## - третий одинаковый удар подряд он читает: блокирует и сразу отвечает.
##   Сменил удар на другой — забыл. По оглушённому можно бить как угодно.

signal phase_changed

## Сколько тиков после оглушения стойку не сломать.
const STEADY_TICKS := 210
## Какой по счёту одинаковый удар босс уже читает.
const HABIT := 3
const HABIT_MEMORY := 170
const HABIT_DAMAGE := 0.15
const HABIT_HEAVY := 28 ## с такого урона стойке удар считается тяжёлым

var is_awake: bool = false
var is_roaring: bool = false ## смена фазы, босс неуязвим
var phase: int = 1

var _steady_left: int = 0
var _was_stunned: bool = false
var _habit: Dictionary[StringName, int] = {}
var _habit_is_heavy: bool = false
var _habit_left: int = 0


## Вызывает BossArena, когда Рэй вошёл.
func wake() -> void:
	if is_awake:
		return
	is_awake = true
	state = State.CHASE
	_start_fight()


func _update_timers() -> void:
	super()
	if state == State.STAGGER:
		_was_stunned = true
	elif _was_stunned:
		_was_stunned = false
		_steady_left = STEADY_TICKS
	_steady_left = maxi(_steady_left - 1, 0)
	_habit_left = maxi(_habit_left - 1, 0)
	if _habit_left == 0:
		_habit.clear()


## Прочёл ли он то, как бьёт Рэй: такие удары он блокирует.
func is_reading() -> bool:
	return _habit.values().any(func(count: int) -> bool: return count >= HABIT)


func is_steady() -> bool:
	return state == State.STAGGER or _steady_left > 0


func _get_poise_damage(hit: HitInfo) -> int:
	return 0 if is_steady() else super(hit)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if _reads(hit):
		return _answer_habit(hit)
	var result := super(hit)
	if _steady_left > 0:
		_flinch_left = 0
	return result


## Твёрдого босса друзья ранят, но не оглушают.
func take_help(damage: int, ticks: int) -> void:
	super(damage, 0 if is_steady() or is_roaring else ticks)


## Запоминает удар и отвечает, не надоел ли он боссу.
func _reads(hit: HitInfo) -> bool:
	if state == State.STAGGER or state == State.DEAD or hit.get_fighter() is Echo:
		return false
	var is_heavy := hit.attack.poise_damage >= HABIT_HEAVY
	if is_heavy != _habit_is_heavy:
		_habit.clear()
	_habit_is_heavy = is_heavy
	_habit_left = HABIT_MEMORY
	var id := hit.attack.id
	_habit[id] = _habit.get(id, 0) + 1
	return _habit[id] >= HABIT


func _answer_habit(hit: HitInfo) -> HitInfo.Result:
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop / 2)
	_since_hit = 0
	_flinch_left = 0
	_cooldown_left = 0
	health.damage(mini(maxi(roundi(hit.damage * HABIT_DAMAGE), 1), health.current - 1))
	return HitInfo.Result.BLOCKED


## Для наследников: паузы перед первыми ударами.
func _start_fight() -> void:
	pass


func _sees_target() -> bool:
	return is_awake and _player.health.current > 0


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		is_roaring = false


func _is_second_phase_due() -> bool:
	return phase == 1 and health.current > 0 and health.current * 2 <= health.maximum


func _roar(ticks: int) -> void:
	phase = 2
	is_roaring = true
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = ticks
	velocity = Vector2.ZERO
	CombatEvents.impact.emit(global_position + Vector2(0.0, -30.0), 7.0)
	CombatEvents.sound_requested.emit(&"boss_roar", global_position)
	phase_changed.emit()
