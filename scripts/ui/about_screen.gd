class_name AboutScreen
extends Control
## «Об игре»: чем сделана и лицензии. Показывать лицензии движка и шрифта
## обязательно, поэтому экран не удалять.

const FONT_LICENSE := "res://assets/fonts/OFL.txt"

@onready var _text: RichTextLabel = $Panel/List/Text
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(hide)


func open() -> void:
	_text.text = _build_text() # каждый раз: язык могли сменить
	show()
	_text.scroll_to_line(0)
	_close.grab_focus()


func _build_text() -> String:
	var parts: PackedStringArray = [
		tr("KAGE: Echoes of the Fallen, версия %s") % ProjectSettings.get_setting("application/config/version"),
		tr("Игра не собирает никаких данных. Сеть нужна только для игры вдвоём по Wi-Fi."),
		tr("Сделано на Godot Engine — godotengine.org"),
		_unwrap(Engine.get_license_text()),
		tr("Шрифт Press Start 2P"),
		_unwrap(FileAccess.get_file_as_string(FONT_LICENSE)),
		tr("Части движка Godot, созданные другими авторами"),
	]
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part.parts:
			parts.append("%s\n© %s\n%s" % [part.name, "\n© ".join(piece.copyright),
				tr("Лицензия: %s") % piece.license])
	var licenses := Engine.get_license_info()
	for id: String in licenses:
		parts.append("%s\n\n%s" % [id, _unwrap(licenses[id])])
	return "\n\n".join(parts)


## Лицензии разбиты на короткие строки. Склеиваем их в абзацы по ширине экрана.
func _unwrap(text: String) -> String:
	var paragraphs: PackedStringArray = []
	for paragraph in text.replace("\r", "").split("\n\n", false):
		var lines: PackedStringArray = []
		for line in paragraph.split("\n", false):
			lines.append(line.strip_edges())
		paragraphs.append(" ".join(lines))
	return "\n\n".join(paragraphs)


## Вверх и вниз прокручивают текст: без этого с геймпада его не прочесть.
func _process(delta: float) -> void:
	if visible:
		var way := Input.get_axis(&"move_up", &"move_down")
		_text.get_v_scroll_bar().value += way * 300.0 * delta


func _input(event: InputEvent) -> void:
	if visible and event is InputEventScreenDrag:
		_text.get_v_scroll_bar().value -= (event as InputEventScreenDrag).relative.y
	elif visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		hide.call_deferred() # после начального экрана, иначе он закроет игру
