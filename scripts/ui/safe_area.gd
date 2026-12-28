class_name SafeArea
extends Node
## Сдвигает элементы вправо из-под выреза камеры на краю экрана.

@export var controls: Array[Control]

var _applied: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var left := get_margins(get_viewport()).x
	for control in controls:
		control.position.x += left - _applied
	_applied = left


## x — отступ слева, y — справа, в пикселях игры (а не телефона).
static func get_margins(viewport: Viewport) -> Vector2:
	var window := Vector2(DisplayServer.window_get_size())
	if not OS.has_feature("mobile") or window.x <= 0.0:
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	return convert_margins(safe, window, viewport.get_visible_rect().size.x)


static func convert_margins(safe: Rect2i, window: Vector2, game_width: float) -> Vector2:
	if safe.size.x <= 0:
		return Vector2.ZERO
	var scale := game_width / window.x
	return Vector2(maxf(safe.position.x, 0.0), maxf(window.x - safe.end.x, 0.0)) * scale
