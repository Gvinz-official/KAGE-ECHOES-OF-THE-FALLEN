class_name PlayerHud
extends Control
## Здоровье, концентрация и Эхо. Метка на полосе — цена приёма или вызова.
## Кружок слева: пустой — записи нет, синий — готова, красный — идёт запись.

## Длина полос при 100 единицах; улучшения делают их длиннее.
const HEALTH_BAR := Rect2(28, 18, 132, 8)
const FOCUS_BAR := Rect2(28, 30, 96, 4)
const ECHO_BAR := Rect2(28, 38, 96, 4)
const ECHO_ICON := Vector2(18, 40)

const SHARD_ICON := Vector2(33, 53)
const EMBLEM := preload("res://assets/ui/emblem.png")
const FRAME_COLOR := Color(0.42, 0.44, 0.66)

@export var player: Player
@export var save_manager: SaveManager

var _shown_health: float = 0.0


func _process(delta: float) -> void:
	# Светлая полоса догоняет красную: видно, сколько сняли последним ударом.
	var health := float(player.health.current)
	_shown_health = health if health > _shown_health else move_toward(_shown_health, health, 45.0 * delta)
	queue_redraw()


func _draw() -> void:
	var health := player.health
	var focus := player.concentration
	var health_bar := _stretch(HEALTH_BAR, health.maximum)
	if player.is_erased(Player.Erased.HEALTH):
		_draw_erased(health_bar)
	else:
		_draw_frame(health_bar)
		_draw_bar(health_bar, _shown_health / health.maximum, Color(0.85, 0.75, 0.75))
		_draw_bar(health_bar, float(health.current) / health.maximum, Color(0.68, 0.12, 0.2))
	_draw_frame(FOCUS_BAR)
	var cost := player.combat.get_technique_cost()
	var ready_color := Color(0.62, 0.86, 1.0) if focus.has(cost) else Color(0.28, 0.42, 0.68)
	_draw_bar(FOCUS_BAR, float(focus.current) / Concentration.MAXIMUM, ready_color)
	_draw_mark(FOCUS_BAR, float(cost) / Concentration.MAXIMUM)
	if player.is_erased(Player.Erased.ECHO):
		_draw_erased(Rect2(ECHO_ICON.x - 4.0, ECHO_BAR.position.y, ECHO_BAR.size.x + 14.0, ECHO_BAR.size.y))
	else:
		_draw_echo(player.echo)
	_draw_relics(Vector2(80, 46))
	if player.has_tea:
		_draw_tea(Vector2(81.0 + player.combat.relics.size() * 19.0, 46.0))
	_draw_arrows(player.combat)
	draw_texture(EMBLEM, Vector2(3, 9))
	if save_manager == null: # в главах на двоих осколков нет
		return
	draw_colored_polygon(PackedVector2Array([SHARD_ICON + Vector2(0, -6), SHARD_ICON + Vector2(3, 0),
		SHARD_ICON + Vector2(0, 5), SHARD_ICON + Vector2(-3, 0)]), Color(1.0, 0.82, 0.45))
	draw_string(get_theme_default_font(), SHARD_ICON + Vector2(8, 4), str(save_manager.state.shards),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.95, 0.92, 0.85))


## Мазок кисти на месте того, что вычеркнул Писарь.
func _draw_erased(bar: Rect2) -> void:
	for i in 3:
		var y := bar.get_center().y + (i - 1) * bar.size.y * 0.45
		draw_line(Vector2(bar.position.x - 3.0 + i * 5.0, y + 1.0), Vector2(bar.end.x + 4.0 - i * 9.0, y - 2.0), Color(0.07, 0.05, 0.17), bar.size.y * 0.7)
	draw_line(Vector2(bar.position.x, bar.get_center().y), Vector2(bar.end.x - 8.0, bar.get_center().y - 2.0), Color(0.36, 0.3, 0.6), 1.0)


