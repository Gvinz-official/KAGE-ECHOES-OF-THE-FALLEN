class_name LessonBoard
extends MemoryStone
## Табличка в учебном дворе. Кнопка в тексте пишется {jump}: имя подставит
## InputNames — своё для клавиатуры, геймпада и экрана телефона.

const WOOD := Color(0.34, 0.22, 0.17)
const WOOD_LIGHT := Color(0.52, 0.35, 0.24)
const WOOD_DARK := Color(0.15, 0.09, 0.1)

var _device: int = -1


func _process(_delta: float) -> void:
	if _device != InputNames.device:
		_device = InputNames.device
		_label.text = InputNames.fill(text)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_device = -1


func _draw() -> void:
	draw_rect(Rect2(-3, -30, 6, 30), WOOD_DARK)
	draw_rect(Rect2(-2, -30, 3, 30), WOOD)
	draw_rect(Rect2(-17, -42, 34, 22), WOOD_DARK)
	draw_rect(Rect2(-16, -41, 32, 20), WOOD)
	draw_rect(Rect2(-16, -41, 32, 1), WOOD_LIGHT)
	draw_rect(Rect2(-16, -32, 32, 1), WOOD_DARK)
	for row: Array in [[-38, -11, 19], [-35, -11, 14], [-29, -11, 21], [-26, -11, 9]]:
		draw_rect(Rect2(row[1], row[0], row[2], 1), Color(0.86, 0.78, 0.62))
