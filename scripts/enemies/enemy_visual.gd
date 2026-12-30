class_name EnemyVisual
extends AnimatedSprite2D
## Анимация врага, предупреждение об ударе и полоска здоровья.

const BAR_WIDTH := 26.0
const WARNING_TICKS := 12

@export var enemy: Enemy
## У босса своя полоса внизу экрана.
@export var show_bar: bool = true

var _was_warning: bool = false
var _was_dead: bool = false


func _physics_process(_delta: float) -> void:
	flip_h = enemy.facing < 0
	speed_scale = 0.0 if enemy.is_frozen() else 1.0
	self_modulate = Color.WHITE
	var is_warning := false
	if enemy.state == Enemy.State.ATTACK:
		animation = enemy.runner.attack.animation
		frame = enemy.runner.get_frame(sprite_frames.get_frame_count(animation))
		# Красная вспышка в конце замаха: пора парировать или уклоняться.
		if enemy.runner.phase == AttackRunner.Phase.STARTUP \
				and enemy.runner.attack.startup - enemy.runner.phase_tick <= WARNING_TICKS:
			self_modulate = Color(2.6, 0.9, 0.9)
			is_warning = true
	else:
		var next := _pick_animation()
		if animation != next:
			play(next)
	if is_warning and not _was_warning:
		CombatEvents.sound_requested.emit(&"warning", enemy.global_position)
	_was_warning = is_warning
	if enemy.state == Enemy.State.DEAD and not _was_dead:
		_was_dead = true
		CombatEvents.enemy_died.emit(enemy.global_position, not show_bar)
	if enemy.flash_left > 0:
		self_modulate = Color(5.0, 5.0, 5.0)
	queue_redraw()


## Капли падают, пока рана кровоточит: чем их больше, тем дольше.
func _draw_blood() -> void:
	var time := Time.get_ticks_msec() * 0.001
	var middle := sprite_frames.get_frame_texture(animation, 0).get_size().y * 0.5
	for i in 2 + int(enemy.bleed_left * 0.1):
		var part := fposmod(time * 1.4 + i * 0.41, 1.0)
		var at := Vector2(sin(i * 2.4) * 7.0, middle - 26.0 + part * 24.0)
		draw_rect(Rect2(at, Vector2(1.5, 3.0)), Color(0.86, 0.1, 0.18, 1.0 - part * 0.6))


func _pick_animation() -> StringName:
	match enemy.state:
		Enemy.State.STAGGER: return &"stagger"
		Enemy.State.DEAD: return &"death"
	return &"walk" if absf(enemy.velocity.x) > 8.0 else &"idle"


func _draw() -> void:
	if enemy.bleed_left > 0 and enemy.state != Enemy.State.DEAD:
		_draw_blood()
	var health := enemy.health
	if not show_bar or health.current == health.maximum or enemy.state == Enemy.State.DEAD:
		return
	var origin := Vector2(-BAR_WIDTH * 0.5, -16.0)
	draw_rect(Rect2(origin, Vector2(BAR_WIDTH, 3.0)), Color(0.05, 0.04, 0.09, 0.9))
	var filled := BAR_WIDTH * health.current / health.maximum
	draw_rect(Rect2(origin, Vector2(filled, 3.0)), Color(0.72, 0.14, 0.2))
