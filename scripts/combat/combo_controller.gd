class_name ComboController
extends Node
## Помнит нажатие удара и решает, какой удар серии будет следующим.

## Сколько тиков помним нажатие, сделанное слишком рано.
const BUFFER_TICKS := 12
## Сколько тиков после конца удара серию ещё можно продолжить.
const LINK_TICKS := 14

@export var weapon: WeaponData

## Уровень владения оружием. Меняется вместе с ним.
var mastery: int = 0

var _button: int = 0
var _buffer_left: int = 0
var _last: AttackData
var _link_left: int = 0


func reset() -> void:
	_buffer_left = 0
	_last = null
	_link_left = 0


func tick(frame: InputFrame, attacking: bool) -> void:
	_buffer_left = maxi(_buffer_left - 1, 0)
	if not attacking:
		_link_left = maxi(_link_left - 1, 0)
		if _link_left == 0:
			_last = null
	if frame.is_pressed(InputFrame.Btn.HEAVY):
		_remember(InputFrame.Btn.HEAVY)
	elif frame.is_pressed(InputFrame.Btn.LIGHT):
		_remember(InputFrame.Btn.LIGHT)


func wants_attack() -> bool:
	return _buffer_left > 0


func wants_heavy() -> bool:
	return wants_attack() and _button == InputFrame.Btn.HEAVY


## Продолжение текущей серии или пусто.
func get_link() -> StringName:
	if _last == null or not wants_attack():
		return &""
	return _last.next_heavy if wants_heavy() else _last.next_light


## Удар начался: нажатие использовано, серия продолжается от него.
func commit(attack: AttackData) -> void:
	_buffer_left = 0
	_last = attack
	_link_left = LINK_TICKS + (WeaponData.MASTERY_LINK_TICKS if mastery >= 2 else 0)


func _remember(button: InputFrame.Btn) -> void:
	_button = button
	_buffer_left = BUFFER_TICKS
