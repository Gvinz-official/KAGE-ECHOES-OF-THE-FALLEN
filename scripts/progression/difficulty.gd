class_name Difficulty
extends RefCounted
## Сложность основной истории. Меняет только удары по Рэю и окно парирования:
## здоровье врагов одинаковое, иначе бой стал бы не труднее, а дольше.
## В играх на двоих её нет: там условия обязаны совпадать на обоих устройствах.

enum Level { EASY, NORMAL, HARD }

const NAMES: Array[String] = ["Лёгкая", "Обычная", "Тяжёлая"]
## Во сколько раз сильнее удары по Рэю.
const HURT: Array[float] = [0.5, 1.0, 1.5]
## На сколько тиков длиннее окно парирования.
const PARRY: Array[int] = [4, 0, -2]


static func apply(level: int, combat: PlayerCombat) -> void:
	combat.hurt_scale = HURT[level]
	combat.guard.parry_bonus = PARRY[level]
