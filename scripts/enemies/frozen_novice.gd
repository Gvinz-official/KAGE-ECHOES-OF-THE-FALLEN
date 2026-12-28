class_name FrozenNovice
extends Enemy
## Ледяной послушник: бьёт ладонью, а потом замирает в стойке.
## Лёгкий удар по стойке он ловит и отвечает. Тяжёлый — раскалывает лёд.
## Можно и просто подождать или зайти за спину.

const HEAVY_POISE := 28
const BREAK_TICKS := 80

@export var stance: AttackData
@export var riposte: AttackData

var _step: int = 0


func is_waiting() -> bool:
	return state == State.ATTACK and runner.attack == stance and runner.phase == AttackRunner.Phase.ACTIVE


func _choose_attack(to_target: Vector2) -> AttackData:
	if absf(to_target.x) > data.attack_range:
		return null
	_step += 1
	return stance if _step % 2 == 0 else data.attack


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_waiting() or hit.facing == facing:
		return super(hit)
	if hit.attack.poise_damage < HEAVY_POISE:
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
		runner.start(riposte, facing)
		CombatEvents.sound_requested.emit(&"block", global_position)
		return HitInfo.Result.BLOCKED
	var result := super(hit)
	if state != State.DEAD:
		_stagger(hit, BREAK_TICKS)
		CombatEvents.sound_requested.emit(&"ice_break", global_position)
	return result