## Надетые реликвии. Потухший «Пепел дома» ждёт святилища.
func _draw_relics(point: Vector2) -> void:
	for relic in player.combat.relics:
		var is_spent := relic.id == RelicData.ASH and player.combat.is_ash_spent
		draw_texture(relic.icon, point, Color(1, 1, 1, 0.3 if is_spent else 1.0))
		point.x += 19.0


## Чашка Михару: выпитая пуста до святилища.
func _draw_tea(point: Vector2) -> void:
	var alpha := 0.35 if player.is_tea_spent else 1.0
	draw_rect(Rect2(point + Vector2(2.0, 6.0), Vector2(11.0, 7.0)), Color(0.9, 0.93, 0.96, alpha))
	draw_rect(Rect2(point + Vector2(4.0, 13.0), Vector2(7.0, 2.0)), Color(0.6, 0.68, 0.78, alpha))
	draw_rect(Rect2(point + Vector2(3.0, 6.0), Vector2(9.0, 2.0)), Color(0.5, 0.72, 0.36, alpha))
	if player.is_tea_spent:
		return
	for i in 2: # пар
		var y := fposmod(Time.get_ticks_msec() * 0.004 + i * 3.0, 6.0)
		draw_rect(Rect2(point + Vector2(5.0 + i * 4.0, 5.0 - y), Vector2(1.0, 2.0)), Color(1.0, 1.0, 1.0, 0.8 - y * 0.13))


## Запас стрел: потраченные бледнее.
func _draw_arrows(combat: PlayerCombat) -> void:
	for i in combat.combo.weapon.arrows:
		var tip := Vector2(29.0 + i * 7.0, 62.0)
		var color := Color(0.85, 0.94, 1.0) if i < combat.arrows else Color(0.3, 0.32, 0.48)
		draw_line(tip, tip + Vector2(0.0, 9.0), color, 1.0)
		draw_line(tip + Vector2(-2.0, 3.0), tip, color, 1.0)
		draw_line(tip + Vector2(2.0, 3.0), tip, color, 1.0)


func _draw_echo(echo: EchoController) -> void:
	var stats := echo.stats
	var bar := _stretch(ECHO_BAR, echo.max_energy)
	_draw_frame(bar)
	if echo.is_recording():
		# Во время записи полоса показывает, сколько места осталось.
		_draw_bar(bar, 1.0 - echo.get_record_progress(), Color(0.95, 0.3, 0.32))
		draw_circle(ECHO_ICON, 4.0, Color(0.95, 0.3, 0.32))
		return
	var enough := echo.energy >= (echo.get_swap_cost() if echo.echo.is_present() else echo.get_call_cost())
	var color := Color(0.6, 0.52, 1.0) if enough else Color(0.32, 0.28, 0.55)
	_draw_bar(bar, echo.energy / echo.max_energy, color)
	_draw_mark(bar, echo.get_call_cost() / echo.max_energy)
	if echo.recording != null:
		draw_circle(ECHO_ICON, 4.0, Color(0.55, 0.85, 1.0) if enough else color)
	else:
		draw_arc(ECHO_ICON, 4.0, 0.0, TAU, 16, Color(0.55, 0.6, 0.8), 1.0)


func _stretch(bar: Rect2, maximum: float) -> Rect2:
	return Rect2(bar.position, Vector2(bar.size.x * maximum / 100.0, bar.size.y))


func _draw_mark(bar: Rect2, part: float) -> void:
	draw_rect(Rect2(bar.position.x + bar.size.x * part, bar.position.y - 1.0, 1.0, 6.0),
		Color(0.8, 0.85, 1.0, 0.8))


func _draw_frame(rect: Rect2) -> void:
	draw_rect(rect.grow(2.0), Color(0.04, 0.03, 0.08, 0.9))
	draw_rect(rect.grow(1.5), Color(FRAME_COLOR, 0.8), false, 1.0)


func _draw_bar(rect: Rect2, part: float, color: Color) -> void:
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(part, 0.0, 1.0), rect.size.y)), color)
	# Светлая верхняя кромка — полоса выглядит объёмной.
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(part, 0.0, 1.0), 1.0)), color.lightened(0.35))
