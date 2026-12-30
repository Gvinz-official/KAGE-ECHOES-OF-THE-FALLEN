class_name MovementController
extends Node
## Движение персонажа: бег, прыжок, уклонение, спрыгивание с платформ, стены.
##
## Результат зависит только от InputFrame и счётчиков тиков (не от реального
## времени). Одинаковые команды дают одинаковый путь — на этом держится Эхо.

signal jumped
signal air_jumped ## «Шаг тени»: второй прыжок
signal dodge_started

const PLATFORM_LAYER := 2 ## номер физического слоя «platforms»
const WORLD_MASK := 1
## Стену ищем на высоте груди: за край в одну плитку не уцепиться.
const GRIP_HEIGHT := 20.0
const GRIP_REACH := 11.0

@export var stats: MovementStats

var facing: int = 1
var input_y: int = 0 ## последнее направление вверх/вниз — для выбора удара

## Управляет бой: пока true, игрок не бегает, не прыгает и не уклоняется.
var locked: bool = false
var drive_speed: float = 0.0 ## шаг вперёд во время удара
var gravity_scale: float = 1.0

## Shadow Dash: рывок работает и в воздухе, один раз до касания земли.
var can_air_dodge: bool = false
## Wall Cling: держаться за стену и отталкиваться от неё.
var can_wall_cling: bool = false
## Shadow Step: ещё один прыжок в воздухе до касания земли или стены.
var can_air_jump: bool = false
## Ветер: на сколько сносит в этом тике, пикселей в секунду. Ставит WindZone.
var drift: float = 0.0
## Во сколько раз вода замедляет бег в этом тике. Рывок и прыжок не вязнут. Ставит WaterZone.
var wade: float = 1.0
## Быстрее этого не падать: раскрытый меч-зонт. 0 — обычное падение. Ставит бой.
var fall_cap: float = 0.0

var _air_dodge_ready: bool = true
var _air_jump_ready: bool = true
var _input_x: int = 0
var _dodge_buffer: int = 0
var _coyote: int = 0
var _jump_buffer: int = 0
var _dodge_left: int = 0
var _dodge_cooldown: int = 0
var _drop_left: int = 0
var _can_cut_jump: bool = false
var _wall_side: int = 0 ## за какую стену держимся: -1, 1 или 0
var _last_wall: int = 0
var _wall_coyote: int = 0
var _wall_lock: int = 0


func is_clinging() -> bool:
	return _wall_side != 0


func is_gliding(body: CharacterBody2D) -> bool:
	return fall_cap > 0.0 and not body.is_on_floor() and body.velocity.y > 0.0 and not is_clinging()


func is_dodging() -> bool:
	return _dodge_left > 0


func is_dodge_invulnerable() -> bool:
	var passed := stats.dodge_ticks - _dodge_left
	return is_dodging() and passed >= stats.dodge_invulnerable_from \
		and passed <= stats.dodge_invulnerable_to


## Игрок просит прыжок или уклонение, и оно сейчас возможно.
func has_buffered_action(body: CharacterBody2D) -> bool:
	return (_jump_buffer > 0 and (_coyote > 0 or _wall_coyote > 0 or _is_air_jump_allowed())) \
		or (_dodge_buffer > 0 and _dodge_cooldown == 0 and _is_dodge_allowed(body.is_on_floor()))


func get_dodge_cooldown() -> int:
	return _dodge_cooldown


func set_dodge_cooldown(ticks: int) -> void:
	_dodge_cooldown = ticks


## Забыть нажатия, сделанные раньше.
func clear_buffers() -> void:
	_jump_buffer = 0
	_dodge_buffer = 0


## Повернуться туда, куда нажато: удар можно начать в другую сторону.
func face_input() -> void:
	if _input_x != 0:
		facing = _input_x


