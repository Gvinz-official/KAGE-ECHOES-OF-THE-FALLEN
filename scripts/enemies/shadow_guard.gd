class_name ShadowGuard
extends Enemy
## Страж тени: растворяется, встаёт за спиной и рубит. Перед ударом всегда виден.
## Подсказка — дым: он поднимается там, где страж сейчас появится.

const STEP_BEHIND := 40.0
const STEP_FROM := 64.0
const STEP_TO := 210.0

@export var vanish: AttackData

var is_hidden: bool = false

var _step: int = 0


func _choose_attack(to_target: Vector2) -> AttackData:
	var distance := absf(to_target.x)
	if distance <= data.attack_range:
		_step += 1
		return vanish if _step % 3 == 0 else data.attack
	return vanish if distance > STEP_FROM and distance < STEP_TO else null


func _tick_attack() -> float:
	var speed := super()
	var was_hidden := is_hidden
	is_hidden = state == State.ATTACK and runner.is_running() and runner.attack == vanish \
		and runner.phase != AttackRunner.Phase.STARTUP
	if is_hidden and not was_hidden:
		CombatEvents.sound_requested.emit(&"vanish", global_position)
	return 0.0 if runner.attack == vanish else speed


func _get_follow_up(attack: AttackData) -> AttackData:
	if attack != vanish:
		return super(attack)
	global_position = find_spot_behind(self, _target, STEP_BEHIND)
	_face(1 if _target.global_position.x > global_position.x else -1)
	return data.attack


func _receive_hit(hit: HitInfo) -> HitInfo.Result:
	return HitInfo.Result.IGNORED if is_hidden else super(hit)


## Место за спиной цели, где есть пол и нет стены. Не нашлось — остаться на месте.
static func find_spot_behind(body: CharacterBody2D, target: Fighter, distance: float) -> Vector2:
	var space := body.get_world_2d().direct_space_state
	for side: int in [-target.movement.facing, target.movement.facing]:
		var chest := target.global_position + Vector2(0.0, -20.0)
		var spot := chest + Vector2(side * distance, 0.0)
		var wall := PhysicsRayQueryParameters2D.create(chest, spot + Vector2(side * 12.0, 0.0), 1)
		if not space.intersect_ray(wall).is_empty():
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters2D.create(spot, spot + Vector2(0.0, 80.0), SOLID_MASK))
		if not ground.is_empty():
			return ground.position
	return body.global_position
