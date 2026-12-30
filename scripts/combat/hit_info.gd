class_name HitInfo
extends RefCounted
## Одно попадание: кто, чем и в какую сторону ударил.

enum Result { IGNORED, HIT, BLOCKED, PARRIED }

var attacker: Node2D
var target: Hurtbox
var attack: AttackData
var facing: int = 1
var damage: int = 0 ## итоговый урон; у Эхо меньше, чем у Рэя


## Чей это удар: стрела помнит, кто её пустил. null — не бойца.
func get_fighter() -> Fighter:
	var arrow := attacker as BowArrow
	return attacker as Fighter if arrow == null or not is_instance_valid(arrow.shooter) else arrow.shooter


func get_knockback() -> Vector2:
	return Vector2(attack.knockback.x * facing, attack.knockback.y)
