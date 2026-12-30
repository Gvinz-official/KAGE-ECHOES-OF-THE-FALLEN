class_name EchoRefusal
extends Node2D
## Перелом: Эхо впервые не повторяет за Рэем. Его зовут добить Маску, а оно роняет
## меч, идёт к ней, встаёт на колени и подносит палец к губам.
##
## Рэй в это время стоит на месте. Точка узла — левый край площадки, size.x — её длина.
## Всё по тикам, на бой не влияет: Эхо и Маску здесь играют отдельные фигуры.

enum Step { WAIT, APPEAR, WALK, KNEEL, LUNGE, HUSH, TALK, UNMASK, NAME, WIND, OVER }

const GROUP := &"echo_refusal"
const GAP := 120.0 ## на столько Маска отступает
const STOP := 30.0 ## столько остаётся между ними
const DROP_AT := 84.0 ## здесь Эхо роняет меч
const WALK_SPEED := 46.0
const TICKS: Dictionary[Step, int] = {
	Step.APPEAR: 70, Step.KNEEL: 56, Step.LUNGE: 44, Step.HUSH: 130, Step.TALK: 40,
	Step.UNMASK: 90, Step.NAME: 30, Step.WIND: 150,
}
const PAPERS := 46
const LIST := preload("res://assets/props/name_scroll.png")

@export var length: float = 800.0
## Где стоит список имён, от левого края площадки.
@export var list_x: float = 640.0
@export var words: DialogueData
@export var name_words: DialogueData
@export var echo_frames: SpriteFrames
@export var mask_frames: SpriteFrames
@export var echo_material: Material
## Флаг победы: после неё сцены больше нет.
@export var flag: StringName

var step: Step = Step.WAIT
var _left: int = 0
var _mask: HillMask
var _player: Player
var _echo: AnimatedSprite2D
var _girl: AnimatedSprite2D
var _side: int = 1 ## с какой стороны от Рэя Маска
var _girl_from: float = 0.0
var _girl_to: float = 0.0
var _sword_x: float = INF

@onready var _room := owner as Room


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 1
	if _room.state.has_flag(flag):
		step = Step.OVER


## Комнату убирают посреди сцены: Рэй не должен остаться замершим.
func _exit_tree() -> void:
	if step != Step.WAIT and step != Step.OVER and is_instance_valid(_player):
		_player.set_active(true)


func begin(mask: HillMask, player: Player) -> void:
	if step != Step.WAIT:
		return
	_mask = mask
	_player = player
	var from := player.echo.echo.global_position if player.echo.echo.is_present() else player.global_position
	player.echo.interrupt()
	player.movement.reset(player)
	player.combat.reset()
	player.set_active(false)
	_side = 1 if mask.global_position.x >= player.global_position.x else -1
	var room_left := _side * (global_position.x + (length if _side > 0 else 0.0) - player.global_position.x)
	if room_left < GAP + 20.0: # у края некуда отступать: Маска встаёт с другой стороны
		_side = -_side
	player.movement.facing = _side
	_girl_from = mask.global_position.x
	_girl_to = player.global_position.x + _side * GAP
	from.x = player.global_position.x + _side * 14.0
	from.y = player.global_position.y
	_echo = _add_actor(echo_frames, &"idle", from, _side)
	_echo.material = echo_material
	_echo.modulate.a = 0.0
	_girl = _add_actor(mask_frames, &"idle", mask.global_position, -_side)
	mask.hide()
	_enter(Step.APPEAR)
	CombatEvents.sound_requested.emit(&"echo_appear", from)


func _add_actor(frames: SpriteFrames, animation: StringName, feet: Vector2, facing: int) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	actor.offset.y = -frames.get_frame_texture(animation, 0).get_size().y * 0.5
	actor.flip_h = facing < 0
	add_child(actor)
	actor.global_position = feet
	actor.play(animation)
	return actor


func _enter(next: Step) -> void:
	step = next
	_left = TICKS.get(next, 0)


