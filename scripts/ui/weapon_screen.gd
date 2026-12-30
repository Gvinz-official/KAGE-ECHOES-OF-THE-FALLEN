class_name WeaponScreen
extends Control
## Выбор оружия у стойки в додзё. Пока экран открыт, игра на паузе.

const ICON_SIZE := Vector2(60, 20)

@export var room_manager: RoomManager
@export var touch_controls: TouchControls

var _buttons: Array[Button] = []
var _close_requested: bool = false

@onready var _rows: VBoxContainer = $Panel/List/Scroll/Rows ## длинный список прокручивается сам
@onready var _mastery: Label = $Panel/List/Mastery
@onready var _close: Button = $Panel/List/Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)
	for id in WeaponArsenal.ORDER:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(560.0, 52.0)
		button.pressed.connect(_equip.bind(id))
		_rows.add_child(button)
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
	_buttons[maxi(WeaponArsenal.ORDER.find(room_manager.state.weapon), 0)].grab_focus()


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
		room_manager.current_room.weapons_requested.connect(open)


func _equip(id: StringName) -> void:
	var state := room_manager.state
	if not id in state.weapons:
		return
	if id != state.weapon:
		CombatEvents.sound_requested.emit(&"upgrade", room_manager.player.global_position)
		state.equip_weapon(id)
	_refresh()


func _refresh() -> void:
	var state := room_manager.state
	for i in _buttons.size():
		var id := WeaponArsenal.ORDER[i]
		var weapon := WeaponData.find(id)
		var is_found := id in state.weapons
		_buttons[i].icon = _pad(weapon.icon) if is_found else null
		_buttons[i].modulate.a = 1.0 if is_found else 0.5
		if is_found:
			_buttons[i].text = "%s%s   %s\n%s" % [tr(weapon.display_name),
				"  — " + tr("в руках") if id == state.weapon else "",
				tr("владение %d/%d") % [state.get_mastery_level(id), WeaponData.MASTERY_STEPS.size()], tr(weapon.description)]
		else:
			_buttons[i].text = "%s\n%s" % [tr("Не найдено"), tr(weapon.hint)]
	_mastery.text = _describe_mastery(state)


## Картинки разной длины получают одну ширину, чтобы текст стоял ровно.
func _pad(icon: Texture2D) -> Texture2D:
	var padded := AtlasTexture.new()
	padded.atlas = icon
	padded.region = Rect2(Vector2.ZERO, icon.get_size())
	var gap := ICON_SIZE - icon.get_size()
	padded.margin = Rect2((gap * 0.5).floor(), gap)
	return padded


func _describe_mastery(state: WorldState) -> String:
	var level := state.get_mastery_level(state.weapon)
	if level == WeaponData.MASTERY_STEPS.size():
		return tr("Этим оружием Рэй владеет полностью")
	return tr("Владение растёт в бою: %d из %d. Дальше — %s") % [state.mastery.get(state.weapon, 0),
		WeaponData.MASTERY_STEPS[level], tr(WeaponData.MASTERY_PERKS[level])]


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"map") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		_close_requested = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close_requested = visible
