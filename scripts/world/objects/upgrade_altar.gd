class_name UpgradeAltar
extends Area2D
## Алтарь клинка в додзё. Рядом с ним «вверх» открывает экран улучшений.

const ALTAR := preload("res://assets/objects/upgrade_altar.png")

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
	Glow.draw(self, Vector2(4, -26), 30.0, Color(0.4, 0.65, 1.0, 0.35))
	draw_texture(ALTAR, Vector2(-24, -32))
