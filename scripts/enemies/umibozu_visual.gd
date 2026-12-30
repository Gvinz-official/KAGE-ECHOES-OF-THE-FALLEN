class_name UmibozuVisual
extends Node2D
## Рисует море-чудовище: голову за кораблём, руку на палубе, лицо и имена.
## Только картинка: где рука и что она делает, решает Umibozu.
const HEAD := preload("res://assets/objects/umibozu_head.png")
const HAND := preload("res://assets/objects/umibozu_hand.png")
const FACE := preload("res://assets/objects/umibozu_face.png")
const FONT := preload("res://resources/ui/font.tres")
const LIFT := 150.0
const NAME_TIME := 3.2

@export var boss: Umibozu

var _time: float = 0.0
var _head: Vector2
var _bow: float = 0.0
var _rise: float = 0.0
var _name: String
var _name_left: float = 0.0
var _name_at: Vector2


func _ready() -> void:
	top_level = true
	_head = _get_rest()
	boss.named.connect(func(text: String) -> void:
		_name = text
		_name_left = NAME_TIME
		_name_at = boss.face)


func _get_rest() -> Vector2:
	return Vector2((boss.deck.x + boss.deck.y) * 0.5, 0.0)


func _process(delta: float) -> void:
	_time += delta
	_name_left = maxf(_name_left - delta, 0.0)
	var is_gone := boss.state == Enemy.State.DEAD
	_rise = move_toward(_rise, 1.0 if boss.is_awake and not is_gone else 0.0, delta * 0.7)
	_bow = move_toward(_bow, 1.0 if boss.is_open() else 0.0, delta * 1.6)
	var goal := _get_rest()
	goal.x = lerpf(goal.x, boss._player.global_position.x, 0.35)
	goal.y = boss.global_position.y - 118.0 + sin(_time * 1.1) * 5.0 + (boss.called * 7.0)
	if boss.is_open():
		goal = boss.face + Vector2(0.0, -34.0)
	_head = _head.lerp(goal, 1.0 - exp(-delta * 3.4))
	queue_redraw()


func _draw() -> void:
	if _rise > 0.0:
		_draw_head()
		_draw_hand()
	if _name_left > 0.0:
		var part := 1.0 - _name_left / NAME_TIME
		var at := _name_at + Vector2(0.0, -58.0 - part * 22.0)
		var alpha := minf(minf(part * 6.0, _name_left * 1.4), 1.0)
		Glow.draw(self, _name_at + Vector2(0.0, -30.0 - part * 60.0), 60.0, Color(0.8, 0.95, 1.0, 0.5 * alpha))
		_text(at, tr(_name), 16, Color(1.0, 0.96, 0.84, alpha))
	elif boss.can_name():
		_text(boss.face + Vector2(0.0, -76.0), tr("Вверх — назвать имя"), 8, Color(1.0, 0.96, 0.84))


func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := (at - Vector2(width * 0.5, 0.0)).round()
	draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.03, 0.05, 0.1, color.a))
	draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_head() -> void:
	var dip := (1.0 - _rise) * 190.0
	var at := _head + Vector2(0.0, dip)
	var shade := Color(1.0, 1.0, 1.0, 0.72 + _bow * 0.28).lerp(Color(1.0, 1.0, 1.0, 0.0), 1.0 - _rise)
	draw_set_transform(at, sin(_time * 0.7) * 0.03)
	draw_texture(HEAD, -HEAD.get_size() * Vector2(0.5, 0.42), shade)
	var look := signf(boss._player.global_position.x - at.x) * 4.0
	var glare := 1.0 - _bow
	if glare > 0.0:
		for side: float in [-1.0, 1.0]:
			var eye := Vector2(side * 19.0 + look, -6.0)
			Glow.draw(self, eye, 22.0, Color(0.7, 1.0, 0.95, 0.6 * glare * _rise))
			draw_circle(eye, 5.0, Color(0.86, 1.0, 0.96, glare * _rise))
			draw_circle(eye + Vector2(look * 0.4, 0.0), 2.0, Color(0.04, 0.1, 0.16, glare * _rise))
	if _bow > 0.0: # лицо одного из утонувших
		Glow.draw(self, Vector2(0.0, 4.0), 60.0, Color(0.75, 0.95, 1.0, 0.55 * _bow))
		draw_texture(FACE, -FACE.get_size() * 0.5 + Vector2(0.0, 6.0), Color(1.0, 1.0, 1.0, _bow))
	draw_set_transform(Vector2.ZERO)
	if boss.is_open(): # сколько ещё лицо будет открыто
		var width := 44.0
		draw_rect(Rect2(at + Vector2(-width * 0.5, 46.0), Vector2(width, 2.0)), Color(0.04, 0.08, 0.14, 0.8))
		draw_rect(Rect2(at + Vector2(-width * 0.5, 46.0), Vector2(width * boss.get_open_part(), 2.0)), Color(0.8, 1.0, 0.96))


