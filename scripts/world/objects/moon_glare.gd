class_name MoonGlare
extends Node2D
## Взгляд красной луны: время от времени её свет выжигает всё под открытым небом.
## Спастись можно под крышей или под куполом Эхо. Клинком свет не остановить.
##
## Точка узла — левый верхний угол зоны. Куда свет не доходит, узел узнаёт сам:
## лучи идут сверху и упираются в плитки. Время считается тиками.

const COLUMN := 8.0
const ROOF_MASK := 3 ## стены и тонкие платформы

@export var size: Vector2 = Vector2(640.0, 320.0)
@export var attack: AttackData
@export var calm_ticks: int = 170
@export var warn_ticks: int = 60
@export var burn_ticks: int = 60
@export var offset_ticks: int = 0

var _tick: int = 0
var _has_burned: bool = false
var _depths: PackedFloat32Array = []
var _light: PackedVector2Array = []

## Свет падает сверху, поэтому стоит за спиной Рэя: блок от него не помогает.
@onready var _ray: Node2D = $Ray


func _ready() -> void:
	z_index = 5


func _physics_process(_delta: float) -> void:
	if _depths.is_empty():
		_measure()
	_tick += 1
	queue_redraw()
	var moment := _get_moment()
	if moment == calm_ticks:
		_has_burned = false
		CombatEvents.sound_requested.emit(&"warning", global_position + size * 0.5)
	elif moment == calm_ticks + warn_ticks:
		CombatEvents.sound_requested.emit(&"moon_burn", global_position + size * 0.5)
	if is_burning() and not _has_burned:
		_burn()


func is_burning() -> bool:
	return _get_moment() >= calm_ticks + warn_ticks


## Достаёт ли свет до точки (в координатах комнаты).
func is_lit(point: Vector2) -> bool:
	var local := point - global_position
	if local.x < 0.0 or local.x >= size.x or local.y < 0.0 or local.y > size.y or _depths.is_empty():
		return false
	return local.y <= _depths[int(local.x / COLUMN)]


func _get_moment() -> int:
	return (_tick + offset_ticks) % (calm_ticks + warn_ticks + burn_ticks)


func _burn() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not is_lit(player.global_position + Vector2(0.0, -16.0)):
		return
	_ray.global_position = player.global_position - Vector2(player.movement.facing * 8.0, 40.0)
	var hit := HitInfo.new()
	hit.attacker = _ray
	hit.attack = attack
	hit.damage = attack.damage
	hit.facing = -player.movement.facing
	_has_burned = player.combat.hurtbox.receive(hit) != HitInfo.Result.IGNORED


func _measure() -> void:
	var space := get_world_2d().direct_space_state
	for i in ceili(size.x / COLUMN):
		var from := global_position + Vector2((i + 0.5) * COLUMN, 0.0)
		var ray := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, size.y), ROOF_MASK)
		ray.hit_from_inside = true
		var found := space.intersect_ray(ray)
		_depths.append(size.y if found.is_empty() else (found.position as Vector2).y - global_position.y)


func _draw() -> void:
	var moment := _get_moment()
	if moment < calm_ticks or _depths.is_empty():
		return
	var color := Color(1.0, 0.2, 0.24, 0.05 + 0.13 * float(moment - calm_ticks) / warn_ticks)
	if is_burning():
		var left := calm_ticks + warn_ticks + burn_ticks - moment
		color = Color(1.0, 0.3, 0.28, minf(0.46 + sin(_tick * 0.7) * 0.05, left / 16.0))
	var start := 0
	for i in range(1, _depths.size() + 1): # соседние столбцы одной высоты рисуются вместе
		if i < _depths.size() and is_equal_approx(_depths[i], _depths[start]):
			continue
		if _depths[start] > 4.0:
			var rect := Rect2(start * COLUMN, 0.0, (i - start) * COLUMN, _depths[start])
			draw_rect(rect, color)
			draw_rect(Rect2(rect.position.x, rect.end.y - 2.0, rect.size.x, 2.0), Color(1.0, 0.6, 0.5, color.a * 1.6))
		start = i
