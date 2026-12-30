class_name EchoController
extends Node
## Управляет Эхо: запись, вызов, обмен местами, энергия.
##
## Кнопка «Запись»: начать / закончить запись.
## Кнопка «Эхо»: вызвать; если Эхо уже здесь — поменяться с ним местами.

signal energy_changed(current: float, maximum: float)

## Обрыв «Красной нити» — не чаще, чем раз в столько тиков.
const THREAD_COOLDOWN := 45

@export var player: Player
@export var stats: EchoStats
@export var echo_scene: PackedScene
@export var burst_scene: PackedScene

var energy: float = 0.0
## Растёт с улучшениями, поэтому отдельно от неизменных EchoStats.
var max_energy: float = 0.0
## «Разлом души»: открывается у алтаря в городе.
var can_soul_break: bool = false
## «Призрачная стража»: открывается у алтаря в шахтах.
var can_shield: bool = false
var echo: Echo
var recording: EchoRecording ## последняя готовая запись

var _current: EchoRecording ## запись, которая идёт сейчас
var _cooldown_left: int = 0
var _burst_cooldown: int = 0
var _thread_cooldown: int = 0
## Свои часы, а не номер кадра: в игре по сети часть кадров — ожидание.
var _clock: int = 0
var _player_hit_at: int = -1000
var _echo_hit_at: int = -1000


func _ready() -> void:
	process_physics_priority = -100 # раньше бойцов: у всех ударов тика одно время
	max_energy = stats.max_energy
	restore_energy()
	echo = echo_scene.instantiate()
	# Рядом с Рэем, а не внутри него: Эхо двигается само по себе.
	player.add_sibling.call_deferred(echo)
	echo.dissolved.connect(_on_echo_dissolved)
	echo.ready.connect(func() -> void:
		echo.combat.runner.connected.connect(_on_echo_hit), CONNECT_ONE_SHOT)
	player.ready.connect(func() -> void:
		player.combat.runner.connected.connect(_on_player_hit), CONNECT_ONE_SHOT)


func _physics_process(_delta: float) -> void:
	_clock += 1


## Рэй и Эхо живут вместе: сцену Рэя удалили — удаляем и Эхо.
func _exit_tree() -> void:
	if is_instance_valid(echo) and not echo.is_queued_for_deletion():
		echo.queue_free()


func is_recording() -> bool:
	return _current != null


## Заполненность записи от 0 до 1.
func get_record_progress() -> float:
	return float(_current.size()) / stats.max_record_ticks if is_recording() else 0.0


func can_summon() -> bool:
	return recording != null and not is_recording() and not echo.is_present() \
		and _cooldown_left == 0 and energy >= get_call_cost() and _is_able_to_act()


## Цена вызова и обмена зависит от оружия, с которым сделана запись.
func get_call_cost() -> float:
	return stats.replay_cost * (recording.weapon.echo_call_scale if recording != null else 1.0)


func get_swap_cost() -> float:
	return stats.swap_cost * (recording.weapon.echo_swap_scale if recording != null else 1.0)


func restore_energy() -> void:
	_set_energy(max_energy)


## Рэя перенесли (дверь, возрождение): запись закончить, Эхо убрать.
func interrupt() -> void:
	_finish_recording()
	if echo.is_inside_tree():
		echo.dissolve()


func tick(frame: InputFrame) -> void:
	_cooldown_left = maxi(_cooldown_left - 1, 0)
	_burst_cooldown = maxi(_burst_cooldown - 1, 0)
	_thread_cooldown = maxi(_thread_cooldown - 1, 0)
	_set_energy(energy + stats.energy_per_second * _get_rest_scale(frame) / Engine.physics_ticks_per_second)

	if frame.is_pressed(InputFrame.Btn.RECORD):
		if is_recording():
			_finish_recording()
		else:
			_start_recording()
	elif frame.is_pressed(InputFrame.Btn.ECHO):
		if echo.is_present():
			swap()
		elif is_recording():
			_finish_recording()
			_summon()
		else:
			_summon()

	if is_recording():
		if not _is_able_to_act():
			_finish_recording() # удар врага не часть приёма
			return
		_current.add(frame)
		if _current.size() >= stats.max_record_ticks or _current.action_count >= stats.max_actions:
			# Последнее нажатие ещё должно доиграть, но записывать больше нельзя.
			_finish_recording()


## «Подушка с пустого стула»: пока Рэй стоит без дела, силы возвращаются быстрее.
func _get_rest_scale(frame: InputFrame) -> float:
	var seat := player.combat.get_relic(RelicData.SEAT)
	var is_resting := frame.move_x == 0 and player.is_on_floor() and player.combat.state == PlayerCombat.State.FREE \
		and not is_recording() and not echo.is_present()
	return seat.value if seat != null and is_resting else 1.0


## Shadow Swap. Возвращает false, если обмен невозможен.
func swap() -> bool:
	if not echo.is_present() or energy < get_swap_cost() or not _is_able_to_act():
		return false
	var player_point := player.global_position
	var echo_point := echo.global_position
	if not _is_free(player, echo_point) or not _is_free(echo, player_point):
		return false
	_set_energy(energy - get_swap_cost())
	_finish_recording()
	player.combat.reset()
	player.movement.reset(player)
	player.combat.grant_invulnerability(stats.swap_invulnerable_ticks)
	player.global_position = echo_point
	echo.global_position = player_point
	CombatEvents.echo_swapped.emit(player_point, echo_point)
	var thread := player.combat.get_relic(RelicData.THREAD)
	if thread != null and _thread_cooldown == 0:
		_thread_cooldown = THREAD_COOLDOWN
		SoulBurst.launch.call_deferred(burst_scene, player, player_point + Vector2(0.0, -20.0), thread.attack)
	return true


