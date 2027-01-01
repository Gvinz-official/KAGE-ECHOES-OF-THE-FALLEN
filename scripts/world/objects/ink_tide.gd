class_name InkTide
extends Node2D
## Чернильный прилив: три волны врагов там, где когда-то пал босс. Теперь он рядом
## с Рэем (OldBoss). Рэй погиб — комната загрузится заново, и бой начнётся сначала.
##
## Место узла — левый край пола, width — ширина арены. Время считается тиками.

signal wave_started(number: int)
signal finished

## Чем особенный этот бой: волны туши по земле, темнота, падающие кристаллы.
enum Trial { NONE, SURGE, DARK, CRYSTALS }

const RISE_TICKS := 54
const PAUSE_TICKS := 70
const REWARD := 150
const HEALTH_SCALE := 1.8 ## к этому времени Рэй сильнее, чем был здесь впервые
const INK := Color(0.56, 0.56, 1.0)
const SAFE_DISTANCE := 120.0
const SURGE_TICKS := 250
const CRYSTAL_TICKS := 170
const WAVE := preload("res://scenes/combat/shockwave.tscn")
const CRYSTAL := preload("res://scenes/combat/falling_crystal.tscn")

@export var flag: StringName
## Без этого флага здесь ещё стоит сам босс.
@export var needs: StringName
@export var width: float = 780.0
@export var gates: Array[ArenaGate]
@export var ally: OldBoss
## Разговор перед боем: звучит один раз.
@export var before: DialogueData
@export var trial: Trial = Trial.NONE
@export var music: AudioStream
@export_group("Волны")
## Сколько врагов в каждой волне; берутся из списка по порядку.
@export var counts: PackedInt32Array
@export var enemies: Array[PackedScene]

var wave: int = 0 ## 0 — бой ещё не начался
var is_on: bool = false
var _wait: int = 0
var _next: int = 0
var _tick: int = 0
var _points: PackedVector2Array = []
var _wash: int = 0
var _is_asked: bool = false
var _foes: Array[Enemy] = []

@onready var _room := owner as Room


func is_ready() -> bool:
	var state := _room.state
	return state.has_flag(RegionMood.STARTS) and state.has_flag(needs) and not state.has_flag(flag)


func _physics_process(_delta: float) -> void:
	_wash = maxi(_wash - 1, 0)
	if _wash > 0 or _wait > 0:
		queue_redraw()
	if not is_on:
		if is_ready():
			_try_start()
		return
	_tick += 1
	if _wait > 0:
		_wait -= 1
		if _wait == RISE_TICKS:
			_choose_points()
		elif _wait == 0:
			_rise()
		return
	_run_trial()
	if not _is_anyone_alive():
		_end_wave()


## Убитые исчезают с арены. Ссылку на исчезнувшего нельзя отдавать функции,
## которая ждёт Enemy, поэтому сначала проверяем её саму.
func _is_anyone_alive() -> bool:
	for foe in _foes:
		if is_instance_valid(foe) and foe.state != Enemy.State.DEAD:
			return true
	return false


func get_player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _try_start() -> void:
	var player := get_player()
	if player == null or player.health.current == 0:
		return
	var offset := player.global_position - global_position
	if offset.x < 30.0 or offset.x > width - 30.0 or absf(offset.y) > 200.0:
		return
	if before != null and not _room.state.has_flag(before.sets):
		if not _is_asked:
			_is_asked = true
			_room.dialogue_requested.emit(before)
		return
	is_on = true
	_wait = RISE_TICKS + 20
	wave = 1
	for gate in gates:
		gate.is_closed = true
	CombatEvents.battle_started.emit(music)
	CombatEvents.sound_requested.emit(&"ink", player.global_position)
	wave_started.emit(wave)


## Враги встают не вплотную к Рэю: сначала там растёт лужа, её видно заранее.
func _choose_points() -> void:
	_points.clear()
	var player_x := get_player().global_position.x - global_position.x
	var count := counts[wave - 1]
	for i in 9:
		var x := 50.0 + (width - 100.0) * ((i * 4) % 9) / 8.0
		if absf(x - player_x) >= SAFE_DISTANCE and _points.size() < count:
			_points.append(Vector2(x, 0.0))
	CombatEvents.sound_requested.emit(&"ink", global_position + _points[0])


