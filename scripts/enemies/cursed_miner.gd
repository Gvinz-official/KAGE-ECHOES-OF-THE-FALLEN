class_name CursedMiner
extends Enemy
## Каторжник: из спины растут кристаллы, лёгкие удары сзади от них отскакивают.
## Тяжёлый удар в спину сбивает кристаллы и надолго его оглушает.

const SHATTER_POISE := 28
const SHATTER_STUN := 80

var is_bare: bool = false ## кристаллы сбиты


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	var from_back := (hit.attacker.global_position.x - global_position.x) * facing < 0.0
	if state == State.DEAD or is_bare or not from_back or state == State.STAGGER:
		return super(hit)
	if hit.attack.poise_damage < SHATTER_POISE:
		_freeze_left = maxi(_freeze_left, hit.attack.hitstop)
		CombatEvents.sound_requested.emit(&"wall_crack", global_position)
		if state == State.PATROL:
			facing = -hit.facing
			state = State.CHASE
		return HitInfo.Result.BLOCKED
	is_bare = true
	CombatEvents.sound_requested.emit(&"crystal_fall", global_position)
	CombatEvents.impact.emit(global_position + Vector2(-facing * 10.0, -24.0), 3.0)
	var result := super(hit)
	if state != State.DEAD:
		_stagger(hit, SHATTER_STUN)
	return result
