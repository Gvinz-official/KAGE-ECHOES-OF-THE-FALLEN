class_name HarvestMother
extends Boss
## Босс «Мать урожая»: пугало ростом с дом, сшитое из одежды тех, кого забрали.
## В ней прячутся жители полей. Каждая шестая часть здоровья отпускает одного.
##
## - взмах рукавом: широкий и низкий, его перепрыгивают или отбивают;
## - прыжок: от удара о землю бегут две волны;
## - вороны: летят из соломы, их можно срубить;
## - объятие: тянет Рэя к себе. Тяжёлый удар во время замаха разрывает его.
## Фаза 2: после взмаха идёт обратный, паузы короче.
##
## Порядок ударов постоянный, случайности нет.
signal villager_freed(index: int)

const HEAVY_POISE := 28
const TORN_TICKS := 100
const ROAR_TICKS := 100
const FURY_COOLDOWN := 24
const VILLAGERS := 6
const NEAR := 96.0
const FAR := 190.0
const PULL := 96.0
const PULL_REACH := 230.0
const WAVE_START := 62.0
const CROW_STEP := 54.0
const SLEEVE := Vector2(46.0, -78.0)

@export var sweep: AttackData
@export var sweep_back: AttackData
@export var leap: AttackData
@export var throw: AttackData
@export var embrace: AttackData
@export var wave_scene: PackedScene
@export var crow_scene: PackedScene

var freed: int = 0
var _step: int = 0
var _leap_speed: float = 0.0


func _start_fight() -> void:
	_cooldown_left = 70
	CombatEvents.sound_requested.emit(&"lullaby", global_position)


func is_embracing() -> bool:
	return state == State.ATTACK and runner.attack == embrace and runner.phase == AttackRunner.Phase.STARTUP


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	var attack: AttackData = null
	match _step % 4:
		0: attack = sweep if distance <= NEAR else leap if distance > FAR else null
		1: attack = throw
		2: attack = leap
		3: attack = embrace if distance <= PULL_REACH else leap
	if attack != null:
		_step += 1
		_leap_speed = clampf(distance * 1.35, 60.0, 330.0)
	return attack


func _get_follow_up(attack: AttackData) -> AttackData:
	return sweep_back if attack == sweep and phase == 2 else null


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left = FURY_COOLDOWN


func _tick_attack() -> float:
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running():
		return speed
	var attack := runner.attack
	if is_embracing():
		_pull()
	if attack == throw and runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		_throw_crows()
	elif attack == leap:
		if runner.phase == AttackRunner.Phase.RECOVERY and before == AttackRunner.Phase.ACTIVE:
			_pound()
		return facing * _leap_speed if runner.phase == AttackRunner.Phase.ACTIVE else 0.0
	return speed


## Объятие тянет и Рэя, и Эхо. В рывке и в блоке ему не поддаются.
func _pull() -> void:
	for player in _players:
		_pull_fighter(player)
		if player.echo.echo.is_present():
			_pull_fighter(player.echo.echo)


func _pull_fighter(fighter: Fighter) -> void:
	var offset := global_position.x - fighter.global_position.x
	if absf(offset) < PULL_REACH and absf(offset) > 20.0 and offset * facing < 0.0:
		fighter.movement.drift = signf(offset) * PULL


func _throw_crows() -> void:
	var from := global_position + Vector2(SLEEVE.x * facing, SLEEVE.y)
	var count := 3 if phase == 1 else 5
	for i in count:
		var shift := (i - (count - 1) * 0.5) * CROW_STEP
		VoiceOrb.launch(crow_scene, self, from + Vector2(0.0, i * 9.0 - 14.0),
			_player.global_position + Vector2(shift, -18.0))


func _pound() -> void:
	CombatEvents.impact.emit(global_position + Vector2(0.0, -2.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	for direction: int in [-1, 1]:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


func _move(speed: float, delta: float) -> void:
	if state == State.ATTACK and runner.attack == leap and runner.phase == AttackRunner.Phase.ACTIVE:
		velocity.x = speed
	super(speed, delta)


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var is_torn := is_embracing() and hit.attack.poise_damage >= HEAVY_POISE
	var result := super(hit)
	if state != State.DEAD and is_torn:
		_stagger(hit, TORN_TICKS)
		CombatEvents.sound_requested.emit(&"straw", global_position)
		CombatEvents.impact.emit(global_position + Vector2(0.0, -60.0), 4.0)
	_free_villagers()
	if state != State.DEAD and _is_second_phase_due():
		_roar(ROAR_TICKS)
		CombatEvents.sound_requested.emit(&"lullaby", global_position)
	return result


func _free_villagers() -> void:
	var due := VILLAGERS - ceili(float(health.current) * VILLAGERS / health.maximum)
	while freed < due:
		villager_freed.emit(freed)
		freed += 1
