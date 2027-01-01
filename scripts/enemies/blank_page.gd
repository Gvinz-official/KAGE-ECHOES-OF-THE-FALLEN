class_name BlankPage
extends Boss
## Босс «Чистый лист»: у него стёрли всё, поэтому он носит чужие лица — тех, кого Рэй вернул.
##
## - лицо Дзина: молот сверху, от удара бежит волна;
## - лицо О-Рин: отходит и бросает фонари;
## - лицо музыканта: посылает кольца звука, их можно разрубить или отбить;
## - лицо Юкари: быстрая пара ударов. Оно приходит во второй фазе
##   или сразу, если Дзина Рэй когда-то не спас.
## Меняя лицо, он пуст и открыт. Каждую вторую смену играет в «Три лица» (FaceTrick).
## Порядок лиц и ударов постоянный, случайности нет.

enum Form { BLANK, SMITH, ORIN, BARD, YUKARI }

const FORM_TICKS := 400
const SWAP_TICKS := 84
const TRICK_EVERY := 2
const OPEN_TICKS := 190
const OPEN_SCALE := 1.3
const ROAR_TICKS := 90
const WAVE_START := 62.0
const KEEP_DISTANCE := 210.0
const LANTERN_STEP := 64.0
const SMITH_SAVED := &"quest_smith/met"

@export var slam: AttackData
@export var throw: AttackData
@export var song: AttackData
@export var slash: AttackData
@export var slash_up: AttackData
@export var burst: AttackData
@export var wave_scene: PackedScene
@export var lantern_scene: PackedScene
@export var ring_scene: PackedScene
## Настоящие лица для «Трёх лиц».
@export var smith_frames: SpriteFrames
@export var orin_frames: SpriteFrames
@export var bard_frames: SpriteFrames
@export var yukari_frames: SpriteFrames

var form: Form = Form.BLANK
var is_swapping: bool = false
var is_open: bool = false ## его узнали, сейчас он беззащитен
var is_hidden: bool = false ## стоит среди друзей
var tricks: int = 0

var _forms: Array[Form] = []
var _form_step: int = 0
var _form_left: int = FORM_TICKS
var _swaps: int = 0
var _home: Vector2
var _must_burst: bool = false


func _start_fight() -> void:
	_home = global_position
	_forms = [Form.SMITH if _has_smith() else Form.YUKARI, Form.ORIN, Form.BARD]
	form = _forms[0]
	_cooldown_left = 70


func _has_smith() -> bool:
	var room := owner as Room
	return room != null and room.state.has_flag(SMITH_SAVED)


func _physics_process(delta: float) -> void:
	if is_hidden: # сейчас он среди троих, за него играет FaceTrick
		velocity = Vector2.ZERO
		return
	super(delta)


# --- Удары ----------------------------------------------------------------------

func _choose_attack(to_target: Vector2) -> AttackData:
	if _must_burst:
		_must_burst = false
		return burst
	var distance := absf(to_target.x)
	match form:
		Form.SMITH: return slam if distance <= 72.0 else null
		Form.ORIN: return throw if distance <= 380.0 else null
		Form.BARD: return song if distance <= 380.0 else null
		Form.YUKARI: return slash if distance <= 54.0 else null
	return null


func _get_follow_up(attack: AttackData) -> AttackData:
	return slash_up if attack == slash else null


func _tick_chase() -> float:
	_form_left -= 1
	if _form_left <= 0 and not _must_burst:
		_swap()
		return 0.0
	var speed := super()
	if form == Form.ORIN or form == Form.BARD:
		return 0.0 if absf(_target.global_position.x - global_position.x) < KEEP_DISTANCE else speed
	return speed


func _tick_attack() -> float:
	_form_left -= 1
	var before := runner.phase
	var speed := super()
	if state != State.ATTACK or not runner.is_running() or before == runner.phase:
		return speed
	if runner.phase == AttackRunner.Phase.ACTIVE:
		if runner.attack == throw:
			_throw_lanterns()
		elif runner.attack == song:
			_send_rings()
	elif runner.phase == AttackRunner.Phase.RECOVERY: # отбитый удар волны не рождает
		if runner.attack == slam:
			_pound([facing] if phase == 1 else [-1, 1])
		elif runner.attack == burst:
			_pound([-1, 1])
	return speed