## Сбросить всё временное состояние: переход в другую комнату, возрождение.
func reset(body: CharacterBody2D) -> void:
	body.velocity = Vector2.ZERO
	body.set_collision_mask_value(PLATFORM_LAYER, true)
	_coyote = 0
	_jump_buffer = 0
	_dodge_left = 0
	_air_dodge_ready = true
	_air_jump_ready = true
	drift = 0.0
	wade = 1.0
	_dodge_buffer = 0
	_dodge_cooldown = 0
	_drop_left = 0
	locked = false
	drive_speed = 0.0
	gravity_scale = 1.0
	_can_cut_jump = false
	_wall_side = 0
	_wall_coyote = 0
	_wall_lock = 0


func tick(body: CharacterBody2D, frame: InputFrame, delta: float) -> void:
	var on_floor := body.is_on_floor()
	var wind := drift
	var slowed := wade
	drift = 0.0
	wade = 1.0
	_update_timers(body, frame, on_floor)
	_wall_side = 0
	if locked:
		_apply_locked(body, on_floor, delta)
		return

	_update_wall(body, frame, on_floor)
	if not is_dodging() and _wall_lock == 0 and frame.move_x != 0:
		facing = frame.move_x

	_try_dodge(on_floor)
	if _dodge_left > 0:
		_dodge_left -= 1
		body.velocity.x = facing * stats.dodge_speed
	else:
		_apply_run(body, frame, on_floor, delta, slowed)

	_apply_gravity(body, on_floor, delta)
	_try_jump(body, frame, on_floor)
	body.move_and_slide()
	# В блоке, на стене и в рывке Рэй ветру не поддаётся.
	if wind != 0.0 and not is_clinging() and not is_dodging():
		body.move_and_collide(Vector2(wind * delta, 0.0))

	# Без Shadow Dash рывок обрывается у края: пропасти им не пересечь.
	if is_dodging() and not body.is_on_floor():
		if can_air_dodge:
			_air_dodge_ready = false
		else:
			end_dodge(body)


## Держаться можно, пока игрок жмёт в сторону стены.
func _update_wall(body: CharacterBody2D, frame: InputFrame, on_floor: bool) -> void:
	if not can_wall_cling or on_floor or is_dodging() or _wall_lock > 0 or frame.move_x == 0:
		return
	var chest := body.global_position + Vector2(0.0, -GRIP_HEIGHT)
	var ray := PhysicsRayQueryParameters2D.create(
		chest, chest + Vector2(frame.move_x * GRIP_REACH, 0.0), WORLD_MASK)
	if body.get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return
	_last_wall = frame.move_x
	_wall_coyote = stats.wall_coyote_ticks
	_air_dodge_ready = true
	_air_jump_ready = true
	if body.velocity.y >= 0.0: # на взлёте стена не тормозит
		_wall_side = frame.move_x


func _is_dodge_allowed(on_floor: bool) -> bool:
	return on_floor or (can_air_dodge and _air_dodge_ready)


## Запомнить направление. Вызывается до боя, чтобы удар начался в нужную сторону.
func read_direction(frame: InputFrame) -> void:
	_input_x = frame.move_x
	input_y = frame.move_y


func _apply_locked(body: CharacterBody2D, on_floor: bool, delta: float) -> void:
	body.velocity.x = move_toward(body.velocity.x, drive_speed, stats.locked_friction * delta)
	_apply_gravity(body, on_floor, delta)
	body.move_and_slide()


func _update_timers(body: CharacterBody2D, frame: InputFrame, on_floor: bool) -> void:
	_coyote = stats.coyote_ticks if on_floor else maxi(_coyote - 1, 0)
	if on_floor:
		_air_dodge_ready = true
		_air_jump_ready = true
	_wall_coyote = 0 if on_floor else maxi(_wall_coyote - 1, 0)
	_wall_lock = 0 if on_floor else maxi(_wall_lock - 1, 0)
	_jump_buffer = maxi(_jump_buffer - 1, 0)
	_dodge_cooldown = maxi(_dodge_cooldown - 1, 0)
	if frame.is_pressed(InputFrame.Btn.JUMP):
		_jump_buffer = stats.jump_buffer_ticks
	_dodge_buffer = maxi(_dodge_buffer - 1, 0)
	if frame.is_pressed(InputFrame.Btn.DODGE):
		_dodge_buffer = stats.dodge_buffer_ticks
	if _drop_left > 0:
		_drop_left -= 1
		if _drop_left == 0:
			body.set_collision_mask_value(PLATFORM_LAYER, true)


