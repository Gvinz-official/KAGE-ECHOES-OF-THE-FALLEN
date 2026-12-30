class_name Umibozu
extends Boss
## Босс «Умибодзу»: море, которое помнит утонувших. Его нельзя убить, только назвать.
##
## Сам узел — это рука: она бьёт по палубе, лежит на ней, и тогда её можно рубить.
## Голова стоит за кораблём, её рисует UmibozuVisual.
## - ладонь: тень показывает место, удар, потом рука отдыхает на досках;
## - взмах: рука едет вдоль всей палубы, её перепрыгивают;
## - хватка: из воды тянутся руки утонувших.
## Когда с моря сбит кусок покрова, волна склоняется и показывает лицо: рядом с ним
## «вверх» называет одно имя. Не успел — лицо закроется, и часть покрова вернётся.
## После второго имени палуба ломается, лицо встаёт высоко: к нему поднимаются по реям.
##
## Порядок ударов постоянный, случайности нет.
signal named(text: String)

enum Step { REST, STRIKE, LIE, OPEN, CALM }

const NAMES_NEEDED := 5
const LOW_NAMES := 2 ## сколько имён называют, пока палуба цела
const REST_TICKS := 46
const LIE_TICKS := 130
const SWEEP_LIE_TICKS := 90
const SWEEP_SPEED := 270.0
const OPEN_TICKS := 780
const CALM_TICKS := 110
const ROAR_TICKS := 100
const CLOSE_HEAL := 40
const TOUCH := Vector2(44.0, 56.0)
const HAND_STEP := 72.0

@export var palm: AttackData
@export var sweep: AttackData
@export var grip: AttackData
@export var wave_scene: PackedScene
@export var hands_scene: PackedScene
## Имена утонувших: Рэй узнал их в Гавани и по дороге.
@export var names: Array[String]
## От и до: где палуба, в координатах комнаты.
@export var deck: Vector2 = Vector2(96.0, 928.0)
## Здесь палуба проломится: на второй фазе ладонь ложится у края, а не в пустоту.
@export var hole: Vector2
## Где волна показывает лицо: на палубе и потом у верхних рей.
@export var low_faces: PackedVector2Array
@export var high_faces: PackedVector2Array

var step: Step = Step.REST
var called: int = 0 ## сколько имён названо
var face: Vector2

var _left: int = 0
var _strikes: int = 0
var _floor: float
var _was_up: bool = true
var _sea: SeaWater
var _hold_y: float


func _start_fight() -> void:
	_floor = global_position.y
	_left = 80
	for sea: SeaWater in get_tree().get_nodes_in_group(SeaWater.GROUP):
		if sea.mode == SeaWater.Mode.LED:
			_sea = sea
	CombatEvents.sound_requested.emit(&"sea_roar", global_position)


func is_open() -> bool:
	return step == Step.OPEN


func is_lying() -> bool:
	return step == Step.LIE


## Здоровье, ниже которого без имени не опуститься.
func get_shell_floor() -> int:
	return maxi(health.maximum - (called + 1) * health.maximum / NAMES_NEEDED, 1)


func get_open_part() -> float:
	return float(_left) / OPEN_TICKS


func _physics_process(delta: float) -> void:
	flash_left = maxi(flash_left - 1, 0)
	if not is_awake or state == State.DEAD:
		return
	if _freeze_left > 0:
		_freeze_left -= 1
		return
	_update_timers()
	if _players.size() > 1:
		_choose_prey()
	_left -= 1
	match step:
		Step.REST:
			if _left <= 0:
				_strike()
		Step.STRIKE:
			_tick_strike(delta)
		Step.LIE:
			if _left <= 0:
				_rest(REST_TICKS)
		Step.OPEN:
			_tick_open()
		Step.CALM:
			if _left <= 0:
				is_roaring = false
				_rest(REST_TICKS)


func _rest(ticks: int) -> void:
	step = Step.REST
	state = State.CHASE
	_left = ticks


func _strike() -> void:
	var order: Array[AttackData] = [palm, palm, sweep, grip]
	if phase == 2:
		order = [palm, sweep, palm, grip, sweep]
	var attack := order[_strikes % order.size()]
	_strikes += 1
	step = Step.STRIKE
	state = State.ATTACK
	var x := _player.global_position.x
	facing = 1 if x < (deck.x + deck.y) * 0.5 else -1
	if attack == sweep:
		global_position = Vector2(deck.x + 30.0 if facing > 0 else deck.y - 30.0, _floor)
	elif attack == palm:
		x = clampf(x, deck.x + 50.0, deck.y - 50.0)
		if phase == 2 and x > hole.x - 34.0 and x < hole.y + 34.0:
			x = hole.x - 34.0 if x < (hole.x + hole.y) * 0.5 else hole.y + 34.0
		global_position = Vector2(x, _floor)
	runner.start(attack, facing)


