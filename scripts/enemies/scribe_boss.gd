class_name ScribeBoss
extends Boss
## Босс «Писарь Содзю». Бьёт строками и вычёркивает с экрана то, на что игрок привык
## смотреть: сначала полосу здоровья, потом подсказки и своё здоровье, потом Эхо.
##
## Отбитая кисть возвращает последнее вычеркнутое. Потом он попробует снова —
## длинным взмахом, который тоже можно отбить. Без Эхо его победить можно.
## Мечом он не убит: роняет кисть и говорит.
const ROAR_TICKS := 90
const CLOSE := 64.0
const COLUMN_STEP := 74.0
const KNEEL_TICKS := 80
const FURY_COOLDOWN := 30
const WAVE_FROM := 64.0
const TAKES: Array[int] = [Player.Erased.HEALTH, Player.Erased.HINTS, Player.Erased.ECHO]

@export var stroke: AttackData
@export var stroke_up: AttackData
@export var write: AttackData
@export var plant: AttackData
@export var erase: AttackData
@export var line_scene: PackedScene
@export var column_scene: PackedScene
@export var wave_scene: PackedScene
@export var farewell: DialogueData

var is_kneeling: bool = false
var erased: int = 0 ## что сейчас вычеркнуто, см. Player.Erased
var unlocked: int = 0 ## сколько всего он уже умеет вычёркивать
var _order: Array[int] = [] ## что вычеркнуто, по порядку: возвращается последнее
var _step: int = 0
var _lines: int = 0
var _kneel_left: int = 0
var _has_spoken: bool = false


func _start_fight() -> void:
	_cooldown_left = 70


func _physics_process(delta: float) -> void:
	if is_awake and not is_kneeling and state != State.DEAD:
		_player.forget(erased)
	super(delta)


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	if _can_take() and _step % 4 == 3:
		attack = erase if distance <= CLOSE + 24.0 else null
	elif distance <= CLOSE:
		attack = [stroke, plant, stroke, write][_step % 4]
	elif _step % 2 == 1 or distance > 190.0:
		attack = write
	if attack != null:
		_step += 1
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return stroke_up if attack == stroke else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or before == runner.phase:
		return speed
	if runner.phase == AttackRunner.Phase.ACTIVE and runner.attack == write:
		_write_lines()
	elif runner.phase == AttackRunner.Phase.RECOVERY and runner.attack == plant:
		CombatEvents.impact.emit(global_position, 5.0)
		CombatEvents.sound_requested.emit(&"boss_slam", global_position)
		for side: int in [-1, 1]:
			var wave := wave_scene.instantiate() as Shockwave
			wave.direction = side
			wave.position = position + Vector2(side * WAVE_FROM, 0.0)
			add_sibling(wave)
	return speed


## По очереди: лежачая строка через весь зал и столбцы вокруг Рэя.
func _write_lines() -> void:
	_lines += 1
	var floor_y := global_position.y
	CombatEvents.sound_requested.emit(&"write_name", global_position)
	if _lines % 2 == 1:
		_put(line_scene, Vector2(_player.global_position.x, floor_y))
		return
	var count := 3 if phase == 1 else 5
	for i in count:
		_put(column_scene, Vector2(_player.global_position.x + (i - (count - 1) * 0.5) * COLUMN_STEP, floor_y))


func _put(scene: PackedScene, at: Vector2) -> void:
	var line := scene.instantiate() as InkLine
	add_sibling(line)
	line.global_position = at


# --- Вычеркнутое --------------------------------------------------------------
func _can_take() -> bool:
	return _order.size() < unlocked


func _take() -> void:
	for bit in TAKES.slice(0, unlocked):
		if erased & bit == 0:
			erased |= bit
			_order.append(bit)
			CombatEvents.sound_requested.emit(&"strike_out", global_position)
			return


func _give_back() -> void:
	if _order.is_empty():
		return
	erased &= ~(_order.pop_back() as int)
	CombatEvents.sound_requested.emit(&"call_name", global_position)
	CombatEvents.pickup_collected.emit(_player.global_position + Vector2(0.0, -40.0))


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	super(hit, result)
	if result == HitInfo.Result.PARRIED:
		_give_back()
	elif result == HitInfo.Result.HIT and hit.attack == erase:
		_take()


# --- Здоровье ------------------------------------------------------------------
func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or is_kneeling or state == State.DEAD:
		return HitInfo.Result.IGNORED
	hit.damage = mini(hit.damage, health.current - 1)
	var result := super(hit)
	_check_phase()
	return result


func _update_timers() -> void:
	super()
	if is_awake and not is_roaring and not is_kneeling and state != State.DEAD:
		_check_phase() # кровь от когтей тоже ведёт бой вперёд


func _check_phase() -> void:
	if health.current <= 1:
		_kneel()
	elif unlocked < TAKES.size() and health.current * 4 <= health.maximum * (TAKES.size() - unlocked):
		unlocked += 1
		var was_second := phase == 2
		_roar(ROAR_TICKS)
		if unlocked == 1 and not was_second:
			phase = 1
		_take()


func _kneel() -> void:
	is_kneeling = true
	erased = 0
	runner.stop()
	state = State.STAGGER
	velocity = Vector2.ZERO
	_kneel_left = KNEEL_TICKS
	_stun_left = KNEEL_TICKS
	CombatEvents.sound_requested.emit(&"disarm", global_position)


func _tick_stun() -> void:
	if not is_kneeling:
		super()
		return
	_kneel_left -= 1
	if _kneel_left > 0:
		return
	if _has_spoken:
		state = State.DEAD
		defeated.emit()
		queue_free()
		return
	_has_spoken = true
	_kneel_left = 2
	var room := owner as Room
	if room != null and farewell != null:
		room.dialogue_requested.emit(farewell)
