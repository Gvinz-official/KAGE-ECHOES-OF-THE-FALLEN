class_name NamePlate
extends UpPrompt
## Лист с именем на подставке. Прочитал — город дописывает то, что этим именем названо,
## и стирает написанное другими именами: сразу все помнить он не умеет.

const GROUP := &"name_plates"
const SHEET := Color(0.96, 0.92, 0.84)
const INK := Color(0.12, 0.09, 0.24)

@export var word: String

var _glow: int = 0
var _is_read: bool = false


func _ready() -> void:
	super()
	_update_hint()


func _update_hint() -> void:
	_hint.text = tr("Вверх — прочесть: %s") % tr(word)


func _use() -> void:
	_glow = 60
	get_tree().call_group(PaperPiece.GROUP, &"read", word)
	get_tree().call_group(GROUP, &"forget", self)
	CombatEvents.sound_requested.emit(&"write_name", global_position)


func _enter_tree() -> void:
	add_to_group(GROUP)


func forget(chosen: NamePlate) -> void:
	_is_read = chosen == self
	queue_redraw()


func is_read() -> bool:
	return _is_read


func _process(_delta: float) -> void:
	if _glow > 0:
		_glow -= 1
		queue_redraw()


func _draw() -> void:
	Glow.draw(self, Vector2(0.0, -24.0), 26.0 + _glow * 0.3, Color(0.5, 0.74, 1.0, 0.6) if _is_read else Color(1.0, 0.82, 0.56, 0.35))
	draw_rect(Rect2(-2.0, -18.0, 4.0, 18.0), Color(0.34, 0.18, 0.22))
	draw_rect(Rect2(-7.0, -2.0, 14.0, 2.0), Color(0.24, 0.12, 0.17))
	draw_rect(Rect2(-10.0, -37.0, 20.0, 21.0), Color(0.2, 0.1, 0.16))
	draw_rect(Rect2(-9.0, -36.0, 18.0, 19.0), SHEET)
	for i in 3:
		draw_rect(Rect2(-6.0 + i * 5.0, -33.0, 2.0, 7.0 + (i * 7 + word.length()) % 5), Color(0.2, 0.5, 0.95) if _is_read else INK)
