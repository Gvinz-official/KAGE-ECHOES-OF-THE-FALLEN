class_name CrystalVein
extends Boss
## Босс «Жила»: сороконожка из кристаллов и цепей.
##
## - бросок головой: отойти, парировать или уклониться;
## - хвост по полу: перепрыгнуть;
## - нырок: уходит под пол и вылезает под Рэем, место выдаёт дрожащая земля;
## - кристаллы с потолка.
## Кузнец Дзин (SmithAlly) время от времени оглушает её молотом: это время бить.
## Фаза 2: быстрее, а от выхода из-под земли бегут волны.
##
## Порядок ударов постоянный, случайности нет.

const ROAR_TICKS := 80
const FURY_COOLDOWN := 28
const TAIL_DISTANCE := 96.0
const BITE_DISTANCE := 150.0
const DIG_SPEED := 190.0
const RISE_COOLDOWN := 24
const CRYSTAL_STEP := 70.0
const WAVE_START := 62.0
const HAMMER_TICKS := 130
const HAMMER_DAMAGE := 16

@export var bite: AttackData
@export var tail: AttackData
@export var dive: AttackData
@export var emerge: AttackData
@export var rain: AttackData
@export var wave_scene: PackedScene
@export var crystal_scene: PackedScene

var _step: int = 0


func _start_fight() -> void:
	_cooldown_left = 60


## Под полом её не достать.
func is_underground() -> bool:
	if state != State.ATTACK:
		return false
	return (runner.attack == dive and runner.phase != AttackRunner.Phase.STARTUP) \
		or (runner.attack == emerge and runner.phase == AttackRunner.Phase.STARTUP)


## x — насколько ушла под пол, y — раскрыта пасть, z — замах хвостом. Для рисования.
func get_pose() -> Vector3:
	if state == State.DEAD:
		return Vector3(clampf(1.0 - _stun_left / float(DEATH_TICKS), 0.0, 1.0), 0.6, 0.0)
	if state == State.STAGGER:
		return Vector3(0.12, 1.0 if is_roaring else 0.3, 0.0)
	if state != State.ATTACK:
		return Vector3.ZERO
	var part := runner.get_phase_progress()
	var is_startup := runner.phase == AttackRunner.Phase.STARTUP
	match runner.attack:
		dive:
			return Vector3(part if is_startup else 1.0, 0.0, 0.0)
		emerge:
			return Vector3(1.0 if is_startup else 1.0 - part if runner.phase == AttackRunner.Phase.ACTIVE else 0.0, 1.0, 0.0)
		tail:
			return Vector3(0.1, 0.0, part if is_startup else 1.0)
	return Vector3(0.0, part if is_startup else 1.0 - part, 0.0)


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var turn := _step % 5
	var attack: AttackData = null
	if turn == 2 or distance > BITE_DISTANCE * 2.0:
		attack = dive
	elif turn == 4:
		attack = rain
	elif turn == 1 and distance <= TAIL_DISTANCE:
		attack = tail
	elif distance <= BITE_DISTANCE:
		attack = bite
	if attack != null:
		_step += 1
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return emerge if attack == dive else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var attack := runner.attack
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	if attack == dive and runner.attack == emerge:
		CombatEvents.sound_requested.emit(&"rumble", global_position)
	var has_begun := runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP
	if runner.attack == dive:
		if has_begun:
			CombatEvents.sound_requested.emit(&"rumble", global_position)
		return 0.0
	if runner.attack == emerge and has_begun:
		facing = 1 if _player.global_position.x > global_position.x else -1
		CombatEvents.impact.emit(global_position + Vector2(0.0, -4.0), 6.0)
		CombatEvents.sound_requested.emit(&"boss_slam", global_position)
		if phase == 2:
			_spawn_waves()
	elif runner.attack == rain and has_begun:
		CombatEvents.sound_requested.emit(&"boss_roar", global_position)
		CombatEvents.impact.emit(global_position + Vector2(0.0, -40.0), 4.0)
		var count := 3 if phase == 1 else 5
		for i in count:
			FallingCrystal.drop_from_ceiling(crystal_scene, self,
				_player.global_position.x + (i - (count - 1) * 0.5) * CRYSTAL_STEP)
	return speed


## Под полом она ползёт к Рэю, но место выхода выбирает заранее: от него можно уйти.
func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == dive and runner.phase == AttackRunner.Phase.ACTIVE:
		var to_player := _player.global_position.x - global_position.x
		var step := clampf(to_player, -DIG_SPEED * delta, DIG_SPEED * delta)
		velocity.x = 0.0
		if not test_move(global_transform, Vector2(step, -1.0)):
			global_position.x += step
	super(speed, delta)


func _spawn_waves() -> void:
	for direction: int in [-1, 1]:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


## Молот Дзина. false — сейчас её не оглушить.
func can_be_hammered() -> bool:
	return is_awake and state != State.DEAD and not is_steady() and not is_underground() and not is_roaring


func take_hammer() -> void:
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = HAMMER_TICKS
	velocity.x = 0.0
	flash_left = 6
	health.damage(mini(HAMMER_DAMAGE, health.current - 1))
	CombatEvents.impact.emit(global_position + Vector2(0.0, -30.0), 6.0)
	CombatEvents.sound_requested.emit(&"iron_crack", global_position)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD or is_underground():
		return HitInfo.Result.IGNORED
	var result := super(hit)
	_flinch_left = 0 # слишком большая, чтобы вздрагивать
	if state != State.DEAD and _is_second_phase_due():
		_step = 2 # вторая фаза начинается с нырка
		_roar(ROAR_TICKS)
	return result


func _tick_stun() -> void:
	super()
	if state != State.STAGGER:
		_cooldown_left = maxi(_cooldown_left, RISE_COOLDOWN)
