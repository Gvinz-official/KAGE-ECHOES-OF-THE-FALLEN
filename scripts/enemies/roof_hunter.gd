class_name RoofHunter
extends CharacterBody2D
## Хаяо в погоне по крышам. Он идёт ровно по следу Рэя: там же бежит, там же
## прыгает. Пока Рэй бежит, расстояние держится, а стоит замешкаться — догоняет и бьёт.
## Убить его тут нельзя, удар лишь ненадолго останавливает.
##
## Время считается тиками, случайности нет. В конце крыш погоня кончается.
const STEP := 0.6 ## короче этого шаг в след не пишется
const LAG := 34 ## столько точек следа между ними, когда он бежит вровень
const REACH := 62.0
const PAUSE_TICKS := 80
const REST_TICKS := 70
const REACHED := &"roof_lane/reached"

@export var strike: AttackData
@export var frames: SpriteFrames
@export var start_x: float = 260.0 ## Рэй прошёл дальше — погоня началась
@export var end_x: float = 2000.0

var facing: int = 1
var is_chasing: bool = false

var _trail: PackedVector2Array = []
var _pause_left: int = 0
var _rest_left: int = 0
var _is_moving: bool = false
var _sprite: AnimatedSprite2D

@onready var runner: AttackRunner = $AttackRunner
@onready var _room := owner as Room


func _ready() -> void:
	($Hurtbox as Hurtbox).handler = _on_hit
	runner.connected.connect(func(_hit: HitInfo, _result: HitInfo.Result) -> void: _rest_left = REST_TICKS + 30)
	if _room.state.has_flag(REACHED):
		queue_free()
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position.y = -frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	add_child(_sprite)
	_sprite.play(&"idle")


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.is_physics_processing():
		return
	var at := player.global_position
	if not is_chasing:
		if at.x > start_x and at.x < end_x:
			is_chasing = true
			_start_trail(at)
			CombatEvents.sound_requested.emit(&"boss_roar", global_position)
		return
	if at.x >= end_x:
		_room.state.set_flag(REACHED)
		runner.stop()
		queue_free() # дальше он ждёт на пирсе
		return
	if at.distance_to(_trail[_trail.size() - 1]) >= STEP:
		_trail.append(at)
	_is_moving = false
	if player.health.current == 0:
		runner.stop()
	elif runner.is_running():
		runner.tick(self)
		if not runner.is_running():
			_rest_left = maxi(_rest_left, REST_TICKS)
	elif _pause_left > 0:
		_pause_left -= 1
	else:
		_follow(at)
	_show()


## До Рэя он сначала добегает по прямой.
func _start_trail(at: Vector2) -> void:
	var count := maxi(int(absf(at.x - global_position.x) / 3.0), 1)
	_trail = []
	for i in count + 1:
		_trail.append(global_position.lerp(at, float(i) / count))


func _follow(at: Vector2) -> void:
	_rest_left = maxi(_rest_left - 1, 0)
	var gap := at - global_position
	if absf(gap.x) > 3.0:
		facing = 1 if gap.x > 0.0 else -1
	if gap.length() < REACH:
		if _rest_left == 0 and absf(gap.y) < 30.0:
			runner.start(strike, facing)
			CombatEvents.sound_requested.emit(&"warning", global_position)
		return
	# Далеко отстал — бежит по следу быстрее, вровень — с той же скоростью, что и Рэй.
	var points := 2 if _trail.size() > LAG * 2 else 1
	if _trail.size() <= LAG and _rest_left > 0:
		return
	for i in points:
		if _trail.size() > 1:
			_trail.remove_at(0)
	global_position = _trail[0]
	_is_moving = true


func _on_hit(hit: HitInfo) -> HitInfo.Result:
	if not is_chasing or _pause_left > 0:
		return HitInfo.Result.IGNORED
	_pause_left = PAUSE_TICKS
	runner.stop()
	CombatEvents.sound_requested.emit(&"block", global_position)
	CombatEvents.impact.emit(hit.target.global_position + Vector2(0.0, -20.0), 2.0)
	return HitInfo.Result.BLOCKED


func _show() -> void:
	_sprite.flip_h = facing < 0
	if runner.is_running():
		_sprite.animation = strike.animation
		_sprite.frame = runner.get_frame(frames.get_frame_count(strike.animation))
		var is_near := runner.phase == AttackRunner.Phase.STARTUP and strike.startup - runner.phase_tick <= EnemyVisual.WARNING_TICKS
		_sprite.self_modulate = Color(2.6, 0.9, 0.9) if is_near else Color.WHITE
		return
	_sprite.self_modulate = Color.WHITE
	var next: StringName = &"stagger" if _pause_left > 0 else (&"walk" if _is_moving else &"idle")
	if _sprite.animation != next:
		_sprite.play(next)
