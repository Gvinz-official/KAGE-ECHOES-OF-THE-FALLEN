class_name MusicPlayer
extends Node
## Музыка: своя у региона, у некоторых комнат и у боя с боссом.
## Дорожки сменяют друг друга плавно, прерванная потом продолжается с того же места.

const FADE_TIME := 1.6
const SILENCE := -50.0

## Пусто — например, на начальном экране.
@export var room_manager: RoomManager
@export var opening: AudioStream
@export var boss_music: AudioStream

var current: AudioStream

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _positions: Dictionary[AudioStream, float] = {}
var _tween: Tween
var _battle: AudioStream


func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = SILENCE
		add_child(player)
		_players.append(player)
	if room_manager == null:
		play(opening)
		return
	CombatEvents.boss_woke.connect(func(boss: Enemy) -> void:
		_battle = boss.data.music if boss != null and boss.data.music != null else boss_music
		play(_battle, 0.4))
	CombatEvents.battle_started.connect(func(music: AudioStream) -> void:
		_battle = music if music != null else boss_music
		play(_battle, 0.4))
	CombatEvents.battle_ended.connect(func() -> void:
		play(_get_room_music(room_manager.current_data), 4.0))
	room_manager.room_entered.connect(_on_room_entered)
	room_manager.boss_defeated.connect(func(_data: EnemyData) -> void:
		play(_get_room_music(room_manager.current_data), 4.0))
	_on_room_entered(room_manager.current_data) # первая комната уже загружена


func play(stream: AudioStream, fade: float = FADE_TIME) -> void:
	if stream == current:
		return
	var old := _players[_active]
	if old.playing and current != null:
		_positions[current] = old.get_playback_position()
	current = stream
	_active = 1 - _active
	var new := _players[_active]
	if _tween != null:
		_tween.kill()
	new.stop()
	if stream != null:
		# Бой с боссом каждый раз начинается с начала.
		new.stream = stream
		new.play(0.0 if stream == _battle else _positions.get(stream, 0.0))
	_tween = create_tween().set_parallel()
	_tween.tween_property(new, ^"volume_db", 0.0, fade).from(-24.0)
	_tween.tween_property(old, ^"volume_db", SILENCE, fade)
	_tween.chain().tween_callback(old.stop)


func _on_room_entered(data: RoomData) -> void:
	play(_get_room_music(data))


func _get_room_music(data: RoomData) -> AudioStream:
	if data.music != null:
		return data.music
	var region := room_manager.world.get_region(data.region_id)
	if region.calm_music != null and room_manager.state.has_flag(region.calm_flag):
		return region.calm_music
	return region.music
