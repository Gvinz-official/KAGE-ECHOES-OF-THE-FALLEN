class_name LastWord
extends Node
## Когда Палач опускает меч, начинает настоящий финал.
## Если Палач побеждён раньше, вместо него в зале стоит клинок: финал можно
## увидеть ещё раз (или впервые, если игру закрыли сразу после боя).

const PAUSE := 130

@export var boss: Boss
@export var altar: EndingAltar

var _left: int = 0

@onready var _room := owner as Room


func _ready() -> void:
	_show_altar(false)
	# Побеждённого босса RoomManager убирает сразу после загрузки комнаты.
	_check.call_deferred()


func _check() -> void:
	if is_instance_valid(boss):
		boss.defeated.connect(func() -> void: _left = PAUSE)
	else:
		_show_altar(true)


func _show_altar(is_shown: bool) -> void:
	altar.visible = is_shown
	altar.process_mode = PROCESS_MODE_INHERIT if is_shown else PROCESS_MODE_DISABLED


func _physics_process(_delta: float) -> void:
	if _left == 0:
		return
	_left -= 1
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if _left > 0 or player.health.current == 0: # погиб вместе с Палачом
		return
	_room.state.set_flag(altar.ending.flag)
	_room.ending_requested.emit(altar.ending, (player.global_position + boss.global_position) * 0.5)
