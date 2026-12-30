class_name VersusMatch
extends Node
## Раунды боя двух игроков: расставляет бойцов, считает время и победы.
## Ничего не рисует — за этим VersusHud и VersusGame.

signal round_started(number: int)
signal fight_started
signal round_ended(winner: int)
signal match_ended(winner: int)

enum Phase { IDLE, INTRO, FIGHT, ROUND_OVER, DONE }

const DRAW := -1
const INTRO_TICKS := 100
const FIGHT_TICKS := 60 * 60
const ROUND_OVER_TICKS := 170
const KNOCKOUT_FREEZE := 22
## Ближе друг к другу бойцы не подходят: иначе удар с шагом проносит насквозь.
const GAP := 22.0
const GAP_HEIGHT := 26.0

@export var players: Array[Player]

var phase: Phase = Phase.IDLE
var ticks_left: int = 0 ## до конца текущей фазы
var round_number: int = 0
var wins: Array[int] = [0, 0]

var _wins_needed: int = 2
var _starts: Array[Vector2] = []


func _ready() -> void:
	process_physics_priority = 10 # после бойцов
	for side in players.size():
		VersusSide.apply(players[side], side)
		players[side].set_active(false)


func start(arena: Room, config: VersusConfig) -> void:
	_starts = [(arena.get_node(^"Objects/Start1") as Node2D).global_position,
		(arena.get_node(^"Objects/Start2") as Node2D).global_position]
	_wins_needed = config.wins
	wins = [0, 0]
	round_number = 0
	for side in players.size():
		players[side].echo.recording = null # запись прошлого боя не переносится
		players[side].combat.equip(WeaponData.find(config.weapons[side]), 0)
		players[side].combat.runner.damage_scale = VersusSide.DAMAGE[config.weapons[side]]
	_start_round()


func stop() -> void:
	phase = Phase.IDLE
	for player in players:
		player.echo.interrupt()
		player.set_active(false)


func get_seconds_left() -> int:
	return ceili(ticks_left / 60.0) if phase == Phase.FIGHT else 0


func _start_round() -> void:
	round_number += 1
	for side in players.size():
		var player := players[side]
		player.revive()
		player.place_at(_starts[side], 1 if side == 0 else -1)
		player.velocity = Vector2(0.0, 30.0) # встать на пол, иначе Рэй «падает» на месте
		player.move_and_slide()
		player.set_active(false)
	_enter(Phase.INTRO, INTRO_TICKS)
	round_started.emit(round_number)


func _enter(new_phase: Phase, ticks: int) -> void:
	phase = new_phase
	ticks_left = ticks


func _physics_process(_delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.DONE:
		return
	ticks_left -= 1
	match phase:
		Phase.INTRO:
			if ticks_left <= 0:
				for player in players:
					player.set_active(true)
				_enter(Phase.FIGHT, FIGHT_TICKS)
				fight_started.emit()
		Phase.FIGHT:
			_tick_fight()
		Phase.ROUND_OVER:
			if ticks_left <= 0:
				_finish_round()


func _tick_fight() -> void:
	# Кто ходит первым, тот первым и попадает. Меняем очередь каждый тик.
	players[0].process_physics_priority = -1 if ticks_left % 2 == 0 else 1
	_keep_apart()
	var is_down := [players[0].health.current == 0, players[1].health.current == 0]
	if is_down[0] or is_down[1]:
		_end_round(DRAW if is_down[0] and is_down[1] else (1 if is_down[0] else 0))
	elif ticks_left <= 0:
		var difference := players[0].health.current - players[1].health.current
		_end_round(DRAW if difference == 0 else (0 if difference > 0 else 1))


## Рывком пройти сквозь соперника можно, шагом и ударом — нет.
func _keep_apart() -> void:
	for player in players:
		if player.movement.is_dodging() or player.combat.state == PlayerCombat.State.DEAD:
			return
	var between := players[1].global_position - players[0].global_position
	var missing := GAP - absf(between.x)
	if missing <= 0.0 or absf(between.y) > GAP_HEIGHT:
		return
	var side := signf(between.x) if between.x != 0.0 else float(players[0].movement.facing)
	players[1].move_and_collide(Vector2(side * missing * 0.5, 0.0))
	# Соперник упёрся в стену — тогда отходит первый.
	missing = GAP - absf(players[1].global_position.x - players[0].global_position.x)
	players[0].move_and_collide(Vector2(-side * missing, 0.0))
	missing = GAP - absf(players[1].global_position.x - players[0].global_position.x)
	players[1].move_and_collide(Vector2(side * maxf(missing, 0.0), 0.0))


func _end_round(winner: int) -> void:
	if winner != DRAW:
		wins[winner] += 1
	for player in players:
		player.echo.interrupt()
		player.freeze(KNOCKOUT_FREEZE)
		player.combat.grant_invulnerability(ROUND_OVER_TICKS + KNOCKOUT_FREEZE)
	_enter(Phase.ROUND_OVER, ROUND_OVER_TICKS)
	round_ended.emit(winner)


func _finish_round() -> void:
	for side in players.size():
		if wins[side] >= _wins_needed:
			_enter(Phase.DONE, 0)
			players[side].set_active(false)
			players[1 - side].set_active(false)
			match_ended.emit(side)
			return
	_start_round()
