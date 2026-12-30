class_name CoopRun
extends Node
## Ход главы на двоих: комнаты по очереди, разговоры, павшие и их спасение.
##
## Всё считается тиками и командами игроков, без ожиданий по времени:
## иначе на двух устройствах главы разошлись бы.

signal room_opened(room: Room)
signal line_changed
signal finished

enum Phase { IDLE, LOADING, TALK, PLAY, LEAVING, LOST, DONE }

const FADE_TICKS := 24
const LOADING_TICKS := 30
const LIMBO := Vector2(-4000.0, -4000.0)
const FALL_MARGIN := 96.0
const FALL_DAMAGE := 12
## Сколько тиков стоять рядом с павшим, чтобы его поднять.
const RAISE_TICKS := 100
const RAISE_REACH := Vector2(30.0, 40.0)
const RAISE_PART := 0.5
const RAISE_INVULNERABLE := 90
const LOST_TICKS := 100
## До павшего не дойти (между вами решётка) — он сам вернётся к напарнику.
## В бою с боссом поднимать нужно руками.
const RETURN_TICKS := 60 * 9
## После победы над боссом — время выдохнуть.
const VICTORY_TICKS := 170
## Реплику нельзя пролистать случайно.
const LINE_TICKS := 25
const MAX_LINE_TICKS := 60 * 12
## Врагов на двоих столько же, но они крепче.
const ENEMY_HEALTH := 1.5
const HEALTH := 130
const AKIRA := preload("res://resources/coop/akira.tres")
const AKIRA_GHOST := preload("res://resources/coop/akira_ghost.tres")

@export var players: Array[Player]
@export var holder: Node2D

var phase: Phase = Phase.IDLE
var ticks_left: int = 0
var room_index: int = 0
var line: int = 0
var is_outro: bool = false
## Насколько каждый уже поднят, в тиках.
var raising: Array[int] = [0, 0]
var state: WorldState
var down_ticks: Array[int] = [0, 0]
var defeats: int = 0

var _grounds: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _victory_left: int = 0
var _has_boss: bool = false

var chapter: CoopChapter
var room: Room


func _ready() -> void:
	process_physics_priority = 10 # после бойцов
	for side in players.size():
		_prepare(players[side], side)


func _prepare(player: Player, side: int) -> void:
	player.health.set_maximum(HEALTH)
	player.health.restore()
	player.movement.can_air_dodge = true
	player.movement.can_wall_cling = true
	player.movement.can_air_jump = true
	player.echo.can_soul_break = true
	player.echo.can_shield = true
	if side == 0:
		VersusSide.paint(player, AKIRA, AKIRA_GHOST, Color(0.75, 1.0, 0.8), Color(1.0, 0.75, 0.35))
	else:
		VersusSide.paint(player)
	player.set_active(false)


func start(new_chapter: CoopChapter, weapons: Array[StringName]) -> void:
	chapter = new_chapter
	state = WorldState.new()
	room_index = 0
	defeats = 0
	for side in players.size():
		players[side].combat.equip(WeaponData.find(weapons[side]), 1)
	_begin_loading()


## Насколько темно на экране, от 0 до 1.
func get_shade() -> float:
	match phase:
		Phase.IDLE, Phase.LOADING:
			return 1.0
		Phase.LEAVING:
			return 1.0 - float(ticks_left) / FADE_TICKS
		Phase.LOST:
			return clampf(1.0 - float(ticks_left) / FADE_TICKS, 0.0, 1.0)
	return 0.0


func is_down(side: int) -> bool:
	return players[side].health.current == 0


func get_line() -> String:
	var lines := chapter.outro if is_outro else chapter.intro
	return lines[line] if phase == Phase.TALK and line < lines.size() else ""


func get_speaker() -> CoopChapter.Who:
	var who := chapter.outro_who if is_outro else chapter.intro_who
	return (who[line] if line < who.size() else -1) as CoopChapter.Who


func get_bosses() -> Array[Boss]:
	var result: Array[Boss] = []
	if room != null:
		for enemy in room.get_enemies():
			if enemy is Boss:
				result.append(enemy)
	return result


func _physics_process(_delta: float) -> void:
	if phase == Phase.IDLE or phase == Phase.DONE:
		return
	ticks_left = maxi(ticks_left - 1, 0)
	match phase:
		Phase.LOADING:
			_tick_loading()
		Phase.TALK:
			_tick_talk()
		Phase.PLAY:
			_tick_play()
		Phase.LEAVING:
			if ticks_left == 0:
				_begin_loading()
		Phase.LOST:
			if ticks_left == 0:
				defeats += 1
				_begin_loading()


# --- Комнаты ----------------------------------------------------------------

func _begin_loading() -> void:
	phase = Phase.LOADING
	ticks_left = LOADING_TICKS
	for player in players:
		player.set_active(false)
		player.place_at(LIMBO, 0)


## Рэя из старой комнаты физика забывает не сразу, поэтому всё по шагам.
func _tick_loading() -> void:
	if ticks_left == LOADING_TICKS - 3:
		open_room(room_index)
	elif ticks_left == LOADING_TICKS - 8:
		_place_players()
	elif ticks_left == 0:
		if room_index == 0 and defeats == 0 and not chapter.intro.is_empty():
			_begin_talk(false)
		else:
			_begin_play()