func _physics_process(_delta: float) -> void:
	if step == Step.WAIT or step == Step.OVER:
		return
	queue_redraw()
	_left -= 1
	match step:
		Step.APPEAR:
			var part := 1.0 - float(_left) / TICKS[Step.APPEAR]
			_echo.modulate.a = minf(part * 2.0, 0.88)
			_girl.global_position.x = lerpf(_girl_from, _girl_to, smoothstep(0.0, 1.0, minf(part * 2.0, 1.0)))
			if _left <= 0:
				_echo.play(&"walk")
				_enter(Step.WALK)
		Step.WALK:
			_echo.global_position.x += _side * WALK_SPEED / 60.0
			var gap := absf(_girl.global_position.x - _echo.global_position.x)
			if gap <= DROP_AT and _sword_x == INF:
				_sword_x = _echo.global_position.x - global_position.x
				_echo.play(&"walk_empty")
				CombatEvents.sound_requested.emit(&"disarm", _echo.global_position)
			if gap <= STOP:
				_echo.play(&"kneel_down")
				_enter(Step.KNEEL)
		Step.KNEEL:
			if _left == TICKS[Step.KNEEL] - 26:
				_girl.play(&"stop")
				CombatEvents.sound_requested.emit(&"swing_light", _girl.global_position)
			if _left <= 0:
				CombatEvents.impact.emit(_echo.global_position + Vector2(0.0, -20.0), 3.0)
				CombatEvents.sound_requested.emit(&"refusal", _echo.global_position)
				_enter(Step.LUNGE)
		Step.LUNGE:
			if _left <= 0:
				_echo.play(&"hush")
				_enter(Step.HUSH)
		Step.HUSH:
			if _left <= 0:
				_enter(Step.TALK)
				_room.dialogue_requested.emit(words)
		Step.TALK:
			if _left <= 0:
				_girl.play(&"unmask")
				_enter(Step.UNMASK)
		Step.UNMASK:
			if _left <= 0:
				_girl.play(&"bare")
				_enter(Step.NAME)
				_room.dialogue_requested.emit(name_words)
		Step.NAME:
			if _left <= 0:
				_enter(Step.WIND)
				CombatEvents.sound_requested.emit(&"gust", _echo.global_position)
		Step.WIND:
			var part := 1.0 - float(_left) / TICKS[Step.WIND]
			_echo.modulate.a = 0.88 * (1.0 - smoothstep(0.35, 0.9, part))
			if _left <= 0:
				_finish()


func _finish() -> void:
	step = Step.OVER
	_echo.queue_free()
	_player.combat.grant_invulnerability(60)
	_player.set_active(true)
	_girl.queue_free()
	queue_redraw()
	if is_instance_valid(_mask):
		_mask.finish()


func _draw() -> void:
	if step != Step.WIND and step != Step.OVER:
		draw_texture(LIST, Vector2(list_x - LIST.get_width() * 0.5, -LIST.get_height()))
	else: # от списка осталась пустая рама
		for side: float in [-43.0, 43.0]:
			draw_line(Vector2(list_x + side, 0.0), Vector2(list_x + side, -55.0), Color(0.4, 0.27, 0.24), 4.0)
		draw_line(Vector2(list_x - 47.0, -55.0), Vector2(list_x + 47.0, -55.0), Color(0.5, 0.34, 0.27), 4.0)
	if step == Step.WAIT or step == Step.OVER:
		return
	if _sword_x != INF: # меч Эхо лежит там, где его бросили
		var alpha := _echo.modulate.a
		Glow.draw(self, Vector2(_sword_x, -3.0), 22.0, Color(0.4, 0.75, 1.0, 0.4 * alpha))
		draw_line(Vector2(_sword_x - 11.0, -1.0), Vector2(_sword_x + 10.0, -2.0), Color(0.75, 0.92, 1.0, alpha), 2.0)
		draw_line(Vector2(_sword_x - 16.0, -1.0), Vector2(_sword_x - 11.0, -1.0), Color(0.2, 0.3, 0.6, alpha), 2.0)
	if step == Step.WIND: # ветер уносит список
		var age := float(TICKS[Step.WIND] - _left)
		for i in PAPERS:
			var late := age - i * 1.4
			if late <= 0.0:
				continue
			var at := Vector2(list_x + (i % 9 - 4) * 9.0 + late * (2.6 + i % 5 * 0.5), -16.0 - i % 5 * 7.0 - late * (0.7 + i % 4 * 0.42) + sin(late * 0.12 + i) * 9.0)
			var turn := Vector2.from_angle(late * 0.16 + i)
			var fold := turn.orthogonal() * (1.2 + absf(sin(late * 0.2 + i)) * 2.4)
			draw_colored_polygon(PackedVector2Array([at - turn * 4.0 - fold, at + turn * 4.0 - fold, at + turn * 4.0 + fold, at - turn * 4.0 + fold]),
				Color(0.99, 0.96, 0.88, clampf((150.0 - age) / 30.0, 0.0, 1.0)))
