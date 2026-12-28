class_name FrameBurst
extends Sprite2D
## Короткая вспышка из нескольких кадров в ряд: пыль, удар. Сыграла — исчезла.

const TICKS_PER_FRAME := 3

var _tick: int = 0


func _init(sheet: Texture2D, frames: int) -> void:
	texture = sheet
	hframes = frames
	hide()


func play(point: Vector2, size: float = 1.0, angle: float = 0.0) -> void:
	position = point.round()
	scale = Vector2.ONE * size
	rotation = angle
	frame = 0
	_tick = 0
	show()


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	_tick += 1
	if _tick < TICKS_PER_FRAME:
		return
	_tick = 0
	if frame == hframes - 1:
		hide()
	else:
		frame += 1
