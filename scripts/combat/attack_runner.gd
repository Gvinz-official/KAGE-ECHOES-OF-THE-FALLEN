class_name AttackRunner
extends Node
## Проигрывает один AttackData по тикам и ищет цели в зоне удара.
## Общий для Рэя и врагов, позже — и для Эхо.

signal connected(hit: HitInfo, result: HitInfo.Result)

enum Phase { NONE, STARTUP, ACTIVE, RECOVERY }

const MAX_FALL_TICKS := 90
const WALL_LAYER := 1

## По каким слоям искать цели (слои *_hurtbox).
@export_flags_2d_physics var target_mask: int = 0

## Множитель урона бойца.
var damage_scale: float = 1.0
## Множитель реликвий для текущего удара, его ставит PlayerCombat.
var relic_scale: float = 1.0
## Длинное древко вплотную бьёт слабее (WeaponData.close_range). Ставит PlayerCombat.
var close_range: float = 0.0
var close_scale: float = 1.0
## Стрела ищет только бойцов и врагов.
var only_living: bool = false

var attack: AttackData
var facing: int = 1
var phase: Phase = Phase.NONE
var phase_tick: int = 0 ## сколько тиков прошло в текущей фазе

var _already_hit: Array[Hurtbox] = []


func is_running() -> bool:
	return phase != Phase.NONE


func can_chain() -> bool:
	return phase == Phase.RECOVERY and phase_tick >= attack.chain_delay


## От 0 до 1 внутри текущей фазы — для рисования.
func get_phase_progress() -> float:
	var length := 1
	match phase:
		Phase.STARTUP: length = attack.startup
		Phase.ACTIVE: length = attack.active
		Phase.RECOVERY: length = attack.recovery
	return clampf(float(phase_tick) / maxf(length, 1.0), 0.0, 1.0)


## Кадр анимации удара. Зависит от фазы, поэтому картинка совпадает с уроном.
func get_frame(total: int) -> int:
	var edge := 1
	if total >= 9:
		edge = 4 if total >= 12 else 3
	var middle := total - edge * 2
	match phase:
		Phase.ACTIVE:
			if middle > edge: # разбег: шаги повторяются
				@warning_ignore("integer_division")
				return edge + (phase_tick / (4 if edge == 4 else 5)) % middle
			return edge + mini(int(get_phase_progress() * middle), middle - 1)
		Phase.RECOVERY:
			return total - edge + mini(int(get_phase_progress() * edge), edge - 1)
	return mini(int(get_phase_progress() * edge), edge - 1)


func start(new_attack: AttackData, new_facing: int) -> void:
	attack = new_attack
	facing = new_facing
	_already_hit.clear()
	_enter(Phase.STARTUP)


func stop() -> void:
	phase = Phase.NONE


## Удар в падении закончился: боец упал в воду.
func land() -> void:
	if phase == Phase.ACTIVE and attack.active_until_land:
		_enter(Phase.RECOVERY)


func tick(body: CharacterBody2D) -> void:
	if not is_running():
		return
	phase_tick += 1
	match phase:
		Phase.STARTUP:
			if phase_tick >= attack.startup:
				_enter(Phase.ACTIVE)
				if attack.self_velocity_y != 0.0:
					body.velocity.y = attack.self_velocity_y
				CombatEvents.attack_swung.emit(attack, body)
				if attack.shot != null:
					BowArrow.launch(body as Fighter, self)
		Phase.ACTIVE:
			if attack.shot == null:
				_find_targets(body)
			# Во время поиска удар могли парировать — тогда он уже остановлен.
			if phase == Phase.ACTIVE and _is_active_over(body):
				_enter(Phase.RECOVERY)
		Phase.RECOVERY:
			if phase_tick >= attack.recovery:
				stop()


## Зона удара в мировых координатах с учётом направления.
func get_world_hitbox(body: Node2D) -> Rect2:
	var rect := attack.hitbox
	if facing < 0:
		rect.position.x = -rect.end.x
	rect.position += body.global_position
	return rect


func _enter(new_phase: Phase) -> void:
	phase = new_phase
	phase_tick = 0


func _is_active_over(body: CharacterBody2D) -> bool:
	if attack.active_until_land:
		return body.is_on_floor() or phase_tick >= MAX_FALL_TICKS
	return phase_tick >= attack.active


func _find_targets(body: CharacterBody2D) -> void:
	var rect := get_world_hitbox(body)
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, rect.get_center())
	query.collision_mask = target_mask
	query.collide_with_bodies = false
	query.collide_with_areas = true

	for found in body.get_world_2d().direct_space_state.intersect_shape(query, 16):
		var hurtbox := found.collider as Hurtbox
		if hurtbox == null or hurtbox in _already_hit:
			continue
		if only_living and not hurtbox.get_parent() is Enemy and not hurtbox.get_parent() is Fighter:
			continue
		if attack.stopped_by_walls and _is_behind_wall(body, hurtbox):
			continue
		_already_hit.append(hurtbox)
		var hit := HitInfo.new()
		hit.attacker = body
		hit.target = hurtbox
		hit.attack = attack
		hit.facing = facing
		var reach := close_scale if _get_gap(body, hurtbox) < close_range else 1.0
		hit.damage = roundi(attack.damage * damage_scale * relic_scale * reach)
		var result := hurtbox.receive(hit)
		if result == HitInfo.Result.IGNORED:
			continue
		var point := hurtbox.global_position.clamp(rect.position, rect.end)
		CombatEvents.attack_connected.emit(hit, result, point)
		connected.emit(hit, result)
		if phase != Phase.ACTIVE:
			return


## Сколько пикселей по горизонтали от бойца до ближнего края цели.
func _get_gap(body: CharacterBody2D, hurtbox: Hurtbox) -> float:
	var shape := (hurtbox.get_child(0) if hurtbox.get_child_count() > 0 else null) as CollisionShape2D
	if shape == null:
		return INF
	return absf(shape.global_position.x - body.global_position.x) - shape.shape.get_rect().size.x * 0.5


## Стена закрывает цель, только если перекрыты обе линии: у груди и у ног.
## Преграда, по которой можно бить, сама себя не закрывает.
func _is_behind_wall(body: CharacterBody2D, hurtbox: Hurtbox) -> bool:
	var target := (hurtbox.get_child(0) as Node2D).global_position if hurtbox.get_child_count() > 0 \
		else hurtbox.global_position
	for height: float in [-26.0, -8.0]:
		var ray := PhysicsRayQueryParameters2D.create(body.global_position + Vector2(0.0, height), target, WALL_LAYER)
		ray.exclude = [body.get_rid()]
		var found := body.get_world_2d().direct_space_state.intersect_ray(ray)
		if found.is_empty() or found.collider == hurtbox.get_parent():
			return false
	return true
