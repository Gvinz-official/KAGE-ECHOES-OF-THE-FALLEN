class_name EnemyVisual
extends AnimatedSprite2D
## Анимация врага, предупреждение об ударе и полоска здоровья.

const BAR_WIDTH := 26.0
const WARNING_TICKS := 12

@export var enemy: Enemy
## У босса своя полоса внизу экрана.
@export var show_bar: bool = true


func _physics_process(_delta: float) -> void:
	flip_h = enemy.facing < 0
	speed_scale = 0.0 if enemy.is_frozen() else 1.0
	self_modulate = Color.WHITE
	if enemy.state == Enemy.State.ATTACK:
		animation = enemy.runner.attack.animation
		frame = enemy.runner.phase - 1
		# Красная вспышка в конце замаха: пора парировать или уклоняться.
		if enemy.runner.phase == AttackRunner.Phase.STARTUP \
				and enemy.runner.attack.startup - enemy.runner.phase_tick <= WARNING_TICKS:
			self_modulate = Color(3.2, 1.1, 1.1)
	else:
		var next := _pick_animation()
		if animation != next:
			play(next)
	if enemy.flash_left > 0:
		self_modulate = Color(5.0, 5.0, 5.0)
	queue_redraw()


func _pick_animation() -> StringName:
	match enemy.state:
		Enemy.State.STAGGER: return &"stagger"
		Enemy.State.DEAD: return &"death"
	return &"walk" if absf(enemy.velocity.x) > 8.0 else &"idle"


func _draw() -> void:
	var health := enemy.health
	if not show_bar or health.current == health.maximum or enemy.state == Enemy.State.DEAD:
		return
	var origin := Vector2(-BAR_WIDTH * 0.5, -24.0)
	draw_rect(Rect2(origin, Vector2(BAR_WIDTH, 3.0)), Color(0.05, 0.04, 0.09, 0.9))
	var filled := BAR_WIDTH * health.current / health.maximum
	draw_rect(Rect2(origin, Vector2(filled, 3.0)), Color(0.72, 0.14, 0.2))
