class_name RailBarrier
extends CharacterBody2D
## Завал на распорках над рельсами: вагонетка проходит под ним, а тот, кто на ней
## стоит, должен подпрыгнуть. Удар клинка разносит его в щепки.
## Точка узла — середина низа завала, под ней распорки до рельсов.

const BARRIER := preload("res://assets/objects/rail_barrier.png")
const POST := 30.0

@export var attack: AttackData

var is_broken: bool = false

var _broken_ticks: int = 0

@onready var runner: AttackRunner = $AttackRunner


func _ready() -> void:
	($Hurtbox as Hurtbox).handler = _on_hit
	runner.connected.connect(func(_hit: HitInfo, _result: HitInfo.Result) -> void: smash())


func _physics_process(_delta: float) -> void:
	if is_broken:
		_broken_ticks += 1
		queue_redraw()
		if _broken_ticks > 40:
			queue_free()
		return
	if not runner.is_running():
		runner.start(attack, -1)
	runner.tick(self)


func _on_hit(_hit: HitInfo) -> HitInfo.Result:
	if is_broken:
		return HitInfo.Result.IGNORED
	smash()
	return HitInfo.Result.HIT


func smash() -> void:
	if is_broken:
		return
	is_broken = true
	CombatEvents.sound_requested.emit(&"wood_break", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, -20.0), 2.0)
	queue_redraw()


func _draw() -> void:
	for x: float in [-9.0, 7.0]:
		draw_rect(Rect2(x, -4.0, 3.0, POST + 4.0), Color(0.24, 0.16, 0.2))
		draw_rect(Rect2(x, -4.0, 1.0, POST + 4.0), Color(0.42, 0.29, 0.28))
	if not is_broken:
		draw_texture(BARRIER, Vector2(-12.0, -40.0))
		return
	for i in 6: # щепки
		var way := Vector2(cos(i * 1.7), -1.0 + sin(i * 2.3) * 0.5) * _broken_ticks * 2.4
		way.y += _broken_ticks * _broken_ticks * 0.09
		draw_set_transform(Vector2(0.0, -20.0) + way, _broken_ticks * 0.2 + i, Vector2.ONE)
		draw_rect(Rect2(-5.0, -1.5, 10.0, 3.0), Color(0.5, 0.32, 0.26, 1.0 - _broken_ticks / 40.0))
	draw_set_transform(Vector2.ZERO)
