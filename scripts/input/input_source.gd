class_name InputSource
extends Node
## Базовый источник команд. Наследники: живой игрок, а позже — запись Эхо.


## Вызывается персонажем ровно один раз за физический тик.
func next_frame() -> InputFrame:
	return InputFrame.new()
