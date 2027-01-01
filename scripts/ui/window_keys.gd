class_name WindowKeys
extends Node
## F11 включает и выключает полный экран в любом месте игры.
## Узел один на всю игру, его добавляет GameSettings.

const NAME := "WindowKeys"


## Полный экран есть только у окна на компьютере.
static func is_supported() -> bool:
	return not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


static func install() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if not is_supported() or tree == null or tree.root.has_node(NAME):
		return
	var keys := WindowKeys.new()
	keys.name = NAME
	keys.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(keys)


static func set_fullscreen(on: bool) -> void:
	if is_supported():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F11:
		var settings := GameSettings.get_current()
		settings.fullscreen = not settings.fullscreen
		settings.save()
		get_viewport().set_input_as_handled()
