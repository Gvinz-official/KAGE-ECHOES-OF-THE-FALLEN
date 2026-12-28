class_name IronMonk
extends Boss
## Босс «Железный монах».
##
## Железная кожа пропускает треть урона. Её раскалывают тяжёлые удары
## и парирования: монах падает и какое-то время уязвим по-настоящему.
## Потом он ударяет в колокол, чтобы выковать кожу заново. Замах у этого удара
## долгий: тяжёлый удар в это время срывает ковку.
## Фаза 2 (половина здоровья): кожа снова цела, прыжки и кристаллы с потолка.
##
## Порядок ударов постоянный, случайности нет.

const IRON := 130 ## сколько урона стойке держит кожа
const PARRY_CRACK := 38
const IRON_DAMAGE := 0.35
const CRACK_TICKS := 130
## Сколько тиков после падения монах дерётся с расколотой кожей.
const CRACKED_TICKS := 300
const REFORGE_BREAK := 28 ## такой удар по стойке срывает ковку
const REFORGE_STUN := 90
const ROAR_TICKS := 90
const LEAP_DISTANCE := 120.0
const SLAM_DISTANCE := 90.0
const FURY_COOLDOWN := 34
## Волна рождается за пределами самого удара, чтобы не бить дважды подряд.
const WAVE_START := 62.0
## Передышка после того, как монах поднялся.
const RISE_COOLDOWN := 30
const CRYSTAL_HEIGHT := 210.0
const CRYSTAL_STEP := 74.0

@export var swing: AttackData
@export var swing_back: AttackData
@export var slam: AttackData
@export var leap: AttackData
@export var toll: AttackData
@export var reforge: AttackData
@export var wave_scene: PackedScene
@export var crystal_scene: PackedScene

var iron: int = IRON
var is_cracked: bool = false
var is_fallen: bool = false

var _cracked_left: int = 0
var _step: int = 0
var _leap_speed: float = 0.0


func _start_fight() -> void:
	_cooldown_left = 70


func is_reforging() -> bool:
	return state == State.ATTACK and runner.attack == reforge and runner.phase == AttackRunner.Phase.STARTUP


func _update_timers() -> void:
	super()
	if state != State.STAGGER:
		_cracked_left = maxi(_cracked_left - 1, 0)


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if is_cracked and _cracked_left == 0:
		return reforge
	if phase == 2 and _step % 4 == 3:
		_step += 1
		return toll
	if distance > LEAP_DISTANCE and (phase == 2 or _step % 2 == 1):
		_step += 1
		_leap_speed = clampf(distance * 1.45, 120.0, 330.0)
		return leap
	if distance <= SLAM_DISTANCE and _step % 3 == 2:
		_step += 1
		return slam
	if distance > data.attack_range:
		return null
	_step += 1
	return swing


func _get_follow_up(attack: AttackData) -> AttackData:
	return swing_back if attack == swing else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	var attack := runner.attack
	var has_begun := runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP
	var has_landed := runner.phase == AttackRunner.Phase.RECOVERY and before == AttackRunner.Phase.ACTIVE
	if attack == leap:
		if has_landed:
			_shake(0.0)
			_spawn_waves([-1, 1])
		# В полёте пол под ногами не нужен, поэтому скорость задаётся здесь.
		return facing * _leap_speed if runner.phase == AttackRunner.Phase.ACTIVE else 0.0
	if has_begun and attack == slam:
		_shake(44.0)
	elif has_landed and attack == slam: # отбитый удар волны не рождает
		_spawn_waves([facing] if phase == 1 else [-1, 1])
	elif has_begun and attack == toll:
		CombatEvents.sound_requested.emit(&"toll", global_position)
		_shake(0.0)
		for i in 3:
			_drop_crystal(_player.global_position.x + (i - 1) * CRYSTAL_STEP)
	elif has_begun and attack == reforge:
		CombatEvents.sound_requested.emit(&"toll", global_position)
		_shake(0.0)
		_restore_iron()
	return speed


## Прыжок летит по прямой, даже если впереди обрыв или Рэй.
func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == leap and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity.x = speed
	super(speed, delta)


func _shake(ahead: float) -> void:
	CombatEvents.impact.emit(global_position + Vector2(facing * ahead, -2.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)


func _spawn_waves(directions: Array) -> void:
	for direction: int in directions:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


## Кристалл появляется под потолком, а если потолок низкий — сразу под ним.
func _drop_crystal(x: float) -> void:
	var from := Vector2(x, global_position.y - 40.0)
	var ray := PhysicsRayQueryParameters2D.create(from, from - Vector2(0.0, CRYSTAL_HEIGHT), 1)
	ray.hit_from_inside = true
	var found := get_world_2d().direct_space_state.intersect_ray(ray)
	var y := from.y - CRYSTAL_HEIGHT
	if not found.is_empty():
		y = (found.position as Vector2).y + 40.0
		if y > from.y - 60.0:
			return # точка в стене
	FallingCrystal.drop(crystal_scene, self, Vector2(x, y))


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var result := HitInfo.Result.BLOCKED
	if is_cracked:
		result = _hit_flesh(hit)
	else:
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop / 2)
		flash_left = 2
		health.damage(mini(maxi(roundi(hit.damage * IRON_DAMAGE), 1), health.current - 1))
		_wear_iron(hit.attack.poise_damage)
	_flinch_left = 0 # слишком тяжёл, чтобы вздрагивать
	if state != State.DEAD and _is_second_phase_due():
		_restore_iron()
		is_fallen = false
		_step = 3 # вторая фаза начинается с колокола
		_roar(ROAR_TICKS)
	return result


## Кожа расколота: урон проходит целиком.
func _hit_flesh(hit: HitInfo) -> HitInfo.Result:
	var was_reforging := is_reforging()
	var was_fallen := is_fallen
	var stun := _stun_left
	var result := super._receive_hit(hit)
	if state == State.DEAD:
		return result
	if was_fallen: # удары не должны поднимать его раньше срока
		state = State.STAGGER
		_stun_left = stun
	elif was_reforging and hit.attack.poise_damage >= REFORGE_BREAK:
		CombatEvents.sound_requested.emit(&"iron_crack", global_position)
		_stagger(hit, REFORGE_STUN)
		_cracked_left = CRACKED_TICKS
	return result


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	super(hit, result)
	if result == HitInfo.Result.PARRIED and not is_cracked:
		_wear_iron(PARRY_CRACK)


func _wear_iron(amount: int) -> void:
	iron -= amount
	if iron > 0:
		return
	is_cracked = true
	is_fallen = true
	_cracked_left = CRACKED_TICKS
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = CRACK_TICKS
	velocity.x = -facing * 60.0
	CombatEvents.sound_requested.emit(&"iron_crack", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -34.0), 7.0)


func _restore_iron() -> void:
	iron = IRON
	is_cracked = false


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		is_fallen = false
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
