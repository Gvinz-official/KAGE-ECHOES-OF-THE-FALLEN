class_name PlayerCombat
extends Node
## Боевые состояния Рэя и Эхо. Сами удары — AttackRunner, серии — ComboController,
## защита — GuardController. Здесь только решается, что сейчас можно делать.

signal parried
signal dodged_perfectly

enum State { FREE, ATTACK, GUARD, HURT, DEAD }

const HURT_TICKS := 16
const HURT_INVULNERABLE_TICKS := 55
const BLOCK_STUN_TICKS := 9
## Сколько тиков после парирования тяжёлый удар станет контратакой.
const COUNTER_TICKS := 32
## Сколько тиков после парирования ждёт «Треснувшая цуба».
const PARRY_BONUS_TICKS := 150
## При какой доле здоровья просыпается «Осколок маски».
const LOW_HEALTH := 0.35
const ASH_INVULNERABLE_TICKS := 90
const PARRY_CONCENTRATION := 25
## Неуязвимость после раны, которая не сбила удар: иначе враг ранил бы каждый тик.
const ARMORED_INVULNERABLE_TICKS := 30
const PARRY_HITSTOP := 9

@export var player: Fighter
@export var movement: MovementController
@export var runner: AttackRunner
@export var combo: ComboController
@export var guard: GuardController
@export var health: Health
@export var concentration: Concentration
@export var hurtbox: Hurtbox

var state: State = State.FREE

## Надетые реликвии. У Эхо — те, что были на Рэе во время записи.
var relics: Array[RelicData] = []
## «Пепел дома» уже спас Рэя и ждёт святилища.
var is_ash_spent: bool = false
## Правила боя двух игроков. В обычной игре null.
var duel: DuelRules
## Во сколько раз сильнее ранят бойца. Меняет Difficulty.
var hurt_scale: float = 1.0
## Сколько стрел осталось (лук).
var arrows: int = 0
var _parry_bonus_left: int = 0
var _is_cup_ready: bool = false
var _stun_left: int = 0
var _invulnerable_left: int = 0
var _dodge_link_left: int = 0
var _counter_left: int = 0
var _dodge_rewarded: bool = false
var _air_attack_used: bool = false


func _ready() -> void:
	hurtbox.handler = receive_hit
	runner.connected.connect(_on_attack_connected)
	movement.dodge_started.connect(func() -> void: _dodge_rewarded = false)


func reset() -> void:
	state = State.FREE
	runner.stop()
	combo.reset()
	guard.reset()
	_stun_left = 0
	_invulnerable_left = 0
	_dodge_link_left = 0
	_counter_left = 0
	_air_attack_used = false
	_parry_bonus_left = 0
	_is_cup_ready = false
	movement.fall_cap = 0.0
	if duel != null:
		duel.reset()
		fill_arrows()
	_update_movement_lock()


## Взять оружие. Начатый удар прерывается: его нет в новом наборе.
func equip(weapon: WeaponData, mastery: int) -> void:
	combo.mastery = mastery
	if combo.weapon == weapon:
		return
	combo.weapon = weapon
	fill_arrows()
	guard.parry_ticks = weapon.parry_ticks
	guard.block_damage = weapon.block_damage
	runner.close_range = weapon.close_range
	runner.close_scale = weapon.close_damage
	if state == State.ATTACK:
		_stop_attack()
	combo.reset()
	_dodge_link_left = 0
	_update_movement_lock()


func fill_arrows() -> void:
	arrows = combo.weapon.arrows if combo.weapon != null else 0


## null — такая реликвия не надета.
func get_relic(id: StringName) -> RelicData:
	for relic in relics:
		if relic.id == id:
			return relic
	return null


## Во сколько раз реликвии усиливают удар, который начинается сейчас.
func _take_relic_scale() -> float:
	var scale := 1.0
	var tsuba := get_relic(RelicData.TSUBA)
	if tsuba != null and _parry_bonus_left > 0:
		scale *= 1.0 + tsuba.value
	_parry_bonus_left = 0
	var feather := get_relic(RelicData.FEATHER)
	if feather != null and not player.is_on_floor():
		scale *= 1.0 + feather.value
	var mask := get_relic(RelicData.MASK)
	if mask != null and health.current <= health.maximum * LOW_HEALTH:
		scale *= 1.0 + mask.value
	return scale


