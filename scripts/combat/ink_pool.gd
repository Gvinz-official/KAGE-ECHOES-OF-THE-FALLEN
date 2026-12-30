class_name InkPool
extends Node2D
## Лужа туши на полу: сначала тонкий след, потом жжёт и вяжет ноги, и высыхает.
## Из неё достаточно выйти или перепрыгнуть.

const WARN_TICKS := 46
const LIFE_TICKS := 300
const DRY_TICKS := 40
const HALF := 28.0
const WADE := 0.6
const BURN_STEP := 50

@export var attack: AttackData

var _tick: int = 0
var _burn_left: int = 0


func _ready() -> void:
	z_index = 2


func is_wet() -> bool:
	return _tick >= WARN_TICKS and _tick < LIFE_TICKS - DRY_TICKS


func _physics_process(_delta: float) -> void:
	_tick += 1
	_burn_left = maxi(_burn_left - 1, 0)
	queue_redraw()
	if _tick >= LIFE_TICKS:
		queue_free()
		return
	if not is_wet():
		return
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		var offset := player.global_position - global_position
		if absf(offset.x) > HALF or absf(offset.y) > 6.0 or not player.is_on_floor():
			continue
		player.movement.wade = WADE
		if _burn_left == 0:
			_burn(player)


func _burn(player: Player) -> void:
	var hit := HitInfo.new()
	hit.attacker = self
	hit.attack = attack
	hit.damage = attack.damage
	hit.facing = -player.movement.facing
	if player.combat.hurtbox.receive(hit) != HitInfo.Result.IGNORED:
		_burn_left = BURN_STEP


func _draw() -> void:
	if _tick < WARN_TICKS:
		var part := float(_tick) / WARN_TICKS
		draw_rect(Rect2(-HALF * part, -2.0, HALF * 2.0 * part, 2.0), Color(1.0, 0.4, 0.46, 0.5 + part * 0.4))
		return
	var alpha := clampf(float(LIFE_TICKS - _tick) / DRY_TICKS, 0.0, 1.0)
	draw_rect(Rect2(-HALF, -4.0, HALF * 2.0, 5.0), Color(0.05, 0.04, 0.13, alpha))
	for i in 7:
		var bump := 2.0 + 2.0 * absf(sin(_tick * 0.06 + i * 1.7))
		draw_rect(Rect2(-HALF + i * 8.0, -4.0 - bump, 7.0, bump), Color(0.11, 0.09, 0.24, alpha))
		draw_rect(Rect2(-HALF + i * 8.0, -5.0 - bump, 7.0, 1.0), Color(0.62, 0.58, 0.95, alpha))
