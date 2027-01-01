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
const DEEP_BREATH := &"deep_breath"
const PAPER_WING := &"paper_wing"

## Дзин вернулся к горну: так он благодарит за спасение.
const SMITH := &"quest_smith/done"
const SMITH_BONUS := 0.1
## Послушник доверил Эхо свою тайну: молчать вдвоём легче.
const SILENCE := &"quest_silence/done"
const SILENCE_BONUS := 10.0
## Михару научила Рэя снова чувствовать вкус и даёт чай в дорогу.
const RICE := &"quest_rice/done"
const RICE_BONUS := 20

@export var save_manager: SaveManager
@export var player: Player
@export var upgrades: Array[UpgradeData]

var _base_health: int


func _ready() -> void:
	_base_health = player.health.maximum
	save_manager.state.upgrades_changed.connect(_apply)
	save_manager.state.ability_unlocked.connect(func(_id: StringName) -> void: _apply())
	save_manager.state.changed.connect(_apply_gifts) # подарки людей приходят по флагам
	GameSettings.get_current().changed.connect(_apply_difficulty)
	_apply_difficulty()
	_apply()


func _apply_difficulty() -> void:
	Difficulty.apply(GameSettings.get_current().difficulty, player.combat)


func _apply() -> void:
	player.movement.can_air_dodge = save_manager.state.has_ability(SHADOW_DASH)
	player.movement.can_wall_cling = save_manager.state.has_ability(WALL_CLING)
	player.movement.can_air_jump = save_manager.state.has_ability(SHADOW_STEP)
	player.movement.can_dive = save_manager.state.has_ability(DEEP_BREATH)
	player.movement.can_glide = save_manager.state.has_ability(PAPER_WING)
	player.echo.can_soul_break = save_manager.state.has_ability(SOUL_BREAK)
	player.echo.can_shield = save_manager.state.has_ability(PHANTOM_GUARD)
	_apply_gifts()

func _apply_gifts() -> void:
	_apply_blade()
	_apply_health()
	player.echo.max_energy = player.echo.stats.max_energy + _get_bonus(ECHO) \
		+ (SILENCE_BONUS if save_manager.state.has_flag(SILENCE) else 0.0)


func _apply_health() -> void:
	var is_fed := save_manager.state.has_flag(RICE)
	player.has_tea = is_fed
	var maximum := _base_health + roundi(_get_bonus(BODY)) + (RICE_BONUS if is_fed else 0)
	if maximum != player.health.maximum:
		player.health.set_maximum(maximum)


func _apply_blade() -> void:
	player.combat.runner.damage_scale = 1.0 + _get_bonus(BLADE) \
		+ (SMITH_BONUS if save_manager.state.has_flag(SMITH) else 0.0)


func _get_bonus(id: StringName) -> float:
	for data in upgrades:
		if data.id == id:
			# В старом сохранении уровней может быть больше, чем теперь в игре.
			return data.step * mini(save_manager.state.get_upgrade_level(id), data.costs.size())
	return 0.0
