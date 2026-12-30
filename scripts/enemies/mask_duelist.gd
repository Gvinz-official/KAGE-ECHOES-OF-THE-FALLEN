class_name MaskDuelist
extends Executioner
## Человек в маске палача. Дерётся приёмами Рэя, но быстрее и легче.
##
## Дуэль нельзя довести до конца: на половине здоровья Маска вдруг останавливается,
## прислушивается к Эхо, говорит и уходит. Это и есть победа.
const LISTEN_TICKS := 70
const LEAVE_TICKS := 55

@export var farewell: DialogueData

var is_listening: bool = false
var is_leaving: bool = false
var _pause_left: int = 0


func _choose_attack(to_target: Vector2) -> AttackData:
	if absf(to_target.x) <= CLOSE:
		_approach = 0
	return super(to_target)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if is_listening:
		return HitInfo.Result.IGNORED
	hit.damage = mini(hit.damage, health.current - 1) # убить её нельзя
	return super(hit)


func _check_phase() -> void:
	if not is_listening and health.current * 2 <= health.maximum:
		_listen()


## Клинок опущен: удары больше не проходят ни в одну сторону.
func _listen() -> void:
	is_listening = true
	is_broken = false
	runner.stop()
	state = State.STAGGER
	velocity = Vector2.ZERO
	_pause_left = LISTEN_TICKS
	_stun_left = LISTEN_TICKS
	_face(1 if _player.global_position.x > global_position.x else -1)
	CombatEvents.sound_requested.emit(&"echo_appear", global_position)


func _tick_stun() -> void:
	if not is_listening:
		super()
		return
	_pause_left -= 1
	if _pause_left > 0:
		return
	if is_leaving:
		state = State.DEAD
		defeated.emit()
		queue_free()
		return
	is_leaving = true
	_pause_left = LEAVE_TICKS
	var room := owner as Room
	if room != null and farewell != null:
		room.dialogue_requested.emit(farewell)
