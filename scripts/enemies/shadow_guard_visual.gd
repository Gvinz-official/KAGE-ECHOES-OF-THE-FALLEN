class_name ShadowGuardVisual
extends EnemyVisual
## Прячет стража, пока он невидим, и рисует дым там, где он появится.


func _physics_process(delta: float) -> void:
	super(delta)
	if (enemy as ShadowGuard).is_hidden:
		self_modulate.a = 0.0


func _draw() -> void:
	var guard := enemy as ShadowGuard
	if not guard.is_hidden:
		super()
		return
	var spot := ShadowGuard.find_spot_behind(guard, guard._player, ShadowGuard.STEP_BEHIND) - global_position
	draw_smoke(self, spot, guard.runner.get_phase_progress(), 1.0)


## Клубы тени поднимаются от земли. Общее со скачком Императора.
static func draw_smoke(canvas: CanvasItem, point: Vector2, part: float, size: float) -> void:
	var time := Time.get_ticks_msec() * 0.003
	Glow.draw(canvas, point + Vector2(0.0, -14.0 * size), 34.0 * size, Color(0.9, 0.16, 0.26, 0.2 + part * 0.4))
	for i in 9:
		var rise := fposmod(time + i * 0.23, 1.0)
		var x := sin(i * 2.4 + time) * 13.0 * size
		canvas.draw_circle(point + Vector2(x, -rise * 36.0 * size), (5.0 - rise * 3.5) * size, Color(0.13, 0.07, 0.2, (1.0 - rise) * (0.4 + part * 0.5)))
