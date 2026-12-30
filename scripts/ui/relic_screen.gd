class_name RelicScreen
extends Control
## Выбор реликвий у полки в додзё. Нажатие надевает или снимает.
## Пока экран открыт, игра на паузе.

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var _buttons: Array[Button] = []
var _close_requested: bool = false

@onready var _grid: GridContainer = $Panel/List/Scroll/Grid
@onready var _slots: Label = $Panel/List/Slots
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)
	for id in RelicKeeper.ORDER:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(300.0, 56.0)
		button.pressed.connect(_toggle.bind(id))
		_grid.add_child(button)
		_buttons.append(button)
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
		room_manager.current_room.relics_requested.connect(open)


func _toggle(id: StringName) -> void:
	if room_manager.state.toggle_relic(id):
		CombatEvents.sound_requested.emit(&"upgrade", room_manager.player.global_position)
	_refresh()


func _refresh() -> void:
	var state := room_manager.state
	var worn := state.worn_relics.size()
	_slots.text = tr("Надето %d из %d") % [worn, state.get_relic_slots()]
	if state.relics.size() < WorldState.RELICS_FOR_SLOT:
		_slots.text += ". " + tr("Ещё одно место — за %d найденных реликвий") % WorldState.RELICS_FOR_SLOT
	elif worn == state.get_relic_slots():
		_slots.text += ". " + tr("Чтобы надеть другую, сначала снимите одну")
	for i in _buttons.size():
		var id := RelicKeeper.ORDER[i]
		var relic := RelicData.find(id)
		var is_found := id in state.relics
		var is_worn := id in state.worn_relics
		_buttons[i].icon = relic.icon if is_found else null
		_buttons[i].modulate.a = 1.0 if is_worn else 0.75 if is_found else 0.45
		_buttons[i].text = "%s%s\n%s" % [tr(relic.display_name), " — " + tr("надето") if is_worn else "",
			tr(relic.description)] \
			if is_found else "%s\n%s" % [tr("Не найдено"), tr(relic.hint)]


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"map") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close_requested = visible
