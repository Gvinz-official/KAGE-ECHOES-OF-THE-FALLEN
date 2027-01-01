class_name NightBed
extends UpPrompt
## Постель в ночлеге: Рэй ложится, экран темнеет, проходит ночь. Мёртвые не спят,
## но он просто полежит. Время считается тиками.

const FADE_TICKS := 50
const DARK_TICKS := 70

## Спать можно, когда есть этот флаг и нет флага ночи.
@export var needs: StringName
@export var flag: StringName

var _tick: int = -1
var _shade: ColorRect


func _ready() -> void:
	super()
	_room.state.changed.connect(_update)
	_update()


func _update() -> void:
	set_deferred(&"monitoring", _room.state.has_flag(needs) and not _room.state.has_flag(flag))


func is_sleeping() -> bool:
	return _tick >= 0


func _use() -> void:
	if is_sleeping():
		return
	_tick = 0
	_player.set_active(false)
	_hint.hide()
	var layer := CanvasLayer.new()
	layer.layer = 5
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.color = Color(0.01, 0.01, 0.04, 0.0)
	layer.add_child(_shade)
	add_child(layer)


func _physics_process(delta: float) -> void:
	if not is_sleeping():
		super(delta)
		return
	_tick += 1
	_shade.color.a = clampf(minf(float(_tick) / FADE_TICKS, float(FADE_TICKS * 2 + DARK_TICKS - _tick) / FADE_TICKS), 0.0, 1.0)
	if _tick == FADE_TICKS + 20:
		_room.state.set_flag(flag)
		CombatEvents.sound_requested.emit(&"step_wood_1", global_position)
	elif _tick >= FADE_TICKS * 2 + DARK_TICKS:
		_tick = -1
		_shade.get_parent().queue_free()
		(get_tree().get_first_node_in_group(&"player") as Player).set_active(true)
