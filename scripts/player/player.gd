class_name Player
extends Fighter
## Рэй: боец под управлением игрока и владелец Эхо.

signal died

@onready var echo: EchoController = $EchoController


func _ready() -> void:
	health.died.connect(died.emit)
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


func revive() -> void:
	combat.is_ash_spent = false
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
