class_name InkBond
extends Node2D
## Строка, которой Писарь связал друзей Рэя. Рвётся от трёх ударов клинка.

signal cut

const HITS := 3
const SHAKE := 12
const INK := Color(0.08, 0.06, 0.2)

@export var flag: StringName
## Строка не поддаётся, пока Рэй не выслушал пленников.
@export var needs: StringName
@export var width: float = 56.0

var _left: int = HITS
var _shake: int = 0

@onready var _room := owner as Room


func _ready() -> void:
	($Hurtbox as Hurtbox).handler = _on_hit
	z_index = 1
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	visible = not _room.state.has_flag(flag)


func _physics_process(_delta: float) -> void:
	_shake = maxi(_shake - 1, 0)
	queue_redraw()


func _on_hit(_hit: HitInfo) -> HitInfo.Result:
	if not visible or _shake > 0:
		return HitInfo.Result.IGNORED
	_shake = SHAKE
	if not needs.is_empty() and not _room.state.has_flag(needs):
		return HitInfo.Result.BLOCKED
	_left -= 1
	CombatEvents.sound_requested.emit(&"bond_cut", global_position)
	if _left <= 0:
		CombatEvents.impact.emit(global_position + Vector2(0.0, -20.0), 5.0)
		_room.state.set_flag(flag)
		cut.emit()
	return HitInfo.Result.HIT


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.003
	for row in _left:
		var y := -12.0 - row * 10.0
		var last := Vector2(-width * 0.5, y)
		for i in range(1, 15): # строка обвивает и дрожит
			var next := Vector2(-width * 0.5 + width * i / 14.0, y + sin(i * 1.3 + time + row * 2.0) * (2.0 + _shake * 0.4))
			draw_line(last, next, Color(0.62, 0.6, 0.98, 0.8), 4.0)
			draw_line(last, next, INK, 2.0)
			if i % 2 == row % 2:
				draw_rect(Rect2(next.x - 1.0, next.y - 4.0, 2.0, 8.0), INK)
			last = next
