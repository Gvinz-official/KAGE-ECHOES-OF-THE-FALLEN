class_name RedWidow
extends Boss
## Босс «Красная вдова». Ткёт нити из душ и поднимается на них под потолок.
##
## На земле: веера и иглы. Затем нити держат её в воздухе, пока целы обе
## катушки. Перерубите обе, пока первая не намоталась заново, — вдова упадёт и
## долго будет открыта. Одному нужно бежать, вдвоём с Эхо это один удар.
## Не успели — она сама бросится вниз.
##
## Случайности нет: удары идут по кругу, поэтому бой можно выучить.

const FAN_DISTANCE := 60.0
## Если Рэй не подпускает её так долго, она бросает иглы.
const APPROACH_TICKS := 100
const PATIENCE := 5
const ROAR_TICKS := 70
const RISE_HEIGHT := 126.0
const RISE_SPEED := 230.0
const SPOOL_DISTANCE := 136.0
const ALOFT_LIMIT := 640
const CAST_PAUSE := 58
## Сколько она висит до первого удара. В первый подъём — дольше, чтобы Рэй
## успел заметить катушки и нити.
const LOOK_TICKS := 40
const FIRST_LOOK_TICKS := 170
const FALL_TICKS := 150
const DIVE_SPEED := 270.0
const NEEDLE_SPREAD := 40.0
const STRIKE_GAP := 58.0

@export var fan: AttackData
@export var fan_back: AttackData
@export var needles: AttackData
## Нити падают сверху столбами.
@export var threads: AttackData
@export_group("В воздухе")
@export var cast: AttackData
## Взмах, пока падают нити.
@export var wave: AttackData
@export var dive: AttackData
@export_group("Сцены")
@export var needle_scene: PackedScene
@export var strike_scene: PackedScene
@export var spool_scene: PackedScene

var is_aloft: bool = false
var is_fallen: bool = false
var spools: Array[WidowSpool] = []

var _home: Vector2
var _step: int = 0
var _approach: int = 0
var _hits_taken: int = 0
var _aloft_ticks: int = 0
var _casts: int = 0
var _rises: int = 0


func _ready() -> void:
	super()
	_home = global_position
	defeated.connect(_drop_spools)


func _start_fight() -> void:
	_cooldown_left = 50


func _update_timers() -> void:
	super()
	if is_aloft:
		_aloft_ticks += 1
		if not spools.is_empty() and spools.all(func(spool: WidowSpool) -> bool: return spool.is_cut()):
			_fall()


# --- Земля ------------------------------------------------------------------

func _tick_chase() -> float:
	if _player.health.current == 0:
		return 0.0
	var offset := _player.global_position.x - global_position.x
	if absf(offset) > 4.0 and _flinch_left == 0:
		_face(1 if offset > 0.0 else -1)
	if is_aloft:
		if _cooldown_left == 0 and _aloft_ticks > (FIRST_LOOK_TICKS if _rises == 1 else LOOK_TICKS):
			_begin(_choose_aloft())
		return 0.0
	_approach += 1
	if _cooldown_left == 0 and _flinch_left == 0:
		var attack := _choose_attack(Vector2(offset, 0.0))
		if attack != null:
			_begin(attack)
			return 0.0
		if is_aloft:
			return 0.0
	if absf(offset) <= FAN_DISTANCE - 16.0:
		return 0.0
	return facing * data.chase_speed if _can_walk(facing) else 0.0


## Первая фаза: веер, иглы, веер, подъём. Вторая добавляет падающие нити.
func _choose_attack(to_target: Vector2) -> AttackData:
	var plan: Array[AttackData] = [fan, needles, fan, null]
	if phase == 2:
		plan = [fan, threads, needles, null]
	var next := plan[_step % plan.size()]
	if next == null:
		_rise()
		return null
	if next == fan and absf(to_target.x) > FAN_DISTANCE:
		return needles if _approach > APPROACH_TICKS else null
	return next


func _begin(attack: AttackData) -> void:
	if not is_aloft:
		_step += 1
	_approach = 0
	state = State.ATTACK
	runner.start(attack, facing)


