class_name InkJournal
extends UpPrompt
## Журнал на столе в опустевшем додзё. Рэй открывает его и видит список, а потом
## чернила на странице шевелятся и утягивают его в бой.

@export var needs: Array[StringName]
@export var dialogue: DialogueData
@export var done_flag: StringName = &"part_one/done"
@export var exit_id: StringName = &"ink"

var _is_read: bool = false


func _ready() -> void:
	super()
	_room.state.changed.connect(_update)
	_update()


func is_ready() -> bool:
	return needs.all(_room.state.has_flag) and not _room.state.has_flag(done_flag)


func _update() -> void:
	visible = is_ready()
	set_deferred(&"monitoring", visible)
	if _is_read and _room.state.has_flag(dialogue.sets):
		_is_read = false
		_enter.call_deferred()


func _use() -> void:
	if not is_ready():
		return
	if _room.state.has_flag(dialogue.sets): # уже читал: сразу в бой
		_enter()
		return
	_is_read = true
	_room.dialogue_requested.emit(dialogue)


func _enter() -> void:
	CombatEvents.sound_requested.emit(&"ink", global_position)
	_room.exit_triggered.emit(exit_id)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var time := Time.get_ticks_msec() * 0.004
	draw_set_transform(Vector2(-14.0, -14.0))
	Glow.draw(self, Vector2(0.0, -22.0), 30.0 + 3.0 * sin(time), Color(0.6, 0.5, 1.0, 0.5))
	draw_rect(Rect2(-15.0, -20.0, 30.0, 4.0), Color(0.93, 0.89, 0.78))
	draw_rect(Rect2(-15.0, -17.0, 30.0, 2.0), Color(0.42, 0.18, 0.22))
	draw_rect(Rect2(-0.5, -20.0, 1.0, 4.0), Color(0.5, 0.44, 0.4))
	for i in 4: # чернила выползают со страницы
		draw_rect(Rect2(-12.0 + i * 7.0, -21.0 - absf(sin(time + i)) * 3.0, 3.0, 3.0 + absf(sin(time + i)) * 3.0), Color(0.06, 0.05, 0.16))
