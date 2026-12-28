class_name Duelist
extends Enemy
## Дуэлянт: два быстрых удара подряд, затем отскок. Стойка слабая,
## но в обмене лёгкими ударами он уходит — его нужно ловить тяжёлым или парировать.

const HOP_TICKS := 16
const HOP_SPEED := 190.0
## После стольких лёгких попаданий подряд он отскакивает.
const PATIENCE := 2

var _hop_left: int = 0
var _hits_taken: int = 0


func _tick_chase() -> float:
	if _hop_left > 0:
		_hop_left -= 1
		return -facing * HOP_SPEED if _can_walk(-facing) else 0.0
	return super()


func _get_follow_up(attack: AttackData) -> AttackData:
	# Рэй уже за спиной — второй удар в пустоту не нужен.
	var is_ahead := (_target.global_position.x - global_position.x) * facing >= 0.0
	return super(attack) if is_ahead else null


func _attack_finished() -> void:
	_hop()


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	var result := super(hit)
	if state != State.CHASE:
		_hits_taken = 0
		return result
	_hits_taken += 1
	if _hits_taken >= PATIENCE:
		_flinch_left = 0
		_hop()
	return result


func _hop() -> void:
	_hits_taken = 0
	_hop_left = HOP_TICKS
	velocity.x = -facing * HOP_SPEED
