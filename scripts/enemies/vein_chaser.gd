class_name VeinChaser
extends CharacterBody2D
## Жила в погоне: ползёт за Рэем по рельсам и кусает, если он рядом.
## Убить её тут нельзя, но удар по голове сбивает бросок и отталкивает.
##
## Время считается тиками. Когда Рэй добрался до конца пути, она уходит под пол:
## дальше с ней дерутся как с боссом.

const DISTANCE := 96.0 ## так близко она держится
const SPEED := 215.0
const PUSH := 74.0
const PUSH_TICKS := 70
const BITE_EVERY := 130
const LUNGE := 240.0
const SINK_TICKS := 50
const REACHED := &"vein_run/reached"

@export var bite: AttackData
## Флаг победы над боссом: после неё погони нет.
@export var boss_flag: StringName
@export var start_x: float = 300.0 ## Рэй прошёл дальше — погоня началась
@export var end_x: float = 2000.0

var facing: int = 1
var is_chasing: bool = false

var _wait: int = 60
var _pushed_left: int = 0
var _sink: int = SINK_TICKS

@onready var runner: AttackRunner = $AttackRunner
@onready var _room := owner as Room


func _ready() -> void:
	($Hurtbox as Hurtbox).handler = _on_hit
	if _room.state.has_flag(boss_flag) or _room.state.has_flag(REACHED):
		queue_free()


func get_pose() -> Vector3:
	var open := 0.0
	if runner.is_running():
		open = runner.get_phase_progress() if runner.phase == AttackRunner.Phase.STARTUP else 1.0 - runner.get_phase_progress()
	return Vector3(float(_sink) / SINK_TICKS, open, 0.0)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var x := player.global_position.x
	if not is_chasing:
		_sink = mini(_sink + 1, SINK_TICKS)
		if x > start_x and x < end_x - 200.0 and player.is_physics_processing() and _sink == SINK_TICKS:
			is_chasing = true
			global_position.x = maxf(x - 190.0, 60.0)
			CombatEvents.sound_requested.emit(&"boss_roar", global_position)
			CombatEvents.impact.emit(global_position + Vector2(0.0, -10.0), 5.0)
		return
	if x >= end_x:
		_room.state.set_flag(REACHED) # от святилища у арены погоня заново не начнётся
	if x >= end_x or player.health.current == 0:
		is_chasing = false
		runner.stop()
		return
	_sink = maxi(_sink - 2, 0)
	_pushed_left = maxi(_pushed_left - 1, 0)
	facing = 1 if x >= global_position.x else -1
	var goal := x - DISTANCE * facing
	var speed := SPEED
	if _pushed_left > 0:
		goal -= PUSH * facing
	if runner.phase == AttackRunner.Phase.ACTIVE:
		goal = x
		speed = LUNGE + 170.0
	global_position.x = move_toward(global_position.x, goal, speed * delta)
	for node in get_parent().get_children():
		var barrier := node as RailBarrier
		if barrier != null and absf(barrier.global_position.x - global_position.x) < 24.0:
			barrier.smash() # ломится напролом
	_bite(absf(x - global_position.x))


func _bite(distance: float) -> void:
	if runner.is_running():
		runner.tick(self)
		return
	_wait -= 1
	if _wait <= 0 and distance < DISTANCE + 16.0:
		_wait = BITE_EVERY
		runner.start(bite, facing)
		CombatEvents.sound_requested.emit(&"warning", global_position)


func _on_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_chasing or _sink > 0 or _pushed_left > 0:
		return HitInfo.Result.IGNORED
	_pushed_left = PUSH_TICKS
	_wait = maxi(_wait, PUSH_TICKS)
	runner.stop()
	CombatEvents.impact.emit(hit.target.global_position + Vector2(facing * 20.0, -44.0), 3.0)
	return HitInfo.Result.HIT
