class_name NamelessBlade
extends UpPrompt
## Третий клинок в Сердце клинков. Пока собраны не все воспоминания, вместо него
## пустые ножны. Собраны все — клинок ведёт к Палачу.
## Как и у концовок, «вверх» нужно нажать дважды.

const SHEATH := preload("res://assets/objects/empty_sheath.png")
const BLADE := preload("res://assets/objects/nameless_blade.png")

## Через какой выход комнаты он уводит и какой флаг открывает этот проход.
@export var exit_id: StringName = &"nameless"
@export var flag: StringName = &"nameless_blade"

@export var needs: StringName

var _is_asked: bool = false


func _ready() -> void:
	super()
	_update_hint()
	body_exited.connect(func(_body: Node2D) -> void:
		_is_asked = false
		_update_hint())


func is_ready() -> bool:
	return EndingAltar.is_awake(_room.state, needs) and _room.world != null and _room.world.has_all_memories(_room.state)


func _update_hint() -> void:
	if not is_ready():
		var world := _room.world
		_hint.text = tr("Пустые ножны")
		if world != null:
			_hint.text += "\n" + tr("Воспоминания: %d из %d") % [world.count_memories(_room.state), world.memories.size()]
	elif _is_asked:
		_hint.text = "%s\n%s" % [tr("Встретить себя прежнего?"), tr("Ещё раз вверх — да")]
	else:
		_hint.text = "%s\n%s" % [tr("Клинок без имени"), tr("Вверх — взять")]


func _use() -> void:
	if not is_ready():
		return
	_is_asked = not _is_asked
	_update_hint()
	if _is_asked:
		CombatEvents.sound_requested.emit(&"ui_move", global_position)
		return
	CombatEvents.sound_requested.emit(&"choice", global_position)
	_room.state.set_flag(flag)
	_room.exit_triggered.emit(exit_id)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_ready():
		draw_texture(SHEATH, Vector2(-24.0, -64.0))
		return
	var time := Time.get_ticks_msec() * 0.002
	Glow.draw(self, Vector2(0.0, -34.0), 56.0 + sin(time) * 4.0 + (14.0 if _is_asked else 0.0), Color(1.0, 1.0, 1.0, 0.5))
	draw_texture(BLADE, Vector2(-24.0, -64.0))
