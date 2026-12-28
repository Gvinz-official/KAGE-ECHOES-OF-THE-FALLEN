class_name UpgradeAltar
extends UpPrompt
## Алтарь клинка в додзё. Рядом с ним «вверх» открывает экран улучшений.

const ALTAR := preload("res://assets/objects/upgrade_altar.png")


func _use() -> void:
	_room.upgrades_requested.emit()


func _draw() -> void:
	Glow.draw(self, Vector2(4, -26), 30.0, Color(0.4, 0.65, 1.0, 0.35))
	draw_texture(ALTAR, Vector2(-24, -32))
