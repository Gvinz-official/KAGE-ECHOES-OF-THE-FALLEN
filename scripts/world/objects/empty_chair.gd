class_name EmptyChair
extends Node2D
## Пустой стул мужа О-Сэй. Сломать его нельзя, но удар по нему она не вынесет:
## бросается заслонить и открывается сама.

signal struck

const CHAIR := preload("res://assets/props/empty_chair.png")
const GROUP := &"empty_chair"
const SHAKE := 14

## После этого флага стула здесь нет: его унесли.
@export var gone_flag: StringName

var _shake: int = 0

@onready var _room := owner as Room


func _ready() -> void:
	add_to_group(GROUP)
	($Hurtbox as Hurtbox).handler = _on_hit
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	visible = not _room.state.has_flag(gone_flag)


func _physics_process(_delta: float) -> void:
	if _shake > 0:
		_shake -= 1
		queue_redraw()


func _on_hit(hit: HitInfo) -> HitInfo.Result:
	if not visible:
		return HitInfo.Result.IGNORED
	_shake = SHAKE
	CombatEvents.sound_requested.emit(&"block", global_position)
	if hit.get_fighter() != null:
		struck.emit()
	return HitInfo.Result.BLOCKED


func _draw() -> void:
	var size := CHAIR.get_size()
	draw_texture(CHAIR, Vector2(-size.x * 0.5 + sin(_shake * 1.6) * _shake * 0.15, -size.y))
