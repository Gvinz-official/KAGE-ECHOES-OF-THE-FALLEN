class_name Enemy
extends CharacterBody2D
## Обычный враг: патруль -> погоня -> атака с явным замахом.
## Лёгкие удары его не прерывают, пока цела стойка; тяжёлые ломают её.
##
## Особые враги наследуют этот класс и меняют только отдельные решения:
## _select_target, _choose_attack, _get_follow_up, _face, _attack_finished,
## _move и _can_recover (летающие).

signal defeated

enum State { PATROL, CHASE, ATTACK, STAGGER, DEAD }

const GRAVITY := 1100.0
const FRICTION := 700.0
const FLINCH_TICKS := 9
const DEATH_TICKS := 45
const PREY_TICKS := 150
## Рана от когтей: раз в столько тиков уходит единица здоровья. Не убивает.
const BLEED_STEP := 18
const BLEED_MAX := 30
const SOLID_MASK := 3 ## world + platforms

@export var data: EnemyData
@export_enum("Влево:-1", "Вправо:1") var facing: int = -1

var state: State = State.PATROL
var flash_left: int = 0 ## тики белой вспышки после попадания

var bleed_left: int = 0 ## сколько здоровья ещё вытечет

var _bleed_tick: int = 0
var _freeze_left: int = 0
var _stun_left: int = 0
var _flinch_left: int = 0
var _cooldown_left: int = 0
var _poise_damage: int = 0
var _since_hit: int = 0
var _player: Player
## В главах на двоих игроков двое: враг выбирает ближнего живого.
var _players: Array[Player] = []
var _prey_left: int = 0
var _target: Fighter

@onready var runner: AttackRunner = $AttackRunner
@onready var health: Health = $Health
@onready var hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	health.maximum = data.max_health
	health.restore()
	hurtbox.handler = _receive_hit
	runner.connected.connect(_on_attack_connected)
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_players.assign(get_tree().get_nodes_in_group(&"player"))
	_target = _player


func is_frozen() -> bool:
	return _freeze_left > 0


func _physics_process(delta: float) -> void:
	flash_left = maxi(flash_left - 1, 0)
	if _freeze_left > 0:
		_freeze_left -= 1
		return
	_update_timers()
	if _players.size() > 1:
		_choose_prey()
	_target = _select_target()

	var speed := 0.0
	match state:
		State.PATROL:
			speed = _tick_patrol()
		State.CHASE:
			speed = _tick_chase()
		State.ATTACK:
			speed = _tick_attack()
		State.STAGGER, State.DEAD:
			_tick_stun()

	if _flinch_left > 0 and state != State.ATTACK:
		speed = 0.0
	_move(speed, delta)


func _update_timers() -> void:
	_cooldown_left = maxi(_cooldown_left - 1, 0)
	_flinch_left = maxi(_flinch_left - 1, 0)
	_since_hit += 1
	_bleed()
	if _since_hit >= data.poise_recovery_ticks:
		_poise_damage = 0
		if data.immortal and health.current < health.maximum:
			health.restore()


func _bleed() -> void:
	if bleed_left == 0 or state == State.DEAD:
		return
	_bleed_tick += 1
	if _bleed_tick < BLEED_STEP:
		return
	_bleed_tick = 0
	bleed_left -= 1
	if health.current > 1:
		health.damage(1)


func _tick_patrol() -> float:
	if data.attack != null and _sees_target():
		state = State.CHASE
		return 0.0
	if data.patrol_speed <= 0.0:
		return 0.0
	if is_on_floor() and not _can_walk(facing):
		facing = -facing
	return facing * data.patrol_speed


func _tick_chase() -> float:
	var to_target := _target.global_position - global_position
	if _target.health.current == 0 or absf(to_target.x) > data.lose_distance \
			or absf(to_target.y) > data.sight.y * 2.0:
		state = State.PATROL
		return 0.0
	if _flinch_left == 0 and absf(to_target.x) > 4.0:
		_face(1 if to_target.x > 0.0 else -1)
	if _cooldown_left == 0 and _flinch_left == 0 and absf(to_target.y) < 40.0:
		var attack := _choose_attack(to_target)
		if attack != null:
			state = State.ATTACK
			runner.start(attack, facing)
			return 0.0
	if absf(to_target.x) <= data.attack_range:
		return 0.0
	return facing * data.chase_speed if _can_walk(facing) else 0.0


func _tick_attack() -> float:
	runner.tick(self)
	if state != State.ATTACK:
		return 0.0 # удар парировали
	if not runner.is_running():
		_cooldown_left = data.attack_cooldown_ticks
		state = State.CHASE
		_attack_finished()
		return 0.0
	if runner.can_chain():
		var next := _get_follow_up(runner.attack)
		if next != null:
			runner.start(next, facing)
			return 0.0
	if runner.phase == AttackRunner.Phase.ACTIVE and _can_walk(facing):
		return facing * runner.attack.lunge_speed
	return 0.0


