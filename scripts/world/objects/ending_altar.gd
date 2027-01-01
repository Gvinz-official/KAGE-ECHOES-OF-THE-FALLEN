class_name EndingAltar
extends UpPrompt
## Клинок в Сердце клинков: здесь игрок выбирает концовку.
## Нужно нажать «вверх» дважды, чтобы не выбрать случайно.

const BLADE := preload("res://assets/objects/choice_blade.png")

@export var ending: EndingData
@export var color: Color = Color(0.5, 0.8, 1.0)

## Клинок спит, пока нет этого флага. Пусто — выбор открыт всегда.
@export var needs: StringName

var _is_asked: bool = false


func _ready() -> void:
	super()
	_update_hint()
	body_exited.connect(func(_body: Node2D) -> void:
		_is_asked = false
		_update_hint())


## Кто уже был здесь до третьей части, у того выбор остался открытым (SaveStorage).
static func is_awake(state: WorldState, flag: StringName) -> bool:
	return flag.is_empty() or state.has_flag(flag) or state.has_flag(&"heart/open")


func _update_hint() -> void:
	if not is_awake(_room.state, needs):
		_hint.text = "%s\n%s" % [tr("Клинок спит"), tr("Ещё не время")]
		return
	_hint.text = "%s\n%s" % ([tr(ending.question), tr("Ещё раз вверх — да")] if _is_asked
		else [tr(ending.title), tr("Вверх — выбрать")])


func _use() -> void:
	if not is_awake(_room.state, needs):
		return
	if not _is_asked:
		_is_asked = true
		_update_hint()
		CombatEvents.sound_requested.emit(&"ui_move", global_position)
		return
	_is_asked = false
	CombatEvents.sound_requested.emit(&"choice", global_position)
	_room.state.set_flag(ending.flag)
	_room.ending_requested.emit(ending, global_position)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_awake(_room.state, needs):
		draw_texture(BLADE, Vector2(-24.0, -64.0), Color(0.4, 0.42, 0.55))
		return
	var time := Time.get_ticks_msec() * 0.002
	Glow.draw(self, Vector2(0.0, -34.0), 52.0 + sin(time) * 4.0 + (14.0 if _is_asked else 0.0), Color(color, 0.55))
	draw_texture(BLADE, Vector2(-24.0, -64.0))
	for i in 7: # души поднимаются к клинку или уходят от него
		var part := fposmod(time * 0.3 + i / 7.0, 1.0)
		draw_rect(Rect2(Vector2(sin(i * 2.4 + part * 5.0) * 20.0, -8.0 - part * 70.0).round(), Vector2(2, 2)), Color(color, 1.0 - part))
