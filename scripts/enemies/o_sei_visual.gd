class_name OSeiVisual
extends EnemyVisual
## О-Сэй: бежит к стулу раскинув руки, открытая — держится за бок.


func _ready() -> void:
	_was_dead = true # пеплом не рассыпается


func _pick_animation() -> StringName:
	var boss := enemy as OSei
	if boss.is_kneeling:
		return &"kneel"
	if boss.is_roaring:
		return &"roar"
	if boss.is_saving:
		return &"save"
	if boss.is_open:
		return &"hurt"
	return super()


func _draw() -> void:
	super()
	var boss := enemy as OSei
	if boss.is_open: # сколько ещё она открыта
		var part := clampf(float(boss._stun_left) / OSei.OPEN_TICKS, 0.0, 1.0)
		draw_rect(Rect2(-17.0, -48.0, 34.0, 4.0), Color(0.05, 0.05, 0.1, 0.8))
		draw_rect(Rect2(-16.0, -47.0, 32.0 * part, 2.0), Color(1.0, 0.86, 0.5))
