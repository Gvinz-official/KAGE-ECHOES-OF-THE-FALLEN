class_name Hayao
extends Boss
## Босс «Хаяо, охотник на мёртвых». Он живой, поэтому его нельзя убить: только
## обезоружить. Полоса внизу — его хватка.
##
## - обычные удары хватку почти не трогают и сами её не сломают;
## - парирование сбивает её сильно, и только оно выбивает меч и заканчивает бой.
## Фаза 1: длинный меч — двойной удар, рывок, ножи. Фаза 2: меч улетел, в руках
## короткий — быстрые тройки и прыжок с ударом.
##
## Порядок ударов постоянный, случайности нет.
const HIT_SCALE := 0.22
const COUNTER_SCALE := 0.6 ## после парирования удары доходят лучше
const PARRY_GRIP := 46
const HEAVY_POISE := 28
const DISARM_TICKS := 120
const CLOSE := 66.0
const FAR := 150.0
const FURY_COOLDOWN := 34
const KNEEL_TICKS := 80
const LEAP_TIME := 0.62
const LEAP_SPEED := -330.0

@export var slash: AttackData
@export var slash_back: AttackData
@export var dash: AttackData
@export var knives: AttackData
@export var leap: AttackData
@export var stab: AttackData
@export var stab_back: AttackData
@export var cut: AttackData
@export var knife_scene: PackedScene
@export var farewell: DialogueData

var is_kneeling: bool = false ## бой кончен, сейчас он заговорит

var _step: int = 0
var _open_left: int = 0
var _leap_run: float = 0.0
var _kneel_left: int = 0
var _has_spoken: bool = false


func _start_fight() -> void:
	_cooldown_left = 70


func is_armed() -> bool:
	return phase == 1


## Рэй уже ударил и мог заметить, что раны его не берут.
func has_felt_hit() -> bool:
	return health.current < health.maximum


## Меч только что выбит и крутится в воздухе.
func is_disarmed_now() -> bool:
	return is_roaring


## Ниже этого хватку опускает только парирование.
func get_grip_floor() -> int:
	return health.maximum / 2 if phase == 1 else 1


func _update_timers() -> void:
	super()
	_open_left = maxi(_open_left - 1, 0)


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	if phase == 1:
		match _step % 4:
			0, 2: attack = slash if distance <= CLOSE else (dash if distance > FAR else null)
			1: attack = dash if distance > CLOSE * 0.5 else slash
			3: attack = knives
	else:
		match _step % 4:
			0, 2: attack = stab if distance <= CLOSE else (leap if distance > FAR else null)
			1: attack = leap
			3: attack = dash
	if attack == null:
		return null
	_step += 1
	if attack == leap:
		_leap_run = clampf(distance / LEAP_TIME, 30.0, 260.0)
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	match attack:
		slash: return slash_back
		stab: return stab_back
		stab_back: return cut
	return null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or before == runner.phase:
		return speed
	if runner.phase == AttackRunner.Phase.ACTIVE and runner.attack == knives:
		_throw_knives()
	return speed


## Два ножа: один в грудь, другой следом чуть ниже. Их отбивают или рубят.
func _throw_knives() -> void:
	var from := global_position + Vector2(facing * 16.0, -26.0)
	for y: float in [-24.0, -10.0]:
		VoiceOrb.launch(knife_scene, self, from + Vector2(0.0, (y + 17.0) * 0.4), _player.global_position + Vector2(0.0, y))


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == leap and runner.phase == AttackRunner.Phase.ACTIVE:
		speed = facing * _leap_run
		velocity.x = speed
	super(speed, delta)


# --- Хватка ---------------------------------------------------------------------

func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or is_kneeling or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var scale := COUNTER_SCALE if _open_left > 0 else HIT_SCALE
	hit.damage = clampi(maxi(roundi(hit.damage * scale), 1), 0, health.current - get_grip_floor())
	bleed_left = 0
	return super(hit)


func _answer_habit(hit: HitInfo) -> HitInfo.Result:
	hit.damage = 0
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop / 2)
	_since_hit = 0
	_flinch_left = 0
	_cooldown_left = 0
	return HitInfo.Result.BLOCKED


## Раны на живом не кровоточат сами: Рэй бьёт плашмя.
func _bleed() -> void:
	bleed_left = 0


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	super(hit, result)
	if result == HitInfo.Result.PARRIED:
		lose_grip()


func lose_grip() -> void:
	if is_kneeling or is_roaring:
		return
	_open_left = data.parried_ticks + 20
	var left := health.current - PARRY_GRIP
	if phase == 1 and left <= health.maximum / 2:
		health.damage(health.current - health.maximum / 2)
		_roar(DISARM_TICKS)
		_step = 0
		CombatEvents.sound_requested.emit(&"disarm", global_position)
	elif phase == 2 and left <= 0:
		health.damage(health.current - 1)
		_kneel()
	else:
		health.damage(PARRY_GRIP)
		CombatEvents.sound_requested.emit(&"iron_crack", global_position)


func _kneel() -> void:
	is_kneeling = true
	runner.stop()
	state = State.STAGGER
	velocity = Vector2.ZERO
	_kneel_left = KNEEL_TICKS
	_stun_left = KNEEL_TICKS
	CombatEvents.sound_requested.emit(&"disarm", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -24.0), 5.0)


func _tick_stun() -> void:
	if not is_kneeling:
		super()
		return
	_kneel_left -= 1
	if _kneel_left > 0:
		return
	if _has_spoken: # договорили: дальше на пирсе сидит уже не враг
		state = State.DEAD
		defeated.emit()
		queue_free()
		return
	_has_spoken = true
	_kneel_left = 2
	var room := owner as Room
	if room != null and farewell != null:
		room.dialogue_requested.emit(farewell)
