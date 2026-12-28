class_name FacelessSpearman
extends Enemy
## Безликий копейщик: бьёт издалека и отскакивает, если подойти вплотную.
## Копьё длинное, но медленное: выпад нужно пройти рывком или парировать.

const CLOSE := 40.0
const HOP_TICKS := 14
const HOP_SPEED := 200.0
const HOP_COOLDOWN := 150

## Удар древком вокруг себя — когда отскочить некуда или рано.
@export var sweep: AttackData

var _hop_left: int = 0
var _hop_cooldown: int = 0


func _update_timers() -> void:
	super()
	_hop_cooldown = maxi(_hop_cooldown - 1, 0)


func _tick_chase() -> float:
	if _hop_left > 0:
		_hop_left -= 1
		return -facing * HOP_SPEED if _can_walk(-facing) else 0.0
	var distance := absf(_target.global_position.x - global_position.x)
	if distance < CLOSE and _hop_cooldown == 0 and _flinch_left == 0 and _can_walk(-facing):
		_hop_left = HOP_TICKS
		_hop_cooldown = HOP_COOLDOWN
		_cooldown_left = maxi(_cooldown_left, HOP_TICKS)
		velocity.x = -facing * HOP_SPEED
		return -facing * HOP_SPEED
	return super()


func _choose_attack(to_target: Vector2) -> AttackData:
	return sweep if absf(to_target.x) < CLOSE else super(to_target)
