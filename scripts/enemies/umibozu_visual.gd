class_name UmibozuVisual
extends Node2D
## Рисует море-чудовище: волну за кораблём, руку на палубе, лицо и имена.
## Волна лежит в комнате сразу за плитками, поэтому доски всегда её закрывают.
## Только картинка: где рука и что она делает, решает Umibozu.
const HEAD := preload("res://assets/objects/umibozu_head.png")
const HAND := preload("res://assets/objects/umibozu_hand.png")
const FACE := preload("res://assets/objects/umibozu_face.png")
const EYES := preload("res://assets/objects/umibozu_eyes.png")
const ARM := preload("res://assets/objects/umibozu_arm.png")
const SPLASH := preload("res://assets/objects/umibozu_splash.png")
const WAVE_SHADER := preload("res://assets/effects/umibozu_wave.gdshader")
const ARM_SHADER := preload("res://assets/effects/umibozu_arm.gdshader")
const FONT := preload("res://resources/ui/font.tres")
const LIFT := 150.0
const FACE_AT := Vector2(140.0, 112.0) ## где на картинке волны лицо
const HIDDEN := 290.0 ## настолько волна уходит вниз, когда её не видно
const WRIST := 48.0 ## запястье над досками
const NAME_TIME := 3.2

@export var boss: Umibozu

var _time: float = 0.0
var _head: Vector2
var _bow: float = 0.0
var _rise: float = 0.0
var _name: String
var _name_left: float = 0.0
var _name_at: Vector2
var _wave: Node2D
var _body: Sprite2D
var _look: Node2D
var _arm: Line2D
var _splash: Sprite2D


func _ready() -> void:
	top_level = true
	_head = _get_rest()
	_make_wave()
	_make_arm()
	boss.named.connect(func(text: String) -> void:
		_name = text
		_name_left = NAME_TIME
		_name_at = boss.face)


func _make_wave() -> void:
	_wave = Node2D.new()
	_body = Sprite2D.new()
	_body.texture = HEAD
	_body.centered = false
	_body.offset = -FACE_AT
	var water := ShaderMaterial.new()
	water.shader = WAVE_SHADER
	_body.material = water
	_look = Node2D.new() # глаза и лицо — поверх волны
	_look.draw.connect(_draw_look)
	_wave.add_child(_body)
	_wave.add_child(_look)
	_wave.hide()
	_put_behind_deck.call_deferred()


## Место в дереве, а не z_index: фон и плитки лежат на одной высоте.
func _put_behind_deck() -> void:
	var room := boss.owner as Room
	var tiles := room.get_node_or_null("Tiles") if room else null
	if tiles == null:
		add_child(_wave)
		return
	room.add_child(_wave)
	var decor := room.get_node_or_null("Decor")
	room.move_child(_wave, mini(tiles.get_index(), decor.get_index() if decor else tiles.get_index()))


func _make_arm() -> void:
	_arm = Line2D.new()
	_arm.texture = ARM
	_arm.texture_mode = Line2D.LINE_TEXTURE_TILE
	_arm.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_arm.joint_mode = Line2D.LINE_JOINT_ROUND
	_arm.width = 32.0
	var shape := Curve.new()
	shape.max_value = 1.6
	shape.add_point(Vector2(0.0, 1.5))
	shape.add_point(Vector2(0.55, 0.95))
	shape.add_point(Vector2(1.0, 0.92))
	_arm.width_curve = shape
	var water := ShaderMaterial.new()
	water.shader = ARM_SHADER
	_arm.material = water
	_arm.show_behind_parent = true
	add_child(_arm)
	_splash = Sprite2D.new()
	_splash.texture = SPLASH
	_arm.add_child(_splash)


func _exit_tree() -> void:
	if is_instance_valid(_wave):
		_wave.queue_free()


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
		goal = boss.face + Vector2(0.0, -40.0)
	_head = _head.lerp(goal, 1.0 - exp(-delta * 3.4))
	_wave.visible = _rise > 0.0
	_wave.position = _head + Vector2(0.0, (1.0 - smoothstep(0.0, 1.0, _rise)) * HIDDEN)
	_wave.rotation = sin(_time * 0.7) * 0.02
	_look.queue_redraw()
	_update_arm()
	queue_redraw()


