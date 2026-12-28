class_name UpgradeScreen
extends Control
## Покупка улучшений за осколки. Пока экран открыт, игра на паузе.

@export var room_manager: RoomManager
@export var progression: PlayerProgression
@export var touch_controls: TouchControls

var _buttons: Array[Button] = []
var _close_requested: bool = false

@onready var _list: VBoxContainer = $Panel/List
@onready var _shards: Label = $Panel/List/Shards
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)
	for data in progression.upgrades:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(400.0, 46.0)
		button.pressed.connect(_buy.bind(data))
		_list.add_child(button)
		_buttons.append(button)
	_list.move_child(_close, -1)
	room_manager.room_entered.connect(func(_data: RoomData) -> void: _watch_room())
	_watch_room()


func open() -> void:
	if visible or room_manager.is_changing():
		return
	touch_controls.release_all()
	_refresh()
	show()
	get_tree().paused = true
	_buttons[0].grab_focus()


func close() -> void:
	if visible:
		hide()
		get_tree().paused = false


## Закрываем в конце кадра, после карты: иначе та же кнопка сразу её откроет.
func _process(_delta: float) -> void:
	if _close_requested:
		_close_requested = false
		close()


func _watch_room() -> void:
	if room_manager.current_room != null:
		room_manager.current_room.upgrades_requested.connect(open)


func _buy(data: UpgradeData) -> void:
	CombatEvents.sound_requested.emit(&"upgrade", room_manager.player.global_position)
	room_manager.state.buy_upgrade(data)
	_refresh()


func _refresh() -> void:
	var state := room_manager.state
	_shards.text = tr("Осколки: %d") % state.shards
	for i in _buttons.size():
		var data := progression.upgrades[i]
		var level := mini(state.get_upgrade_level(data.id), data.costs.size())
		var is_full := level == data.costs.size()
		_buttons[i].text = "%s  %d/%d   —   %s\n%s" % [tr(data.display_name), level, data.costs.size(),
			tr("освоено") if is_full else tr("%d оск.") % data.costs[level], tr(data.description)]
		# Не disabled: иначе с геймпада нельзя прочитать, чего не хватает.
		_buttons[i].modulate.a = 0.5 if is_full or state.shards < data.costs[level] else 1.0


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"map") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close_requested = visible
