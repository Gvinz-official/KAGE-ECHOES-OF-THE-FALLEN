class_name FriendAlly
extends Node2D
## Друг в бою: Дзин бьёт молотом, О-Рин бросает фонари, музыкант сбивает врагов с ритма.
## Друзей не ранят, и последний удар они оставляют Рэю. Время считается тиками.

enum Role { SMITH, ORIN, BARD, BLADE }

const SPEED := 128.0
const REACH: Dictionary[Role, float] = {Role.SMITH: 54.0, Role.ORIN: 330.0, Role.BARD: 260.0, Role.BLADE: 58.0}
const REST: Dictionary[Role, int] = {Role.SMITH: 190, Role.ORIN: 170, Role.BARD: 230, Role.BLADE: 110}
const DAMAGE: Dictionary[Role, int] = {Role.SMITH: 22, Role.ORIN: 14, Role.BARD: 4, Role.BLADE: 12}
const STUN: Dictionary[Role, int] = {Role.SMITH: 80, Role.ORIN: 0, Role.BARD: 70, Role.BLADE: 0}
const ACTION: Dictionary[Role, StringName] = {Role.SMITH: &"hammer", Role.ORIN: &"throw", Role.BARD: &"song", Role.BLADE: &"slash"}
const SWING_TICKS := 44
const HIT_TICK := 24
const FLY_TICKS := 34
const LANTERN := preload("res://assets/props/lantern.png")

@export var role: Role = Role.SMITH
@export var frames: SpriteFrames
## Он здесь, пока есть первый флаг и нет второго.
@export var appears_with: StringName
@export var leaves_with: StringName
## Ещё один обязательный флаг: Дзин в бою, только если Рэй его когда-то спас.
@export var needs: StringName
## В бою с Чистым листом друзья входят во второй фазе.
@export var page: BlankPage
## В бою с Тысячей дракон сам решает, чья сейчас очередь.
@export var dragon: Thousand

var is_swinging: bool = false
var is_taken: bool = false ## его держит дракон

var _wait: int = 70
var _tick: int = 0
var _facing: int = 1
var _is_running: bool = false
var _goal: Enemy
var _shot_from: Vector2
var _shot_left: int = 0
var _ring: int = 0
var _sprite: AnimatedSprite2D

@onready var _room := owner as Room
@onready var _home: float = position.x


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position.y = -frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	add_child(_sprite)
	_sprite.play(&"idle")
	_wait += role * 40 # бьют по очереди


func is_here() -> bool:
	var state := _room.state
	if not needs.is_empty() and not state.has_flag(needs):
		return false
	if dragon != null:
		return is_instance_valid(dragon) and dragon.calls(self)
	if page != null:
		return is_instance_valid(page) and page.is_awake and page.phase == 2 and not page.is_hidden
	return state.has_flag(appears_with) and not state.has_flag(leaves_with)


func _physics_process(delta: float) -> void:
	visible = is_here()
	if not visible:
		is_swinging = false
		_shot_left = 0
		return
	_is_running = false
	_wait = maxi(_wait - 1, 0)
	_ring = maxi(_ring - 1, 0)
	_fly()
	if is_swinging:
		_swing()
	else:
		_approach(delta)
	_show()
	queue_redraw()


func _find_goal() -> Enemy:
	var best: Enemy = null
	for enemy in _room.get_enemies():
		if enemy.state == Enemy.State.DEAD or not enemy.can_be_helped_with():
			continue
		if best == null or absf(enemy.position.x - position.x) < absf(best.position.x - position.x):
			best = enemy
	return best


func _approach(delta: float) -> void:
	_goal = _find_goal()
	var goal_x := _home
	if _goal != null:
		var gap := _goal.position.x - position.x
		_facing = 1 if gap >= 0.0 else -1
		if _wait == 0 and absf(gap) <= REACH[role] and absf(_goal.position.y - position.y) < 90.0:
			is_swinging = true
			_tick = 0
			return
		if _wait == 0:
			goal_x = _goal.position.x
	var step := goal_x - position.x
	if (role == Role.SMITH or role == Role.BLADE) and absf(step) > 4.0: # О-Рин и музыкант бьют с места
		_facing = 1 if step > 0.0 else -1
		position.x += clampf(step, -SPEED * delta, SPEED * delta)
		_is_running = true


func _swing() -> void:
	_tick += 1
	if _tick == HIT_TICK:
		_wait = REST[role]
		match role:
			Role.BLADE:
				_strike()
				CombatEvents.sound_requested.emit(&"swing_enemy", global_position)
			Role.SMITH:
				_strike()
				CombatEvents.sound_requested.emit(&"boss_slam", global_position)
				CombatEvents.impact.emit(global_position + Vector2(_facing * 34.0, -4.0), 4.0)
			Role.ORIN:
				_shot_left = FLY_TICKS
				_shot_from = global_position + Vector2(_facing * 14.0, -40.0)
				CombatEvents.sound_requested.emit(&"dodge", global_position)
			Role.BARD:
				_ring = 40
				CombatEvents.sound_requested.emit(&"biwa", global_position)
				for enemy in _room.get_enemies():
					if enemy.can_be_helped_with() and absf(enemy.position.x - position.x) < REACH[role]:
						enemy.take_help(DAMAGE[role], STUN[role])
	elif _tick >= SWING_TICKS:
		is_swinging = false


func _strike() -> void:
	if is_instance_valid(_goal) and _goal.can_be_helped_with() and absf(_goal.position.x - position.x) < REACH[role] + 40.0:
		_goal.take_help(DAMAGE[role], STUN[role])


func _fly() -> void:
	if _shot_left == 0:
		return
	_shot_left -= 1
	if _shot_left == 0 and is_instance_valid(_goal) and _goal.can_be_helped_with():
		_goal.take_help(DAMAGE[role], STUN[role])
		CombatEvents.sound_requested.emit(&"fire", _goal.global_position)


func _show() -> void:
	_sprite.flip_h = _facing < 0
	if is_swinging:
		var count := frames.get_frame_count(ACTION[role])
		_sprite.animation = ACTION[role]
		_sprite.frame = mini(_tick * count / SWING_TICKS, count - 1)
		return
	var next: StringName = (&"run" if frames.has_animation(&"run") else &"walk") if _is_running else &"idle"
	if _sprite.animation != next:
		_sprite.play(next)


func _draw() -> void:
	if _ring > 0: # звук расходится кольцом
		var part := 1.0 - _ring / 40.0
		draw_arc(Vector2(0.0, -24.0), 20.0 + part * 220.0, 0.0, TAU, 40, Color(0.7, 0.8, 1.0, 0.7 * (1.0 - part)), 2.0)
	if _shot_left > 0 and is_instance_valid(_goal):
		var part := 1.0 - float(_shot_left) / FLY_TICKS
		var at := _shot_from.lerp(_goal.global_position + Vector2(0.0, -20.0), part) - Vector2(0.0, sin(part * PI) * 46.0) - global_position
		Glow.draw(self, at, 28.0, Color(1.0, 0.5, 0.25, 0.6))
		draw_set_transform(at, part * 7.0, Vector2.ONE)
		draw_texture(LANTERN, Vector2(-16.0, -16.0))
		draw_set_transform(Vector2.ZERO)