func _draw() -> void:
	if _rise > 0.0:
		_draw_hand()
	if _name_left > 0.0:
		var part := 1.0 - _name_left / NAME_TIME
		var at := _name_at + Vector2(0.0, -58.0 - part * 22.0)
		var alpha := minf(minf(part * 6.0, _name_left * 1.4), 1.0)
		Glow.draw(self, _name_at + Vector2(0.0, -30.0 - part * 60.0), 60.0, Color(0.8, 0.95, 1.0, 0.5 * alpha))
		_text(at, tr(_name), 16, Color(1.0, 0.96, 0.84, alpha))
	elif boss.is_open():
		_draw_open_time()
	if boss.can_name() and _name_left <= 0.0:
		_text(boss.face + Vector2(0.0, -76.0), tr("Вверх — назвать имя"), 8, Color(1.0, 0.96, 0.84))


func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := (at - Vector2(width * 0.5, 0.0)).round()
	draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.03, 0.05, 0.1, color.a))
	draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_look() -> void:
	var look := signf(boss._player.global_position.x - _wave.position.x) * 4.0
	var glare := 1.0 - _bow
	if glare > 0.0:
		for side: float in [-1.0, 1.0]:
			Glow.draw(_look, Vector2(side * 19.0 + look, -4.0), 24.0, Color(0.6, 1.0, 0.95, (0.5 + sin(_time * 2.3) * 0.12) * glare))
		_look.draw_texture(EYES, -EYES.get_size() * 0.5 + Vector2(look, -4.0), Color(1.0, 1.0, 1.0, glare))
	if _bow > 0.0: # лицо одного из утонувших
		Glow.draw(_look, Vector2(0.0, 4.0), 62.0, Color(0.75, 0.95, 1.0, 0.5 * _bow))
		_look.draw_texture(FACE, -FACE.get_size() * 0.5 + Vector2(0.0, 4.0), Color(1.0, 1.0, 1.0, _bow))


## Сколько ещё лицо будет открыто.
func _draw_open_time() -> void:
	var width := 44.0
	var from := boss.face + Vector2(-width * 0.5, -72.0)
	draw_rect(Rect2(from - Vector2.ONE, Vector2(width + 2.0, 4.0)), Color(0.04, 0.08, 0.14, 0.85))
	draw_rect(Rect2(from, Vector2(width * boss.get_open_part(), 2.0)), Color(0.8, 1.0, 0.96))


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


## От плеча в волне к запястью.
func _update_arm() -> void:
	var lift := _get_lift()
	_arm.visible = _rise > 0.0 and lift >= 0.0
	if not _arm.visible:
		return
	var wrist := _get_wrist(lift)
	var shoulder := _wave.position + Vector2(signf(wrist.x - _head.x) * 62.0, 66.0)
	# Из волны рука выходит вверх, на ладонь ложится сверху.
	var rise := shoulder + Vector2(signf(wrist.x - shoulder.x) * 26.0, -78.0 + sin(_time * 2.0) * 5.0)
	var fall := wrist + Vector2(0.0, -72.0)
	var hold := wrist + Vector2(0.0, 12.0)
	var points := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		points.append(shoulder.bezier_interpolate(rise, fall, hold, t))
	_arm.points = points
	_splash.position = shoulder


func _get_wrist(lift: float) -> Vector2:
	return boss.global_position + Vector2(0.0, -WRIST - lift * LIFT)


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
	var tone := Color(2.4, 0.9, 0.9) if is_near else (Color(3.0, 3.0, 3.0) if boss.flash_left > 0 else Color.WHITE)
	# Когти стоят на досках: нижний край картинки — это пол.
	draw_set_transform(at + Vector2(0.0, 1.0 - lift * LIFT), 0.0, Vector2(boss.facing, 1.0))
	draw_texture(HAND, -HAND.get_size() * Vector2(0.5, 1.0), tone)
	draw_set_transform(Vector2.ZERO)
	if boss.is_lying():
		for i in 6: # вода стекает с пальцев
			var part := fposmod(_time * 1.3 + i * 0.31, 1.0)
			draw_rect(Rect2(at + Vector2((i - 2.5) * 17.0, -8.0 + part * 8.0), Vector2(2.0, 3.0)), Color(0.7, 0.95, 1.0, 1.0 - part))
