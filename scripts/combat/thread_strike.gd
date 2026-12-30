class_name ThreadStrike
extends CharacterBody2D
## Нить, падающая сверху: сначала тонкая линия показывает место, потом удар.

@export var attack: AttackData
@export var strike_sound: StringName = &"thread"

@onready var _runner: AttackRunner = $AttackRunner


func _ready() -> void:
	_runner.start(attack, 1)


func _physics_process(_delta: float) -> void:
	var before := _runner.phase
	_runner.tick(self)
	if _runner.phase == AttackRunner.Phase.ACTIVE and before == AttackRunner.Phase.STARTUP:
		CombatEvents.sound_requested.emit(strike_sound, global_position)
	if not _runner.is_running():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if not _runner.is_running():
		return
	var top := attack.hitbox.position.y
	var part := _runner.get_phase_progress()
	match _runner.phase:
		AttackRunner.Phase.STARTUP:
			var alpha := 0.25 + part * 0.5
			draw_line(Vector2(0, top), Vector2.ZERO, Color(1.0, 0.3, 0.36, alpha), 1.0)
			draw_line(Vector2(-10.0 + part * 8.0, -1), Vector2(10.0 - part * 8.0, -1), Color(1.0, 0.4, 0.4, alpha), 2.0)
		AttackRunner.Phase.ACTIVE:
			Glow.draw(self, Vector2(0, -16), 40.0, Color(1.0, 0.2, 0.3, 0.7))
			draw_line(Vector2(0, top), Vector2.ZERO, Color(0.95, 0.14, 0.26), 8.0)
			draw_line(Vector2(0, top), Vector2.ZERO, Color(1.0, 0.86, 0.86), 3.0)
		_:
			draw_line(Vector2(0, top), Vector2.ZERO, Color(0.95, 0.14, 0.26, 1.0 - part), 4.0 * (1.0 - part) + 1.0)
