class_name RoomCamera
extends Camera2D
## Плавно следует за игроком, заглядывает вперёд и не выходит за край комнаты.

@export var target: Player
@export var look_ahead: float = 36.0
@export var look_ahead_speed: float = 90.0
@export var follow_speed: Vector2 = Vector2(9.0, 7.0)
## Камера смотрит чуть выше ступней игрока.
@export var target_offset: Vector2 = Vector2(0.0, -36.0)

## Во сколько раз тряска слабеет за тик.
@export_range(0.0, 1.0) var shake_decay: float = 0.84

var _shake: float = 0.0
var _bounds: Rect2
var _focus: Vector2
var _ahead: float = 0.0


func _physics_process(delta: float) -> void:
	_ahead = move_toward(_ahead, target.movement.facing * look_ahead, look_ahead_speed * delta)
	var wanted := _clamp_to_bounds(_wanted_point())
	_focus.x = lerpf(_focus.x, wanted.x, 1.0 - exp(-follow_speed.x * delta))
	_focus.y = lerpf(_focus.y, wanted.y, 1.0 - exp(-follow_speed.y * delta))
	# Целые пиксели — иначе пиксель-арт дрожит.
	global_position = _focus.round()
	offset = (Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake).round()
	_shake = _shake * shake_decay if _shake > 0.4 else 0.0


## Сила — в пикселях. Удары не складываются, берётся самый сильный.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func set_room_bounds(bounds: Rect2) -> void:
	_bounds = bounds


## Мгновенно встать на игрока (после перехода между комнатами).
func snap_to_target() -> void:
	_ahead = target.movement.facing * look_ahead
	_focus = _clamp_to_bounds(_wanted_point())
	global_position = _focus.round()
	reset_smoothing()


func _wanted_point() -> Vector2:
	return target.global_position + target_offset + Vector2(_ahead, 0.0)


func _clamp_to_bounds(point: Vector2) -> Vector2:
	var half := get_viewport_rect().size * 0.5
	return Vector2(
		_clamp_axis(point.x, _bounds.position.x, _bounds.end.x, half.x),
		_clamp_axis(point.y, _bounds.position.y, _bounds.end.y, half.y))


func _clamp_axis(value: float, low: float, high: float, half: float) -> float:
	if high - low <= half * 2.0:
		return (low + high) * 0.5 # комната меньше экрана — показываем по центру
	return clampf(value, low + half, high - half)
