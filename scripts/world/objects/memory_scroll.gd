class_name MemoryScroll
extends UpPrompt
## Свиток в комнате воспоминаний: найденную сцену можно посмотреть снова.

const PAPER := preload("res://assets/objects/memory_scroll.png")
const PORTRAIT := Vector2(24, 36)
const EMPTY := preload("res://assets/objects/memory_scroll_empty.png")

@export var memory: MemoryData

var _portrait: Texture2D
var _portrait_part: Rect2


func _ready() -> void:
	super()
	if is_found():
		_prepare_portrait()
	_update_hint()


func _update_hint() -> void:
	_hint.text = "%s\n%s" % ([tr(memory.title), tr("Вверх — вспомнить")] if is_found()
		else [tr(memory.place), tr("Ещё не найдено")])


func is_found() -> bool:
	return _room.state.has_flag(memory.flag)


func _use() -> void:
	if is_found():
		_room.memory_requested.emit(memory, global_position)


func _draw() -> void:
	if not is_found():
		draw_texture(EMPTY, Vector2(-18, -72))
		return
	Glow.draw(self, Vector2(0, -44), 40.0, Color(0.4, 0.65, 1.0, 0.35))
	draw_texture(PAPER, Vector2(-18, -72))
	# Тушью на бумаге — тот, о ком это воспоминание.
	draw_texture_rect_region(_portrait, Rect2(Vector2(-12, -62), PORTRAIT), _portrait_part, Color(0.75, 0.75, 1.0))


## Голова и плечи первого, кто есть в сцене.
func _prepare_portrait() -> void:
	var actor := memory.actors[0]
	FineArt.refine(actor.frames)
	_portrait = actor.frames.get_frame_texture(actor.idle, 0)
	var used := _portrait.get_image().get_used_rect()
	# У кого оружие длинное, лицо ищем не в середине рисунка, а над ногами.
	var middle := _portrait.get_width() / 2 if used.size.x > 60 else used.get_center().x
	_portrait_part = Rect2(Vector2(middle - PORTRAIT.x * 0.5, used.position.y).round(), PORTRAIT)
