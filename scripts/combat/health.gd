class_name Health
extends Node

signal changed(current: int, maximum: int)
signal died

@export var maximum: int = 100

var current: int


func _ready() -> void:
	restore()


func restore() -> void:
	current = maximum
	changed.emit(current, maximum)


## Прибавка сразу лечит на ту же величину.
func set_maximum(value: int) -> void:
	if current > 0:
		current = clampi(current + value - maximum, 1, value)
	maximum = value
	changed.emit(current, maximum)


## Поднять павшего с частью здоровья.
func raise(amount: int) -> void:
	current = clampi(amount, 1, maximum)
	changed.emit(current, maximum)


func heal(amount: int) -> void:
	if current > 0:
		current = mini(current + amount, maximum)
		changed.emit(current, maximum)


func damage(amount: int) -> void:
	if current <= 0:
		return
	current = maxi(current - amount, 0)
	changed.emit(current, maximum)
	if current == 0:
		died.emit()
