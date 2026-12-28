class_name Boss
extends Enemy
## Общее у всех боссов: спит до входа Рэя, на половине здоровья меняет фазу.

signal phase_changed

var is_awake: bool = false
var is_roaring: bool = false ## смена фазы, босс неуязвим
var phase: int = 1


## Вызывает BossArena, когда Рэй вошёл.
func wake() -> void:
	if is_awake:
		return
	is_awake = true
	state = State.CHASE
	_start_fight()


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
