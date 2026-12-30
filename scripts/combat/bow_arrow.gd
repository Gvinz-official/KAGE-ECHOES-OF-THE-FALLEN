class_name BowArrow
extends CharacterBody2D
## Стрела из лука Рэя или Эхо. Летит прямо и гаснет о стену.
## Рычаги и стены не трогает: загадки решают клинком и Эхо, а не издалека.

const SCENE := "res://scenes/combat/bow_arrow.tscn"
const HAND := Vector2(12.0, -23.0)
const SPEED := 460.0

@export var attack: AttackData

var shooter: Fighter
var _heading: Vector2 = Vector2.RIGHT

@onready var _runner: AttackRunner = $AttackRunner


static func launch(from: Fighter, bow: AttackRunner) -> void:
	for degrees in bow.attack.shot_angles:
		var arrow := (load(SCENE) as PackedScene).instantiate() as BowArrow
		arrow.attack = bow.attack.shot
		arrow.shooter = from
		arrow._heading = Vector2.RIGHT.rotated(-deg_to_rad(degrees)) * Vector2(bow.facing, 1.0)
		from.add_sibling(arrow)
		arrow.global_position = from.global_position + Vector2(bow.facing * HAND.x, HAND.y)
		arrow._runner.target_mask = bow.target_mask
		arrow._runner.damage_scale = bow.damage_scale
		arrow._runner.relic_scale = bow.relic_scale


func _ready() -> void:
	_runner.only_living = true
	_runner.connected.connect(_on_connected)
	if attack != null: # в игре по сети стрелу могут собрать из слепка: удар придёт следом
		_runner.start(attack, 1 if _heading.x >= 0.0 else -1)


func is_from_echo() -> bool:
	return is_instance_valid(shooter) and shooter is Echo


func _physics_process(_delta: float) -> void:
	_runner.tick(self) # сначала ищем цель: стрела могла появиться вплотную к ней
	if is_queued_for_deletion():
		return
	velocity = _heading * SPEED
	move_and_slide()
	if get_slide_collision_count() > 0 or not _runner.is_running():
		_break()
	queue_redraw()


## Попадание стрелы — такое же попадание бойца: даёт силы, владение и «Разлом души».
func _on_connected(hit: HitInfo, result: HitInfo.Result) -> void:
	if is_instance_valid(shooter) and result == HitInfo.Result.HIT:
		shooter.combat.runner.connected.emit(hit, result)
	queue_free()


func _break() -> void:
	CombatEvents.sound_requested.emit(&"arrow_stuck", global_position)
	queue_free()


func _draw() -> void:
	var color := Color(0.5, 0.82, 1.0) if not is_from_echo() else Color(0.6, 0.6, 1.0)
	var side := _heading.orthogonal() * 3.0
	Glow.draw(self, Vector2.ZERO, 16.0, Color(color, 0.4))
	draw_line(-_heading * 34.0, -_heading * 12.0, Color(color, 0.3), 1.0)
	draw_line(-_heading * 13.0, _heading * 8.0, Color(0.36, 0.26, 0.24), 2.0)
	draw_line(_heading * 5.0, _heading * 11.0, Color(0.94, 0.98, 1.0), 2.0)
	for part: float in [-13.0, -10.0]:
		draw_line(_heading * part + side, _heading * (part + 4.0), color, 1.0)
		draw_line(_heading * part - side, _heading * (part + 4.0), color, 1.0)
