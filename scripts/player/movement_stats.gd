class_name MovementStats
extends Resource
## Все числа движения. Меняются в инспекторе: resources/player/rei_movement.tres
## Расстояния в пикселях (1 тайл = 16 px), время окон — в тиках (60 тиков = 1 с).

@export_group("Бег")
@export var run_speed: float = 150.0
@export var ground_acceleration: float = 1500.0
@export var ground_friction: float = 1900.0
@export var air_acceleration: float = 1100.0

@export_group("Прыжок")
## Высота полного прыжка. 68 px — это 4 тайла с небольшим запасом.
@export var jump_height: float = 68.0
@export var time_to_apex: float = 0.36
## Во сколько раз быстрее падаем, чем взлетаем: убирает ощущение «луны».
@export var fall_gravity_multiplier: float = 1.4
## Доля скорости, остающаяся при раннем отпускании кнопки (короткий прыжок).
@export_range(0.0, 1.0) var jump_cut: float = 0.45
@export var max_fall_speed: float = 420.0
## Сколько тиков после схода с края ещё можно прыгнуть.
@export var coyote_ticks: int = 6
## Сколько тиков помним нажатие прыжка, сделанное до приземления.
@export var jump_buffer_ticks: int = 7
## Сколько тиков игнорируем тонкие платформы после «вниз + прыжок».
@export var drop_through_ticks: int = 10

## «Шаг тени»: доля обычной силы прыжка у второго прыжка.
@export_range(0.0, 1.2) var air_jump_scale: float = 0.94

@export_group("Уклонение")
@export var dodge_speed: float = 330.0
@export var dodge_ticks: int = 16
@export var dodge_cooldown_ticks: int = 24
## Сколько тиков помним нажатие уклонения (например, в конце удара).
@export var dodge_buffer_ticks: int = 7
## Неуязвимость: с какого по какой тик уклонения.
@export var dodge_invulnerable_from: int = 1
@export var dodge_invulnerable_to: int = 12

@export_group("Стена")
## Скорость сползания, пока Рэй держится за стену.
@export var wall_slide_speed: float = 46.0
## Толчок в сторону от стены.
@export var wall_jump_push: float = 130.0
## Доля обычной силы прыжка.
@export_range(0.0, 1.2) var wall_jump_scale: float = 1.0
## Сколько тиков после толчка направление не слушается игрока.
@export var wall_jump_lock_ticks: int = 5
## Сколько тиков после отрыва от стены ещё можно оттолкнуться.
@export var wall_coyote_ticks: int = 6

@export_group("Бой")
## Как быстро гасится скорость во время удара, блока и отбрасывания.
@export var locked_friction: float = 900.0


func get_gravity() -> float:
	return 2.0 * jump_height / (time_to_apex * time_to_apex)


func get_jump_velocity() -> float:
	return -2.0 * jump_height / time_to_apex
