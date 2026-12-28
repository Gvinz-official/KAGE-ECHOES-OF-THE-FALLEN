class_name FireLantern
extends CharacterBody2D
## Брошенный фонарь: летит дугой и разливает огонь на полу.
## И фонарь в полёте, и огонь можно погасить ударом клинка.

const GRAVITY := 560.0
const SPEED := 190.0
const BURN_TICKS := 160
## Огонь жжёт не постоянно, а вспышками.
const FLARE_TICKS := 26
const LANTERN := preload("res://assets/props/lantern.png")

@export var hit_attack: AttackData
@export var fire_attack: AttackData

var is_burning: bool = false

var _burn_left: int = BURN_TICKS

@onready var _runner: AttackRunner = $AttackRunner
@onready var _hurtbox: Hurtbox = $Hurtbox


static func launch(scene: PackedScene, source: Node2D, from: Vector2, to: Vector2) -> FireLantern:
	var lantern := scene.instantiate() as FireLantern
	var time := clampf(from.distance_to(to) / SPEED, 0.5, 1.2)
	lantern.velocity = Vector2((to.x - from.x) / time, (to.y - from.y) / time - GRAVITY * time * 0.5)
	source.add_sibling(lantern)
	lantern.global_position = from
	return lantern


func _ready() -> void:
	_hurtbox.handler = _on_cut
	_runner.connected.connect(_on_connected)
	_runner.start(hit_attack, 1 if velocity.x >= 0.0 else -1)


func _physics_process(delta: float) -> void:
	velocity.y += GRAVITY * delta
	if is_burning:
		velocity.x = 0.0
		_burn_left -= 1
		if _burn_left <= 0:
			queue_free()
			return
		if _burn_left % FLARE_TICKS == 0:
			_runner.start(fire_attack, _runner.facing)
	move_and_slide()
	_runner.tick(self)
	if is_on_floor() and not is_burning:
		_ignite()
	elif is_on_wall():
		velocity.x = 0.0
	queue_redraw()


func _ignite() -> void:
	is_burning = true
	_runner.start(fire_attack, _runner.facing)
	CombatEvents.sound_requested.emit(&"fire", global_position)


func _on_connected(_hit: HitInfo, _result: HitInfo.Result) -> void:
	if not is_burning:
		_put_out()


func _on_cut(_hit: HitInfo) -> HitInfo.Result:
	if is_queued_for_deletion():
		return HitInfo.Result.IGNORED
	_put_out()
	return HitInfo.Result.HIT


func _put_out() -> void:
	CombatEvents.sound_requested.emit(&"voice_burst", global_position)
	queue_free()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.012
	if not is_burning:
		Glow.draw(self, Vector2(0, -6), 30.0, Color(1.0, 0.45, 0.2, 0.5))
		draw_set_transform(Vector2(0, -6), time, Vector2.ONE)
		draw_texture(LANTERN, Vector2(-16, -16))
		return
	var fade := minf(_burn_left / 30.0, 1.0)
	Glow.draw(self, Vector2(0, -8), 44.0, Color(1.0, 0.4, 0.15, 0.5 * fade))
	for i in 7:
		var x := (i - 3) * 7.0
		var height := (18.0 - absf(i - 3) * 3.0 + sin(time + i * 2.1) * 4.0) * fade
		_draw_flame(x, height, 5.0, Color(0.82, 0.2, 0.12, 0.9))
		_draw_flame(x, height * 0.6, 3.0, Color(1.0, 0.72, 0.3, 0.95))


func _draw_flame(x: float, height: float, half: float, color: Color) -> void:
	if height > 1.0:
		draw_colored_polygon(PackedVector2Array([Vector2(x - half, 0), Vector2(x, -height), Vector2(x + half, 0)]), color)
