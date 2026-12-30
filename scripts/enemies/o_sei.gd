class_name OSei
extends Boss
## Босс «Настоятельница О-Сэй». Бережёт пустой стул мужа, которого сама вписала
## в список «в гости к предкам».
##
## - посохом-нагинатой отводит лёгкие удары, тяжёлые и удары после её промаха проходят;
## - если ударить по стулу, она бросается его заслонить, принимает удар и открывается;
## Фаза 2: зовёт бумажных гостей — они встают из пола там, где стоит Рэй.
##
## Убить её нельзя: на последней черте она опускается на колени и говорит.
## Порядок ударов постоянный, случайности нет.

const GUARD_SCALE := 0.35
const OPEN_SCALE := 1.25
const HEAVY_POISE := 28
const CLOSE := 92.0
const FAR := 170.0
const SAVE_SPEED := 460.0
const SAVE_LIMIT := 70 ## дольше бежать к стулу не бывает
const SAVE_DAMAGE := 16
const OPEN_TICKS := 105
const SAVE_REST := 420 ## столько тиков после этого она на стул не отвлекается
const CHARMS := 3
const GUESTS := 5
const GUEST_EVERY := 24
const KNEEL_TICKS := 70

@export var sweep: AttackData
@export var sweep_back: AttackData
@export var thrust: AttackData
@export var charms: AttackData
@export var pray: AttackData
@export var charm_scene: PackedScene
@export var guest_scene: PackedScene
@export var farewell: DialogueData

var chair: EmptyChair ## стул комнаты: нужен, только чтобы его заслонять
var saved: int = 0 ## сколько раз она заслонила стул
var is_saving: bool = false
var is_open: bool = false
var is_kneeling: bool = false
var _step: int = 0
var _save_rest: int = 0
var _save_left: int = 0
var _guests_left: int = 0
var _guest_wait: int = 0
var _kneel_left: int = 0
var _has_spoken: bool = false


func _start_fight() -> void:
	chair = get_tree().get_first_node_in_group(EmptyChair.GROUP) as EmptyChair
	if chair != null:
		chair.struck.connect(save_chair)
	_cooldown_left = 60


func has_felt_hit() -> bool:
	return health.current < health.maximum


func _update_timers() -> void:
	super()
	_save_rest = maxi(_save_rest - 1, 0)
	if _guests_left > 0:
		_guest_wait -= 1
		if _guest_wait <= 0:
			_call_guest()


# --- Удары ----------------------------------------------------------------------

func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	match _step % (4 if phase == 1 else 5):
		0, 2: attack = sweep if distance <= CLOSE else (thrust if distance > FAR else null)
		1: attack = charms
		3: attack = thrust
		4: attack = pray
	if attack != null:
		_step += 1
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return sweep_back if attack == sweep else null


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or before == runner.phase or runner.phase != AttackRunner.Phase.ACTIVE:
		return speed
	if runner.attack == charms:
		_throw_charms()
	elif runner.attack == pray:
		_guests_left = GUESTS
		_guest_wait = 1
		CombatEvents.sound_requested.emit(&"paper_rise", global_position)
	return speed


## Три бумажных оберега веером. Их рубят, отбивают или пережидают в рывке.
func _throw_charms() -> void:
	var from := global_position + Vector2(facing * 18.0, -34.0)
	for i in CHARMS:
		VoiceOrb.launch(charm_scene, self, from, _player.global_position + Vector2(0.0, -18.0 - (i - 1) * 34.0))


## Гость встаёт там, где Рэй сейчас, и опаздывает, если он не стоит на месте.
func _call_guest() -> void:
	_guests_left -= 1
	_guest_wait = GUEST_EVERY
	var guest := guest_scene.instantiate() as Node2D
	add_sibling(guest)
	guest.global_position = Vector2(_player.global_position.x, global_position.y)


# --- Стул -------------------------------------------------------------------------

## По стулу ударили: бросить всё и бежать к нему.
func save_chair() -> void:
	if chair == null or not is_awake or is_roaring or is_kneeling or is_saving or is_open or _save_rest > 0 or state == State.DEAD:
		return
	is_saving = true
	_save_left = SAVE_LIMIT
	_guests_left = 0
	runner.stop()
	state = State.STAGGER
	_stun_left = SAVE_LIMIT + 2
	CombatEvents.sound_requested.emit(&"osei_cry", global_position)


func _tick_stun() -> void:
	if is_kneeling:
		_tick_kneel()
		return
	if is_saving:
		_save_left -= 1
		var gap := chair.global_position.x - global_position.x
		_face(1 if gap > 0.0 else -1)
		if absf(gap) < 12.0 or _save_left <= 0:
			_take_blow()
		return
	super()
	if state != State.STAGGER:
		is_open = false


## Заслонила собой: удар достался ей.
func _take_blow() -> void:
	is_saving = false
	is_open = true
	saved += 1
	_save_rest = SAVE_REST
	_stun_left = OPEN_TICKS
	velocity = Vector2.ZERO
	_face(1 if _player.global_position.x > global_position.x else -1)
	_lose(SAVE_DAMAGE)
	flash_left = 8
	CombatEvents.impact.emit(global_position + Vector2(0.0, -24.0), 5.0)
	CombatEvents.sound_requested.emit(&"osei_open", global_position)


func _move(speed: float, delta: float) -> void:
	if is_saving:
		speed = signf(chair.global_position.x - global_position.x) * SAVE_SPEED
		velocity.x = speed
	super(speed, delta)


# --- Защита -----------------------------------------------------------------------

## Посох отводит лёгкие удары, пока она не бьёт сама и не открыта.
func is_warding() -> bool:
	return state != State.STAGGER and (state != State.ATTACK or runner.phase != AttackRunner.Phase.RECOVERY)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or is_kneeling or is_saving or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var is_warded := is_warding() and hit.attack.poise_damage < HEAVY_POISE
	hit.damage = maxi(roundi(hit.damage * (GUARD_SCALE if is_warded else (OPEN_SCALE if is_open else 1.0))), 1)
	hit.damage = mini(hit.damage, health.current - 1)
	var result := super(hit)
	_check_limits()
	if is_warded and result == HitInfo.Result.HIT and not is_kneeling and not is_roaring:
		CombatEvents.sound_requested.emit(&"block", global_position)
		return HitInfo.Result.BLOCKED
	return result


func _bleed() -> void:
	super()
	if state != State.STAGGER:
		_check_limits()


func _lose(amount: int) -> void:
	health.damage(mini(amount, health.current - 1))
	_check_limits()


func _check_limits() -> void:
	if is_kneeling or is_roaring or not is_awake:
		return
	if health.current <= 1:
		_kneel()
	elif _is_second_phase_due():
		is_open = false
		_step = 4 # первым делом — гости
		_roar(90)


func _kneel() -> void:
	is_kneeling = true
	is_open = false
	_guests_left = 0
	runner.stop()
	state = State.STAGGER
	velocity = Vector2.ZERO
	_kneel_left = KNEEL_TICKS
	_stun_left = KNEEL_TICKS
	CombatEvents.sound_requested.emit(&"osei_open", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -24.0), 6.0)


func _tick_kneel() -> void:
	_kneel_left -= 1
	if _kneel_left > 0:
		return
	if _has_spoken: # договорили: дальше у стула сидит уже не враг
		state = State.DEAD
		defeated.emit()
		queue_free()
		return
	_has_spoken = true
	_kneel_left = 2
	var room := owner as Room
	if room != null and farewell != null:
		room.dialogue_requested.emit(farewell)
