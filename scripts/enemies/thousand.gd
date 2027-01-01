class_name Thousand
extends Boss
## Босс «Тысяча»: список поднялся драконом из свитков и хочет последнюю строку.
##
## Узел — место под головой дракона. Он:
## - ныряет в Рэя и застревает в земле: это главное время для ударов;
## - проносится над самой землёй, его перепрыгивают;
## - роняет столбцы имён;
## - со второй фазы хватает Юкари. Пока её не отбили, она не дерётся, а он лечится.
## Юкари бьётся рядом, остальные друзья выходят по очереди (calls()).
## Порядок действий постоянный, случайности нет.
enum Step { HOVER, AIM, DIVE, LIE, SWEEP, RAIN, RISE, OVER }

const HOVER_TICKS := 74
const AIM_TICKS := 46
const LOCK_TICKS := 16
const DIVE_TICKS := 16
const LIE_TICKS := 150
const SWEEP_SPEED := 300.0
const SWEEP_LIE := 84
const RAIN_TICKS := 90
const RISE_TICKS := 40
const ROAR_TICKS := 100
const COLUMN_STEP := 90.0
const HOLD_TICKS := 420
const HOLD_HEALTH := 90
const HOLD_HEAL := 50
const FREED_TICKS := 190
const AIR_SCALE := 0.5
const HELP_TICKS := 520
const HEIGHT := 176.0

@export var dive: AttackData
@export var sweep: AttackData
@export var grab: AttackData
@export var column_scene: PackedScene
@export var ally: FriendAlly
## От и до: где земля, в координатах комнаты.
@export var ground: Vector2 = Vector2(80.0, 900.0)
@export var end_flag: StringName

var step: Step = Step.HOVER
var heading: Vector2 = Vector2.LEFT ## куда смотрит голова
var is_holding: bool = false ## Юкари у него в пасти
var hold_health: int = 0
var _left: int = 60
var _tick: int = 0
var _moves: int = 0
var _from: Vector2
var _to: Vector2
var _floor: float
var _rained: int = 0
var _help: Array[FriendAlly.Role] = [FriendAlly.Role.SMITH, FriendAlly.Role.ORIN, FriendAlly.Role.BARD, FriendAlly.Role.BLADE]


func _ready() -> void:
	super()
	_floor = global_position.y
	global_position.y = _floor - HEIGHT


func _start_fight() -> void:
	CombatEvents.sound_requested.emit(&"dragon_roar", global_position)


func is_lying() -> bool:
	return step == Step.LIE


## Игру закрыли посреди последней сцены: дракон ждёт, пока его не допишут.
func linger(state: WorldState) -> bool:
	if state.has_flag(end_flag):
		return false
	is_awake = true
	step = Step.OVER
	return true


func is_over() -> bool:
	return step == Step.OVER


## Кто из друзей сейчас в бою. Юкари (без гостя) здесь всегда.
func calls(friend: FriendAlly) -> bool:
	if not is_awake or step == Step.OVER:
		return false
	if friend == ally:
		return not is_holding
	return _help[_tick / HELP_TICKS % _help.size()] == friend.role


func get_progress() -> float:
	return clampf(1.0 - float(_left) / AIM_TICKS, 0.0, 1.0)


func get_target() -> Vector2:
	return _to


func _physics_process(delta: float) -> void:
	flash_left = maxi(flash_left - 1, 0)
	_tick += 1
	if not is_awake or step == Step.OVER:
		_hover()
		return
	if _freeze_left > 0:
		_freeze_left -= 1
		return
	_left -= 1
	match step:
		Step.HOVER:
			_hover()
			if _left <= 0:
				is_roaring = false
				_act()
		Step.AIM:
			_aim()
		Step.DIVE:
			_fall()
		Step.LIE:
			_lie()
		Step.SWEEP:
			_rush(delta)
		Step.RAIN:
			_hover()
			_rain()
		Step.RISE:
			_go(_from.lerp(_get_sky(), smoothstep(0.0, 1.0, 1.0 - float(_left) / RISE_TICKS)))
			if _left <= 0:
				_set_step(Step.HOVER, HOVER_TICKS)


