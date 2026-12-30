class_name VersusHud
extends Control
## Полосы двух бойцов, время, счёт и крупные надписи посередине.
## Сверху вниз: здоровье, блок, концентрация, энергия Эхо.

const HEALTH_SIZE := Vector2(220, 10)
const THIN := Vector2(120, 3)
const MARGIN := 14.0
const TOUCH_MARGIN := 62.0 ## справа место кнопки паузы
const GOLD := Color(1.0, 0.86, 0.5)

@export var versus: VersusMatch

var wins_needed: int = 2
var has_touch: bool = false

var _shown: Array[float] = [0.0, 0.0]
var _text: String = ""
var _text_color: Color = Color.WHITE
var _text_left: float = 0.0


func _ready() -> void:
	versus.round_started.connect(func(number: int) -> void:
		show_text(tr("Раунд %d") % number, Color.WHITE, 1.6))
	versus.fight_started.connect(func() -> void: show_text(tr("Бой!"), GOLD, 0.7))
	versus.round_ended.connect(_on_round_ended)


func show_text(text: String, color: Color, seconds: float) -> void:
	_text = text
	_text_color = color
	_text_left = seconds
	queue_redraw()


func _on_round_ended(winner: int) -> void:
	if winner == VersusMatch.DRAW:
		show_text(tr("Ничья"), Color.WHITE, 2.6)
	else:
		show_text(tr("Раунд за: %s") % tr(VersusSide.NAMES[winner]), VersusSide.COLORS[winner], 2.6)


func _process(delta: float) -> void:
	for side in 2:
		var health := float(versus.players[side].health.current)
		_shown[side] = health if health > _shown[side] else move_toward(_shown[side], health, 60.0 * delta)
	_text_left -= delta
	queue_redraw()


func _draw() -> void:
	for side in 2:
		_draw_side(side)
		_draw_marker(side)
	var font := get_theme_default_font()
	var seconds := versus.get_seconds_left()
	if versus.phase == VersusMatch.Phase.FIGHT:
		_draw_centered(font, str(seconds), 26.0, 16, Color(1.0, 0.45, 0.4) if seconds <= 10 else Color(0.92, 0.94, 1.0))
	if _text_left > 0.0:
		_draw_centered(font, _text, 128.0, 24, Color(_text_color, minf(_text_left * 4.0, 1.0)))


func _draw_centered(font: Font, text: String, y: float, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var point := Vector2((size.x - width) * 0.5, y).round()
	draw_string_outline(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.03, 0.03, 0.08, color.a))
	draw_string(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_side(side: int) -> void:
	var player := versus.players[side]
	var color := VersusSide.COLORS[side]
	var health := player.health
	var bar := _place(side, 14.0, HEALTH_SIZE)
	_draw_bar(side, bar, _shown[side] / health.maximum, Color(0.92, 0.88, 0.85))
	_draw_bar(side, bar, float(health.current) / health.maximum, color.darkened(0.2), false)
	_draw_bar(side, _place(side, 30.0, THIN), player.combat.duel.guard / DuelRules.GUARD_MAX, Color(0.95, 0.8, 0.45))
	var focus := player.concentration
	var is_ready := focus.has(player.combat.get_technique_cost())
	_draw_bar(side, _place(side, 38.0, THIN), float(focus.current) / Concentration.MAXIMUM,
		Color(0.62, 0.9, 1.0) if is_ready else Color(0.3, 0.45, 0.65))
	var echo := player.echo
	if echo.is_recording():
		_draw_bar(side, _place(side, 46.0, THIN), 1.0 - echo.get_record_progress(), Color(0.95, 0.3, 0.32))
	else:
		_draw_bar(side, _place(side, 46.0, THIN), echo.energy / echo.max_energy,
			Color(0.66, 0.56, 1.0) if echo.recording != null else Color(0.36, 0.32, 0.55))
	# Выигранные раунды — ближе к середине, под полосой здоровья.
	for i in wins_needed:
		var x := bar.end.x - 5.0 - i * 13.0 if side == 0 else bar.position.x + 5.0 + i * 13.0
		var center := Vector2(x, 36.0)
		draw_circle(center, 5.0, Color(0.04, 0.03, 0.08, 0.9))
		draw_arc(center, 4.5, 0.0, TAU, 16, Color(GOLD, 0.8), 1.0)
		if i < versus.wins[side]:
			draw_circle(center, 3.0, GOLD)


func _place(side: int, y: float, bar: Vector2) -> Rect2:
	var margins := SafeArea.get_margins(get_viewport())
	var x := MARGIN + margins.x if side == 0 \
		else size.x - margins.y - (TOUCH_MARGIN if has_touch else MARGIN) - bar.x
	return Rect2(Vector2(x, y).round(), bar)


## Стрелка над головой: в свалке видно, кто где.
func _draw_marker(side: int) -> void:
	var tip := (versus.players[side].get_global_transform_with_canvas().origin + Vector2(0.0, -44.0)).round()
	for extra: float in [2.0, 0.0]: # сначала тёмная подложка
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-5.0 - extra, -6.0 - extra),
			tip + Vector2(5.0 + extra, -6.0 - extra), tip + Vector2(0.0, extra)]),
			VersusSide.COLORS[side] if extra == 0.0 else Color(0.03, 0.03, 0.08))


## Полосы убывают к краям экрана, как в файтингах.
func _draw_bar(side: int, rect: Rect2, part: float, color: Color, with_frame: bool = true) -> void:
	if with_frame:
		draw_rect(rect.grow(2.0), Color(0.04, 0.03, 0.08, 0.9))
		draw_rect(rect.grow(1.5), Color(0.42, 0.44, 0.66, 0.8), false, 1.0)
	var width := rect.size.x * clampf(part, 0.0, 1.0)
	var x := rect.position.x if side == 0 else rect.end.x - width
	draw_rect(Rect2(x, rect.position.y, width, rect.size.y), color)
	draw_rect(Rect2(x, rect.position.y, width, 1.0), color.lightened(0.35))
