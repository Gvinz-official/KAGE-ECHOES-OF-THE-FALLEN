class_name SmithAlly
extends Node2D
## Дзин в бою с Жилой. Подбегает и бьёт молотом: она оглушена, самое время нападать.
## Его не ранят: он знает её повадки двадцать лет. Время считается тиками.

const SPEED := 120.0
const REACH := 62.0
const FIRST_WAIT := 300
const REST_TICKS := 620
const SWING_TICKS := 44
const HIT_TICK := 30

@export var frames: SpriteFrames
@export var vein: CrystalVein
## Он помогает, только если Рэй открыл его клетку.
@export var needs: StringName = &"quest_smith/cage"

var is_swinging: bool = false

var _wait: int = FIRST_WAIT
var _tick: int = 0
var _facing: int = 1
var _is_running: bool = false
var _sprite: AnimatedSprite2D

@onready var _home: float = position.x


func _ready() -> void:
	if not (owner as Room).state.has_flag(needs):
		queue_free()
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position.y = -frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	add_child(_sprite)
	_sprite.play(&"idle")
	if vein != null:
		vein.defeated.connect(queue_free) # дальше с ним можно поговорить: его сменит Npc


func _physics_process(delta: float) -> void:
	_is_running = false
	if not is_instance_valid(vein): # побеждена раньше, комнату открыли заново
		queue_free()
		return
	if vein.is_awake:
		if is_swinging:
			_swing()
		else:
			_approach(delta)
	_show()


func _approach(delta: float) -> void:
	_wait = maxi(_wait - 1, 0)
	var is_ready := _wait == 0 and vein.can_be_hammered()
	var goal := vein.position.x if is_ready else _home
	var gap := goal - position.x
	if is_ready and absf(gap) <= REACH:
		_facing = 1 if gap >= 0.0 else -1
		is_swinging = true
		_tick = 0
	elif absf(gap) > 3.0:
		_facing = 1 if gap > 0.0 else -1
		position.x += clampf(gap, -SPEED * delta, SPEED * delta)
		_is_running = true


func _swing() -> void:
	_tick += 1
	if _tick == HIT_TICK and vein.can_be_hammered() and absf(vein.position.x - position.x) < REACH + 50.0:
		vein.take_hammer()
		_wait = REST_TICKS
	elif _tick >= SWING_TICKS:
		is_swinging = false


func _show() -> void:
	_sprite.flip_h = _facing < 0
	if is_swinging:
		_sprite.animation = &"hammer"
		_sprite.frame = mini(_tick * frames.get_frame_count(&"hammer") / SWING_TICKS, frames.get_frame_count(&"hammer") - 1)
	else:
		var next: StringName = &"run" if _is_running else &"idle"
		if _sprite.animation != next:
			_sprite.play(next)
