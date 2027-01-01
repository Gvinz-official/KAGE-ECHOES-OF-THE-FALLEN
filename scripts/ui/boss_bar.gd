class_name BossBar
extends Control
## Имя и здоровье босса внизу экрана, пока идёт бой.

const HEIGHT := 7.0

var _boss: Enemy
var _shown: float = 0.0


func _ready() -> void:
	CombatEvents.boss_woke.connect(func(boss: Enemy) -> void:
		_boss = boss
		_shown = 0.0)


func _process(delta: float) -> void:
	# Комнату сменили или босс погиб — полоса исчезает сама.
	visible = is_instance_valid(_boss) and _boss.is_inside_tree() and _boss.health.current > 0
	if visible:
		var current := float(_boss.health.current)
		_shown = move_toward(_shown, current, _boss.health.maximum * delta * (1.2 if _shown < current else 0.25))
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_boss):
		return
	if _boss._player.is_erased(Player.Erased.HINTS): # Писарь вычеркнул и себя
		draw_line(Vector2(0.0, 19.0), Vector2(size.x, 15.0), Color(0.07, 0.05, 0.17), 9.0)
		return
	var health := _boss.health
	draw_string(get_theme_default_font(), Vector2(0.0, 10.0), tr(_boss.data.display_name),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, Color(0.92, 0.88, 0.9))
	var bar := Rect2(0.0, 17.0, size.x, HEIGHT)
	draw_rect(bar.grow(1.0), Color(0.05, 0.04, 0.09, 0.9))
	draw_rect(Rect2(bar.position, Vector2(size.x * _shown / health.maximum, HEIGHT)), Color(0.85, 0.75, 0.75))
	draw_rect(Rect2(bar.position, Vector2(size.x * minf(_shown, health.current) / health.maximum, HEIGHT)),
		Color(0.68, 0.12, 0.2))
	# Метка второй фазы.
	draw_rect(Rect2(size.x * 0.5, 15.0, 1.0, HEIGHT + 4.0), Color(0.9, 0.85, 0.9, 0.8))
