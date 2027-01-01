class_name MercyTrial
extends Area2D
## Последний дом. Меч занесён, внизу подсказка из обучения: «Нажмите, чтобы ударить».
## Пройти можно, только ничего не нажимая. Любая кнопка — и отсчёт начинается снова.
## Потом Рэй прикладывает палец к губам, а в дверях это видит её отец.
const STILL_TICKS := 540
const HUSH_TICKS := 190
const FATHER_TICKS := 130
const FONT := preload("res://resources/ui/font.tres")

enum Step { WAIT, RAISED, HUSH, FATHER, OVER }

@export var flag: StringName
@export var girl_frames: SpriteFrames
@export var father_frames: SpriteFrames
@export var girl_at: Vector2 = Vector2(46.0, 0.0)
@export var father_at: Vector2 = Vector2(-150.0, 0.0)

var step: Step = Step.WAIT
var held: int = 0
var refusals: int = 0 ## сколько раз рука не послушалась
var _blink: int = 0
var _girl: AnimatedSprite2D
var _father: AnimatedSprite2D

@onready var _room := owner as Room


func _ready() -> void:
	z_index = 2
	_girl = _add(girl_frames, girl_at, true)
	_father = _add(father_frames, father_at, false)
	_father.hide()
	if _room.state.has_flag(flag):
		step = Step.OVER
		_girl.hide()


func _add(frames: SpriteFrames, at: Vector2, is_left: bool) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.position = at - Vector2(0.0, frames.get_frame_texture(&"idle", 0).get_size().y * 0.5)
	sprite.flip_h = is_left
	add_child(sprite)
	sprite.play(&"idle")
	return sprite


func _physics_process(_delta: float) -> void:
	_blink += 1
	queue_redraw()
	if step == Step.OVER:
		return
	var player := _get_player()
	if player == null:
		return
	match step:
		Step.WAIT:
			if player.is_on_floor():
				step = Step.RAISED
				held = 0
				player.global_position.x = global_position.x
				player.movement.facing = 1
				CombatEvents.sound_requested.emit(&"warning", global_position)
		Step.RAISED:
			_hold(player, &"raised")
			if player.is_pressing and held > 20:
				held = 20
				refusals += 1
			held += 1
			if held >= STILL_TICKS:
				_next(Step.HUSH)
		Step.HUSH:
			_hold(player, &"hush")
			held += 1
			if held == 60:
				_girl.play(&"hush" if girl_frames.has_animation(&"hush") else &"idle")
				CombatEvents.sound_requested.emit(&"sea_sigh", global_position)
			if held >= HUSH_TICKS:
				_father.show()
				_father.play(&"cut")
				CombatEvents.sound_requested.emit(&"strike_out", global_position + father_at)
				_next(Step.FATHER)
		Step.FATHER:
			_hold(player, &"hush")
			held += 1
			if held >= FATHER_TICKS:
				_next(Step.OVER)
				_room.state.set_flag(flag)


func _next(to: Step) -> void:
	step = to
	held = 0


func _hold(player: Player, pose: StringName) -> void:
	player.pose = pose
	player.is_held = true


func _get_player() -> Player:
	for body in get_overlapping_bodies():
		if body is Player:
			return body
	return null


func _draw() -> void:
	if step != Step.RAISED:
		return
	var alpha := 0.55 + 0.45 * sin(_blink * 0.07)
	_text(InputNames.fill("Нажмите {light_attack}, чтобы ударить"), -92.0, Color(1.0, 0.95, 0.9, alpha))
	if refusals > 0 and held < 130:
		_text(tr("Рука не слушается."), -78.0, Color(1.0, 0.6, 0.55))


func _text(text: String, y: float, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var from := Vector2(-width * 0.5, y).round()
	draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 5, Color(0.05, 0.03, 0.08, color.a))
	draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
