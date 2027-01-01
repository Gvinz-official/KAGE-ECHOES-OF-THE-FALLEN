class_name OldBoss
extends FriendAlly
## Бывший босс, который вернулся встать между чернилами и людьми. Дерётся рядом
## с Рэем, пока идёт прилив, потом ждёт разговора, прощается и уходит в свет.

const LEAVE_TICKS := 130
const PALE := Color(0.82, 0.94, 1.18, 0.86)

@export var tide: InkTide
## Разговор после боя ставит этот флаг: босс уходит.
@export var farewell: StringName
## Как выглядит после прощания: учитель снимает повязку. Пусто — так же.
@export var last_frames: SpriteFrames

var _leaving: int = 0
var _ticks: int = 0


func _ready() -> void:
	super()
	_wait = 60
	_sprite.modulate = PALE
	_leaving = LEAVE_TICKS if _room.state.has_flag(farewell) else 0
	# Зеркальный ронин повторяет удары Рэя: попал Рэй — бьёт и он.
	if role == Role.RONIN:
		CombatEvents.attack_connected.connect(_on_player_hit)


func is_here() -> bool:
	return _room.state.has_flag(RegionMood.STARTS) and _room.state.has_flag(tide.needs) and _leaving < LEAVE_TICKS


func _physics_process(delta: float) -> void:
	super(delta)
	_ticks += 1
	if not visible or not _room.state.has_flag(farewell):
		return
	if last_frames != null and _sprite.sprite_frames != last_frames:
		_sprite.sprite_frames = last_frames
		frames = last_frames
		_sprite.play(&"idle")
	_leaving += 1
	_sprite.modulate.a = PALE.a * (1.0 - float(_leaving) / LEAVE_TICKS)


func _find_goal() -> Enemy:
	return super() if tide.is_on else null


func _on_player_hit(hit: HitInfo, result: HitInfo.Result, _point: Vector2) -> void:
	if hit.attacker is Player and result == HitInfo.Result.HIT and not is_swinging:
		_wait = mini(_wait, 4)


func _draw() -> void:
	super()
	if _leaving > 0: # уходит не дымом, а светом
		for i in 26:
			var part := fposmod(_ticks * 0.011 + i * 0.137, 1.0)
			var at := Vector2(sin(i * 2.3 + part * 4.0) * 22.0, -6.0 - part * 92.0).round()
			draw_rect(Rect2(at, Vector2(2.0, 2.0)), Color(1.0, 0.9, 0.68, (1.0 - part) * minf(_leaving / 20.0, 1.0)))
