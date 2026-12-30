class_name WindLift
extends Node2D
## Поток ветра, который несёт раскрытое «Бумажное крыло»: вверх, вбок или наискосок.
## Того, кто без крыла, он не трогает. Точка узла — левый верхний угол. Время — в тиках.

const LEAVES := 22

@export var size: Vector2 = Vector2(64.0, 240.0)
## Скорость потока, пикселей в секунду. Минус — вверх.
@export var flow: Vector2 = Vector2(0.0, -120.0)
## Поток дует не всё время: столько тиков дует и столько молчит. Ноль — дует всегда.
@export var blow_ticks: int = 0
@export var calm_ticks: int = 0
@export var shift: int = 0
@export var color: Color = Color(1.0, 0.97, 0.86)

var _tick: int = 0


func _ready() -> void:
	z_index = 2


func _physics_process(_delta: float) -> void:
	_tick += 1
	queue_redraw()
	if not is_blowing():
		return
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		_carry(player)
		if player.echo.echo.is_present():
			_carry(player.echo.echo)


func is_blowing() -> bool:
	return blow_ticks == 0 or (_tick + shift) % (blow_ticks + calm_ticks) < blow_ticks


func _carry(fighter: Fighter) -> void:
	if Rect2(global_position, size).has_point(fighter.global_position + Vector2(0.0, -16.0)):
		blow(fighter.movement, flow)


## Общее с проверкой проходимости (tools/qa/reach.gd).
static func blow(movement: MovementController, wind: Vector2) -> void:
	movement.lift = maxf(-wind.y, 0.0)
	if movement.is_winging():
		movement.drift = wind.x


func _draw() -> void:
	var strength := 1.0 if is_blowing() else 0.22
	var way := flow.normalized()
	var side := way.orthogonal()
	var along := absf(way.x) * size.x + absf(way.y) * size.y
	var across := absf(way.y) * size.x + absf(way.x) * size.y
	for i in LEAVES:
		var part := fposmod(i * 0.381 + _tick / 60.0 * flow.length() * (0.7 + i % 4 * 0.14) / along, 1.0)
		var wave := sin(_tick * 0.05 + i * 1.7) * 5.0
		var at := size * 0.5 + way * (part - 0.5) * along + side * ((fposmod(i * 0.618, 1.0) - 0.5) * (across - 14.0) + wave)
		var alpha := sin(part * PI) * strength
		if i % 4 == 0: # листок чая
			var turn := _tick * 0.09 + i
			draw_line((at - Vector2.from_angle(turn) * 2.5).round(), (at + Vector2.from_angle(turn) * 2.5).round(), Color(0.45, 0.68, 0.3, alpha), 2.0)
		else:
			draw_line((at - way * (8.0 + i % 3 * 7.0)).round(), at.round(), Color(color, alpha * 0.42), 1.0)
