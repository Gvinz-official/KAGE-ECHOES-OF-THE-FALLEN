class_name CoopHud
extends Control
## То, чего нет в обычной игре: здоровье напарника, где он, кого поднимать,
## полосы боссов и реплики.

const PARTNER_BAR := Vector2(96, 6)
const MARGIN := 14.0
const TOUCH_MARGIN := 62.0 ## справа место кнопки паузы
const BOSS_WIDTH := 220.0 ## уже, чем в истории: по бокам полосы двух игроков
const EDGE := 26.0
const TALK := Rect2(70, 34, 500, 76) ## вверху: внизу стоят сами герои
const LINE_HEIGHT := 12.0

@export var run: CoopRun

var my_side: int = 0
var is_playing: bool = false

## Полоса догоняет здоровье босса не сразу. Ключ — номер босса: сам он исчезает.
var _shown: Dictionary[int, float] = {}
var _line_age: float = 0.0


func _ready() -> void:
	run.line_changed.connect(func() -> void: _line_age = 0.0)


func _process(delta: float) -> void:
	_line_age += delta
	queue_redraw()


func _draw() -> void:
	if run.phase == CoopRun.Phase.TALK:
		_draw_talk()
	if not is_playing or run.room == null:
		return
	_draw_partner()
	for side in 2:
		if run.is_down(side):
			_draw_down(side)
	_draw_bosses()


func _to_screen(point: Vector2) -> Vector2:
	return (get_viewport().get_canvas_transform() * point).round()


func _draw_partner() -> void:
	var side := 1 - my_side
	var partner := run.players[side]
	var health := partner.health
	var margins := SafeArea.get_margins(get_viewport())
	var right := size.x - margins.y - (TOUCH_MARGIN if TouchControls.is_shown() else MARGIN)
	var bar := Rect2(Vector2(right - PARTNER_BAR.x, 26.0).round(), PARTNER_BAR)
	draw_string(get_theme_default_font(), Vector2(bar.position.x, 20.0), tr("Напарник"),
		HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x, 8, Color(0.92, 0.88, 0.85))
	draw_rect(bar.grow(2.0), Color(0.04, 0.03, 0.08, 0.9))
	draw_rect(bar.grow(1.5), Color(0.42, 0.44, 0.66, 0.8), false, 1.0)
	var part := float(health.current) / health.maximum
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y)), Color(0.85, 0.62, 0.5) if part > 0.3 else Color(0.9, 0.25, 0.25))
	# Напарник за краем экрана: стрелка показывает, в какой он стороне.
	var point := _to_screen(partner.global_position + Vector2(0.0, -20.0))
	if Rect2(Vector2.ZERO, size).has_point(point):
		return
	var at := point.clamp(Vector2(EDGE, 70.0), size - Vector2(EDGE, EDGE))
	var way := (point - at).normalized()
	draw_circle(at, 9.0, Color(0.04, 0.03, 0.08, 0.75))
	draw_colored_polygon([at + way * 8.0, at + way.orthogonal() * 5.0 - way * 4.0, at - way.orthogonal() * 5.0 - way * 4.0],
		Color(1.0, 0.35, 0.3) if run.is_down(side) else Color(1.0, 0.9, 0.78))


## Кольцо над павшим заполняется, пока напарник стоит рядом.
func _draw_down(side: int) -> void:
	var at := _to_screen(run.players[side].global_position + Vector2(0.0, -34.0))
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	draw_circle(at, 11.0, Color(0.05, 0.03, 0.07, 0.85))
	draw_arc(at, 9.0, 0.0, TAU, 28, Color(1.0, 0.35, 0.3, 0.4 + beat * 0.5), 2.0)
	draw_arc(at, 9.0, -PI * 0.5, -PI * 0.5 + TAU * run.raising[side] / CoopRun.RAISE_TICKS, 28, Color(0.7, 0.95, 1.0), 3.0)
	draw_line(at + Vector2(0, -4), at + Vector2(0, 4), Color(1, 1, 1, 0.9), 2.0)
	draw_line(at + Vector2(-4, 0), at + Vector2(4, 0), Color(1, 1, 1, 0.9), 2.0)
	var text := tr("Напарник упал: встаньте рядом") if side != my_side else tr("Вы упали: ждите напарника")
	_draw_centered(text, 78.0, Color(1.0, 0.82, 0.7))


func _draw_bosses() -> void:
	var bosses := run.get_bosses()
	var y := 18.0
	for boss in bosses:
		if not boss.is_awake:
			continue
		var health := boss.health
		var shown := move_toward(_shown.get(boss.get_instance_id(), float(health.maximum)), health.current, health.maximum * 0.006)
		_shown[boss.get_instance_id()] = shown
		var bar := Rect2(Vector2((size.x - BOSS_WIDTH) * 0.5, y + 6.0).round(), Vector2(BOSS_WIDTH, 5.0))
		_draw_centered(tr(boss.data.display_name), y + 2.0, Color(0.92, 0.88, 0.9))
		draw_rect(bar.grow(1.0), Color(0.05, 0.04, 0.09, 0.9))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * shown / health.maximum, bar.size.y)), Color(0.85, 0.75, 0.75))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * health.current / health.maximum, bar.size.y)), Color(0.68, 0.12, 0.2))
		draw_rect(Rect2(bar.position + Vector2(BOSS_WIDTH * 0.5, -1.0), Vector2(1.0, 7.0)), Color(0.9, 0.85, 0.9, 0.8))
		y += 22.0


func _draw_talk() -> void:
	var text := tr(run.get_line())
	var box := TALK
	box.position.x = roundf((size.x - box.size.x) * 0.5)
	draw_rect(box, Color(0.03, 0.03, 0.07, 0.86))
	draw_rect(box, Color(0.42, 0.44, 0.66, 0.8), false, 1.0)
	var font := get_theme_default_font()
	var top := box.position + Vector2(14.0, 16.0)
	match run.get_speaker():
		CoopChapter.Who.REI:
			draw_string(font, top, tr("Рэй"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.55, 0.8, 1.0))
		CoopChapter.Who.PALE:
			draw_string(font, top, tr("Светлый ронин"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.86, 0.72))
	var shown := mini(int(_line_age * 45.0), text.length())
	var point := top + Vector2(0.0, 18.0)
	for row in split_rows(text, font, box.size.x - 28.0):
		draw_string(font, point, row.left(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.93, 0.94, 1.0))
		shown = maxi(shown - row.length(), 0)
		point.y += LINE_HEIGHT
	draw_string(font, box.end - Vector2(150.0, 8.0), tr("Удар — дальше"), HORIZONTAL_ALIGNMENT_RIGHT, 138.0, 8, Color(0.6, 0.66, 0.85))


## Делит реплику на строки по словам. Сразу всю, чтобы слова не прыгали при печати.
static func split_rows(text: String, font: Font, width: float) -> PackedStringArray:
	var rows: PackedStringArray = [""]
	for word in text.split(" "):
		var longer := word if rows[-1].is_empty() else rows[-1] + " " + word
		if font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > width:
			rows.append(word)
		else:
			rows[-1] = longer
	return rows


func _draw_centered(text: String, y: float, color: Color) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var point := Vector2((size.x - width) * 0.5, y).round()
	draw_string_outline(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 4, Color(0.03, 0.03, 0.08, color.a))
	draw_string(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