func _throw_lanterns() -> void:
	for i in 2 if phase == 1 else 3:
		var x := _player.global_position.x + (i - 0.5 if phase == 1 else i - 1.0) * LANTERN_STEP
		FireLantern.launch(lantern_scene, self, global_position + Vector2(facing * 26.0, -36.0), Vector2(x, global_position.y))


func _send_rings() -> void:
	var from := global_position + Vector2(facing * 22.0, -26.0)
	for i in 1 if phase == 1 else 2:
		VoiceOrb.launch(ring_scene, self, from, _player.global_position + Vector2(0.0, -20.0 - i * 46.0))


func _pound(directions: Array) -> void:
	CombatEvents.impact.emit(global_position + Vector2(facing * 30.0, -2.0), 6.0)
	CombatEvents.sound_requested.emit(&"boss_slam", global_position)
	for direction: int in directions:
		var wave: Shockwave = wave_scene.instantiate()
		wave.direction = direction
		wave.position = position + Vector2(direction * WAVE_START, 0.0)
		add_sibling(wave)


# --- Лица -------------------------------------------------------------------------

func _swap() -> void:
	is_swapping = true
	form = Form.BLANK
	runner.stop()
	state = State.STAGGER
	_poise_damage = 0
	_stun_left = SWAP_TICKS
	velocity = Vector2.ZERO
	_swaps += 1
	CombatEvents.sound_requested.emit(&"face_change", global_position)


func _tick_stun() -> void:
	super()
	if state == State.STAGGER or state == State.DEAD:
		return
	is_open = false
	if not is_swapping and form != Form.BLANK:
		return
	is_swapping = false
	if _swaps % TRICK_EVERY == 0 and _swaps > 0:
		_swaps += 1 # следующая смена будет обычной
		_play_trick()
	else:
		_take_next_face()


func _update_timers() -> void:
	super()
	if is_swapping: # смена лица — не оглушение, твёрдости после неё нет
		_was_stunned = false


func _take_next_face() -> void:
	_form_step += 1
	form = _forms[_form_step % _forms.size()]
	_form_left = FORM_TICKS
	_cooldown_left = 40


func _play_trick() -> void:
	is_hidden = true
	velocity = Vector2.ZERO
	var faces: Array[SpriteFrames] = [smith_frames if _has_smith() else yukari_frames, orin_frames, bard_frames]
	var trick := FaceTrick.launch(self, Vector2(_home.x, global_position.y), faces, (tricks * 2 + 1) % faces.size())
	trick.guessed.connect(_on_guessed)
	tricks += 1


func _on_guessed(is_right: bool, point: Vector2) -> void:
	is_hidden = false
	global_position = point
	_take_next_face()
	_face(1 if _player.global_position.x > point.x else -1)
	CombatEvents.impact.emit(point + Vector2(0.0, -24.0), 6.0)
	if is_right:
		is_open = true
		state = State.STAGGER
		_poise_damage = 0
		_stun_left = OPEN_TICKS
		flash_left = 8
		CombatEvents.sound_requested.emit(&"osei_open", point)
	else: # ударили своего: лист смеётся и бьёт по кругу
		state = State.CHASE
		_must_burst = true
		_cooldown_left = 0
		CombatEvents.sound_requested.emit(&"boss_roar", point)


func can_be_helped_with() -> bool:
	return super() and is_awake and not is_hidden and not is_roaring


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_awake or is_hidden or is_roaring or state == State.DEAD:
		return HitInfo.Result.IGNORED
	if is_open or is_swapping:
		hit.damage = roundi(hit.damage * OPEN_SCALE)
	var result := super(hit)
	_check_phase()
	return result


func take_help(damage: int, ticks: int) -> void:
	super(damage, ticks)
	_check_phase()


func _check_phase() -> void:
	if state == State.DEAD or not _is_second_phase_due():
		return
	is_open = false
	is_swapping = true # после крика сразу «Три лица»
	form = Form.BLANK
	_forms = [Form.YUKARI, Form.ORIN, Form.SMITH if _has_smith() else Form.YUKARI, Form.BARD]
	_form_step = -1
	_swaps = TRICK_EVERY
	_roar(ROAR_TICKS)


func _die(hit: HitInfo) -> void:
	form = Form.BLANK
	is_open = false
	is_swapping = false
	super(hit)
