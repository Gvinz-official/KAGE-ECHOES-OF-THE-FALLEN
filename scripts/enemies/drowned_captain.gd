class_name DrownedCaptain
extends Boss
## Босс «Капитан Без Берега». Он обещал увезти всех, а увёз только себя.
##
## - якорь: широкий взмах, его перепрыгивают, отбивают или обходят рывком;
## - бросок якоря: далеко и прямо, удар виден по долгому замаху;
## - удар сверху: по палубе бегут две волны, а в прилив по бокам бьют столбы воды;
## - колокол: зовёт прилив. Тяжёлый удар во время замаха обрывает звон.
## Прилив: палуба под водой, бой идёт на поверхности, и море бьёт столбами.
## Фаза 2: взмах становится двойным, а паузы короче.
##
## Порядок ударов постоянный, случайности нет.
const HEAVY_POISE := 28
const BROKEN_TICKS := 100
const ROAR_TICKS := 100
const TIDE_TICKS := 560
const FURY_COOLDOWN := 26
const NEAR := 92.0
const FAR := 210.0
const WAVE_START := 62.0
const SPOUT_STEP := 62.0
const RIDE_DEPTH := 10.0 ## в прилив он стоит почти на самой воде

@export var swing: AttackData
@export var swing_back: AttackData
@export var slam: AttackData
@export var throw: AttackData
@export var bell: AttackData
@export var spout: AttackData
@export var wave_scene: PackedScene
@export var spout_scene: PackedScene

var _step: int = 0
var _sea: SeaWater


func _start_fight() -> void:
	_cooldown_left = 70
	for sea: SeaWater in get_tree().get_nodes_in_group(SeaWater.GROUP):
		if sea.mode == SeaWater.Mode.CALLED:
			_sea = sea
	CombatEvents.sound_requested.emit(&"ship_bell", global_position)


func is_ringing() -> bool:
	return state == State.ATTACK and runner.attack == bell and runner.phase == AttackRunner.Phase.STARTUP


## Вода подняла его над палубой.
func is_afloat() -> bool:
	return _sea != null and global_position.y > _sea.get_surface() + RIDE_DEPTH - 3.0


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var reach: AttackData = throw if distance > FAR else null
	var attack: AttackData = null
	if _sea != null and _sea.is_called():
		match _step % 3:
			0: attack = spout
			1: attack = swing if distance <= NEAR else reach
			2: attack = slam if distance <= NEAR else throw
	else:
		match _step % 4:
			0: attack = swing if distance <= NEAR else reach
			1: attack = throw
			2: attack = slam if distance <= NEAR * 1.6 else reach
			3: attack = bell
	if attack != null:
		_step += 1
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return swing_back if attack == swing and phase == 2 else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or runner.phase == before:
		return speed
	match runner.phase:
		AttackRunner.Phase.ACTIVE:
			if runner.attack == bell:
				_call_tide()
			elif runner.attack == spout:
				_raise_spouts(3 if phase == 1 else 5)
		AttackRunner.Phase.RECOVERY:
			if runner.attack == slam:
				_pound()
	return speed


func _call_tide() -> void:
	CombatEvents.sound_requested.emit(&"ship_bell", global_position)
	if _sea != null:
		_sea.call_tide(TIDE_TICKS)
		_step = 0


## Средний столб — под Рэем, остальные рядом: стоять на месте нельзя.
func _raise_spouts(count: int) -> void:
	for i in count:
		_add_spout(_player.global_position.x + (i - (count - 1) * 0.5) * SPOUT_STEP)


func _add_spout(x: float) -> void:
	var column := spout_scene.instantiate() as WaterSpout
	column.position = Vector2(x, _sea.get_surface() + RIDE_DEPTH if is_afloat() else global_position.y)
	add_sibling(column)


func _pound() -> void:
	CombatEvents.impact.emit(global_position + Vector2(0.0, -2.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	for direction: int in [-1, 1]:
		if is_afloat():
			_add_spout(global_position.x + direction * (WAVE_START + 30.0))
			continue
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


func _move(speed: float, delta: float) -> void:
	if not is_afloat():
		super(speed, delta)
		return
	velocity.x = move_toward(velocity.x, speed, FRICTION * delta)
	velocity.y = clampf((_sea.get_surface() + RIDE_DEPTH - global_position.y) * 8.0, -150.0, 150.0)
	move_and_slide()


func _can_walk(direction: int) -> bool:
	if is_afloat():
		return not test_move(global_transform, Vector2(direction * 4.0, 0.0))
	return super(direction)


func _can_recover() -> bool:
	return super() or is_afloat()


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var is_broken := is_ringing() and hit.attack.poise_damage >= HEAVY_POISE
	var result := super(hit)
	if state != State.DEAD and is_broken:
		_stagger(hit, BROKEN_TICKS)
		CombatEvents.sound_requested.emit(&"iron_crack", global_position)
		CombatEvents.impact.emit(global_position + Vector2(0.0, -40.0), 4.0)
	if state != State.DEAD and _is_second_phase_due():
		_roar(ROAR_TICKS)
		if _sea != null:
			_sea.call_tide(TIDE_TICKS + ROAR_TICKS)
			_step = 0
	return result
