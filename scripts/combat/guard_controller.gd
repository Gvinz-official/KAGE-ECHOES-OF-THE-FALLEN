class_name GuardController
extends Node
## Блок и окно идеального парирования.

## Парирование срабатывает, если удар пришёл в первые тики после нажатия.
@export var parry_ticks: int = 9
## Окно при частом нажатии: «долбить» блок невыгодно.
@export var spam_parry_ticks: int = 3
@export var spam_interval: int = 28
## Прибавка к окну от сложности, у любого оружия одинаковая.
var parry_bonus: int = 0
## Доля урона, проходящая через блок.
@export_range(0.0, 1.0) var block_damage: float = 0.25

var _parry_left: int = 0
var _since_press: int = 1000


func reset() -> void:
	_parry_left = 0
	_since_press = 1000


func tick(frame: InputFrame) -> void:
	_parry_left = maxi(_parry_left - 1, 0)
	_since_press += 1
	if frame.is_pressed(InputFrame.Btn.BLOCK):
		_parry_left = maxi(parry_ticks + parry_bonus, spam_parry_ticks) if _since_press >= spam_interval else spam_parry_ticks
		_since_press = 0


func is_parrying() -> bool:
	return _parry_left > 0


## После удачного парирования следующее снова получает полное окно.
func parry_succeeded() -> void:
	_since_press = 1000
