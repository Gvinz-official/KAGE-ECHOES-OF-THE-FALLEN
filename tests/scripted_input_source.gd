class_name ScriptedInputSource
extends InputSource
## Источник команд для тестов: сценарий задаёт кадр функцией от номера тика.

## func(tick: int, frame: InputFrame) -> void
var script_fn: Callable
var tick: int = 0


func play(fn: Callable) -> void:
	script_fn = fn
	tick = 0


func next_frame() -> InputFrame:
	var frame := InputFrame.new()
	if script_fn.is_valid():
		script_fn.call(tick, frame)
	tick += 1
	return frame
