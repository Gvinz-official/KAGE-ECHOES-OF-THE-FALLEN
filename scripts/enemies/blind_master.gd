class_name BlindMaster
extends Boss
## Босс «Слепой мастер». Он не видит и бьёт туда, где слышал звук.
##
## Громкость: удар клинка > рывок и приземление > бег. Стоящего и закрытого
## блоком он не слышит. Самый громкий звук побеждает, поэтому Эхо уводит его:
## разрубив пустоту на месте Эхо, мастер теряется и открыт.
## Долгая тишина не спасает: он бьёт в землю и находит Рэя по отзвуку.
##
## Случайности нет и кнопки он не читает — только то, что произошло на арене.

const LOUD_STRIKE := 3
const LOUD_MOVE := 2
const LOUD_STEP := 1
const STEP_SPEED := 40.0
## Сколько тиков громкий звук заглушает тихие.
const MEMORY_TICKS := 24
const SILENCE_TICKS := 110
const LOST_TICKS := 105
const ROAR_TICKS := 70
const CUT_DISTANCE := 56.0
const IAI_DISTANCE := 84.0
const IAI_COOLDOWN := 170
## После стольких попаданий подряд он отскакивает.
const PATIENCE := 4
const HOP_TICKS := 18
const HOP_SPEED := 210.0
const VOICE_SPREAD := 34.0

@export var cut: AttackData
@export var cut_back: AttackData
@export var iai: AttackData
## Отзвук: бьёт ножнами в землю и слушает.
@export var tap: AttackData
@export_group("Фаза 2")
@export var iai_return: AttackData
@export var voices: AttackData
@export var orb_scene: PackedScene

## Где и когда мастер услышал последний звук.
var heard: Vector2
var heard_echo: bool = false
var silence: int = 0

var _loudness: int = 0
var _airborne: Dictionary[Fighter, bool] = {}
var _iai_cooldown: int = 0
var _hop_left: int = 0
var _hits_taken: int = 0
var _step: int = 0
var _aimed_at_echo: bool = false
var _landed_hit: bool = false


func _ready() -> void:
	super()
	runner.connected.connect(func(_hit: HitInfo, _result: HitInfo.Result) -> void: _landed_hit = true)


func is_lost() -> bool:
	return state == State.STAGGER and _aimed_at_echo and not is_roaring


func _start_fight() -> void:
	_cooldown_left = 50
	_iai_cooldown = 60
	_hear(_player, LOUD_STRIKE)


func _update_timers() -> void:
	super()
	_iai_cooldown = maxi(_iai_cooldown - 1, 0)
	silence += 1
	if is_awake:
		_listen()


# --- Слух -------------------------------------------------------------------

func _listen() -> void:
	var loudest: Fighter = null
	var loudness := 0
	for fighter: Fighter in [_player, _player.echo.echo]:
		var noise := _get_noise(fighter)
		# При равной громкости слышнее Эхо: в нём звенит чужая сталь.
		if noise > 0 and noise >= loudness:
			loudest = fighter
			loudness = noise
	if loudest != null and (loudness >= _loudness or silence > MEMORY_TICKS):
		_hear(loudest, loudness)


func _hear(fighter: Fighter, loudness: int) -> void:
	heard = fighter.global_position
	heard_echo = fighter is Echo
	_loudness = loudness
	silence = 0


func _get_noise(fighter: Fighter) -> int:
	if fighter is Echo and not (fighter as Echo).is_present():
		_airborne[fighter] = false
		return 0
	var on_floor := fighter.is_on_floor()
	var landed: bool = on_floor and _airborne.get(fighter, false)
	_airborne[fighter] = not on_floor
	if fighter.health.current == 0:
		return 0
	if fighter.combat.state == PlayerCombat.State.ATTACK \
			and fighter.combat.runner.phase == AttackRunner.Phase.ACTIVE:
		return LOUD_STRIKE
	if landed or fighter.movement.is_dodging():
		return LOUD_MOVE
	if on_floor and absf(fighter.velocity.x) > STEP_SPEED:
		return LOUD_STEP
	return 0


