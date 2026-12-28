class_name UpgradeAltar
extends Area2D
## Алтарь клинка в додзё. Рядом с ним «вверх» открывает экран улучшений.

var _player: Player
var _was_up: bool = true

@onready var _hint: Label = $Hint
@onready var _room := owner as Room


func _ready() -> void:
	_hint.hide()
	body_entered.connect(func(body: Node2D) -> void:
		_player = body as Player
		_was_up = true
		_hint.visible = _player != null)
	body_exited.connect(func(_body: Node2D) -> void:
		_player = null
		_hint.hide())


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	var is_up := _player.movement.input_y < 0
	if is_up and not _was_up and _player.is_on_floor() and _player.combat.state == PlayerCombat.State.FREE:
		_room.upgrades_requested.emit()
	_was_up = is_up


func _draw() -> void:
	draw_rect(Rect2(-22, -5, 44, 5), Color(0.24, 0.16, 0.18))
	draw_rect(Rect2(-17, -14, 34, 9), Color(0.32, 0.21, 0.22))
	draw_rect(Rect2(-17, -14, 34, 1), Color(0.6, 0.42, 0.34))
	for x: int in [-11, 11]:
		draw_line(Vector2(x, -14), Vector2(x, -24), Color(0.4, 0.27, 0.25), 2.0)
	draw_line(Vector2(-20, -23), Vector2(21, -26), Color(0.72, 0.88, 1.0), 2.0)
	draw_line(Vector2(-20, -23), Vector2(-12, -23.6), Color(0.45, 0.12, 0.2), 3.0)
	draw_circle(Vector2(4, -25), 9.0, Color(0.5, 0.75, 1.0, 0.12))
