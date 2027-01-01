class_name WaterZone
extends Node2D
## Вода на рисовых полях. По мелкой бежать тяжело, но прыжок и рывок не вязнут.
## Глубокая вода Рэя не держит: он теряет немного здоровья и оказывается там,
## где в последний раз твёрдо стоял. Эхо в ней растворяется.
##
## Точка узла — левый верхний угол, верхняя кромка — поверхность.
const WADE := 0.62
const DROWN_DAMAGE := 12
## На сколько уйти под воду, чтобы глубина забрала.
const DROWN_DEPTH := 22.0
const SPLASH_SPEED := 90.0

@export var size: Vector2 = Vector2(160.0, 16.0)
@export var is_deep: bool = false
## Не вода, а тушь Бумажного города.
@export var is_ink: bool = false

var _dry: Dictionary[Player, Vector2] = {}
var _wet: Dictionary[Fighter, bool] = {}


func _ready() -> void:
	z_index = 2 # перед бойцами и поверх света комнаты


func _physics_process(_delta: float) -> void:
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		_check(player)
		if player.echo.echo.is_present():
			_check(player.echo.echo)
		if is_deep and player.is_on_floor() and _is_solid_ground(player):
			_dry[player] = player.global_position
	queue_redraw()


## Рэй стоит на земле, а не на подъёмнике или листе: к возвращению их уже не будет.
func _is_solid_ground(player: Player) -> bool:
	for i in player.get_slide_collision_count():
		var hit := player.get_slide_collision(i)
		if hit.get_normal().y < -0.7:
			return not (hit.get_collider() is AnimatableBody2D or hit.get_collider() is PaperPiece)
	return false


func _check(fighter: Fighter) -> void:
	var feet := fighter.global_position - global_position
	var is_in := feet.x > 0.0 and feet.x < size.x and feet.y > 2.0 and feet.y <= size.y + 2.0
	if is_in and not _wet.get(fighter, false) and absf(fighter.velocity.y) > SPLASH_SPEED:
		CombatEvents.sound_requested.emit(&"splash", fighter.global_position)
	_wet[fighter] = is_in
	if not is_in:
		return
	fighter.movement.wade = WADE
	if is_deep and feet.y >= DROWN_DEPTH:
		_drown(fighter)


func _drown(fighter: Fighter) -> void:
	var echo := fighter as Echo
	if echo != null:
		echo.dissolve.call_deferred()
		return
	var player := fighter as Player
	if not _dry.has(player) or player.combat.state == PlayerCombat.State.DEAD:
		return
	CombatEvents.sound_requested.emit(&"splash", player.global_position)
	player.place_at(_dry[player], 0)
	player.combat.drown(DROWN_DAMAGE)


## Вода повторяет закат: светлая кромка, блики бегут, внизу темнее.
func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.001
	var top := Color(0.85, 0.36, 0.28, 0.42) if not is_deep else Color(0.62, 0.2, 0.26, 0.6)
	var low := Color(0.3, 0.1, 0.2, 0.5) if not is_deep else Color(0.1, 0.03, 0.12, 0.94)
	if is_ink:
		top = Color(0.2, 0.17, 0.42, 0.85)
		low = Color(0.03, 0.02, 0.1, 0.98)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)], [top, top, low, low])
	var x := 0.0
	while x < size.x:
		var wave := sin(x * 0.09 + time * 1.7) + sin(x * 0.041 - time * 1.1)
		draw_rect(Rect2(x, roundf(wave * 0.8), minf(8.0, size.x - x), 1.0), Color(Color(0.66, 0.64, 1.0) if is_ink else Color(1.0, 0.8, 0.6), 0.6 + wave * 0.12))
		x += 8.0
	for i in int(size.x / 22.0): # блики
		var part := fposmod(i * 0.618 + time * 0.02, 1.0)
		var y := 4.0 + fposmod(i * 0.37, 1.0) * maxf(minf(size.y, 40.0) - 7.0, 1.0)
		var length := 5.0 + 6.0 * absf(sin(time * 1.3 + i))
		draw_rect(Rect2(minf(part * size.x, size.x - length), y, length, 1.0), Color(Color(0.6, 0.6, 1.0) if is_ink else Color(1.0, 0.72, 0.5), 0.3))
