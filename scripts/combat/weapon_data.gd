class_name WeaponData
extends Resource
## Оружие: набор ударов и то, с какого удара начинается серия.

@export var id: StringName
@export var display_name: String
@export var attacks: Array[AttackData]

@export_group("Начальные удары")
@export var ground_light: StringName
@export var ground_heavy: StringName
@export var air_light: StringName
@export var air_heavy: StringName
@export var dodge_heavy: StringName
@export var parry_heavy: StringName
## Вверх + тяжёлый.
@export var launcher: StringName
## Вниз + тяжёлый, тратит концентрацию.
@export var technique: StringName


func get_attack(attack_id: StringName) -> AttackData:
	for attack in attacks:
		if attack.id == attack_id:
			return attack
	return null
