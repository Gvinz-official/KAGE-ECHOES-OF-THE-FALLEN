class_name PrisonGuard
extends Node2D
## Страж тюрьмы: ходит с фонарём туда и обратно. Он не бьёт и его не убить —
## он уже мёртв и просто стережёт. Заметил Рэя — звонит, и Рэй снова у входа.
##
## Обойти можно так: переждать в нише (HideSpot), пройти над светом по балкам
## или отвлечь Эхо: на него страж идёт смотреть.
## Время считается тиками, случайности нет.

const SPEED := 34.0
const SIGHT := 138.0
const LOW := 14.0 ## видит всё от пола до этой высоты над собой…
const HIGH := 46.0 ## …и чуть выше головы
const NEAR := 46.0
const TOUCH := 13.0
const NOTICE_TICKS := 26
const TURN_TICKS := 70
const ECHO_RANGE := 260.0
const HEAR_RANGE := 120.0
const LOST_TICKS := 50

## Насколько он отходит влево и вправо от своего места.
@export var left: float = 100.0
@export var right: float = 100.0
@export_enum("Влево:-1", "Вправо:1") var facing: int = 1
@export var frames: SpriteFrames
## С любым из этих флагов стражи здесь больше нет.
@export var leaves_with: Array[StringName]

var alert: int = 0
var is_lured: bool = false

var _wait: int = 0
var _is_ringing: bool = false
var _sprite: AnimatedSprite2D
var _mark: Label

@onready var _room := owner as Room
@onready var _home: float = position.x


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position.y = -frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	add_child(_sprite)
	_sprite.play(&"walk")
	_mark = Label.new()
	_mark.position = Vector2(-8.0, -74.0)
	_mark.z_index = 3
	_mark.add_theme_font_size_override(&"font_size", 16)
	add_child(_mark)
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	var is_here := not leaves_with.any(_room.state.has_flag)
	visible = is_here
	set_physics_process(is_here)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if _is_ringing or player == null:
		return
	is_lured = false
	var goal := position.x
	var before := position.x
	var echo := player.echo.echo
	if echo.is_present() and _is_level(echo.global_position) and absf(echo.global_position.x - global_position.x) < ECHO_RANGE:
		is_lured = true
		_wait = LOST_TICKS
		facing = 1 if echo.global_position.x > global_position.x else -1
		if absf(echo.global_position.x - global_position.x) > 30.0:
			goal += facing * SPEED * 1.5 * delta
	elif _hears(player):
		facing = 1 if player.global_position.x > global_position.x else -1
		_wait = LOST_TICKS
	elif _wait > 0:
		_wait -= 1
		if _wait == 0 and _is_at_end():
			facing = -facing
	elif alert == 0:
		goal += facing * SPEED * delta
	position.x = clampf(goal, _home - left - (80.0 if is_lured else 0.0), _home + right + (80.0 if is_lured else 0.0))
	if _wait == 0 and _is_at_end():
		_wait = TURN_TICKS
	_look(player)
	_show(absf(position.x - before) > 0.01)


func _is_at_end() -> bool:
	return position.x <= _home - left + 0.5 if facing < 0 else position.x >= _home + right - 0.5


func _is_level(point: Vector2) -> bool:
	var height := global_position.y - point.y
	return height > -LOW and height < HIGH


## Удар клинка в тишине слышно.
func _hears(player: Player) -> bool:
	return player.combat.state == PlayerCombat.State.ATTACK and _is_level(player.global_position) \
		and absf(player.global_position.x - global_position.x) < HEAR_RANGE


func sees(player: Player) -> bool:
	if player.health.current == 0 or not _is_level(player.global_position) or HideSpot.is_hidden(player):
		return false
	var gap := player.global_position.x - global_position.x
	if absf(gap) < TOUCH:
		return true
	if gap * facing < 0.0 or absf(gap) > SIGHT:
		return false
	var eyes := Vector2(0.0, -22.0)
	var ray := PhysicsRayQueryParameters2D.create(global_position + eyes, player.global_position + eyes, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _look(player: Player) -> void:
	if not sees(player):
		alert = maxi(alert - 1, 0)
		return
	if alert == 0:
		CombatEvents.sound_requested.emit(&"warning", global_position)
	alert += 3 if absf(player.global_position.x - global_position.x) < NEAR else 1
	if alert >= NOTICE_TICKS:
		_ring(player)


func _ring(player: Player) -> void:
	_is_ringing = true
	player.set_active(false)
	_sprite.play(&"alarm")
	CombatEvents.sound_requested.emit(&"toll", global_position)
	CombatEvents.impact.emit(global_position, 4.0)
	_mark.text = "!"
	queue_redraw()
	_room.restart_requested.emit()


func _show(is_walking: bool) -> void:
	_sprite.flip_h = facing < 0
	var next: StringName = &"walk" if is_walking else &"idle"
	if _sprite.animation != next:
		_sprite.play(next)
	_mark.text = "?" if is_lured or (alert > 0 and alert * 2 < NOTICE_TICKS) else "!" if alert > 0 else ""
	queue_redraw()


## Свет фонаря — ровно то, что он видит. Чем ближе тревога, тем он краснее.
func _draw() -> void:
	var part := clampf(alert / float(NOTICE_TICKS), 0.0, 1.0)
	var color := Color(1.0, 0.8, 0.45).lerp(Color(1.0, 0.2, 0.2), part)
	if is_lured:
		color = Color(0.55, 0.75, 1.0)
	var lamp := Vector2(facing * 18.0, -34.0)
	var far := facing * SIGHT
	draw_polygon(PackedVector2Array([lamp, Vector2(far, -HIGH), Vector2(far, 0.0), Vector2(facing * 4.0, 0.0)]),
		PackedColorArray([Color(color, 0.34 + part * 0.2), Color(color, 0.05 + part * 0.15), Color(color, 0.08 + part * 0.15), Color(color, 0.2)]))
