class_name FallingCrystal
extends CharacterBody2D
## Кристалл под потолком. Дрожит, потом падает и разбивается о пол.
## В комнате ждёт, пока под ним пройдут; монах сбивает их колоколом.

const CRYSTAL := preload("res://assets/objects/falling_crystal.png")
const WARN_TICKS := 42
const GRAVITY := 900.0
const MAX_SPEED := 460.0
const SENSE_X := 26.0
## Насколько выше босса появляется сбитый им кристалл.
const DROP_HEIGHT := 210.0
const SENSE_Y := 340.0

@export var attack: AttackData
## true — висит, пока снизу никто не пройдёт.
@export var is_waiting: bool = true

var is_falling: bool = false

var _warn_left: int = WARN_TICKS

@onready var _runner: AttackRunner = $AttackRunner


static func drop(scene: PackedScene, source: Node2D, point: Vector2) -> void:
	var crystal := scene.instantiate() as FallingCrystal
	crystal.is_waiting = false
	source.add_sibling(crystal)
	crystal.global_position = point


## Кристалл появляется под потолком, а если потолок низкий — сразу под ним.
static func drop_from_ceiling(scene: PackedScene, source: Node2D, x: float) -> void:
	var from := Vector2(x, source.global_position.y - 40.0)
	var ray := PhysicsRayQueryParameters2D.create(from, from - Vector2(0.0, DROP_HEIGHT), 1)
	ray.hit_from_inside = true
	var found := source.get_world_2d().direct_space_state.intersect_ray(ray)
	var y := from.y - DROP_HEIGHT
	if not found.is_empty():
		y = (found.position as Vector2).y + 40.0
		if y > from.y - 60.0:
			return # точка в стене
	drop(scene, source, Vector2(x, y))


func _physics_process(delta: float) -> void:
	queue_redraw()
	if is_waiting:
		is_waiting = not _is_someone_below()
		return
	if _warn_left > 0:
		_warn_left -= 1
		if _warn_left == 0:
			is_falling = true
			_runner.start(attack, 1)
		return
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_SPEED)
	move_and_slide()
	_runner.tick(self)
	if is_on_floor() or not _runner.is_running():
		CombatEvents.sound_requested.emit(&"crystal_fall", global_position)
		CombatEvents.impact.emit(global_position + Vector2(0.0, -6.0), 2.0)
		queue_free()


func _is_someone_below() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return false
	var offset := player.global_position - global_position
	return absf(offset.x) < SENSE_X and offset.y > 0.0 and offset.y < SENSE_Y


func _draw() -> void:
	var shake := 0.0
	if not is_waiting and not is_falling:
		shake = 1.0 if _warn_left % 4 < 2 else -1.0
		var part := 1.0 - float(_warn_left) / WARN_TICKS
		draw_line(Vector2(0.0, 0.0), Vector2(0.0, 260.0), Color(0.75, 0.62, 1.0, 0.12 + part * 0.3), 1.0)
		for i in 3: # крошка
			draw_rect(Rect2(i * 6.0 - 7.0, fposmod(part * 60.0 + i * 17.0, 46.0), 2.0, 2.0), Color(0.7, 0.6, 1.0, 0.8))
	Glow.draw(self, Vector2(0.0, -16.0), 26.0, Color(0.6, 0.45, 1.0, 0.45))
	draw_texture(CRYSTAL, Vector2(-10.0 + shake, -40.0))
