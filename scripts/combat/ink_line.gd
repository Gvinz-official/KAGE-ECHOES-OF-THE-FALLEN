class_name InkLine
extends ThreadStrike
## Строка, которую Писарь пишет по воздуху: сначала бледная, потом бьёт.
## Лежачую перепрыгивают, от стоячих столбцов отходят.
func _draw() -> void:
	if not _runner.is_running():
		return
	var zone := attack.hitbox
	var part := _runner.get_phase_progress()
	var is_lying := zone.size.x > zone.size.y
	var count := int((zone.size.x if is_lying else zone.size.y) / 14.0)
	match _runner.phase:
		AttackRunner.Phase.STARTUP:
			draw_rect(zone, Color(1.0, 0.36, 0.4, 0.06 + part * 0.16))
			_letters(zone, count, is_lying, Color(0.95, 0.4, 0.46, 0.3 + part * 0.6), ceili(count * minf(part * 1.5, 1.0)), 1.0)
		AttackRunner.Phase.ACTIVE:
			Glow.draw(self, zone.get_center(), 60.0, Color(0.7, 0.5, 1.0, 0.5))
			draw_rect(zone, Color(0.06, 0.04, 0.16, 0.9))
			_letters(zone, count, is_lying, Color(1.0, 0.94, 0.9), count, 2.0)
		_:
			_letters(zone, count, is_lying, Color(0.3, 0.24, 0.5, 1.0 - part), count, 1.0)


func _letters(zone: Rect2, count: int, is_lying: bool, color: Color, shown: int, width: float) -> void:
	for i in shown:
		var at := zone.position + (Vector2(i * 14.0 + 7.0, zone.size.y * 0.5) if is_lying else Vector2(zone.size.x * 0.5, i * 14.0 + 7.0))
		draw_line(at + Vector2(0.0, -4.0), at + Vector2(0.0, 4.0), color, width)
		draw_line(at + Vector2(-3.0, -2.0 + i % 3), at + Vector2(3.0, -2.0 + i % 3), color, width)
		if i % 2 == 0:
			draw_line(at + Vector2(-3.0, 3.0), at + Vector2(2.0, 1.0), color, width)