# --- Решения, которые меняют наследники -------------------------------------

## За кем охотиться. Обычные враги Эхо не замечают.
func _select_target() -> Fighter:
	return _player


## Каким ударом атаковать сейчас. null — ещё рано.
func _choose_attack(to_target: Vector2) -> AttackData:
	return data.attack if absf(to_target.x) <= data.attack_range else null


## Удар, который продолжает серию. null — серия закончена.
func _get_follow_up(attack: AttackData) -> AttackData:
	return data.follow_up if attack == data.attack else null


func _face(direction: int) -> void:
	facing = direction


func _attack_finished() -> void:
	pass


func _move(speed: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, speed, FRICTION * delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 420.0)
	move_and_slide()


## Насколько удар расшатывает стойку.
func _get_poise_damage(hit: HitInfo) -> int:
	return hit.attack.poise_damage


## Можно ли прийти в себя после оглушения.
func _can_recover() -> bool:
	return is_on_floor()

# ----------------------------------------------------------------------------

func _tick_stun() -> void:
	_stun_left -= 1
	if _stun_left > 0:
		return
	if state == State.DEAD:
		queue_free()
	elif _can_recover():
		state = State.CHASE if data.attack != null else State.PATROL


func _sees_target() -> bool:
	if _target == null or _target.health.current == 0:
		return false
	var distance := (_target.global_position - global_position).abs()
	if distance.x > data.sight.x or distance.y > data.sight.y:
		return false
	# Стены закрывают обзор.
	var eyes := Vector2(0.0, -24.0)
	var ray := PhysicsRayQueryParameters2D.create(
		global_position + eyes, _target.global_position + eyes, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


## Впереди нет стены и есть пол.
func _can_walk(direction: int) -> bool:
	if test_move(global_transform, Vector2(direction * 4.0, -1.0)):
		return false
	var edge := global_position + Vector2(direction * 12.0, -4.0)
	var ray := PhysicsRayQueryParameters2D.create(edge, edge + Vector2(0.0, 12.0), SOLID_MASK)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if state == State.DEAD:
		return HitInfo.Result.IGNORED
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
	flash_left = hit.attack.hitstop + 3
	_since_hit = 0
	_poise_damage += _get_poise_damage(hit)
	var amount := hit.damage
	if data.immortal:
		amount = mini(amount, health.current - 1)
	health.damage(amount)
	if hit.attack.bleed > 0:
		bleed_left = mini(bleed_left + hit.attack.bleed, BLEED_MAX)

	if health.current == 0:
		_die(hit)
	elif _poise_damage >= data.poise:
		_stagger(hit, data.stagger_ticks)
	elif state != State.ATTACK:
		_flinch_left = FLINCH_TICKS
		velocity.x = hit.get_knockback().x * data.knockback_scale
		if state == State.PATROL and data.attack != null:
			facing = -hit.facing
			state = State.CHASE
	return HitInfo.Result.HIT


func _die(hit: HitInfo) -> void:
	_stagger(hit, DEATH_TICKS)
	state = State.DEAD
	defeated.emit()


## Цель меняется не чаще, чем раз в PREY_TICKS, и не посреди удара:
## враг, который мечется между двумя, никого бы не ударил.
func _choose_prey() -> void:
	_prey_left = maxi(_prey_left - 1, 0)
	var is_lost := _player.health.current == 0
	if (_prey_left > 0 or state == State.ATTACK) and not is_lost:
		return
	var best: Player = null
	for player in _players:
		if player.health.current > 0 and (best == null or _get_prey_distance(player) < _get_prey_distance(best)):
			best = player
	if best != null and best != _player:
		_player = best
		_prey_left = PREY_TICKS


func _get_prey_distance(player: Player) -> float:
	return global_position.distance_to(player.global_position)


## Побеждённый обычно исчезает из комнаты. Кто ещё нужен сцене после боя,
## остаётся: возвращает true и больше не дерётся.
func linger(_state: WorldState) -> bool:
	return false


## Может ли друг Рэя сейчас помочь против этого врага.
func can_be_helped_with() -> bool:
	return state != State.DEAD and health.current > 1


## Удар друга (FriendAlly): открывает врага, но последний удар оставляет Рэю.
func take_help(damage: int, ticks: int) -> void:
	health.damage(mini(damage, health.current - 1))
	flash_left = 6
	if ticks <= 0 or state == State.STAGGER:
		return
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = ticks
	velocity = Vector2.ZERO


func _stagger(hit: HitInfo, ticks: int) -> void:
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = ticks
	velocity = hit.get_knockback() * data.knockback_scale


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
	if result == HitInfo.Result.PARRIED:
		runner.stop()
		state = State.STAGGER
		_poise_damage = 0
		_stun_left = data.parried_ticks
		velocity.x = -facing * 90.0