## Загрузить комнату главы. Отдельно, потому что её же зовёт сверка по сети.
func open_room(index: int) -> void:
	room_index = index
	if room != null:
		holder.remove_child(room)
		room.queue_free()
	room = chapter.rooms[index].instantiate() as Room
	room.room_id = StringName("%s_%d" % [chapter.id, index])
	room.state = state
	holder.add_child(room)
	_has_boss = false
	for enemy in room.get_enemies():
		enemy.set_physics_process(false) # пока герои говорят, враги ждут
		if enemy is Boss:
			_has_boss = true
		else:
			enemy.health.set_maximum(roundi(enemy.data.max_health * ENEMY_HEALTH))
	room_opened.emit(room)


func _place_players() -> void:
	for side in players.size():
		var player := players[side]
		player.revive()
		var point := (room.get_node("Objects/Start%d" % (side + 1)) as Node2D).global_position
		player.place_at(point, 1)
		player.velocity = Vector2(0.0, 30.0)
		player.move_and_slide()
		_grounds[side] = point
		raising[side] = 0
		down_ticks[side] = 0


func _begin_play() -> void:
	phase = Phase.PLAY
	_victory_left = VICTORY_TICKS
	for player in players:
		player.set_active(true)
	for enemy in room.get_enemies():
		enemy.set_physics_process(true)
	for boss in get_bosses():
		boss.wake()
		CombatEvents.boss_woke.emit(boss)


func _tick_play() -> void:
	for side in players.size():
		_watch_fall(side)
		_tick_raising(side)
	if is_down(0) and is_down(1):
		phase = Phase.LOST
		ticks_left = LOST_TICKS
		return
	if is_down(0) or is_down(1):
		return # уйти можно только вдвоём
	if _has_boss:
		if get_bosses().is_empty():
			_victory_left -= 1
			if _victory_left <= 0:
				_leave()
	elif players.all(_is_at_exit):
		_leave()


func _is_at_exit(player: Player) -> bool:
	var way := room.get_node_or_null(^"Objects/Way") as CoopWay
	return way != null and way.has_player(player)


func _leave() -> void:
	for player in players:
		player.echo.interrupt()
		player.set_active(false)
	if room_index + 1 < chapter.rooms.size():
		room_index += 1
		phase = Phase.LEAVING
		ticks_left = FADE_TICKS
	elif chapter.outro.is_empty():
		_finish()
	else:
		_begin_talk(true)


func _finish() -> void:
	phase = Phase.DONE
	finished.emit()


# --- Павшие -----------------------------------------------------------------

func _watch_fall(side: int) -> void:
	var player := players[side]
	if player.is_on_floor() and not is_down(side):
		_grounds[side] = player.global_position
	if player.global_position.y <= room.size.y + FALL_MARGIN:
		return
	# Упавший в пропасть возвращается к напарнику: так никто не застрянет один.
	var other := 1 - side
	var point := _grounds[other] if not is_down(other) else _grounds[side]
	player.place_at(point, 0)
	player.combat.grant_invulnerability(60)
	if not is_down(side):
		player.health.damage(mini(FALL_DAMAGE, player.health.current - 1))


func _tick_raising(side: int) -> void:
	if not is_down(side):
		raising[side] = 0
		down_ticks[side] = 0
		return
	var helper := players[1 - side]
	down_ticks[side] += 1
	if not _has_boss and down_ticks[side] >= RETURN_TICKS and helper.is_on_floor() and not is_down(1 - side):
		players[side].place_at(helper.global_position, 0)
		_raise(side)
		return
	var offset := (helper.global_position - players[side].global_position).abs()
	var is_helping := helper.health.current > 0 and helper.is_on_floor() \
		and offset.x < RAISE_REACH.x and offset.y < RAISE_REACH.y \
		and helper.combat.state in [PlayerCombat.State.FREE, PlayerCombat.State.GUARD]
	raising[side] = raising[side] + 1 if is_helping else maxi(raising[side] - 1, 0)
	if raising[side] >= RAISE_TICKS:
		_raise(side)


func _raise(side: int) -> void:
	raising[side] = 0
	players[side].raise(RAISE_PART, RAISE_INVULNERABLE)
	CombatEvents.sound_requested.emit(&"ability", players[side].global_position)


# --- Разговоры --------------------------------------------------------------

func _begin_talk(outro: bool) -> void:
	is_outro = outro
	line = 0
	phase = Phase.TALK
	ticks_left = MAX_LINE_TICKS
	line_changed.emit()


func _tick_talk() -> void:
	var is_skipped := false
	for player in players: # перелистнуть может любой
		var frame := player.input_source.next_frame()
		if frame.pressed & (InputFrame.Btn.LIGHT | InputFrame.Btn.JUMP):
			is_skipped = true
	if ticks_left > 0 and (not is_skipped or ticks_left > MAX_LINE_TICKS - LINE_TICKS):
		return
	line += 1
	ticks_left = MAX_LINE_TICKS
	if line >= (chapter.outro if is_outro else chapter.intro).size():
		if is_outro:
			_finish()
		else:
			_begin_play()
	line_changed.emit()
