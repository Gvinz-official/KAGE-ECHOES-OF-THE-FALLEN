class_name StillTrial
extends Area2D
## Человек, который ждал палача: меч лежит на земле, старик заносит свой, и Рэй
## должен стоять. Ни шага, ни удара. Шевельнулся — старик опускает меч и ждёт снова.
## Время считается тиками.
const STILL_TICKS := 480
const RAISE_AT := 90
const FALL_AT := 400 ## старик роняет меч

@export var frames: SpriteFrames
## Испытание идёт, когда есть этот флаг и нет второго.
@export var needs: StringName
@export var done_flag: StringName
@export var words: DialogueData
@export var old_man: Vector2 = Vector2(34.0, 0.0)

var held: int = 0

var _sprite: AnimatedSprite2D
var _is_over: bool = false

@onready var _room := owner as Room
@onready var _hint: Label = $Hint


func _ready() -> void:
	_hint.z_index = 3
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position = old_man - Vector2(0.0, frames.get_frame_texture(&"idle", 0).get_size().y * 0.5)
	_sprite.flip_h = old_man.x > 0.0
	add_child(_sprite)
	_sprite.play(&"idle")
	_room.state.changed.connect(_update)
	_update()


func is_on() -> bool:
	return _room.state.has_flag(needs) and not _room.state.has_flag(done_flag)


func _update() -> void:
	visible = is_on()


func _physics_process(_delta: float) -> void:
	if not is_on() or _is_over:
		return
	var player := _get_player()
	_hint.visible = player != null and held < RAISE_AT
	if player == null or not _is_still(player):
		if held >= RAISE_AT:
			CombatEvents.sound_requested.emit(&"step_wood_0", global_position)
		held = 0
	else:
		held += 1
		if held == RAISE_AT:
			CombatEvents.sound_requested.emit(&"warning", global_position)
		elif held == FALL_AT:
			CombatEvents.sound_requested.emit(&"disarm", global_position + old_man)
		elif held >= STILL_TICKS:
			_is_over = true
			_room.dialogue_requested.emit(words)
	_show()


func _get_player() -> Player:
	for body in get_overlapping_bodies():
		if body is Player:
			return body
	return null


func _is_still(player: Player) -> bool:
	return player.is_on_floor() and player.velocity.length() < 2.0 and player.combat.state == PlayerCombat.State.FREE \
		and player.movement.input_y == 0 and not player.echo.is_recording()


func _show() -> void:
	var next: StringName = &"idle"
	if held >= FALL_AT:
		next = &"drop"
	elif held >= RAISE_AT:
		next = &"raise"
	if _sprite.animation != next:
		_sprite.play(next)


func _draw() -> void: # меч Рэя лежит между ними
	draw_line(Vector2(6.0, -1.0), Vector2(28.0, -1.0), Color(0.06, 0.07, 0.12), 3.0)
	draw_line(Vector2(6.0, -2.0), Vector2(22.0, -2.0), Color(0.62, 0.84, 1.0), 1.0)
	draw_line(Vector2(22.0, -2.0), Vector2(28.0, -2.0), Color(0.3, 0.32, 0.5), 2.0)
