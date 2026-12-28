class_name PlayerProgression
extends Node
## Применяет к Рэю купленные улучшения и открытые способности.

const BLADE := &"blade"
const BODY := &"body"
const ECHO := &"echo"
const SHADOW_DASH := &"shadow_dash"
const WALL_CLING := &"wall_cling"
const SOUL_BREAK := &"soul_break"
const PHANTOM_GUARD := &"phantom_guard"
const SHADOW_STEP := &"shadow_step"

@export var save_manager: SaveManager
@export var player: Player
@export var upgrades: Array[UpgradeData]

var _base_health: int


func _ready() -> void:
	_base_health = player.health.maximum
	save_manager.state.upgrades_changed.connect(_apply)
	save_manager.state.ability_unlocked.connect(func(_id: StringName) -> void: _apply())
	_apply()


func _apply() -> void:
	player.movement.can_air_dodge = save_manager.state.has_ability(SHADOW_DASH)
	player.movement.can_wall_cling = save_manager.state.has_ability(WALL_CLING)
	player.movement.can_air_jump = save_manager.state.has_ability(SHADOW_STEP)
	player.echo.can_soul_break = save_manager.state.has_ability(SOUL_BREAK)
	player.echo.can_shield = save_manager.state.has_ability(PHANTOM_GUARD)
	player.combat.runner.damage_scale = 1.0 + _get_bonus(BLADE)
	player.health.set_maximum(_base_health + roundi(_get_bonus(BODY)))
	player.echo.max_energy = player.echo.stats.max_energy + _get_bonus(ECHO)


func _get_bonus(id: StringName) -> float:
	for data in upgrades:
		if data.id == id:
			# В старом сохранении уровней может быть больше, чем теперь в игре.
			return data.step * mini(save_manager.state.get_upgrade_level(id), data.costs.size())
	return 0.0
