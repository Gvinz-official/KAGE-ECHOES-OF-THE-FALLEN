class_name FpsCounter
extends Label
## FPS, самый долгий кадр за секунду, вызовы отрисовки и память.
## Включается в настройках — чтобы измерить игру на настоящем телефоне.

var _worst: float = 0.0
var _left: float = 0.0


func _ready() -> void:
	var settings := GameSettings.get_current()
	visible = settings.show_fps
	settings.changed.connect(func() -> void: visible = settings.show_fps)


func _process(delta: float) -> void:
	_worst = maxf(_worst, delta)
	_left -= delta
	if not visible or _left > 0.0:
		return
	text = tr("%d FPS   худший кадр %.0f мс   отрисовок %d   память %.0f МБ") % [
		Engine.get_frames_per_second(), _worst * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		(Performance.get_monitor(Performance.MEMORY_STATIC)
			+ Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0]
	_worst = 0.0
	_left = 1.0
