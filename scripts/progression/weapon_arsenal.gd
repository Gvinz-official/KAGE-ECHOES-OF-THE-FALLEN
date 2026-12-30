class_name WeaponArsenal
extends Node
## Даёт Рэю выбранное оружие и считает владение им.

const ORDER: Array[StringName] = [&"katana", &"twin_blades", &"nodachi", &"kusarigama", &"umbrella", &"naginata", &"claws", &"fans", &"bow", &"kanabo"]

@export var save_manager: SaveManager
@export var player: Player


func _ready() -> void:
	save_manager.state.weapon_changed.connect(_apply)
	_apply()
	player.combat.runner.connected.connect(_on_hit)


func _apply() -> void:
	var state := save_manager.state
	var weapon := WeaponData.find(state.weapon)
	if weapon != player.combat.combo.weapon:
		player.echo.interrupt() # в одной записи — одно оружие
	player.combat.equip(weapon, state.get_mastery_level(state.weapon))


## Манекен не учит: он бессмертен. Удары Эхо не считаются — оно и так умеет.
func _on_hit(hit: HitInfo, result: HitInfo.Result) -> void:
	var enemy := hit.target.get_parent() as Enemy
	if result == HitInfo.Result.HIT and enemy != null and not enemy.data.immortal:
		save_manager.state.add_mastery(save_manager.state.weapon, hit.attack.damage)