## Насколько рука поднята: 1 — высоко, 0 — на досках.
func _get_lift() -> float:
	var runner := boss.runner
	match boss.step:
		Umibozu.Step.STRIKE:
			if runner.attack == boss.grip:
				return -1.0
			if runner.phase == AttackRunner.Phase.STARTUP:
				var part := runner.get_phase_progress()
				return 0.12 if runner.attack == boss.sweep else 1.0 - maxf(part - 0.82, 0.0) * 5.0
			return 0.0
		Umibozu.Step.LIE:
			return 0.0
	return -1.0


func _draw_hand() -> void:
	var lift := _get_lift()
	if lift < 0.0:
		return
	var runner := boss.runner
	var at := boss.global_position
	var is_near := runner.phase == AttackRunner.Phase.STARTUP and runner.attack.startup - runner.phase_tick <= EnemyVisual.WARNING_TICKS
	if runner.phase == AttackRunner.Phase.STARTUP and runner.attack == boss.palm: # тень на палубе
		var part := runner.get_phase_progress()
		var half := 20.0 + part * 24.0
		draw_rect(Rect2(at.x - half, at.y - 2.0, half * 2.0, 3.0), Color(0.02, 0.05, 0.1, 0.35 + part * 0.4))
		draw_rect(Rect2(at.x - half, at.y - 1.0, half * 2.0, 1.0), Color(0.6, 1.0, 0.95, part * 0.8))
	var wrist := at + Vector2(0.0, -14.0 - lift * LIFT)
	var shoulder := _head + Vector2(signf(at.x - _head.x) * 50.0, 60.0)
	var elbow := (wrist + shoulder) * 0.5 + Vector2(0.0, -40.0 + sin(_time * 2.0) * 5.0)
	var points := PackedVector2Array()
	for i in 15:
		var t := i / 14.0
		points.append(shoulder.lerp(elbow, t).lerp(elbow.lerp(wrist, t), t))
	draw_polyline(points, Color(0.04, 0.09, 0.16, 0.9), 26.0)
	draw_polyline(points, Color(0.1, 0.22, 0.31, 0.95), 21.0)
	for i in points.size() - 1:
		var foam := sin(_time * 5.0 - i * 0.8)
		draw_line(points[i] + Vector2(-7.0, -4.0 + foam * 2.0), points[i + 1] + Vector2(-7.0, -4.0 + foam * 2.0), Color(0.5, 0.78, 0.82, 0.45), 2.0)
	var tone := Color(2.4, 0.9, 0.9) if is_near else (Color(3.0, 3.0, 3.0) if boss.flash_left > 0 else Color.WHITE)
	draw_set_transform(wrist, 0.0, Vector2(boss.facing, 1.0))
	draw_texture(HAND, -HAND.get_size() * Vector2(0.5, 0.62), tone)
	draw_set_transform(Vector2.ZERO)
	if boss.is_lying():
		for i in 6: # вода стекает с пальцев
			var part := fposmod(_time * 1.3 + i * 0.31, 1.0)
			draw_rect(Rect2(at + Vector2((i - 2.5) * 17.0, -8.0 + part * 8.0), Vector2(2.0, 3.0)), Color(0.7, 0.95, 1.0, 1.0 - part))
