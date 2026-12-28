class_name LightWall
extends StaticBody2D
## Стена света: поток из кристалла под потолком. Его не разрубить.
## Если Эхо заслонит поток куполом «Призрачной стражи», кристалл перегорит навсегда.
##
## Точка узла — середина верхней кромки, как у FlagDoor.

const EMITTER := preload("res://assets/objects/light_crystal.png")
## Сколько тиков купол должен держать поток.
const HOLD_TICKS := 45

@export var flag: StringName
@export var size: Vector2 = Vector2(16.0, 64.0)

var _held: int = 0
var _cut_y: float = 0.0 ## докуда сейчас доходит свет

@onready var _room := owner as Room
@onready var _shape: CollisionShape2D = $Shape


func _ready() -> void:
	var box := RectangleShape2D.new()
	box.size = size
	_shape.shape = box
	_shape.position = Vector2(0.0, size.y * 0.5)
	_cut_y = size.y
	if is_dark():
		_shape.set_deferred(&"disabled", true)


func is_dark() -> bool:
	return _room.state.has_flag(flag)


func _physics_process(_delta: float) -> void:
	queue_redraw()
	if is_dark():
		return
	var echo := _find_shield()
	_cut_y = size.y
	if echo == null:
		_held = maxi(_held - 1, 0)
		return
	var center := echo.get_shield_center() - global_position
	_cut_y = clampf(center.y - sqrt(maxf(echo.shield_radius ** 2 - center.x ** 2, 0.0)), 6.0, size.y)
	_held += 1
	if _held >= HOLD_TICKS:
		_go_dark()


## Эхо под куполом, который дотянулся до потока.
func _find_shield() -> Echo:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.echo.echo.is_shielding():
		return null
	var echo := player.echo.echo
	var rect := Rect2(global_position - Vector2(size.x * 0.5, 0.0), size)
	var center := echo.get_shield_center()
	return echo if center.distance_to(center.clamp(rect.position, rect.end)) <= echo.shield_radius else null


func _go_dark() -> void:
	_room.state.set_flag(flag)
	_shape.set_deferred(&"disabled", true)
	CombatEvents.sound_requested.emit(&"light_off", global_position)
	CombatEvents.impact.emit(global_position + Vector2(0.0, 8.0), 4.0)


func _draw() -> void:
	var dark := is_dark()
	if not dark:
		var time := Time.get_ticks_msec() * 0.004
		var heat := float(_held) / HOLD_TICKS
		var width := size.x * (1.0 - heat * 0.4)
		for layer: Array in [[1.0, 0.22], [0.66, 0.4], [0.3, 0.95]]:
			var half: float = width * layer[0] * 0.5
			draw_rect(Rect2(-half, 4.0, half * 2.0, _cut_y - 4.0), Color(0.8, 0.74, 1.0, layer[1]))
		for i in 6: # искры бегут вниз вместе со светом
			var y := fposmod(time * 34.0 + i * size.y / 6.0, size.y)
			if y < _cut_y:
				draw_rect(Rect2(roundf(sin(i * 2.4) * size.x * 0.6), y, 1.0, 4.0), Color(1.0, 0.98, 1.0, 0.8))
		Glow.draw(self, Vector2(0.0, _cut_y), 26.0 + sin(time * 3.0) * 2.0 + heat * 14.0, Color(0.75, 0.66, 1.0, 0.6))
		Glow.draw(self, Vector2(0.0, 6.0), 30.0, Color(0.8, 0.7, 1.0, 0.6))
	draw_texture(EMITTER, Vector2(-16.0, -2.0), Color(0.3, 0.28, 0.42) if dark else Color.WHITE)
