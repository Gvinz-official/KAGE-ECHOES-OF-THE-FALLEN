class_name ShadowEmperor
extends Boss
## Последний босс «Император теней».
##
## Сам он бьёт клинком, раскалывает пол и шагает сквозь тень за спину Рэю.
## Ещё он приказывает — и ему служат тени павших: нити вдовы, камни монаха,
## волны стража. Каждый приказ Рэй уже видел в бою с его хозяином.
## Фаза 2 (половина здоровья): приказов сразу два. На последней четверти он
## почти не отдыхает, но и сам дольше открыт после тяжёлого удара.
##
## Порядок ударов постоянный, случайности нет.

enum Order { THREADS, CRYSTALS, WAVES }

const SLAM_DISTANCE := 96.0
const FAR := 150.0
const APPROACH_TICKS := 100
const PATIENCE := 5
const ROAR_TICKS := 100
const STEP_BEHIND := 58.0
const WAVE_START := 66.0
const THREAD_STEP := 62.0
const CRYSTAL_STEP := 78.0
const RISE_COOLDOWN := 28
const FURY_PART := 0.25
const FURY_COOLDOWN := 26

@export var sweep: AttackData
@export var sweep_back: AttackData
@export var slam: AttackData
@export var vanish: AttackData
@export var strike: AttackData
@export var command: AttackData
## Половина ширины зала от места, где он стоит в начале.
@export var half_width: float = 270.0

@export_group("Тени павших")
@export var thread_scene: PackedScene
@export var crystal_scene: PackedScene
@export var wave_scene: PackedScene

var is_hidden: bool = false

var _home: Vector2
var _step: int = 0
var _orders: int = 0
var _approach: int = 0
var _hits_taken: int = 0


func _ready() -> void:
	super()
	_home = global_position


func _start_fight() -> void:
	_cooldown_left = 80


func is_furious() -> bool:
	return health.current <= health.maximum * FURY_PART


# --- Решения ----------------------------------------------------------------

func _tick_chase() -> float:
	_approach += 1
	return super()


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	if _hits_taken >= PATIENCE or distance > FAR or _approach > APPROACH_TICKS:
		attack = vanish if _step % 2 == 0 else command
	elif distance <= data.attack_range:
		attack = [sweep, slam, sweep, command][_step % 4]
	elif distance <= SLAM_DISTANCE and _step % 4 == 1:
		attack = slam
	if attack == null:
		return null
	_step += 1
	_approach = 0
	_hits_taken = 0
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	if attack == sweep:
		return sweep_back
	if attack == vanish:
		global_position = get_step_point()
		_face(1 if _player.global_position.x > global_position.x else -1)
		return strike
	return null


func _attack_finished() -> void:
	if is_furious():
		_cooldown_left = FURY_COOLDOWN


## Куда он выйдет из тени. Дым на этом месте виден заранее.
func get_step_point() -> Vector2:
	var side := -_player.movement.facing
	var x := _player.global_position.x + side * STEP_BEHIND
	if absf(x - _home.x) > half_width: # за спиной стена
		x = _player.global_position.x - side * STEP_BEHIND
	return Vector2(x, _home.y)


# --- Удары ------------------------------------------------------------------

func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	var is_running := state == State.ATTACK and runner.is_running()
	var was_hidden := is_hidden
	is_hidden = is_running and runner.attack == vanish and runner.phase != AttackRunner.Phase.STARTUP
	if is_hidden and not was_hidden:
		CombatEvents.sound_requested.emit(&"vanish", global_position)
	if not is_running:
		return speed
	var has_begun := runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP
	var has_landed := runner.phase == AttackRunner.Phase.RECOVERY and before == AttackRunner.Phase.ACTIVE
	if runner.attack == slam and has_begun:
		CombatEvents.impact.emit(global_position + Vector2(facing * 50.0, -2.0), 6.0)
		CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	elif runner.attack == slam and has_landed: # отбитый удар волны не рождает
		for side: int in ([facing] if phase == 1 else [-1, 1]):
			_send_wave(global_position.x + side * WAVE_START, side)
	elif runner.attack == command and has_begun:
		_give_order()
		if phase == 2:
			_give_order()
	return speed


func _give_order() -> void:
	var order := _orders % Order.size() as Order
	_orders += 1
	CombatEvents.sound_requested.emit(&"toll", global_position)
	match order:
		Order.THREADS:
			for i in range(-1, 2):
				var thread := thread_scene.instantiate() as ThreadStrike
				add_sibling(thread)
				thread.global_position = Vector2(_player.global_position.x + i * THREAD_STEP, _home.y)
		Order.CRYSTALS:
			for i in range(-1, 2):
				FallingCrystal.drop_from_ceiling(crystal_scene, self, _player.global_position.x + (i + 0.5) * CRYSTAL_STEP)
		Order.WAVES: # одна волна от дальней стены зала
			var side := -1 if _player.global_position.x > _home.x else 1
			_send_wave(_home.x + side * half_width, -side)


func _send_wave(x: float, direction: int) -> void:
	var wave := wave_scene.instantiate() as Shockwave
	wave.direction = direction
	wave.position = Vector2(x, _home.y)
	add_sibling(wave)


# --- Раны -------------------------------------------------------------------

func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or is_hidden or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var result := super(hit)
	if state == State.DEAD:
		return result
	if _is_second_phase_due():
		_step = 3 # вторая фаза начинается с приказа
		_hits_taken = 0
		_roar(ROAR_TICKS)
		return result
	if state == State.CHASE:
		_hits_taken += 1
		if _hits_taken >= PATIENCE: # нельзя забить его одними лёгкими ударами
			_flinch_left = 0
			_cooldown_left = 0
	return result


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
