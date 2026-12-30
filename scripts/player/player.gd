class_name Player
extends Fighter
## Рэй: боец под управлением игрока и владелец Эхо.

signal died
## Рэй выпил «Чай в дорогу».
signal tea_drunk

## При какой доле здоровья Рэй достаёт чай и сколько он лечит.
const TEA_AT := 0.3
const TEA_HEAL := 40

## Михару даёт с собой чай: хватает на один раз до святилища.
var has_tea: bool = false
var is_tea_spent: bool = false

@onready var echo: EchoController = $EchoController


func _ready() -> void:
	health.died.connect(died.emit)
	health.changed.connect(func(_current: int, _maximum: int) -> void: _drink_tea.call_deferred())
	combat.hurtbox.handler = _receive_hit


func _before_actions(frame: InputFrame) -> void:
	echo.tick(frame)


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
