class_name Shockwave
extends CharacterBody2D
## Волна, бегущая по земле. Её можно перепрыгнуть, пройти рывком или заблокировать.

@export var attack: AttackData

var direction: int = 1

@onready var _runner: AttackRunner = $AttackRunner


func _ready() -> void:
	_runner.start(attack, direction)


func _physics_process(_delta: float) -> void:
	_runner.tick(self)
	velocity = Vector2(direction * attack.lunge_speed, 0.0)
	move_and_slide()
	if is_on_wall() or not _runner.is_running():
		queue_free()
	queue_redraw()


func _draw() -> void:
	var flicker := sin(Time.get_ticks_msec() * 0.03) * 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(-direction * 14, 0), Vector2(-direction * 4, -9 + flicker),
		Vector2(direction * 5, -17 - flicker), Vector2(direction * 9, 0)]), Color(0.9, 0.3, 0.3, 0.85))
	draw_colored_polygon(PackedVector2Array([Vector2(-direction * 6, 0), Vector2(direction * 3, -10 + flicker),
		Vector2(direction * 7, 0)]), Color(1.0, 0.75, 0.6))
