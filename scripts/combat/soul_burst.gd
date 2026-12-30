class_name SoulBurst
extends CharacterBody2D
## Разлом души: волна от одновременного удара Рэя и Эхо.

@export var attack: AttackData

@onready var _runner: AttackRunner = $AttackRunner


static func launch(scene: PackedScene, player: Player, point: Vector2, blow: AttackData = null) -> void:
	var burst := scene.instantiate() as SoulBurst
	burst.position = point
	if blow != null:
		burst.attack = blow
	player.add_sibling(burst)
	burst._runner.target_mask = player.combat.runner.target_mask # чей удар, того и волна
	burst._runner.damage_scale = player.combat.runner.damage_scale
	burst._runner.start(burst.attack, player.movement.facing)
	CombatEvents.impact.emit(point, burst.attack.shake)
	CombatEvents.sound_requested.emit(&"soul_break" if blow == null else &"thread_snap", point)


func _physics_process(_delta: float) -> void:
	_runner.tick(self)
	if not _runner.is_running():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _runner.phase == AttackRunner.Phase.STARTUP:
		return
	var size := attack.hitbox.size.x / 92.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(size, size))
	var part := 1.0 if _runner.phase == AttackRunner.Phase.RECOVERY else 0.0
	part = part * 0.4 + _runner.get_phase_progress() * (0.6 if part > 0.0 else 0.4)
	var fade := 1.0 - part
	Glow.draw(self, Vector2.ZERO, 40.0 + part * 50.0, Color(0.45, 0.7, 1.0, fade * 0.7))
	draw_arc(Vector2.ZERO, 14.0 + part * 44.0, 0.0, TAU, 32, Color(0.8, 0.94, 1.0, fade), 3.0 * fade + 1.0)
	# Трещины расходятся от середины.
	for i in 8:
		var angle := i * TAU / 8.0 + 0.3
		var from := Vector2.from_angle(angle) * (6.0 + part * 26.0)
		var middle := Vector2.from_angle(angle + 0.16) * (18.0 + part * 34.0)
		var to := Vector2.from_angle(angle - 0.05) * (30.0 + part * 42.0)
		draw_polyline(PackedVector2Array([from, middle, to]), Color(0.92, 0.98, 1.0, fade), 2.0)
