class_name EchoInputSource
extends InputSource
## Отдаёт бойцу команды из записи. Когда запись кончилась — пустые кадры.

@export var fighter: Fighter

var _recording: EchoRecording
var _mirror: int = 1
var _tick: int = 0


func play(recording: EchoRecording, mirror: int) -> void:
	_recording = recording
	_mirror = mirror
	_tick = 0


func is_finished() -> bool:
	return _recording == null or _tick >= _recording.size()


func next_frame() -> InputFrame:
	# Пока Эхо замерло от попадания, запись ждёт вместе с ним.
	if is_finished() or fighter.is_frozen():
		return InputFrame.new()
	_tick += 1
	return _recording.get_frame(_tick - 1, _mirror)
