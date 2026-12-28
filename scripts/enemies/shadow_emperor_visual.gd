class_name ShadowEmperorVisual
extends EnemyVisual
## Скрывает Императора в тени и показывает дым там, где он выйдет.


func _physics_process(delta: float) -> void:
	super(delta)
	if (enemy as ShadowEmperor).is_hidden:
		self_modulate.a = 0.0


func _pick_animation() -> StringName:
	var emperor := enemy as ShadowEmperor
	if emperor.is_roaring:
		return &"roar"
	return super() if emperor.is_awake else &"rest"


func _draw() -> void:
	var emperor := enemy as ShadowEmperor
	if emperor.is_hidden:
		ShadowGuardVisual.draw_smoke(self, emperor.get_step_point() - global_position, emperor.runner.get_phase_progress(), 1.7)
	elif emperor.is_awake and emperor.is_furious() and emperor.state != Enemy.State.DEAD:
		Glow.draw(self, Vector2(0.0, 26.0), 70.0, Color(1.0, 0.15, 0.22, 0.3))
