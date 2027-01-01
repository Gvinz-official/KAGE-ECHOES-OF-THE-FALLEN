class_name Player
extends Fighter
## Рэй: боец под управлением игрока и владелец Эхо.

signal died
## Рэй выпил «Чай в дорогу».
signal tea_drunk

## Что Писарь может вычеркнуть с экрана.
enum Erased { HEALTH = 1, HINTS = 2, ECHO = 4 }

## Сколько тиков держится то, что каждый тик подтверждают узлы комнаты.
const HOLD_TICKS := 3
## При какой доле здоровья Рэй достаёт чай и сколько он лечит.
const TEA_AT := 0.3
const TEA_HEAL := 40

## Михару даёт с собой чай: хватает на один раз до святилища.
var has_tea: bool = false
var is_tea_spent: bool = false

## Чужой облик (последний вечер деревни) и кнопки, которые сейчас молчат.
var disguise: SpriteFrames
## Поза, в которой его держит сцена. Пусто — обычная анимация.
var pose: StringName
var is_held: bool = false ## сцена держит Рэя на месте
## Игрок сейчас что-нибудь нажимает: считается до того, как кнопки замолчали.
var is_pressing: bool = false
var erased: int = 0 ## см. Erased
var _muted: int = 0
var _wear_left: int = 0
var _forget_left: int = 0

@onready var echo: EchoController = $EchoController


func _ready() -> void:
	health.died.connect(died.emit)
	health.changed.connect(func(_current: int, _maximum: int) -> void: _drink_tea.call_deferred())
	combat.hurtbox.handler = _receive_hit


func _before_actions(frame: InputFrame) -> void:
	is_pressing = frame.pressed != 0 or frame.held != 0 or frame.move_x != 0 or frame.move_y != 0
	_silence(frame)
	echo.tick(frame)


## Комната надевает на Рэя чужой облик. Звать каждый тик: иначе всё вернётся само.
func wear(frames: SpriteFrames, muted: int) -> void:
	disguise = frames
	_muted = muted
	_wear_left = HOLD_TICKS


## Писарь вычеркнул часть экрана. Звать каждый тик.
func forget(what: int) -> void:
	erased = what
	_forget_left = HOLD_TICKS


func is_erased(what: Erased) -> bool:
	return erased & what != 0


func _silence(frame: InputFrame) -> void:
	_wear_left = maxi(_wear_left - 1, 0)
	_forget_left = maxi(_forget_left - 1, 0)
	if _wear_left == 0:
		disguise = null
		_muted = 0
	if _forget_left == 0:
		erased = 0
	var muted := _muted
	if is_erased(Erased.ECHO):
		muted |= InputFrame.Btn.ECHO | InputFrame.Btn.RECORD
	if is_held:
		muted = ~0
		frame.move_x = 0
		frame.move_y = 0
	frame.pressed &= ~muted
	frame.held &= ~muted
	if not is_held:
		pose = &""
	is_held = false


func place_at(point: Vector2, new_facing: int) -> void:
	echo.interrupt()
	super(point, new_facing)


## Удар сначала встречает купол Эхо, если Рэй под ним.
func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	var can_be_hit := combat.state != PlayerCombat.State.DEAD and combat.state != PlayerCombat.State.GUARD \
		and not combat.is_invulnerable() and not movement.is_dodge_invulnerable() and is_physics_processing()
	if can_be_hit and echo.try_shield(hit):
		return HitInfo.Result.BLOCKED
	return combat.receive_hit(hit)


## Святилище: всё, что тратится один раз, снова с Рэем.
func refill() -> void:
	combat.is_ash_spent = false
	is_tea_spent = false


func _drink_tea() -> void:
	if not has_tea or is_tea_spent or health.current == 0 or health.current > health.maximum * TEA_AT:
		return
	is_tea_spent = true
	health.heal(TEA_HEAL)
	CombatEvents.sound_requested.emit(&"tea", global_position)
	tea_drunk.emit()


func revive() -> void:
	refill()
	combat.fill_arrows()
	health.restore()
	concentration.reset()
	echo.restore_energy()


## Напарник поднял: встать на том же месте с частью здоровья.
func raise(part: float, invulnerable_ticks: int) -> void:
	health.raise(roundi(health.maximum * part))
	combat.reset()
	combat.grant_invulnerability(invulnerable_ticks)


## Заморозить на время перехода между комнатами.
func set_active(active: bool) -> void:
	set_physics_process(active)