## Место в небе: восьмёрка над серединой арены.
func _get_sky() -> Vector2:
	var middle := (ground.x + ground.y) * 0.5
	return Vector2(middle + sin(_tick * 0.021) * (ground.y - ground.x) * 0.34, _floor - HEIGHT + sin(_tick * 0.042) * 34.0)


func _hover() -> void:
	_go(global_position.lerp(_get_sky(), 0.08))


func _go(point: Vector2) -> void:
	var way := point - global_position
	if way.length() > 0.6:
		heading = heading.lerp(way.normalized(), 0.2).normalized()
	global_position = point


func _set_step(next: Step, ticks: int) -> void:
	step = next
	_left = ticks
	_from = global_position


func _act() -> void:
	var order: Array[StringName] = [&"dive", &"dive", &"sweep", &"rain"]
	if phase == 2:
		order = [&"grab", &"dive", &"sweep", &"rain", &"dive"]
	elif phase == 3:
		order = [&"sweep", &"dive", &"grab", &"rain", &"dive", &"sweep"]
	var move := order[_moves % order.size()]
	_moves += 1
	match move:
		&"dive", &"grab":
			if move == &"grab" and (ally == null or is_holding):
				move = &"dive"
			_set_step(Step.AIM, AIM_TICKS)
			runner.start(grab if move == &"grab" else dive, facing)
			state = State.ATTACK
			_to = _pick_place()
		&"sweep":
			var is_left := _player.global_position.x > (ground.x + ground.y) * 0.5
			facing = 1 if is_left else -1
			_set_step(Step.AIM, AIM_TICKS)
			_to = Vector2(ground.x + 24.0 if is_left else ground.y - 24.0, _floor)
			runner.start(sweep, facing)
			state = State.ATTACK
		&"rain":
			_rained = 0
			_set_step(Step.RAIN, RAIN_TICKS)
	CombatEvents.sound_requested.emit(&"warning", global_position)


func _pick_place() -> Vector2:
	var x := ally.global_position.x if runner.attack == grab else _player.global_position.x
	return Vector2(clampf(x, ground.x + 20.0, ground.y - 20.0), _floor)


func _aim() -> void:
	if runner.attack == sweep: # заходит с края к самой земле
		_go(_from.lerp(_to, smoothstep(0.0, 1.0, get_progress())))
		if _left <= 0:
			heading = Vector2(facing, 0.0)
			_set_step(Step.SWEEP, 600)
			_force_active()
			CombatEvents.sound_requested.emit(&"dragon_roar", global_position)
		return
	if _left > LOCK_TICKS:
		_to = _pick_place()
	var above := Vector2(_to.x - signf(_to.x - global_position.x) * 60.0, _floor - HEIGHT - 26.0)
	_go(global_position.lerp(above, 0.06))
	heading = heading.lerp(global_position.direction_to(_to), 0.3).normalized()
	if _left <= 0:
		_set_step(Step.DIVE, DIVE_TICKS)
		facing = 1 if _to.x >= global_position.x else -1
		_force_active()


## Фазы удара ведёт путь дракона, а не часы: замах уже показан прицелом.
func _force_active() -> void:
	while runner.phase == AttackRunner.Phase.STARTUP:
		runner.tick(self)


func _fall() -> void:
	global_position = _from.lerp(_to, 1.0 - float(_left) / DIVE_TICKS)
	heading = _from.direction_to(_to)
	runner.tick(self)
	if _left > 0 or step != Step.DIVE:
		return
	global_position = _to
	CombatEvents.impact.emit(_to, 8.0)
	CombatEvents.sound_requested.emit(&"boss_slam", _to)
	if runner.attack == grab:
		is_holding = true
		hold_health = HOLD_HEALTH
		ally.is_taken = true
		_land(HOLD_TICKS)
	else:
		_land(LIE_TICKS)


