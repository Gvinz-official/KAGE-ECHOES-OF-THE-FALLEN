class_name LanLobby
extends Control
## Мультиплеер: сюжет на двоих или PvP → создать или найти игру → комната ожидания.
## Главу, арену и число побед выбирает хозяин, оружие — каждый себе.

var _setup := LanSetup.new()
var _link: LanLink
var _finder: LanFinder

@onready var _choice: Control = $Choice
@onready var _one_device: Button = $Search/OneDevice
@onready var _search: Control = $Search
@onready var _create: Button = $Search/Create
@onready var _found: VBoxContainer = $Search/Found
@onready var _empty: Label = $Search/Empty
@onready var _address: LineEdit = $Search/Manual/Address
@onready var _join: Button = $Search/Manual/Join
@onready var _notice: Label = $Notice
@onready var _room: Control = $Room
@onready var _mode: Button = $Room/Mode
@onready var _place: Button = $Room/Place
@onready var _about: Label = $Room/About
@onready var _names: Array[Label] = [$Room/Sides/One/Name, $Room/Sides/Two/Name]
@onready var _weapons: Array[Button] = [$Room/Sides/One/Weapon, $Room/Sides/Two/Weapon]
@onready var _figures: Array[AnimatedSprite2D] = [$Room/Sides/One/Place/Figure, $Room/Sides/Two/Place/Figure]
@onready var _start: Button = $Room/Start
@onready var _back: Button = $Back


func _ready() -> void:
	_link = LanLink.open(get_tree())
	_link.joined.connect(_on_joined)
	_link.lost.connect(_on_lost)
	_link.received.connect(_on_received)
	_finder = LanFinder.new()
	add_child(_finder)
	_finder.changed.connect(_show_found)
	($Choice/Cards/Story/Button as Button).pressed.connect(_choose.bind(LanSetup.Mode.CHAPTERS))
	($Choice/Cards/Duel/Button as Button).pressed.connect(_choose.bind(LanSetup.Mode.VERSUS))
	_one_device.pressed.connect(func() -> void:
		get_tree().change_scene_to_file(LanSetup.SCENES[LanSetup.Mode.VERSUS]))
	_create.pressed.connect(_on_create_pressed)
	_join.pressed.connect(func() -> void: _connect(_address.text.strip_edges(), LanLink.PORT))
	_address.text_submitted.connect(func(_text: String) -> void: _join.pressed.emit())
	_mode.pressed.connect(func() -> void:
		_setup.mode = (_setup.mode + 1) % LanSetup.Mode.size() as LanSetup.Mode
		_on_setup_changed())
	_place.pressed.connect(func() -> void:
		if _setup.mode == LanSetup.Mode.CHAPTERS:
			_setup.chapter = (_setup.chapter + 1) % CoopChapter.PATHS.size()
		else:
			_setup.arena = (_setup.arena + 1) % VersusConfig.ARENAS.size()
		_on_setup_changed())
	for side in 2:
		_weapons[side].pressed.connect(_on_weapon_pressed)
	_start.pressed.connect(_on_start_pressed)
	_back.pressed.connect(go_back)
	_setup = LanSetup.from_dict(LanSetup.last.to_dict())
	if _link.is_joined: # вернулись после игры
		_open_room()
		_on_joined()
	else:
		_open_choice()


func go_back() -> void:
	if _room.visible:
		_link.close()
		_open_search()
	elif _search.visible:
		_open_choice()
	else:
		LanSetup.go_to_title(get_tree())


func _open_choice() -> void:
	_link.close()
	_finder.stop()
	_room.hide()
	_search.hide()
	_choice.show()
	_notice.text = ""
	(($Choice/Cards/Story/Button if _setup.mode == LanSetup.Mode.CHAPTERS else $Choice/Cards/Duel/Button) as Button).grab_focus()


func _choose(mode: LanSetup.Mode) -> void:
	_setup.mode = mode
	_open_search()


static func get_mode_name(mode: LanSetup.Mode) -> String:
	return "Сюжет на двоих" if mode == LanSetup.Mode.CHAPTERS else "PvP на арене"


func _open_search(message: String = "") -> void:
	_room.hide()
	_choice.hide()
	_search.show()
	_one_device.visible = _setup.mode == LanSetup.Mode.VERSUS
	_notice.text = message
	_finder.search()
	_show_found()
	_create.grab_focus()


func _open_room() -> void:
	_search.hide()
	_choice.hide()
	_room.show()
	_notice.text = ""
	_refresh()


