class_name PlayerHud
extends Control
## Здоровье и концентрация Рэя. Метка на синей полосе — цена приёма.

const HEALTH_BAR := Rect2(28, 18, 132, 8)
const FOCUS_BAR := Rect2(28, 30, 96, 4)

@export var player: Player

var _shown_health: float = 0.0


func _process(delta: float) -> void:
	# Светлая полоса догоняет красную: видно, сколько сняли последним ударом.
	var health := float(player.health.current)
	_shown_health = health if health > _shown_health else move_toward(_shown_health, health, 45.0 * delta)
	queue_redraw()


func _draw() -> void:
	var health := player.health
	var focus := player.concentration
	_draw_bar(HEALTH_BAR, 1.0, Color(0.06, 0.05, 0.1, 0.85))
	_draw_bar(HEALTH_BAR, _shown_health / health.maximum, Color(0.85, 0.75, 0.75))
	_draw_bar(HEALTH_BAR, float(health.current) / health.maximum, Color(0.68, 0.12, 0.2))
	_draw_bar(FOCUS_BAR, 1.0, Color(0.06, 0.05, 0.1, 0.85))
	var weapon := player.combat.combo.weapon
	var cost := weapon.get_attack(weapon.technique).concentration_cost
	var ready_color := Color(0.62, 0.86, 1.0) if focus.has(cost) else Color(0.28, 0.42, 0.68)
	_draw_bar(FOCUS_BAR, float(focus.current) / Concentration.MAXIMUM, ready_color)
	var mark := FOCUS_BAR.position.x + FOCUS_BAR.size.x * cost / Concentration.MAXIMUM
	draw_rect(Rect2(mark, FOCUS_BAR.position.y - 1.0, 1.0, 6.0), Color(0.8, 0.85, 1.0, 0.8))


func _draw_bar(rect: Rect2, part: float, color: Color) -> void:
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(part, 0.0, 1.0), rect.size.y)), color)
