class_name LostSpirit
extends UpPrompt
## Непозванный: дух в старых местах, который шепчет своё имя. Пока Рэй не умеет
## называть вслух, помочь ему нечем. Назвал — дух кланяется и уходит.
const FRAMES := preload("res://resources/enemies/name_shade_frames.tres")
const LEAVE_TICKS := 90
const SHARDS := 30

@export var word: String

var _leaving: int = 0
var _sprite: AnimatedSprite2D


func _ready() -> void:
	super()
	if _room.state.has_flag(_room.get_key(self)):
		queue_free()
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = FRAMES
	_sprite.position.y = -FRAMES.get_frame_texture(&"idle", 0).get_size().y * 0.5
	_sprite.modulate = Color(0.7, 0.85, 1.3, 0.55)
	add_child(_sprite)
	_sprite.play(&"idle")
	_update_hint()


func _update_hint() -> void:
	_hint.text = tr("Вверх — назвать: %s") % tr(word) if _room.state.has_ability(NameShade.VOICE) \
		else tr("Он шепчет имя. Повторить не выходит")


func _use() -> void:
	if _leaving > 0 or not _room.state.has_ability(NameShade.VOICE):
		return
	_leaving = LEAVE_TICKS
	_hint.hide()
	_sprite.play(&"bow")
	_room.state.set_flag(_room.get_key(self))
	_room.state.add_shards(SHARDS)
	CombatEvents.sound_requested.emit(&"call_name", global_position)
	CombatEvents.pickup_collected.emit(global_position + Vector2(0.0, -24.0))


func _physics_process(delta: float) -> void:
	super(delta)
	if _leaving == 0:
		return
	_leaving -= 1
	_sprite.modulate.a = 0.55 * _leaving / LEAVE_TICKS
	if _leaving == 0:
		queue_free()