func _on_create_pressed() -> void:
	if _link.host() != OK:
		_notice.text = "Не получилось создать игру. Закройте другие копии игры"
		return
	# По имени устройства второй игрок узнаёт, чья это игра.
	_finder.announce(_link.port, _get_device_name(), _setup.mode)
	_open_room()


static func _get_device_name() -> String:
	var device := OS.get_model_name()
	if device == "GenericDevice" or device.is_empty():
		device = OS.get_name()
	return device.replace("|", " ").left(24)


func _connect(address: String, port: int) -> void:
	if not address.is_valid_ip_address():
		_notice.text = "Введите адрес с экрана второго игрока, например 192.168.0.5"
		return
	_notice.text = "Подключаемся…"
	if _link.join(address, port) != OK:
		_notice.text = "Не получилось подключиться"


func _show_found() -> void:
	for child in _found.get_children():
		child.queue_free()
	for game in _finder.games:
		var button := Button.new()
		button.text = "%s — %s (%s)" % [tr(get_mode_name(game.mode)), game.title, game.address]
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.pressed.connect(_connect.bind(game.address, game.port))
		_found.add_child(button)
	_empty.visible = _finder.games.is_empty()


func _on_joined() -> void:
	_finder.stop()
	_open_room()
	if _link.is_host:
		_send_setup()
	else:
		_link.send(LanLink.Kind.CHOICE, _setup.weapons[1])


func _on_lost(reason: String) -> void:
	_link.close()
	_open_search(reason)


func _on_received(kind: LanLink.Kind, data: Variant) -> void:
	match kind:
		LanLink.Kind.SETUP:
			var mine := _setup.weapons[1]
			_setup = LanSetup.from_dict(data)
			_setup.weapons[1] = mine
			_refresh()
		LanLink.Kind.CHOICE:
			_setup.weapons[1 if _link.is_host else 0] = LanSetup.check_weapon(data)
			if _link.is_host:
				_send_setup()
			_refresh()
		LanLink.Kind.START:
			LanSetup.play(LanSetup.from_dict(data), get_tree())


func _on_weapon_pressed() -> void:
	var side := _link.get_side()
	_setup.weapons[side] = LanSetup.next_weapon(_setup.weapons[side])
	if _link.is_host:
		_send_setup()
	else:
		_link.send(LanLink.Kind.CHOICE, _setup.weapons[side])
	_refresh()


func _on_setup_changed() -> void:
	_finder.mode = _setup.mode
	_send_setup()
	_refresh()


func _send_setup() -> void:
	_link.send(LanLink.Kind.SETUP, _setup.to_dict())


func _on_start_pressed() -> void:
	_link.send(LanLink.Kind.START, _setup.to_dict())
	LanSetup.play(_setup, get_tree())


func _refresh() -> void:
	var is_host := _link.is_host
	var is_chapters := _setup.mode == LanSetup.Mode.CHAPTERS
	_mode.text = get_mode_name(_setup.mode)
	if is_chapters:
		var chapter := CoopChapter.find(_setup.chapter)
		_place.text = tr("Глава %d: %s") % [_setup.chapter + 1, tr(chapter.title)]
		_about.text = tr(chapter.about)
		if CoopChapter.is_done(chapter.id):
			_place.text += " · " + tr("пройдена")
	else:
		_place.text = tr("Арена: %s") % tr(VersusConfig.ARENAS[_setup.arena].display_name)
		_about.text = tr("Кто первым выиграет два раунда")
	for button: Button in [_mode, _place]:
		button.disabled = not is_host
	for side in 2:
		var weapon := WeaponData.find(_setup.weapons[side])
		var is_me := side == _link.get_side()
		var is_here := is_me or _link.is_joined
		_names[side].text = tr("Вы") if is_me else (tr("Напарник") if is_here else tr("Ждём…"))
		_weapons[side].text = tr("Оружие: %s") % tr(weapon.display_name) if is_here else "—"
		_weapons[side].disabled = not is_me
		_figures[side].visible = is_here
		_figures[side].sprite_frames = weapon.frames
		_figures[side].play(&"idle")
	_figures[0].material = CoopRun.AKIRA if is_chapters else null
	_start.disabled = not is_host or not _link.is_joined
	_start.text = "Начать" if is_host else "Начинает хозяин игры"
	if is_host and not _link.is_joined:
		var addresses := LanFinder.get_addresses()
		_notice.text = tr("Ждём второго игрока. Адрес этого устройства: %s") % addresses[0] if not addresses.is_empty() \
			else tr("Нет сети. Включите Wi-Fi или раздайте его с телефона")
	else:
		_notice.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