## «Пустая чаша» лечит один раз за приём, сколько бы ударов в нём ни было.
func _drink_cup() -> void:
	var cup := get_relic(RelicData.CUP)
	if cup != null and _is_cup_ready:
		health.heal(roundi(cup.value))
	_is_cup_ready = false


## Сколько концентрации стоит удар с учётом владения.
func get_cost(attack: AttackData) -> int:
	var discount := WeaponData.MASTERY_DISCOUNT if combo.mastery >= 1 else 0
	return maxi(attack.concentration_cost - discount, 0)


func get_technique_cost() -> int:
	return get_cost(combo.weapon.get_attack(combo.weapon.technique))


func is_invulnerable() -> bool:
	return _invulnerable_left > 0


func grant_invulnerability(ticks: int) -> void:
	_invulnerable_left = maxi(_invulnerable_left, ticks)


func tick(frame: InputFrame) -> void:
	_update_timers()
	combo.tick(frame, state == State.ATTACK)
	guard.tick(frame)

	match state:
		State.ATTACK:
			_tick_attack(frame)
		State.GUARD:
			_tick_guard(frame)
		State.HURT:
			_stun_left -= 1
			if _stun_left <= 0:
				state = State.FREE
	if state == State.FREE and not _try_attack():
		if frame.is_held(InputFrame.Btn.BLOCK) and _can_guard():
			state = State.GUARD
	_update_movement_lock()
	movement.fall_cap = _get_fall_cap(frame)


func _update_timers() -> void:
	if duel != null:
		duel.tick(state == State.HURT)
	_invulnerable_left = maxi(_invulnerable_left - 1, 0)
	_counter_left = maxi(_counter_left - 1, 0)
	_parry_bonus_left = maxi(_parry_bonus_left - 1, 0)
	_dodge_link_left = maxi(_dodge_link_left - 1, 0)
	if movement.is_dodging():
		_dodge_link_left = combo.weapon.dodge_link_ticks
	if _is_steady():
		_air_attack_used = false


func _tick_attack(frame: InputFrame) -> void:
	if movement.is_swimming():
		runner.land()
	runner.tick(player)
	if state != State.ATTACK:
		return # удар парировали
	if not runner.is_running():
		state = State.FREE
		return
	# Лёгкий удар в воздухе не должен «приклеивать» к земле.
	if runner.attack.id == combo.weapon.air_light and player.is_on_floor():
		_stop_attack()
		return
	if runner.can_chain() and not runner.attack.follow_up.is_empty() and not movement.has_buffered_action(player):
		runner.start(combo.weapon.get_attack(runner.attack.follow_up), runner.facing)
		return
	if not runner.can_chain() or _try_attack():
		return
	if movement.has_buffered_action(player) or frame.is_held(InputFrame.Btn.BLOCK):
		_stop_attack()


func _tick_guard(frame: InputFrame) -> void:
	_stun_left = maxi(_stun_left - 1, 0)
	if _stun_left > 0:
		return
	if _try_attack():
		return
	if not frame.is_held(InputFrame.Btn.BLOCK) or not _can_guard():
		state = State.FREE


## На воде Рэй дерётся и защищается так же, как на земле.
func _is_steady() -> bool:
	return player.is_on_floor() or movement.is_swimming()


func _can_guard() -> bool:
	return _is_steady() and not movement.is_dodging() \
		and not movement.has_buffered_action(player)


func _stop_attack() -> void:
	runner.stop()
	state = State.FREE