## Призрачная стража: купол принимает удар, который пришёлся по Рэю.
## Возвращает false, если купола нет, Рэй не под ним или не хватает энергии.
func try_shield(hit: HitInfo) -> bool:
	if not echo.is_shielding() or energy < stats.shield_cost:
		return false
	if echo.get_shield_center().distance_to(player.global_position + Vector2(0.0, -18.0)) > stats.shield_radius:
		return false
	_set_energy(energy - stats.shield_cost)
	if hit.attack.breaks_echo:
		echo.dissolve.call_deferred()
	return true


func _start_recording() -> void:
	# Начало только с земли и в покое боя: так повтор совпадёт с записью.
	if player.combat.state != PlayerCombat.State.FREE or not player.is_on_floor() \
			or player.movement.is_dodging():
		return
	player.combat.combo.reset()
	player.combat.guard.reset()
	player.movement.clear_buffers()
	_current = EchoRecording.new()
	_current.start_facing = player.movement.facing
	_current.start_velocity = player.velocity
	_current.start_dodge_cooldown = player.movement.get_dodge_cooldown()
	_current.start_concentration = player.concentration.current
	_current.start_arrows = player.combat.arrows
	_current.weapon = player.combat.combo.weapon
	_current.mastery = player.combat.combo.mastery
	_current.relics = player.combat.relics
	CombatEvents.echo_record_changed.emit(true)


func _finish_recording() -> void:
	if not is_recording():
		return
	if _current.size() >= stats.min_record_ticks:
		recording = _current
	_current = null
	CombatEvents.echo_record_changed.emit(false)


func _summon() -> void:
	if not can_summon():
		return
	_set_energy(energy - get_call_cost())
	echo.movement.can_air_dodge = player.movement.can_air_dodge
	echo.movement.can_wall_cling = player.movement.can_wall_cling
	echo.movement.can_air_jump = player.movement.can_air_jump
	echo.movement.can_dive = player.movement.can_dive
	echo.movement.can_glide = player.movement.can_glide
	echo.can_shield = can_shield
	echo.shield_radius = stats.shield_radius
	echo.start(recording, player.global_position, player.movement.facing, stats)
	echo.combat.runner.damage_scale *= player.combat.runner.damage_scale
	CombatEvents.echo_appeared.emit(player.global_position)


func _is_able_to_act() -> bool:
	return player.combat.state != PlayerCombat.State.HURT \
		and player.combat.state != PlayerCombat.State.DEAD


## Поместится ли боец в точке, не застряв в стене или закрывшейся двери.
func _is_free(fighter: Fighter, point: Vector2) -> bool:
	var shape_node: CollisionShape2D = fighter.get_node("CollisionShape2D")
	var shape := RectangleShape2D.new()
	# Чуть меньше тела: касание пола и стен — не помеха.
	shape.size = (shape_node.shape as RectangleShape2D).size - Vector2(2.0, 2.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, point + shape_node.position)
	# Тонкие платформы не мешают: сквозь них можно пройти.
	query.collision_mask = fighter.collision_mask & ~(1 << MovementController.PLATFORM_LAYER - 1)
	return fighter.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _set_energy(value: float) -> void:
	value = clampf(value, 0.0, max_energy)
	if value != energy:
		energy = value
		energy_changed.emit(energy, max_energy)


func _on_echo_dissolved() -> void:
	var bell := player.combat.get_relic(RelicData.BELL)
	_cooldown_left = roundi(stats.cooldown_ticks * (bell.value if bell != null else 1.0))
	var letter := player.combat.get_relic(RelicData.LETTER)
	if letter != null:
		_set_energy(energy + letter.value)
	CombatEvents.echo_vanished.emit(echo.global_position)


func _on_player_hit(_hit: HitInfo, result: HitInfo.Result) -> void:
	if result == HitInfo.Result.HIT:
		_set_energy(energy + stats.energy_per_hit)
		_player_hit_at = _clock
		_check_sync()


func _on_echo_hit(_hit: HitInfo, result: HitInfo.Result) -> void:
	if result == HitInfo.Result.HIT:
		_echo_hit_at = _clock
		_check_sync()


func _check_sync() -> void:
	if absi(_player_hit_at - _echo_hit_at) > stats.sync_window_ticks:
		return
	player.concentration.add(stats.sync_concentration)
	_try_soul_break()
	# Одна пара ударов — одна награда.
	_player_hit_at = -1000
	_echo_hit_at = -2000


## Разлом души: Рэй и Эхо попали вместе — удар расходится волной.
func _try_soul_break() -> void:
	if not can_soul_break or _burst_cooldown > 0 or energy < stats.soul_break_cost:
		return
	_burst_cooldown = stats.soul_break_cooldown_ticks
	_set_energy(energy - stats.soul_break_cost)
	# Эхо может попасть, когда клинок Рэя уже вернулся: тогда волна идёт перед ним.
	var point := player.global_position + Vector2(player.movement.facing * 24.0, -20.0)
	if player.combat.runner.is_running():
		point = player.combat.runner.get_world_hitbox(player).get_center()
	SoulBurst.launch.call_deferred(burst_scene, player, point)
