class_name GameSounds
extends Node
## Все звуки боя и мира. Слушает CombatEvents и сам ничего не решает.

const VOICES := 12
const HEARING := 460.0 ## дальше от камеры звук не слышен
const ECHO_QUIETER := -7.0

@export var room_manager: RoomManager
@export var camera: RoomCamera

## Пол под ногами, когда комнат нет (бой двух игроков).
var is_floor_wooden: bool = false

var _streams: Dictionary[StringName, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _step: int = 0


func _ready() -> void:
	# Загружаем заранее, чтобы первый удар не вызвал рывок на телефоне.
	for sound in SoundBank.VOLUMES:
		_streams[sound] = SoundBank.get_stream(sound)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	CombatEvents.attack_swung.connect(_on_attack_swung)
	CombatEvents.attack_connected.connect(_on_attack_connected)
	CombatEvents.fighter_acted.connect(_on_fighter_acted)
	CombatEvents.impact.connect(func(point: Vector2, _strength: float) -> void: _play_at(&"boss_slam", point))
	CombatEvents.enemy_died.connect(func(point: Vector2, _is_boss: bool) -> void: _play_at(&"enemy_death", point))
	CombatEvents.sound_requested.connect(_play_at)
	CombatEvents.pickup_collected.connect(func(_point: Vector2) -> void: play(&"pickup", 0.0, 0.0))
	CombatEvents.echo_record_changed.connect(func(is_recording: bool) -> void:
		play(&"echo_record", 0.0, 0.0, 1.25 if is_recording else 0.9))
	CombatEvents.echo_appeared.connect(func(_point: Vector2) -> void: play(&"echo_appear"))
	CombatEvents.echo_vanished.connect(func(_point: Vector2) -> void: play(&"echo_vanish"))
	CombatEvents.echo_swapped.connect(func(_from: Vector2, _to: Vector2) -> void: play(&"echo_swap"))


## variation — насколько каждый раз меняется высота: одинаковые удары утомляют слух.
func play(sound: StringName, extra_db: float = 0.0, variation: float = 0.06, pitch: float = 1.0) -> void:
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _streams[sound]
	voice.volume_db = SoundBank.VOLUMES[sound] + extra_db
	voice.pitch_scale = pitch * randf_range(1.0 - variation, 1.0 + variation)
	voice.play()


func _play_at(sound: StringName, point: Vector2, extra_db: float = 0.0) -> void:
	var distance := absf(point.x - camera.get_screen_center_position().x)
	if distance < HEARING:
		play(sound, extra_db - 10.0 * maxf(distance / HEARING - 0.4, 0.0))


func _on_attack_swung(attack: AttackData, attacker: Node2D) -> void:
	if not attacker is Fighter:
		_play_at(&"swing_enemy" if attack.damage < 24 else &"swing_heavy", attacker.global_position)
		return
	var weapon := (attacker as Fighter).combat.combo.weapon
	var sound := weapon.swing_heavy if attack.damage >= CombatEffects.HEAVY_DAMAGE else weapon.swing_light
	play(sound, ECHO_QUIETER if attacker is Echo else 0.0)


func _on_attack_connected(hit: HitInfo, result: HitInfo.Result, point: Vector2) -> void:
	match result:
		HitInfo.Result.PARRIED: _play_at(&"parry", point)
		HitInfo.Result.BLOCKED: _play_at(&"block", point)
		_: _play_at(&"hit_heavy" if hit.attack.damage >= CombatEffects.HEAVY_DAMAGE else &"hit_light", point)


func _on_fighter_acted(action: StringName, _point: Vector2, is_echo: bool) -> void:
	var sound := action
	if action == &"step":
		_step = (_step + 1) % 3
		var on_wood := is_floor_wooden if room_manager == null else room_manager.current_data.region_id == &"dojo"
		sound = StringName("step_%s_%d" % ["wood" if on_wood else "stone", _step])
	play(sound, ECHO_QUIETER if is_echo else 0.0)