func _get_follow_up(attack: AttackData) -> AttackData:
	if attack == fan:
		_face(1 if _player.global_position.x > global_position.x else -1)
		return fan_back
	return null


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or runner.phase != AttackRunner.Phase.ACTIVE:
		return speed
	if before == AttackRunner.Phase.STARTUP:
		match runner.attack:
			needles, cast:
				_throw_needles()
			threads:
				_drop_threads(1)
			dive:
				_leave_threads()
				var offset := _player.global_position.x - global_position.x
				velocity.x = clampf(offset * 2.0, -DIVE_SPEED, DIVE_SPEED)
	if runner.attack == dive:
		return velocity.x
	return speed


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left /= 2
	if is_aloft:
		_cooldown_left = CAST_PAUSE if phase == 1 else CAST_PAUSE - 16


func _throw_needles() -> void:
	var from := global_position + Vector2(facing * 14.0, -38.0)
	var to := _player.global_position + Vector2(0.0, -18.0)
	for i in 3:
		VoiceOrb.launch(needle_scene, self, from, to + (to - from).orthogonal().normalized() * (i - 1) * NEEDLE_SPREAD)


## Одна нить всегда целится в Рэя, остальные отрезают путь.
func _drop_threads(sides: int) -> void:
	for i in range(-sides, sides + 1):
		var strike := strike_scene.instantiate() as ThreadStrike
		add_sibling(strike)
		strike.global_position = Vector2(_player.global_position.x + i * STRIKE_GAP, _home.y)


# --- Воздух -----------------------------------------------------------------

func _rise() -> void:
	is_aloft = true
	_rises += 1
	_aloft_ticks = 0
	_casts = 0
	_cooldown_left = 0
	velocity = Vector2.ZERO
	for side: int in [-1, 1]:
		var spool := spool_scene.instantiate() as WidowSpool
		spool.widow = self
		add_sibling(spool)
		spool.is_marked = _rises == 1
		spool.global_position = _home + Vector2(side * SPOOL_DISTANCE, 0.0)
		spools.append(spool)
	CombatEvents.sound_requested.emit(&"thread", global_position)


func _choose_aloft() -> AttackData:
	if _aloft_ticks > ALOFT_LIMIT:
		return dive
	_casts += 1
	if _casts % 2 == 0:
		return cast
	# Нити падают сами, вдова только взмахивает рукой.
	_drop_threads(0 if phase == 1 else 1)
	return wave


func _fall() -> void:
	_leave_threads()
	runner.stop()
	is_fallen = true
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = FALL_TICKS
	velocity = Vector2.ZERO
	CombatEvents.sound_requested.emit(&"thread_snap", global_position)


func _leave_threads() -> void:
	is_aloft = false
	_step += 1
	_hits_taken = 0
	_drop_spools()


func _drop_spools() -> void:
	for spool in spools:
		spool.queue_free()
	spools.clear()


func _move(speed: float, delta: float) -> void:
	if not is_aloft:
		super(speed, delta)
		return
	var place := _home - Vector2(0.0, RISE_HEIGHT + sin(_aloft_ticks * 0.05) * 5.0)
	velocity = ((place - global_position) / delta).limit_length(RISE_SPEED)
	move_and_slide()


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		is_fallen = false


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var was_fallen := is_fallen
	var stun := _stun_left
	var result := super(hit)
	if state == State.DEAD:
		is_aloft = false
		return result
	if _is_second_phase_due():
		if is_aloft:
			_leave_threads()
		is_fallen = false
		_step = 3 # вторая фаза начинается с подъёма
		_roar(ROAR_TICKS)
		return result
	if state == State.STAGGER:
		if is_aloft:
			_fall()
		elif was_fallen: # удары не должны поднимать её раньше срока
			_stun_left = maxi(_stun_left, stun)
		return result
	if state == State.CHASE and not is_aloft:
		_hits_taken += 1
		if _hits_taken >= PATIENCE: # нельзя забить её одними лёгкими ударами
			_hits_taken = 0
			_flinch_left = 0
			_cooldown_left = 0
			_begin(needles)
	return result