func _tick_strike(delta: float) -> void:
	var before := runner.phase
	runner.tick(self)
	if step != Step.STRIKE:
		return # отбили
	if runner.phase == AttackRunner.Phase.ACTIVE:
		if runner.attack == sweep:
			global_position.x = clampf(global_position.x + facing * SWEEP_SPEED * delta, deck.x, deck.y)
		if before == AttackRunner.Phase.STARTUP:
			_land()
	elif not runner.is_running():
		if runner.attack == grip:
			_rest(REST_TICKS)
			return
		if runner.attack == palm and phase == 2:
			_send_waves()
		step = Step.LIE
		state = State.CHASE
		_left = LIE_TICKS if runner.attack == palm else SWEEP_LIE_TICKS


func _land() -> void:
	if runner.attack == palm:
		CombatEvents.impact.emit(global_position + Vector2(0.0, -4.0), 7.0)
		CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	elif runner.attack == sweep:
		CombatEvents.sound_requested.emit(&"tide", global_position)
	else:
		_call_hands()


func _send_waves() -> void:
	for direction: int in [-1, 1]:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * 66.0, 0.0)
		add_sibling(wave)


## Средняя хватка — под Рэем, остальные рядом: стоять на месте нельзя.
func _call_hands() -> void:
	var count := 3 if phase == 1 else 5
	for i in count:
		var x := _player.global_position.x + (i - (count - 1) * 0.5) * HAND_STEP
		if x < deck.x or x > deck.y:
			continue
		var hands := hands_scene.instantiate() as SeaHands
		hands.position = Vector2(x, _floor)
		add_sibling(hands)


# --- Имена --------------------------------------------------------------------

func _open_face() -> void:
	step = Step.OPEN
	state = State.STAGGER
	runner.stop()
	_left = OPEN_TICKS
	_was_up = true
	face = _pick_face()
	CombatEvents.sound_requested.emit(&"sea_sigh", face)


## Дальнее от Рэя место: до лица нужно дойти.
func _pick_face() -> Vector2:
	var places := low_faces if called < LOW_NAMES else high_faces
	var best := places[0]
	for place in places:
		if absf(place.x - _player.global_position.x) > absf(best.x - _player.global_position.x):
			best = place
	return best


func can_name() -> bool:
	return is_open() and get_namer() != null


func get_namer() -> Player:
	for player in _players:
		var offset := player.global_position - face
		if player.health.current > 0 and absf(offset.x) <= TOUCH.x and absf(offset.y) <= TOUCH.y:
			return player
	return null


func _tick_open() -> void:
	var namer := get_namer()
	var is_up := namer != null and namer.movement.input_y < 0
	if is_up and not _was_up and namer.combat.state == PlayerCombat.State.FREE:
		_call_name()
		return
	_was_up = is_up
	if _left <= 0:
		health.heal(CLOSE_HEAL)
		_rest(REST_TICKS)


func _call_name() -> void:
	named.emit(names[called % names.size()])
	called += 1
	CombatEvents.sound_requested.emit(&"name_bell", face)
	CombatEvents.impact.emit(face, 4.0)
	if _sea != null:
		_sea.lead(float(called) / NAMES_NEEDED)
	if called >= NAMES_NEEDED:
		health.damage(health.current)
		state = State.DEAD
		defeated.emit()
		return
	health.damage(maxi(health.current - (health.maximum - called * health.maximum / NAMES_NEEDED), 0))
	step = Step.CALM
	is_roaring = true
	_left = CALM_TICKS
	if called == LOW_NAMES:
		phase = 2
		_left = ROAR_TICKS + CALM_TICKS
		_strikes = 0
		CombatEvents.sound_requested.emit(&"sea_roar", global_position)
		phase_changed.emit()


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	var can_hit := is_awake and state != State.DEAD and (is_lying() or (step == Step.STRIKE and runner.phase == AttackRunner.Phase.RECOVERY))
	if not can_hit:
		return HitInfo.Result.IGNORED
	flash_left = 5
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
	health.damage(mini(hit.damage, health.current - get_shell_floor()))
	bleed_left = 0 # у воды нет крови
	if health.current <= get_shell_floor():
		_open_face()
	return HitInfo.Result.HIT


## Отбитая ладонь падает на палубу и лежит дольше.
func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
	if result == HitInfo.Result.PARRIED:
		runner.stop()
		step = Step.LIE
		state = State.CHASE
		_left = LIE_TICKS + 50
