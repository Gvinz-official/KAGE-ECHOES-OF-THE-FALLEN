class_name UpPrompt
extends Area2D
## Общее у предметов, которыми пользуются, нажав «вверх» рядом с ними.

var _player: Player
var _was_up: bool = true

@onready var _hint: Label = $Hint
@onready var _room := owner as Room


func _ready() -> void:
	_hint.hide()
	_hint.z_index = 3 # выше света комнаты
	# На светлом небе порта без обводки не прочесть.
	_hint.add_theme_color_override(&"font_outline_color", Color(0.04, 0.04, 0.09))
	_hint.add_theme_constant_override(&"outline_size", 6)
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
		_use()
	_was_up = is_up


## Язык сменили в настройках: надпись, собранную из частей, нужно собрать заново.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_hint()


## Для наследников: составить надпись. Готовую надпись из сцены Godot переведёт сам.
func _update_hint() -> void:
	pass


## Для наследников: что происходит по нажатию.
func _use() -> void:
	pass