# --- Решения ----------------------------------------------------------------

func _tick_chase() -> float:
	if _player.health.current == 0:
		return 0.0
	if _hop_left > 0:
		_hop_left -= 1
		return -facing * HOP_SPEED if _can_walk(-facing) else 0.0
	var offset := heard.x - global_position.x
	if absf(offset) > 4.0 and _flinch_left == 0:
		_face(1 if offset > 0.0 else -1)
	if _cooldown_left == 0 and _flinch_left == 0:
		var attack := _choose_attack(Vector2(offset, 0.0))
		if attack != null:
			_begin(attack)
			return 0.0
	if absf(offset) <= CUT_DISTANCE - 14.0:
		return 0.0
	return facing * data.chase_speed if _can_walk(facing) else 0.0


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if phase == 2 and _step % 3 == 2:
		_step += 1
		return voices
	if silence >= SILENCE_TICKS:
		return tap
	if distance > IAI_DISTANCE and _iai_cooldown == 0:
		_iai_cooldown = IAI_COOLDOWN
		_step += 1
		return iai
	# Старый звук рядом — там уже может никого не быть, но он проверит клинком.
	if distance <= CUT_DISTANCE and silence < SILENCE_TICKS / 2:
		_step += 1
		return cut
	return null


func _begin(attack: AttackData) -> void:
	state = State.ATTACK
	_aimed_at_echo = heard_echo and attack != tap
	_landed_hit = false
	runner.start(attack, facing)


func _get_follow_up(attack: AttackData) -> AttackData:
	match attack:
		cut:
			_aimed_at_echo = heard_echo # за время удара мог зазвучать кто-то другой
			return cut_back
		tap:
			# Отзвук выдал Рэя: мастер бьёт туда, где тот стоит.
			_hear(_player, LOUD_STRIKE)
			_face(1 if heard.x > global_position.x else -1)
			_aimed_at_echo = false
			_landed_hit = false
			_iai_cooldown = IAI_COOLDOWN
			return iai
		iai:
			if phase == 2 and not _landed_hit:
				_face(1 if heard.x > global_position.x else -1)
				return iai_return
	return null


func _tick_attack() -> float:
	var before := runner.phase
	super()
	if state != State.ATTACK or not runner.is_running():
		return 0.0
	var is_active := runner.phase == AttackRunner.Phase.ACTIVE
	if is_active and before == AttackRunner.Phase.STARTUP:
		if runner.attack == tap:
			CombatEvents.sound_requested.emit(&"master_tap", global_position)
		elif runner.attack == voices:
			_cast_voices()
	if is_active and _can_walk(facing):
		velocity.x = facing * runner.attack.lunge_speed
		return velocity.x
	if before == AttackRunner.Phase.ACTIVE: # выпад заканчивается резко, а не скольжением
		velocity.x *= 0.35
	return 0.0


func _cast_voices() -> void:
	var from := global_position + Vector2(facing * 12.0, -40.0)
	for i in 3:
		VoiceOrb.launch(orb_scene, self, from, heard + Vector2(0.0, -18.0 - (i - 1) * VOICE_SPREAD))


func _attack_finished() -> void:
	if phase == 2:
		_cooldown_left /= 2
	if _aimed_at_echo and not _landed_hit:
		# Клинок прошёл сквозь пустоту: главное окно для атаки.
		state = State.STAGGER
		_poise_damage = 0
		_stun_left = LOST_TICKS


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	var result := super(hit)
	if _is_second_phase_due():
		_aimed_at_echo = false
		_step = 2 # вторая фаза начинается с голосов
		_roar(ROAR_TICKS)
		return result
	if state != State.CHASE:
		_hits_taken = 0
		return result
	_hits_taken += 1
	if _hits_taken >= PATIENCE:
		_hits_taken = 0
		_flinch_left = 0
		_hop_left = HOP_TICKS
		_iai_cooldown = 0
		velocity.x = -facing * HOP_SPEED
	return result
