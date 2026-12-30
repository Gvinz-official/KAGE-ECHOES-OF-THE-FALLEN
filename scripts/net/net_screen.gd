class_name NetScreen
extends Control
## Окна поверх игры по сети: ждём второго, пауза, связь потеряна, итог.
## Пауза общая: открыл один — остановились оба.

var session: NetSession
var _is_over: bool = false

@onready var _panel: Control = $Panel
@onready var _title: Label = $Panel/Center/List/Title
@onready var _note: Label = $Panel/Center/List/Note
@onready var _resume: Button = $Panel/Center/List/Resume
@onready var _lobby: Button = $Panel/Center/List/Lobby
@onready var _exit: Button = $Panel/Center/List/Exit
@onready var _waiting: Label = $Waiting


func _ready() -> void:
	_resume.pressed.connect(func() -> void: session.set_hold(false))
	_lobby.pressed.connect(func() -> void: LanSetup.go_to_lobby(get_tree()))
	_exit.pressed.connect(func() -> void: LanSetup.go_to_title(get_tree()))


## Создаёт сеанс для сцены и ждёт, пока загрузится второй.
func open(simulation: NetSimulation) -> NetSession:
	show()
	session = NetSession.new()
	get_parent().get_parent().add_child(session)
	session.started.connect(_waiting.hide)
	session.waiting_changed.connect(func(on: bool) -> void: _waiting.visible = on and not _is_over)
	session.hold_changed.connect(_on_hold_changed)
	var link := LanLink.current
	link.lost.connect(_on_lost)
	link.received.connect(_on_received)
	_waiting.show()
	session.begin.call_deferred(link, simulation)
	return session


func go_back() -> void:
	if not _is_over and session.is_running:
		session.set_hold(not session.holds[session.side])


func show_result(title: String, note: String, color: Color) -> void:
	_is_over = true
	_waiting.hide()
	_open(title, note, color)
	_resume.hide()
	_lobby.show()
	_lobby.grab_focus()


func _open(title: String, note: String, color: Color = Color.WHITE) -> void:
	_title.text = title
	_title.add_theme_color_override(&"font_color", color)
	_note.text = note
	_note.visible = not note.is_empty()
	_panel.show()


func _on_hold_changed() -> void:
	if _is_over:
		return
	if not session.is_held():
		_panel.hide()
		get_viewport().gui_release_focus()
		return
	var is_mine := session.holds[session.side]
	_open(tr("Пауза"), "" if is_mine else tr("Паузу открыл второй игрок"))
	_resume.visible = is_mine
	_lobby.hide()
	(_resume if is_mine else _exit).grab_focus()


func _on_lost(reason: String) -> void:
	_is_over = true
	_waiting.hide()
	get_tree().paused = true
	_open(tr("Связь потеряна"), tr(reason))
	_resume.hide()
	_lobby.hide()
	_exit.grab_focus()


func _on_received(kind: LanLink.Kind, data: Variant) -> void:
	# Хозяин уже начал следующую игру, а мы ещё смотрим на итог.
	if kind == LanLink.Kind.START:
		LanSetup.play(LanSetup.from_dict(data), get_tree())
