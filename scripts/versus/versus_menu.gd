class_name VersusMenu
extends Control
## Выбор перед боем: оружие и управление каждого, арена, длина матча.

signal start_requested(config: VersusConfig)
signal exit_requested

var config: VersusConfig

@onready var _weapons: Array[Button] = [$Sides/One/Weapon, $Sides/Two/Weapon]
@onready var _schemes: Array[Button] = [$Sides/One/Scheme, $Sides/Two/Scheme]
@onready var _hints: Array[Label] = [$Sides/One/Hint, $Sides/Two/Hint]
@onready var _figures: Array[AnimatedSprite2D] = [$Sides/One/Place/Figure, $Sides/Two/Place/Figure]
@onready var _arena: Button = $Bottom/Match/Arena
@onready var _wins: Button = $Bottom/Match/Wins
@onready var _start: Button = $Bottom/Go/Start
@onready var _notice: Label = $Bottom/Notice


func _ready() -> void:
	for side in 2:
		_weapons[side].pressed.connect(func() -> void:
			config.next_weapon(side)
			refresh())
		_schemes[side].pressed.connect(func() -> void:
			config.next_scheme(side)
			refresh())
	_arena.pressed.connect(func() -> void:
		config.next_arena()
		refresh())
	_wins.pressed.connect(func() -> void:
		config.next_wins()
		refresh())
	_start.pressed.connect(func() -> void: start_requested.emit(config))
	($Bottom/Go/Exit as Button).pressed.connect(exit_requested.emit)
	Input.joy_connection_changed.connect(_on_joy_changed)


func open() -> void:
	config = VersusConfig.get_last()
	refresh()
	show()
	if _start.disabled:
		_weapons[0].grab_focus()
	else:
		_start.grab_focus()


## Геймпад подключили или вынули прямо в меню.
func _on_joy_changed(_device: int, _connected: bool) -> void:
	if visible:
		config.check_schemes()
		refresh()


func refresh() -> void:
	for side in 2:
		var weapon := WeaponData.find(config.weapons[side])
		_weapons[side].text = tr("Оружие: %s") % tr(weapon.display_name)
		_schemes[side].text = tr(VersusInputSource.NAMES[config.schemes[side]])
		_hints[side].text = VersusInputSource.get_hint(config.schemes[side])
		_figures[side].sprite_frames = weapon.frames
		_figures[side].play(&"idle")
	_arena.text = tr("Арена: %s") % tr(VersusConfig.ARENAS[config.arena].display_name)
	_wins.text = tr("До побед: %d") % config.wins
	_start.disabled = not config.is_ready()
	_notice.text = "Подключите геймпад для второго игрока" if _start.disabled else ""
