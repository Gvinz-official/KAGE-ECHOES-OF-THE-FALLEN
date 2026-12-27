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


func damage(amount: int) -> void:
	if current <= 0:
		return
	current = maxi(current - amount, 0)
	changed.emit(current, maximum)
	if current == 0:
		died.emit()
