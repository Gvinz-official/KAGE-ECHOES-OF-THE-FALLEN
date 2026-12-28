class_name WindZone
extends Node2D
## Порывы ветра на перевале: тишина, свист, потом ветер сносит бойцов в сторону.
## Устоять можно в блоке, на стене или за камнем, который закрывает от ветра.
## Попутный порыв, наоборот, помогает перелететь пропасть.
##
## Точка узла — левый верхний угол зоны. Время считается тиками.

const SHELTER := 44.0
const STREAKS := 26

@export var size: Vector2 = Vector2(480.0, 240.0)
@export_enum("Влево:-1", "Вправо:1") var direction: int = -1
## Сила сноса, пикселей в секунду. Рэй бежит со скоростью 150.
@export var strength: float = 95.0
@export var calm_ticks: int = 150
@export var warn_ticks: int = 50
@export var blow_ticks: int = 100
## Сдвиг начала, чтобы соседние зоны дули по очереди.
@export var offset_ticks: int = 0

var _tick: int = 0


func _ready() -> void:
	z_index = 5


func _physics_process(_delta: float) -> void:
	_tick += 1
	queue_redraw()
	var moment := _get_moment()
	if moment == calm_ticks:
		CombatEvents.sound_requested.emit(&"gust", global_position + size * 0.5)
	if not is_blowing():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	_push(player)
	if player.echo.echo.is_present():
		_push(player.echo.echo)


func is_blowing() -> bool:
	return _get_moment() >= calm_ticks + warn_ticks


func _get_moment() -> int:
	return (_tick + offset_ticks) % (calm_ticks + warn_ticks + blow_ticks)


func _push(fighter: Fighter) -> void:
	if not Rect2(global_position, size).has_point(fighter.global_position + Vector2(0.0, -16.0)):
		return
	if not _is_sheltered(fighter):
		fighter.movement.drift = direction * strength


## Стена с той стороны, откуда дует.
func _is_sheltered(fighter: Fighter) -> bool:
	var chest := fighter.global_position + Vector2(0.0, -12.0)
	var ray := PhysicsRayQueryParameters2D.create(chest, chest - Vector2(direction * SHELTER, 0.0), 1)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _draw() -> void:
	var moment := _get_moment()
	if moment < calm_ticks:
		return
	var warning := clampf(float(moment - calm_ticks) / warn_ticks, 0.0, 1.0)
	var left := calm_ticks + warn_ticks + blow_ticks - moment
	var alpha := minf(warning * 0.35 + (0.35 if is_blowing() else 0.0), left / 20.0)
	var speed := 150.0 + (430.0 if is_blowing() else 0.0)
	var length := 14.0 + (34.0 if is_blowing() else 0.0)
	for i in STREAKS: # снежная позёмка
		var part := fposmod(i * 0.381 + _tick / 60.0 * speed / size.x * (0.8 + i % 5 * 0.1), 1.0)
		var x := size.x * (part if direction > 0 else 1.0 - part)
		var y := size.y * fposmod(i * 0.618, 1.0) + sin(_tick * 0.05 + i) * 4.0
		var tail := clampf(x - direction * length, 0.0, size.x)
		draw_line(Vector2(tail, y).round(), Vector2(x, y).round(), Color(0.86, 0.94, 1.0, alpha * (0.5 + i % 3 * 0.25)), 1.0)
