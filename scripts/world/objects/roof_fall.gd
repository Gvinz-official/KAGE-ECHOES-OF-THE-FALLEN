class_name RoofFall
extends Node2D
## Дуэль под дождём: крыша не выдерживает, и Маска ловит Рэя за руку.
##
## Пока дуэли не было, это обычный кусок крыши. Потом он проваливается, Рэй повисает
## над улицей, Маска держит его — и отпускает над нижней крышей. Дальше дыра остаётся.
## Точка узла — левый верхний угол куска крыши. Всё по тикам.
enum Step { WHOLE, CRACK, SLIDE, HOLD, TALK, OPEN }

const CRACK_TICKS := 70
const SLIDE_TICKS := 34
const HOLD_TICKS := 60
const RELEASE_TICKS := 46
const GROUP := &"roof_fall"
const HANG := Vector2(-12.0, 34.0) ## от края дыры: ступни повисшего Рэя
const DEBRIS := 14

@export var size: Vector2 = Vector2(160.0, 48.0)
## Флаг победы в этой дуэли.
@export var flag: StringName
@export var words: DialogueData

var step: Step = Step.WHOLE

var _left: int = 0
var _body: StaticBody2D
var _mask: RainMask
var _player: Player
var _from: Vector2
var _mask_from: Vector2

@onready var _room := owner as Room


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 1
	if _room.state.has_flag(flag):
		step = Step.OPEN
		return
	_body = StaticBody2D.new()
	_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = size * 0.5
	_body.add_child(shape)
	add_child(_body)


## Комнату убирают посреди сцены: Рэй не должен остаться замершим.
func _exit_tree() -> void:
	if step in [Step.SLIDE, Step.HOLD, Step.TALK]:
		_release()


func begin(mask: RainMask, player: Player) -> void:
	if step != Step.WHOLE:
		return
	_mask = mask
	_player = player
	_enter(Step.CRACK, CRACK_TICKS)
	CombatEvents.sound_requested.emit(&"roof_crack", global_position + size * 0.5)


func _physics_process(_delta: float) -> void:
	queue_redraw()
	if step == Step.WHOLE or step == Step.OPEN:
		return
	_left -= 1
	match step:
		Step.CRACK:
			if _left <= 0:
				_break()
		Step.SLIDE:
			var part := 1.0 - float(_left) / SLIDE_TICKS
			_player.global_position = _from.lerp(_get_hang(), part * part)
			_mask.global_position = _mask_from.lerp(_get_edge() + Vector2(16.0, 0.0), smoothstep(0.0, 1.0, part))
			if _left <= 0:
				_player.movement.is_hanging = true
				CombatEvents.sound_requested.emit(&"grab", _player.global_position)
				_enter(Step.HOLD, HOLD_TICKS)
		Step.HOLD:
			_player.global_position = _get_hang() + Vector2(sin(_left * 0.12) * 1.5, 0.0)
			if _left <= 0:
				_enter(Step.TALK, RELEASE_TICKS)
				if words != null:
					_room.dialogue_requested.emit(words)
		Step.TALK:
			if _left <= 0:
				_release()
				_mask.leave()


func _enter(next: Step, ticks: int) -> void:
	step = next
	_left = ticks


## Правый край дыры: отсюда Маска тянет руку.
func _get_edge() -> Vector2:
	return global_position + Vector2(size.x, 0.0)


func _get_hang() -> Vector2:
	return _get_edge() + HANG


func _break() -> void:
	_body.queue_free()
	_body = null
	CombatEvents.impact.emit(global_position + size * 0.5, 7.0)
	CombatEvents.sound_requested.emit(&"roof_break", global_position + size * 0.5)
	_player.echo.interrupt()
	_player.movement.reset(_player)
	_player.combat.reset()
	_player.movement.facing = 1
	_player.set_active(false)
	_from = _player.global_position
	_mask_from = _mask.global_position
	_enter(Step.SLIDE, SLIDE_TICKS)


func _release() -> void:
	step = Step.OPEN
	if is_instance_valid(_player):
		_player.movement.is_hanging = false
		_player.combat.grant_invulnerability(60)
		_player.set_active(true)


func _draw() -> void:
	if step == Step.WHOLE or step == Step.CRACK:
		_draw_tiles(sin(_left * 2.1) * 1.5 if step == Step.CRACK else 0.0)
		if step == Step.CRACK:
			_draw_cracks(1.0 - float(_left) / CRACK_TICKS)
		return
	for side: float in [0.0, size.x]: # обломанные балки по краям
		var way := 1.0 if side == 0.0 else -1.0
		for i in 3:
			draw_line(Vector2(side, 7.0 + i * 15.0), Vector2(side + way * (12.0 - i * 3.0), 10.0 + i * 15.0), Color(0.27, 0.17, 0.2), 4.0)
	if step == Step.SLIDE or step == Step.HOLD:
		_draw_debris(float(SLIDE_TICKS - _left if step == Step.SLIDE else SLIDE_TICKS + HOLD_TICKS - _left))


func _draw_cracks(part: float) -> void:
	for i in 5:
		var x := size.x * (i + 0.5) / 5.0
		draw_polyline([Vector2(x, 0.0), Vector2(x + 7.0, size.y * 0.35 * part), Vector2(x - 5.0, size.y * 0.7 * part),
			Vector2(x + 4.0, size.y * part)], Color(0.02, 0.02, 0.05), 2.0)


func _draw_debris(age: float) -> void:
	for i in DEBRIS:
		var at := Vector2(size.x * fposmod(i * 0.618, 1.0) + sin(i * 3.0) * age * 0.4, 10.0 + age * age * (0.07 + (i % 4) * 0.02))
		draw_set_transform(at, age * 0.09 * (1.0 if i % 2 == 0 else -1.0))
		draw_rect(Rect2(-7.0, -2.0, 14.0, 5.0), Color(0.2, 0.22, 0.32) if i % 3 != 0 else Color(0.34, 0.2, 0.2))
	draw_set_transform(Vector2.ZERO)


## Черепица рядами, под ней балка.
func _draw_tiles(shake: float) -> void:
	draw_rect(Rect2(shake, 0.0, size.x, size.y), Color(0.1, 0.09, 0.15))
	for row in 3:
		var y := row * 9.0
		var x := -(row % 2) * 6.0
		while x < size.x:
			var from := maxf(x, 0.0)
			var width := minf(x + 11.0, size.x) - from
			if width > 0.0:
				draw_rect(Rect2(from + shake, y, width, 8.0), Color(0.21, 0.23, 0.33).darkened(row * 0.16))
				draw_rect(Rect2(from + shake, y, width, 1.0), Color(0.46, 0.54, 0.68).darkened(row * 0.2))
			x += 12.0
	draw_rect(Rect2(shake, 28.0, size.x, 5.0), Color(0.3, 0.18, 0.2))
	draw_rect(Rect2(shake, 28.0, size.x, 1.0), Color(0.5, 0.32, 0.3))
