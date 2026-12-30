class_name HillMask
extends MaskDuelist
## Третья дуэль с Маской, среди горящих холмов. Она дерётся насмерть: после
## удара сверху по земле бегут огни, а на половине здоровья её не взять вовсе —
## она отводит всё, что умеет Рэй.
##
## Конец боя ведёт EchoRefusal: Эхо, которого зовут добить её, отказывается.

## Если Рэй так и не позвал Эхо, оно выйдет само.
const PATIENCE := 60 * 16
const MERCY := 0.3
const HURRY := 10
const WAVE_FROM := 40.0

@export var last: AttackData
@export var wave_scene: PackedScene

var is_unbeatable: bool = false
var _unbeatable_ticks: int = 0
var _hit_by_slam: bool = false


func _get_follow_up(attack: AttackData) -> AttackData:
	return last if attack == slash_wide and is_unbeatable else super(attack)


func _attack_finished() -> void:
	super()
	if is_unbeatable:
		_cooldown_left = HURRY


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or runner.attack != slam:
		return speed
	if before == AttackRunner.Phase.ACTIVE and runner.phase == AttackRunner.Phase.RECOVERY and is_on_floor():
		for side: int in [-1, 1]:
			var wave := wave_scene.instantiate() as Shockwave
			wave.direction = side
			add_sibling(wave)
			wave.global_position = global_position + Vector2(side * WAVE_FROM + side * 24.0, 0.0)
	return speed


## Вместо того чтобы опустить клинок, она становится неодолимой.
func _listen() -> void:
	if is_unbeatable:
		return
	is_unbeatable = true
	is_broken = false
	_roar(ROAR_TICKS)
	phase = 1 # своего Эхо у неё нет


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if is_unbeatable and not is_listening and not is_roaring and state != State.DEAD:
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop / 2)
		CombatEvents.sound_requested.emit(&"parry", global_position)
		return HitInfo.Result.BLOCKED
	hit.damage = mini(hit.damage, maxi(health.current - health.maximum / 2, 1))
	return super(hit)


func _check_phase() -> void:
	if not is_unbeatable and not is_listening and health.current * 2 <= health.maximum + 1:
		_listen()


func _update_timers() -> void:
	super()
	if not is_unbeatable or is_roaring or is_listening or _player.health.current == 0:
		return
	_unbeatable_ticks += 1
	var called := _player.echo.echo.is_present()
	if called or _unbeatable_ticks > PATIENCE or _player.health.current <= _player.health.maximum * MERCY:
		_call_refusal()


func _call_refusal() -> void:
	var refusal := get_tree().get_first_node_in_group(EchoRefusal.GROUP) as EchoRefusal
	if refusal == null or not is_on_floor() or not _player.is_on_floor():
		return
	is_listening = true
	is_broken = false
	runner.stop()
	state = State.STAGGER
	velocity = Vector2.ZERO
	_stun_left = 2
	refusal.begin(self, _player)


func _tick_stun() -> void:
	if is_listening:
		return # ждёт, пока сцена не доиграет
	super()


## Клинок опущен навсегда. Засчитать конец дуэли.
func finish() -> void:
	state = State.DEAD
	defeated.emit()
	queue_free()
