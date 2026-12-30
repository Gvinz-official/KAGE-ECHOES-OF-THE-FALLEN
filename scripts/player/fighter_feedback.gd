class_name FighterFeedback
extends Node2D
## Замечает шаги, прыжки, приземления, рывки и раны бойца и сообщает о них
## CombatEvents: там появятся пыль и звук. Ещё рисует следы рывка.
## Только смотрит на бойца и ничего в нём не меняет.

const TRAIL_POOL := 5
const TRAIL_EVERY := 3 ## тиков между следами
const TRAIL_MATERIAL := preload("res://resources/echo/spirit_material.tres")
const HARD_LANDING := 140.0

@export var fighter: Fighter
@export var visual: AnimatedSprite2D

var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _state: PlayerCombat.State = PlayerCombat.State.FREE
var _trails: Array[Sprite2D] = []
var _next_trail: int = 0
var _tick: int = 0


func _ready() -> void:
	# Узел готов раньше самого бойца, поэтому ждём его.
	fighter.ready.connect(func() -> void:
		fighter.movement.jumped.connect(_report.bind(&"jump"))
		fighter.movement.air_jumped.connect(func() -> void:
			_leave_trail()
			_report(&"air_jump"))
		fighter.movement.dodge_started.connect(_report.bind(&"dodge")), CONNECT_ONE_SHOT)
	visual.frame_changed.connect(_on_frame_changed)
	for i in TRAIL_POOL:
		var trail := Sprite2D.new()
		trail.top_level = true
		trail.z_index = -1
		trail.material = TRAIL_MATERIAL
		trail.modulate.a = 0.0
		add_child(trail)
		_trails.append(trail)


## Цвет следов рывка: у второго игрока он свой.
func set_trail_material(new_material: Material) -> void:
	for trail in _trails:
		trail.material = new_material


func _physics_process(delta: float) -> void:
	var on_floor := fighter.is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > HARD_LANDING:
		_report(&"land")
	_was_on_floor = on_floor
	_fall_speed = fighter.velocity.y
	var state := fighter.combat.state
	if state != _state:
		if state == PlayerCombat.State.HURT:
			_report(&"hurt")
		elif state == PlayerCombat.State.DEAD:
			_report(&"death")
		_state = state
	_tick += 1
	for trail in _trails:
		trail.modulate.a = move_toward(trail.modulate.a, 0.0, delta * 2.6)
	if fighter.movement.is_dodging() and _tick % TRAIL_EVERY == 0:
		_leave_trail()


func _leave_trail() -> void:
	var trail := _trails[_next_trail]
	_next_trail = (_next_trail + 1) % TRAIL_POOL
	trail.texture = visual.sprite_frames.get_frame_texture(visual.animation, visual.frame)
	trail.global_position = visual.global_position
	trail.flip_h = visual.flip_h
	trail.modulate.a = 0.55


## Нога касается земли в начале и в середине круга бега.
func _on_frame_changed() -> void:
	if visual.animation != &"run":
		return
	@warning_ignore("integer_division")
	var half := visual.sprite_frames.get_frame_count(&"run") / 2
	if visual.frame % half == 0 and fighter.is_on_floor():
		_report(&"step")


func _report(action: StringName) -> void:
	CombatEvents.fighter_acted.emit(action, fighter.global_position, fighter is Echo)
