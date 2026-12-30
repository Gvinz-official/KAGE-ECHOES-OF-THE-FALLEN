class_name CoopBossVisual
extends EnemyVisual
## Облик боссов глав на двоих. Берёт анимации, которые есть у этого бойца.


func _pick_animation() -> StringName:
	var boss := enemy as Boss
	var picked := super()
	if boss.is_roaring:
		picked = &"roar"
	elif not boss.is_awake and sprite_frames.has_animation(&"rest"):
		picked = &"rest"
	elif boss.state == Enemy.State.STAGGER and boss._stun_left > 100 and sprite_frames.has_animation(&"fallen"):
		picked = &"fallen"
	elif boss is GateBrother and boss.phase == 2 and sprite_frames.has_animation(picked + "_2"):
		picked = StringName(picked + "_2")
	return picked


func _draw() -> void:
	super()
	var brother := enemy as GateBrother
	if brother != null and brother.is_kneeling: # когда встанет
		var center := Vector2(0.0, 2.0)
		draw_arc(center, 10.0, 0.0, TAU, 28, Color(0.05, 0.04, 0.09, 0.9), 5.0)
		draw_arc(center, 10.0, -PI * 0.5, -PI * 0.5 + TAU * brother.get_kneel_part(), 28, Color(1.0, 0.8, 0.45), 3.0)
	var keeper := enemy as SealKeeper
	if keeper != null and keeper.is_awake and not keeper.is_open and keeper.state != Enemy.State.DEAD:
		draw_arc(Vector2(0.0, 24.0), 46.0, 0.0, TAU, 40, Color(1.0, 0.78, 0.4, 0.28), 1.5)
