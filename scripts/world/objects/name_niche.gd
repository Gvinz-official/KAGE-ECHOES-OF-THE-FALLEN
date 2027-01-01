class_name NameNiche
extends Area2D
## Ниша в стене Колодца. Рэй проходит мимо — имя звучит вслух, и он его запоминает.
const BOARD := preload("res://assets/props/name_board.png")
const FONT := preload("res://resources/ui/font.tres")
const SHOW_TICKS := 260

@export var id: StringName
@export var word: String
## Кем он был и как бился: по этому узнают тень.
@export var words: String

var _left: int = 0

@onready var _room := owner as Room


func _ready() -> void:
	z_index = 2
	body_entered.connect(_on_body_entered)


func is_known() -> bool:
	return _room.state.has_flag(NameShade.get_known_flag(id))


func _on_body_entered(_body: Node2D) -> void:
	if _left == 0:
		CombatEvents.sound_requested.emit(&"call_name", global_position)
	_left = SHOW_TICKS
	_room.state.set_flag(NameShade.get_known_flag(id))


func _physics_process(_delta: float) -> void:
	_left = maxi(_left - 1, 0)
	queue_redraw()


func _draw() -> void:
	var size := BOARD.get_size()
	Glow.draw(self, Vector2(0.0, -40.0), 46.0, Color(1.0, 0.74, 0.4, 0.5 if is_known() else 0.2))
	draw_texture(BOARD, Vector2(-size.x * 0.5, -size.y))
	if _left == 0:
		return
	var alpha := minf(minf((SHOW_TICKS - _left) / 20.0, _left / 50.0), 1.0)
	_text(tr(word), -76.0, 16, Color(1.0, 0.86, 0.58, alpha))
	_text(tr(words), -66.0, 8, Color(0.95, 0.93, 0.9, alpha))


func _text(text: String, y: float, text_size: int, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var from := Vector2(-width * 0.5, y).round()
	draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 5, Color(0.03, 0.03, 0.09, color.a))
	draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
