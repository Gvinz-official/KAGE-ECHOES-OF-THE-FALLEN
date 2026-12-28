class_name HitInfo
extends RefCounted
## Одно попадание: кто, чем и в какую сторону ударил.

enum Result { IGNORED, HIT, BLOCKED, PARRIED }

var attacker: Node2D
var target: Hurtbox
var attack: AttackData
var facing: int = 1
var damage: int = 0 ## итоговый урон; у Эхо меньше, чем у Рэя


func get_knockback() -> Vector2:
	return Vector2(attack.knockback.x * facing, attack.knockback.y)
