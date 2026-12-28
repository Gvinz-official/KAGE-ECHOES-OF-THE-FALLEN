class_name Shockwave
extends CharacterBody2D
## Волна, бегущая по земле. Её можно перепрыгнуть, пройти рывком или заблокировать.

@export var attack: AttackData

var direction: int = 1

@onready var _runner: AttackRunner = $AttackRunner


func _ready() -> void:
	_runner.start(attack, direction)
	CombatEvents.sound_requested.emit(&"wave", global_position)


func _physics_process(_delta: float) -> void:
	_runner.tick(self)
	velocity = Vector2(direction * attack.lunge_speed, 0.0)
	move_and_slide()
	if is_on_wall() or not _runner.is_running():
		queue_free()
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.02
	Glow.draw(self, Vector2(0, -8), 24.0, Color(1.0, 0.2, 0.2, 0.5))
	# Языки пламени: впереди выше, сзади ниже.
	for i in 5:
		var x := direction * (8.0 - i * 6.0)
		var height := 20.0 - i * 3.0 + sin(time + i * 1.9) * 3.0
		_draw_flame(x, height, 5.0, Color(0.75, 0.12, 0.2, 0.9 - i * 0.12))
		_draw_flame(x + direction, height * 0.55, 3.0, Color(1.0, 0.7, 0.5, 0.9 - i * 0.15))


func _draw_flame(x: float, height: float, half: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x - half, 0), Vector2(x - direction * half * 0.6, -height),
		Vector2(x + half, 0)]), color)
