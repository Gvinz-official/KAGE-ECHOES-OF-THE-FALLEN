class_name MovementController
extends Node
## Движение персонажа: бег, прыжок, уклонение, спрыгивание с платформ.
##
## Результат зависит только от InputFrame и счётчиков тиков (не от реального
## времени). Одинаковые команды дают одинаковый путь — на этом держится Эхо.

signal jumped
signal dodge_started

const PLATFORM_LAYER := 2 ## номер физического слоя «platforms»

@export var stats: MovementStats

var facing: int = 1

var _coyote: int = 0
var _jump_buffer: int = 0
var _dodge_left: int = 0
var _dodge_cooldown: int = 0
var _drop_left: int = 0
var _can_cut_jump: bool = false


func is_dodging() -> bool:
	return _dodge_left > 0


## Сбросить всё временное состояние: переход в другую комнату, возрождение.
func reset(body: CharacterBody2D) -> void:
	body.velocity = Vector2.ZERO
	body.set_collision_mask_value(PLATFORM_LAYER, true)
	_coyote = 0
	_jump_buffer = 0
	_dodge_left = 0
	_dodge_cooldown = 0
	_drop_left = 0
	_can_cut_jump = false


func tick(body: CharacterBody2D, frame: InputFrame, delta: float) -> void:
	var on_floor := body.is_on_floor()
	_update_timers(body, frame, on_floor)

	if not is_dodging() and frame.move_x != 0:
		facing = frame.move_x

	_try_dodge(frame, on_floor)
	if _dodge_left > 0:
		_dodge_left -= 1
		body.velocity.x = facing * stats.dodge_speed
	else:
		_apply_run(body, frame, on_floor, delta)

	_apply_gravity(body, on_floor, delta)
	_try_jump(body, frame, on_floor)
	body.move_and_slide()

	# Уклонение — только по земле: пропасти оставлены для будущего Shadow Dash.
	if is_dodging() and not body.is_on_floor():
		_end_dodge(body)


func _update_timers(body: CharacterBody2D, frame: InputFrame, on_floor: bool) -> void:
	_coyote = stats.coyote_ticks if on_floor else maxi(_coyote - 1, 0)
	_jump_buffer = maxi(_jump_buffer - 1, 0)
	_dodge_cooldown = maxi(_dodge_cooldown - 1, 0)
	if frame.is_pressed(InputFrame.Btn.JUMP):
		_jump_buffer = stats.jump_buffer_ticks
	if _drop_left > 0:
		_drop_left -= 1
		if _drop_left == 0:
			body.set_collision_mask_value(PLATFORM_LAYER, true)


func _try_dodge(frame: InputFrame, on_floor: bool) -> void:
	if not frame.is_pressed(InputFrame.Btn.DODGE):
		return
	if not on_floor or is_dodging() or _dodge_cooldown > 0:
		return
	_dodge_left = stats.dodge_ticks
	_dodge_cooldown = stats.dodge_ticks + stats.dodge_cooldown_ticks
	dodge_started.emit()


func _end_dodge(body: CharacterBody2D) -> void:
	_dodge_left = 0
	body.velocity.x = clampf(body.velocity.x, -stats.run_speed, stats.run_speed)


func _apply_run(body: CharacterBody2D, frame: InputFrame, on_floor: bool, delta: float) -> void:
	var rate := stats.air_acceleration
	if on_floor:
		rate = stats.ground_friction if frame.move_x == 0 else stats.ground_acceleration
	body.velocity.x = move_toward(body.velocity.x, frame.move_x * stats.run_speed, rate * delta)


func _apply_gravity(body: CharacterBody2D, on_floor: bool, delta: float) -> void:
	if on_floor:
		return
	var gravity := stats.get_gravity()
	if body.velocity.y > 0.0:
		gravity *= stats.fall_gravity_multiplier
	body.velocity.y = minf(body.velocity.y + gravity * delta, stats.max_fall_speed)


func _try_jump(body: CharacterBody2D, frame: InputFrame, on_floor: bool) -> void:
	if _jump_buffer > 0 and _coyote > 0:
		_jump_buffer = 0
		_coyote = 0
		if on_floor and frame.move_y > 0 and _start_drop(body):
			return
		if is_dodging():
			_end_dodge(body)
		body.velocity.y = stats.get_jump_velocity()
		_can_cut_jump = true
		jumped.emit()

	if body.velocity.y >= 0.0:
		_can_cut_jump = false
	elif _can_cut_jump and not frame.is_held(InputFrame.Btn.JUMP):
		body.velocity.y *= stats.jump_cut
		_can_cut_jump = false


## Возвращает false, если под ногами сплошной пол — тогда будет обычный прыжок.
func _start_drop(body: CharacterBody2D) -> bool:
	body.set_collision_mask_value(PLATFORM_LAYER, false)
	if body.test_move(body.global_transform, Vector2(0.0, 4.0)):
		body.set_collision_mask_value(PLATFORM_LAYER, true)
		return false
	_drop_left = stats.drop_through_ticks
	return true