func _try_attack() -> bool:
	if not combo.wants_attack():
		return false
	var attack := combo.weapon.get_attack(_pick_attack())
	if attack != null and attack.arrow_cost > arrows:
		attack = combo.weapon.get_attack(combo.weapon.no_arrows if _is_steady() else combo.weapon.air_heavy)
	if attack == null or not concentration.has(get_cost(attack)):
		return false
	if movement.is_dodging():
		movement.end_dodge(player)
	concentration.spend(get_cost(attack))
	arrows -= attack.arrow_cost
	movement.face_input()
	if movement.is_clinging() and attack.id in [combo.weapon.wall_light, combo.weapon.wall_heavy]:
		movement.facing = -movement.get_wall_side() # бить от стены
	combo.commit(attack)
	runner.relic_scale = _take_relic_scale()
	_is_cup_ready = attack.concentration_cost > 0
	runner.start(attack, movement.facing)
	state = State.ATTACK
	if duel != null:
		_invulnerable_left = 0 # нельзя бить, пока ты неуязвим
	_counter_left = 0
	_dodge_link_left = 0
	if not _is_steady() and attack.id != combo.weapon.wall_light:
		_air_attack_used = true
	return true


## Пустой id — сейчас бить нельзя, нажатие останется в памяти на несколько тиков.
func _pick_attack() -> StringName:
	var weapon := combo.weapon
	var heavy := combo.wants_heavy()
	if movement.is_clinging() and not weapon.wall_light.is_empty():
		return weapon.wall_heavy if heavy else weapon.wall_light
	if not _is_steady():
		if heavy:
			return weapon.air_heavy
		return &"" if _air_attack_used else weapon.air_light

	if heavy and _counter_left > 0:
		return weapon.parry_heavy
	if heavy and _dodge_link_left > 0:
		return weapon.dodge_heavy
	if movement.is_dodging():
		return &""
	if heavy and movement.input_y < 0:
		return weapon.launcher
	if heavy and movement.input_y > 0 \
			and concentration.has(get_technique_cost()):
		return weapon.technique
	var link := combo.get_link()
	if not link.is_empty():
		return link
	return weapon.ground_heavy if heavy else weapon.ground_light


## «Катушка змея»: держать прыжок, падая, — и ветер подхватит.
func _get_fall_cap(frame: InputFrame) -> float:
	if _can_glide(frame):
		return combo.weapon.glide_speed
	var reel := get_relic(RelicData.REEL)
	if reel != null and state == State.FREE and frame.is_held(InputFrame.Btn.JUMP) and player.velocity.y > 0.0 \
			and not _is_steady() and not movement.is_dodging():
		return reel.value
	return 0.0


func _can_glide(frame: InputFrame) -> bool:
	return combo.weapon.glide_speed > 0.0 and state == State.FREE and frame.is_held(InputFrame.Btn.BLOCK) \
		and not _is_steady() and not movement.is_dodging()


func _update_movement_lock() -> void:
	movement.locked = state != State.FREE
	movement.drive_speed = 0.0
	movement.gravity_scale = 1.0
	movement.hold_wall = state == State.ATTACK and not combo.weapon.wall_light.is_empty() \
		and runner.attack.id == combo.weapon.wall_light
	if state != State.ATTACK:
		return
	if runner.phase != AttackRunner.Phase.RECOVERY:
		movement.drive_speed = runner.facing * runner.attack.lunge_speed
	if runner.attack.id == combo.weapon.air_light:
		movement.gravity_scale = 0.4 # лёгкое зависание, чтобы успеть продолжить


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	if hit.attacker == player:
		player.freeze(hit.attack.hitstop)
	if duel != null and result == HitInfo.Result.PARRIED:
		_stagger(DuelRules.PARRIED_STUN)
	if result == HitInfo.Result.HIT:
		var gain := hit.attack.concentration_gain
		if not player.is_on_floor() and get_relic(RelicData.FEATHER) != null:
			gain *= 2
		concentration.add(gain)
		_drink_cup()
		if hit.attacker == player:
			arrows = mini(arrows + 1, combo.weapon.arrows)


