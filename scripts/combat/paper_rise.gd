class_name PaperRise
extends ThreadStrike
## Бумажный гость встаёт из пола: сначала лист шевелится на земле, потом складывается в человека.

const GUEST := preload("res://assets/objects/guest_rise.png")
const FRAMES := 5


func _draw() -> void:
	if not _runner.is_running():
		return
	var part := _runner.get_phase_progress()
	var frame := 0
	var alpha := 1.0
	match _runner.phase:
		AttackRunner.Phase.STARTUP:
			Glow.draw(self, Vector2(0.0, -4.0), 22.0 + part * 18.0, Color(1.0, 0.86, 0.6, 0.25 + part * 0.45))
			draw_line(Vector2(-16.0, -1.0), Vector2(16.0, -1.0), Color(1.0, 0.4, 0.34, 0.3 + part * 0.6), 2.0)
			frame = 1 if part > 0.55 else 0
		AttackRunner.Phase.ACTIVE:
			frame = 2 + mini(int(part * 3.0), 2)
		_:
			frame = FRAMES - 1
			alpha = 1.0 - part
	var size := Vector2(GUEST.get_width() / float(FRAMES), GUEST.get_height())
	draw_texture_rect_region(GUEST, Rect2(Vector2(-size.x * 0.5, -size.y), size), Rect2(Vector2(size.x * frame, 0.0), size), Color(1.0, 1.0, 1.0, alpha))
