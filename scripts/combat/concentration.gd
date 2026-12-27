class_name Concentration
extends Node
## Ресурс мастерства: растёт за парирование, точное уклонение и комбо.

signal changed(current: int, maximum: int)

const MAXIMUM := 100

var current: int = 0


func add(amount: int) -> void:
	_set_value(current + amount)


func has(amount: int) -> bool:
	return current >= amount


func spend(amount: int) -> void:
	_set_value(current - amount)


func reset() -> void:
	_set_value(0)


func _set_value(value: int) -> void:
	value = clampi(value, 0, MAXIMUM)
	if value != current:
		current = value
		changed.emit(current, MAXIMUM)