func receive_hit(hit: HitInfo) -> HitInfo.Result:
	if state == State.DEAD or is_invulnerable():
		return HitInfo.Result.IGNORED
	if not player.is_physics_processing():
		return HitInfo.Result.IGNORED # идёт переход между комнатами
	if movement.is_dodge_invulnerable():
		if not _dodge_rewarded:
			_dodge_rewarded = true
			concentration.add(combo.weapon.dodge_concentration)
			dodged_perfectly.emit()
		return HitInfo.Result.IGNORED

	var from_front := (hit.attacker.global_position.x - player.global_position.x) * movement.facing >= 0.0
	var is_shot := not hit.attacker is Enemy and not hit.attacker is Fighter
	if state == State.GUARD and (from_front or (is_shot and combo.weapon.blocks_shots_around)):
		if guard.is_parrying():
			guard.parry_succeeded()
			concentration.add(PARRY_CONCENTRATION + (WeaponData.MASTERY_PARRY if combo.mastery >= 3 else 0))
			_counter_left = COUNTER_TICKS
			_parry_bonus_left = PARRY_BONUS_TICKS
			_stun_left = 0
			player.freeze(PARRY_HITSTOP)
			parried.emit()
			var grain := get_relic(RelicData.GRAIN)
			if grain != null:
				health.heal(roundi(grain.value))
			return HitInfo.Result.PARRIED
		_stun_left = BLOCK_STUN_TICKS
		player.velocity.x = hit.get_knockback().x * 0.6
		player.freeze(hit.attack.hitstop / 2)
		if duel != null and duel.wear_guard(hit):
			_stagger(DuelRules.GUARD_BREAK_STUN)
			CombatEvents.impact.emit(player.global_position + Vector2(0.0, -16.0), 4.0)
		_take_damage(roundi(hit.damage * guard.block_damage))
		return HitInfo.Result.BLOCKED

	if state == State.ATTACK and runner.attack.armored and runner.phase != AttackRunner.Phase.RECOVERY:
		_invulnerable_left = ARMORED_INVULNERABLE_TICKS
		player.freeze(hit.attack.hitstop / 2)
		_take_damage(hit.damage if duel == null else duel.take_damage(hit))
		return HitInfo.Result.HIT

	_stagger(HURT_TICKS)
	_invulnerable_left = HURT_INVULNERABLE_TICKS
	var damage := hit.damage
	if duel != null:
		damage = duel.take_damage(hit)
		_stun_left = DuelRules.STUN + hit.attack.hitstop
		_invulnerable_left = 0
		if duel.is_knockdown(hit):
			_stun_left = DuelRules.KNOCKDOWN_STUN
			_invulnerable_left = DuelRules.KNOCKDOWN_INVULNERABLE
			duel.end_string()
	player.velocity = hit.get_knockback() + Vector2(0.0, -90.0)
	player.freeze(hit.attack.hitstop)
	_take_damage(damage)
	return HitInfo.Result.HIT


## Сбить всё, что боец делал, и оглушить его.
func _stagger(ticks: int) -> void:
	runner.stop()
	combo.reset()
	if movement.is_dodging():
		movement.end_dodge(player)
	state = State.HURT
	_stun_left = ticks


## Цепи Тюремщика: боец схвачен и ничего не может, пока их не разобьют.
func bind(ticks: int) -> void:
	if state != State.DEAD:
		_stagger(ticks)


## Глубокая вода: боец сбит и теряет немного здоровья, но не тонет насмерть.
func drown(amount: int) -> void:
	if state == State.DEAD:
		return
	_stagger(HURT_TICKS)
	_invulnerable_left = HURT_INVULNERABLE_TICKS
	health.damage(mini(amount, health.current - 1))


func release() -> void:
	if state == State.HURT:
		state = State.FREE
		_stun_left = 0


func _take_damage(amount: int) -> void:
	if amount > 0:
		amount = maxi(roundi(amount * hurt_scale), 1)
	if amount >= health.current and not is_ash_spent and get_relic(RelicData.ASH) != null:
		is_ash_spent = true
		amount = health.current - 1
		_invulnerable_left = maxi(_invulnerable_left, ASH_INVULNERABLE_TICKS)
		CombatEvents.sound_requested.emit(&"ability", player.global_position)
		CombatEvents.impact.emit(player.global_position + Vector2(0.0, -16.0), 4.0)
	health.damage(amount)
	if health.current == 0:
		state = State.DEAD
		runner.stop()