func _rise() -> void:
	_foes.clear()
	var home := _room.get_node_or_null(^"Enemies")
	if home == null:
		home = Node2D.new()
		home.name = "Enemies"
		_room.add_child(home)
	for point in _points:
		var enemy := enemies[_next % enemies.size()].instantiate() as Enemy
		_next += 1
		var data := enemy.data.duplicate() as EnemyData
		data.max_health = roundi(data.max_health * HEALTH_SCALE)
		data.sight = Vector2(2000.0, 260.0) # прилив знает, где Рэй
		data.lose_distance = 4000.0
		enemy.data = data
		enemy.modulate = INK
		enemy.position = position + point - Vector2(0.0, 1.0)
		enemy.defeated.connect(func() -> void: _room.state.add_shards(data.shards))
		home.add_child(enemy)
		_foes.append(enemy)
		CombatEvents.impact.emit(enemy.global_position + Vector2(0.0, -10.0), 2.0)


func _end_wave() -> void:
	if wave < counts.size():
		wave += 1
		_wait = RISE_TICKS + PAUSE_TICKS
		wave_started.emit(wave)
		return
	is_on = false
	_wash = 90
	for gate in gates:
		gate.is_closed = false
	_room.state.add_shards(REWARD)
	_room.state.set_flag(flag)
	if RegionMood.is_all_clear(_room.state):
		_room.state.set_flag(RegionMood.CLEAR)
	CombatEvents.sound_requested.emit(&"tide_out", get_player().global_position)
	CombatEvents.battle_ended.emit()
	finished.emit()


func _run_trial() -> void:
	match trial:
		Trial.SURGE:
			if _tick % SURGE_TICKS == 0:
				_send_surge()
			_stop_surges()
		Trial.CRYSTALS:
			if _tick % CRYSTAL_TICKS == 0:
				var x := clampf(get_player().global_position.x, global_position.x + 30.0, global_position.x + width - 30.0)
				FallingCrystal.drop(CRYSTAL, self, Vector2(x, global_position.y - FallingCrystal.DROP_HEIGHT))


## Волна туши бежит по земле от дальнего от Рэя края.
func _send_surge() -> void:
	var is_left := get_player().global_position.x - global_position.x > width * 0.5
	var surge := WAVE.instantiate() as Shockwave
	surge.direction = 1 if is_left else -1
	surge.modulate = Color(0.55, 0.6, 2.4)
	add_sibling(surge)
	surge.global_position = global_position + Vector2(36.0 if is_left else width - 36.0, 0.0)


## Страж держит ворота: волна, которая до него дошла, разбивается о щит.
func _stop_surges() -> void:
	for node in get_parent().get_children():
		var surge := node as Shockwave
		if surge != null and absf(surge.global_position.x - ally.global_position.x) < 20.0:
			CombatEvents.impact.emit(surge.global_position + Vector2(0.0, -12.0), 3.0)
			CombatEvents.sound_requested.emit(&"block", surge.global_position)
			surge.queue_free()


func _draw() -> void:
	if _wait > 0 and _wait <= RISE_TICKS:
		var part := 1.0 - float(_wait) / RISE_TICKS
		for point in _points:
			Glow.draw(self, point + Vector2(0.0, -8.0), 22.0 + part * 20.0, Color(0.42, 0.32, 1.0, 0.25 + part * 0.5))
			draw_rect(Rect2(point.x - 20.0 * part, -2.0, 40.0 * part, 3.0), Color(0.06, 0.05, 0.18))
			for i in 5: # струи тянутся вверх
				var high := part * (10.0 + absf(sin(i * 2.1 + _wait * 0.2)) * 22.0)
				draw_rect(Rect2(point.x - 14.0 + i * 6.0, -high, 3.0, high), Color(0.08, 0.07, 0.24, 0.9))
	if _wash > 0: # чернила уходят светлой полосой от середины к краям
		var part := 1.0 - _wash / 90.0
		var middle := width * 0.5
		for side: int in [-1, 1]:
			Glow.draw(self, Vector2(middle + side * part * middle, -14.0), 70.0, Color(1.0, 0.84, 0.6, 0.7 * (1.0 - part)))
