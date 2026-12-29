class_name UiSounds
extends Node
## Звуки кнопок. Положите узел рядом с экраном: он сам найдёт все кнопки
## у своего родителя.

var _move := AudioStreamPlayer.new()
var _confirm := AudioStreamPlayer.new()


func _ready() -> void:
	_setup(_move, &"ui_move")
	_setup(_confirm, &"ui_confirm")
	_connect_buttons.call_deferred()


func _setup(player: AudioStreamPlayer, sound: StringName) -> void:
	player.stream = SoundBank.get_stream(sound)
	player.volume_db = SoundBank.VOLUMES[sound]
	player.bus = &"SFX"
	add_child(player)


func _connect_buttons() -> void:
	for node in get_parent().find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		button.focus_entered.connect(_play.bind(_move))
		button.pressed.connect(_play.bind(_confirm))


## Кнопка могла уже сменить сцену, тогда играть негде.
func _play(player: AudioStreamPlayer) -> void:
	if player.is_inside_tree():
		player.play()
