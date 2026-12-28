class_name CrackedWall
extends StaticBody2D
## Треснувшая стена. Её раскалывают только вдвоём: Рэй и Эхо должны ударить
## почти одновременно, и у Рэя должен быть «Разлом души».
##
## Точка узла — середина верхней кромки, как у FlagDoor.

const BRICKS := preload("res://assets/objects/cracked_wall.png")
## Сколько тиков стена помнит удар. Щедрее, чем в бою: здесь важна мысль, а не реакция.
const MEMORY_TICKS := 40

@export var flag: StringName
@export var size: Vector2 = Vector2(16.0, 64.0)

var _since_player: int = 1000
var _since_echo: int = 1000

@onready var _room := owner as Room
@onready var _shape: CollisionShape2D = $Shape
@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	var box := RectangleShape2D.new()
	box.size = size
	_shape.shape = box
	_shape.position = Vector2(0.0, size.y * 0.5)
	var wide := RectangleShape2D.new()
	wide.size = size + Vector2(8.0, 0.0)
	var hurt := _hurtbox.get_node(^"Shape") as CollisionShape2D
	hurt.shape = wide
	hurt.position = _shape.position
	_hurtbox.handler = _on_hit
	if _is_broken():
		_open()


func _physics_process(_delta: float) -> void:
	_since_player += 1
	_since_echo += 1
	queue_redraw()


func _is_broken() -> bool:
	return _room.state.has_flag(flag)


func _on_hit(hit: HitInfo) -> HitInfo.Result:
	if _is_broken():
		return HitInfo.Result.IGNORED
	if hit.attacker is Echo:
		_since_echo = 0
	elif hit.attacker is Player:
		_since_player = 0
	else:
		return HitInfo.Result.IGNORED
	if maxi(_since_player, _since_echo) <= MEMORY_TICKS and _room.state.has_ability(PlayerProgression.SOUL_BREAK):
		_room.state.set_flag(flag)
		CombatEvents.sound_requested.emit(&"soul_break", global_position)
		for part: float in [0.2, 0.5, 0.8]:
			CombatEvents.impact.emit(global_position + Vector2(0.0, size.y * part), 6.0)
		_open()
	else:
		CombatEvents.sound_requested.emit(&"wall_crack", global_position)
	return HitInfo.Result.HIT


func _open() -> void:
	visible = false
	_shape.set_deferred(&"disabled", true)
	_hurtbox.queue_free()
	set_physics_process(false)


func _draw() -> void:
	var rect := Rect2(-size.x * 0.5, 0.0, size.x, size.y)
	draw_texture_rect(BRICKS, rect, true)
	# Трещина тлеет голубым; после первого удара вспыхивает и ждёт второго.
	var heat := 1.0 - minf(mini(_since_player, _since_echo) / float(MEMORY_TICKS), 1.0)
	var glow := 0.45 + 0.15 * sin(Time.get_ticks_msec() * 0.003) + heat * 0.5
	Glow.draw(self, rect.get_center(), 26.0 + heat * 16.0, Color(0.4, 0.7, 1.0, glow * 0.5))
	var crack := PackedVector2Array()
	for i in 9:
		crack.append(Vector2([-1, 3, -2, 4, 0, -4, 2, -3, 1][i], size.y * (0.06 + i * 0.11)))
	draw_polyline(crack, Color(0.05, 0.04, 0.1), 4.0)
	draw_polyline(crack, Color(0.6, 0.85, 1.0, glow), 1.0 + heat)
	for i: int in [2, 4, 6]:
		draw_line(crack[i], crack[i] + Vector2(7 if i % 4 == 0 else -6, 7), Color(0.5, 0.78, 1.0, glow * 0.8), 1.0)