func _try_dodge(on_floor: bool) -> void:
	if _dodge_buffer == 0:
		return
	if not _is_dodge_allowed(on_floor) or is_dodging() or _dodge_cooldown > 0:
		return
	_dodge_buffer = 0
	_wall_lock = 0
	_dodge_left = stats.dodge_ticks
	_dodge_cooldown = stats.dodge_ticks + stats.dodge_cooldown_ticks
	dodge_started.emit()


func end_dodge(body: CharacterBody2D) -> void:
	_dodge_left = 0
	body.velocity.x = clampf(body.velocity.x, -stats.run_speed, stats.run_speed)


func _apply_run(body: CharacterBody2D, frame: InputFrame, on_floor: bool, delta: float, slowed: float) -> void:
	if _wall_lock > 0:
		return
	var rate := stats.air_acceleration
	if on_floor:
		rate = stats.ground_friction if frame.move_x == 0 else stats.ground_acceleration
	body.velocity.x = move_toward(body.velocity.x, frame.move_x * stats.run_speed * slowed, rate * delta)


func _apply_gravity(body: CharacterBody2D, on_floor: bool, delta: float) -> void:
	if on_floor and body.velocity.y >= 0.0:
		return
	if is_dodging() and can_air_dodge:
		body.velocity.y = 0.0 # рывок в воздухе идёт ровно
		return
	var gravity := stats.get_gravity() * gravity_scale
	if body.velocity.y > 0.0:
		gravity *= stats.fall_gravity_multiplier
	body.velocity.y = minf(body.velocity.y + gravity * delta, stats.max_fall_speed)
	if fall_cap > 0.0:
		body.velocity.y = minf(body.velocity.y, fall_cap)
	if is_clinging():
		body.velocity.y = minf(body.velocity.y, stats.wall_slide_speed)


func _try_jump(body: CharacterBody2D, frame: InputFrame, on_floor: bool) -> void:
	if _jump_buffer > 0 and _coyote > 0:
		_jump_buffer = 0
		_coyote = 0
		if on_floor and frame.move_y > 0 and _start_drop(body):
			return
		if is_dodging():
			end_dodge(body)
		body.velocity.y = stats.get_jump_velocity()
		_can_cut_jump = true
		jumped.emit()
	elif _jump_buffer > 0 and _wall_coyote > 0 and not is_dodging():
		_jump_wall(body)
	elif _jump_buffer > 0 and _is_air_jump_allowed():
		_jump_in_air(body)
	if body.velocity.y >= 0.0:
		_can_cut_jump = false
	elif _can_cut_jump and not frame.is_held(InputFrame.Btn.JUMP):
		body.velocity.y *= stats.jump_cut
		_can_cut_jump = false


func _jump_wall(body: CharacterBody2D) -> void:
	_jump_buffer = 0
	_wall_coyote = 0
	_wall_side = 0
	_wall_lock = stats.wall_jump_lock_ticks
	facing = -_last_wall
	body.velocity = Vector2(facing * stats.wall_jump_push, stats.get_jump_velocity() * stats.wall_jump_scale)
	_can_cut_jump = true
	jumped.emit()


func _is_air_jump_allowed() -> bool:
	return can_air_jump and _air_jump_ready


func _jump_in_air(body: CharacterBody2D) -> void:
	_jump_buffer = 0
	_air_jump_ready = false
	if is_dodging():
		end_dodge(body)
	body.velocity.y = stats.get_jump_velocity() * stats.air_jump_scale
	_can_cut_jump = true
	air_jumped.emit()


## Возвращает false, если под ногами сплошной пол — тогда будет обычный прыжок.
func _start_drop(body: CharacterBody2D) -> bool:
	body.set_collision_mask_value(PLATFORM_LAYER, false)
	if body.test_move(body.global_transform, Vector2(0.0, 4.0)):
		body.set_collision_mask_value(PLATFORM_LAYER, true)
		return false
	_drop_left = stats.drop_through_ticks
	return true