func _land(ticks: int) -> void:
	runner.stop()
	state = State.CHASE
	_set_step(Step.LIE, ticks)


func _lie() -> void:
	heading = heading.lerp(Vector2(facing * 0.96, 0.28), 0.12).normalized()
	if _left > 0:
		return
	if is_holding: # не отбили: он вписал в себя ещё кусок
		_let_go()
		health.heal(HOLD_HEAL)
		CombatEvents.sound_requested.emit(&"dragon_roar", global_position)
	_set_step(Step.RISE, RISE_TICKS)


func _let_go() -> void:
	is_holding = false
	if ally != null:
		ally.is_taken = false


func _rush(delta: float) -> void:
	global_position.x += facing * SWEEP_SPEED * delta
	heading = Vector2(facing, 0.0)
	runner.tick(self)
	var is_done := global_position.x >= ground.y - 24.0 if facing > 0 else global_position.x <= ground.x + 24.0
	if is_done and step == Step.SWEEP:
		CombatEvents.impact.emit(global_position, 6.0)
		_land(SWEEP_LIE)


func _rain() -> void:
	var waves := 1 if phase == 1 else 2
	if _rained < waves and _left <= RAIN_TICKS - 10 - _rained * 44:
		for i in 5:
			var x := _player.global_position.x + (i - 2 + 0.5 * (_rained % 2)) * COLUMN_STEP
			if x < ground.x or x > ground.y:
				continue
			var column := column_scene.instantiate() as InkLine
			add_sibling(column)
			column.global_position = Vector2(x, _floor)
		_rained += 1
		CombatEvents.sound_requested.emit(&"write_name", global_position)
	if _left <= 0:
		_set_step(Step.HOVER, HOVER_TICKS)


# --- Здоровье ------------------------------------------------------------------
func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or step == Step.OVER:
		return HitInfo.Result.IGNORED
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
	var amount := hit.damage if is_lying() else maxi(roundi(hit.damage * AIR_SCALE), 1)
	_lose(amount)
	return HitInfo.Result.HIT


func can_be_helped_with() -> bool:
	return is_awake and is_lying() and not is_roaring


func take_help(damage: int, _ticks: int) -> void:
	_lose(mini(damage, health.current - 1))


func _lose(amount: int) -> void:
	flash_left = 6
	health.damage(amount)
	if is_holding:
		hold_health -= amount
		if hold_health <= 0: # отбили
			_let_go()
			_left = FREED_TICKS
			CombatEvents.sound_requested.emit(&"parry", global_position)
			CombatEvents.impact.emit(global_position + Vector2(0.0, -20.0), 6.0)
	if health.current == 0:
		_finish()
	elif phase < 3 and health.current * 3 <= health.maximum * (3 - phase):
		_next_phase()


func _next_phase() -> void:
	phase += 1
	_moves = 0
	_let_go()
	runner.stop()
	state = State.CHASE
	is_roaring = true
	_set_step(Step.RISE, RISE_TICKS)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -30.0), 7.0)
	CombatEvents.sound_requested.emit(&"dragon_roar", global_position)
	if phase == 3 and _player.has_tea and _player.is_tea_spent: # Михару прислала ещё чашку
		_player.is_tea_spent = false
		CombatEvents.sound_requested.emit(&"tea", _player.global_position)
	phase_changed.emit()


## Мечом список не закрыть. Дракон взлетает и ждёт последнюю строку.
func _finish() -> void:
	_let_go()
	runner.stop()
	state = State.DEAD
	step = Step.OVER
	CombatEvents.sound_requested.emit(&"dragon_roar", global_position)
	defeated.emit()


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
	if result != HitInfo.Result.PARRIED:
		return
	runner.stop() # отбитая голова падает и лежит дольше
	global_position.y = _floor
	CombatEvents.impact.emit(global_position, 6.0)
	_land(LIE_TICKS + 50)
