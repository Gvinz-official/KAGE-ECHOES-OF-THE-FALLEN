class_name MaskAlly
extends Node2D
## Маска в бою с Чернильным псом. На середине боя она выбивает люк снизу и встаёт
## рядом с Рэем: подбегает и бьёт, и пёс оглушён. Её не ранят. Время — тиками.

const SPEED := 190.0
const REACH := 74.0
const LEAP_TICKS := 38
const LEAP_HEIGHT := 96.0
const FIRST_WAIT := 110
const REST_TICKS := 430
const SWING_TICKS := 40
const HIT_TICK := 22
const GUARD_DISTANCE := 130.0

@export var frames: SpriteFrames
@export var hound: InkHound
## Доски люка: разлетаются, когда она появляется.
@export var hatch: CanvasItem

var is_here: bool = false
var is_swinging: bool = false

var _wait: int = FIRST_WAIT
var _tick: int = 0
var _facing: int = 1
var _is_running: bool = false
var _sprite: AnimatedSprite2D

@onready var _floor: float = position.y


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position.y = -frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	add_child(_sprite)
	hide()
	if hound != null:
		hound.phase_changed.connect(_appear)
		hound.defeated.connect(queue_free) # дальше с ней говорят: её сменит Npc


func _appear() -> void:
	is_here = true
	_tick = 0
	show()
	if hatch != null:
		hatch.hide()
	CombatEvents.sound_requested.emit(&"roof_break", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -8.0), 6.0)


func is_leaping() -> bool:
	return is_here and _tick < LEAP_TICKS and position.y != _floor


func _physics_process(delta: float) -> void:
	if not is_here or not is_instance_valid(hound):
		return
	_is_running = false
	if _wait > REST_TICKS: # защита от неверных чисел
		_wait = REST_TICKS
	if _tick < LEAP_TICKS and not is_swinging and _wait == FIRST_WAIT:
		_tick += 1
		position.y = _floor - sin(float(_tick) / LEAP_TICKS * PI) * LEAP_HEIGHT
		if _tick == LEAP_TICKS:
			position.y = _floor
			_wait -= 1
	elif is_swinging:
		_swing()
	else:
		_approach(delta)
	_show()


func _approach(delta: float) -> void:
	_wait = maxi(_wait - 1, 0)
	var is_ready := _wait == 0 and hound.can_be_stabbed()
	var gap := hound.position.x - position.x
	_facing = 1 if gap >= 0.0 else -1
	if is_ready and absf(gap) <= REACH:
		is_swinging = true
		_tick = 0
		return
	# Пока отдыхает, держится от пса в стороне, но не за спиной у стены.
	var goal := position.x + gap if is_ready else hound.position.x - _facing * GUARD_DISTANCE
	var step := goal - position.x
	if absf(step) > 6.0 and (is_ready or absf(gap) < GUARD_DISTANCE - 30.0 or absf(gap) > GUARD_DISTANCE + 60.0):
		var next := position.x + clampf(step, -SPEED * delta, SPEED * delta)
		if _is_inside(next):
			position.x = next
			_is_running = true


func _is_inside(x: float) -> bool:
	var chest := global_position + Vector2(0.0, -16.0)
	var ray := PhysicsRayQueryParameters2D.create(chest, Vector2(x + signf(x - position.x) * 14.0, chest.y), 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _swing() -> void:
	_tick += 1
	if _tick == HIT_TICK and hound.can_be_stabbed() and absf(hound.position.x - position.x) < REACH + 50.0:
		hound.take_stab()
		_wait = REST_TICKS
	elif _tick >= SWING_TICKS:
		is_swinging = false


func _show() -> void:
	_sprite.flip_h = _facing < 0
	if is_swinging:
		_sprite.animation = &"slash_wide"
		_sprite.frame = mini(_tick * frames.get_frame_count(&"slash_wide") / SWING_TICKS, frames.get_frame_count(&"slash_wide") - 1)
		return
	var next: StringName = &"walk" if _is_running else &"idle"
	if _sprite.animation != next:
		_sprite.play(next)
