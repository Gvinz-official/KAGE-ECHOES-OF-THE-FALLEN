class_name MemoryActor
extends Resource
## Один силуэт в воспоминании. Время — в секундах от начала сцены.

@export var frames: SpriteFrames
## Где стоит, в пикселях от середины сцены.
@export var x: float = 0.0
## Насколько поднят над полом (для духов).
@export var lift: float = 0.0
@export var looks_left: bool = false
@export var idle: StringName = &"idle"
## Этот человек здесь, только если есть такой флаг: Дзина можно и не спасти.
@export var needs: StringName

@export_group("Переход")
@export var walk: StringName = &"walk"
@export var walk_to: float = 0.0
@export var walk_from_time: float = 0.0
## Меньше или равно началу — никуда не идёт.
@export var walk_to_time: float = 0.0

@export_group("Действие")
## Проигрывается один раз. Пусто — ничего не делает.
@export var action: StringName
@export var action_time: float = 0.0
## После действия замереть на последнем кадре.
@export var holds_action: bool = false

@export_group("Исчезновение")
## Ноль — виден до конца.
## С какой секунды человек виден. Ноль — с самого начала.
@export var from_time: float = 0.0
@export var fade_time: float = 0.0


func is_walking(time: float) -> bool:
	return time >= walk_from_time and time < walk_to_time


func get_x(time: float) -> float:
	if walk_to_time <= walk_from_time:
		return x
	return lerpf(x, walk_to, clampf(inverse_lerp(walk_from_time, walk_to_time, time), 0.0, 1.0))


func get_alpha(time: float) -> float:
	if time < from_time:
		return clampf(1.0 - (from_time - time) / 1.2, 0.0, 1.0)
	return 1.0 if fade_time <= 0.0 else clampf(1.0 - (time - fade_time) / 1.2, 0.0, 1.0)


func get_texture(time: float) -> Texture2D:
	FineArt.refine(frames)
	if not action.is_empty() and time >= action_time:
		var step := int((time - action_time) * 14.0)
		var last := frames.get_frame_count(action) - 1
		if step <= last or holds_action:
			return frames.get_frame_texture(action, mini(step, last))
	var animation := walk if is_walking(time) else idle
	var index := int(time * frames.get_animation_speed(animation))
	return frames.get_frame_texture(animation, index % frames.get_frame_count(animation))
