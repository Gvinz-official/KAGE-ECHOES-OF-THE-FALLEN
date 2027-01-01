class_name ScribeFarewell
extends Node2D
## Последние минуты Содзю: закрывает дочь собой, держит кисть, пишет своё имя, уходит.
## Что показать, решают флаги. Чернила уходят вверх, когда имя написано.
const FADE_TICKS := 150

@export var frames: SpriteFrames
@export var shield_flag: StringName
@export var brush_flag: StringName
@export var signed_flag: StringName

var _gone: int = 0
var _tick: int = 0
var _sprite: AnimatedSprite2D

@onready var _room := owner as Room


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.position.y = -frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	add_child(_sprite)
	if _room.state.has_flag(signed_flag):
		_gone = FADE_TICKS
	_update()


func _physics_process(_delta: float) -> void:
	_tick += 1
	_update()


func _update() -> void:
	var state := _room.state
	visible = state.has_flag(shield_flag) and _gone < FADE_TICKS
	if not visible:
		return
	var next: StringName = &"last" if state.has_flag(brush_flag) else &"shield"
	if state.has_flag(signed_flag):
		_gone += 1
		_sprite.modulate.a = 1.0 - float(_gone) / FADE_TICKS
	if _sprite.animation != next:
		_sprite.play(next)
	queue_redraw()


func _draw() -> void:
	if _gone == 0:
		return
	for i in 22: # чернила уходят из него, и под ними — свет
		var part := fposmod(_tick * 0.012 + i * 0.13, 1.0)
		var at := Vector2(sin(i * 2.1 + part * 4.0) * 16.0, -8.0 - part * 70.0)
		draw_rect(Rect2(at, Vector2(2.0, 3.0)), Color(0.12, 0.1, 0.26, 1.0 - part) if i % 2 == 0 else Color(1.0, 0.86, 0.6, 1.0 - part))
