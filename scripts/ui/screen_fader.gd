class_name ScreenFader
extends ColorRect
## Чёрная шторка для переходов между комнатами.


func _ready() -> void:
	# Карта ставит игру на паузу, а затемнение должно закончиться.
	process_mode = Node.PROCESS_MODE_ALWAYS
	color.a = 0.0


func fade_out(duration: float) -> void:
	await _fade_to(1.0, duration)


func fade_in(duration: float) -> void:
	await _fade_to(0.0, duration)


func _fade_to(alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, ^"color:a", alpha, duration)
	await tween.finished
