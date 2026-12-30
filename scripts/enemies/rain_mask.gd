class_name RainMask
extends MaskDuelist
## Вторая дуэль с Маской, на крышах под дождём. Она быстрее и почти побеждает:
## раненая, после широкого удара делает ещё один выпад и почти не ждёт.
##
## Конец боя ведёт RoofFall: крыша проваливается, и Маска ловит Рэя за руку.
const HURRY := 14

@export var last: AttackData


func _get_follow_up(attack: AttackData) -> AttackData:
	return last if attack == slash_wide and _is_hurried() else super(attack)


func _attack_finished() -> void:
	super()
	if _is_hurried():
		_cooldown_left = HURRY


func _is_hurried() -> bool:
	return health.current * 4 <= health.maximum * 3


func _listen() -> void:
	super()
	var roof := get_tree().get_first_node_in_group(RoofFall.GROUP) as RoofFall
	if roof != null and _player.health.current > 0:
		roof.begin(self, _player)


func _tick_stun() -> void:
	if is_listening and not is_leaving:
		return # ждёт, пока крыша не доиграет сцену
	super()


## Отпустила руку и уходит по крышам.
func leave() -> void:
	is_leaving = true
	_pause_left = LEAVE_TICKS
