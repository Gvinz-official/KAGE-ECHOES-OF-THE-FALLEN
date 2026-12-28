class_name SnowRavenVisual
extends EnemyVisual
## Сбитый ворон лежит на снегу.


func _pick_animation() -> StringName:
	if enemy.state == Enemy.State.STAGGER and enemy.is_on_floor():
		return &"grounded"
	return super()
