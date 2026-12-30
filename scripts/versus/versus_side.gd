class_name VersusSide
extends RefCounted
## Превращает двух одинаковых Рэев в соперников: кто кого может ударить и цвета.

const HEALTH := 200
## Поправка урона, чтобы оружие было равным. Подобрана боями ботов.
const DAMAGE: Dictionary[StringName, float] = {
	&"katana": 1.0, &"twin_blades": 1.0, &"nodachi": 0.8, &"kusarigama": 1.12, &"umbrella": 0.88, &"naginata": 0.72, &"claws": 1.25, &"fans": 1.28, &"bow": 1.18, &"kanabo": 0.76}
const HURTBOXES: Array[int] = [16, 32] ## слои player_hurtbox и enemy_hurtbox
const COLORS: Array[Color] = [Color(0.5, 0.78, 1.0), Color(1.0, 0.42, 0.36)]
const NAMES: Array[String] = ["Игрок 1", "Игрок 2"]
const RIVAL := preload("res://resources/versus/rival.tres")
const RIVAL_GHOST := preload("res://resources/versus/rival_ghost.tres")


static func apply(player: Player, side: int) -> void:
	player.combat.duel = DuelRules.new()
	player.health.set_maximum(HEALTH)
	player.movement.can_air_dodge = true
	player.movement.can_wall_cling = true
	player.movement.can_air_jump = true
	player.echo.can_soul_break = true
	player.echo.can_shield = true
	var echo := player.echo.echo
	echo.is_fragile = true
	for fighter: Fighter in [player, echo]:
		(fighter.get_node(^"Hurtbox") as Hurtbox).collision_layer = HURTBOXES[side]
		(fighter.get_node(^"AttackRunner") as AttackRunner).target_mask = HURTBOXES[1 - side]
	if side == 1:
		paint(player)


## Как выглядит герой: сам боец, его Эхо и следы от ударов.
static func paint(player: Player, look: Material = RIVAL, ghost: Material = RIVAL_GHOST,
		light: Color = Color(1.0, 0.78, 0.66), heavy: Color = Color(1.0, 0.36, 0.3)) -> void:
	var echo := player.echo.echo
	(player.get_node(^"Visual") as CanvasItem).material = look
	(echo.get_node(^"Visual") as CanvasItem).material = ghost
	for fighter: Fighter in [player, echo]:
		var slash := fighter.get_node(^"SlashVisual") as SlashVisual
		slash.color_light = light
		slash.color_heavy = heavy
	(player.get_node(^"Feedback") as FighterFeedback).set_trail_material(ghost)
	if echo.is_node_ready():
		(echo.get_node(^"Feedback") as FighterFeedback).set_trail_material(ghost)
	else:
		echo.ready.connect(func() -> void:
			(echo.get_node(^"Feedback") as FighterFeedback).set_trail_material(ghost), CONNECT_ONE_SHOT)
