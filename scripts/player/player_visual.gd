class_name PlayerVisual
extends AnimatedSprite2D
## Выбирает анимацию по состоянию движения и боя. На игровую логику не влияет.

@export var player: Fighter

var _was_on_floor: bool = true
var _landing: bool = false


func _ready() -> void:
	animation_finished.connect(func() -> void: _landing = false)


func _physics_process(_delta: float) -> void:
	flip_h = player.movement.facing < 0
	var frames_now := player.combat.combo.weapon.frames
	var rei := player as Player
	if rei != null and rei.disguise != null:
		frames_now = rei.disguise
	if sprite_frames != frames_now:
		sprite_frames = frames_now
		play(&"idle")
	speed_scale = 0.0 if player.is_frozen() else 1.0
	var combat := player.combat
	# Мигание, пока Рэй неуязвим после удара.
	var blink := combat.is_invulnerable() and Engine.get_physics_frames() % 8 < 4
	modulate.a = 0.35 if blink and combat.state != PlayerCombat.State.DEAD else 1.0

	if rei != null and not rei.pose.is_empty() and sprite_frames.has_animation(rei.pose):
		if animation != rei.pose:
			play(rei.pose)
		return
	var on_floor := player.is_on_floor()
	if on_floor and not _was_on_floor:
		_landing = true
	_was_on_floor = on_floor

	if combat.state == PlayerCombat.State.ATTACK:
		# Кадр зависит от фазы удара, поэтому картинка всегда совпадает с уроном.
		_landing = false
		animation = combat.runner.attack.animation
		frame = combat.runner.get_frame(sprite_frames.get_frame_count(animation))
		return

	var next := _pick_animation(on_floor)
	if next != &"land":
		_landing = false
	if animation != next:
		play(next)


func _pick_animation(on_floor: bool) -> StringName:
	match player.combat.state:
		PlayerCombat.State.GUARD: return &"guard"
		PlayerCombat.State.HURT: return &"hurt"
		PlayerCombat.State.DEAD: return &"death"
	if player.movement.is_dodging():
		return &"dodge"
	if player.movement.is_clinging() or player.movement.is_hanging:
		return &"cling"
	if player.movement.is_gliding(player) and sprite_frames.has_animation(&"glide"):
		return &"glide"
	if player.movement.is_winging():
		return &"fall"
	if player.movement.is_swimming():
		return &"swim"
	if not on_floor:
		return &"jump" if player.velocity.y < 0.0 else &"fall"
	if absf(player.velocity.x) > 10.0:
		return &"run"
	return &"land" if _landing else &"idle"
