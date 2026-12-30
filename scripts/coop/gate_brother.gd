class_name GateBrother
extends FallenGuardian
## Босс первой главы на двоих: братья-привратники. Дерутся как Падший страж.
##
## Убить одного нельзя: он опускается на колено и встаёт, если второй ещё
## на ногах. Оба должны упасть почти вместе.
## Каждый держится своего противника: игрокам лучше разойтись.

const KNEEL_TICKS := 480
const RISE_PART := 0.4

@export var brother: GateBrother
## Кого из игроков он выбирает, пока тот жив.
@export_range(0, 1) var prey_side: int = 0

var is_kneeling: bool = false


func _start_fight() -> void:
	super()
	_cooldown_left = 60 + prey_side * 55 # бьют не разом
	_charge_cooldown_left = 170 + prey_side * 130


## Сколько ещё простоит на колене, от 1 до 0.
func get_kneel_part() -> float:
	return float(_stun_left) / KNEEL_TICKS if is_kneeling else 0.0


func _choose_prey() -> void:
	if _players[prey_side].health.current > 0:
		_player = _players[prey_side]
	else:
		super()


func _die(hit: HitInfo) -> void:
	if not is_instance_valid(brother) or brother.is_kneeling or brother.state == State.DEAD:
		is_kneeling = false
		super(hit)
		if is_instance_valid(brother) and brother.is_kneeling:
			brother.is_kneeling = false
			brother._die(hit)
		return
	is_kneeling = true
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = KNEEL_TICKS
	velocity = Vector2.ZERO
	CombatEvents.impact.emit(global_position + Vector2(0.0, -24.0), 5.0)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if is_kneeling:
		return HitInfo.Result.IGNORED
	return super(hit)


func _check_phase() -> void:
	if not is_kneeling:
		super()


func _tick_stun() -> void:
	if not is_kneeling:
		super()
		return
	_stun_left -= 1
	if _stun_left > 0:
		return
	is_kneeling = false
	health.raise(roundi(health.maximum * RISE_PART))
	phase = 2
	_roar(ROAR_TICKS)
