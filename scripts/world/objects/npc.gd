class_name Npc
extends UpPrompt
## Человек, с которым можно поговорить. «Вверх» начинает первый подходящий разговор.
## Огонёк над головой — есть что-то новое.

const MARK_Y := -52.0

## Кто это. Пусто — не человек, а вещь, которую Рэй рассматривает: на неё укажет искра.
@export var frames: SpriteFrames
@export var animation: StringName = &"idle"
@export_enum("Влево:-1", "Вправо:1") var facing: int = -1
## Поворачиваться к Рэю, когда он рядом.
@export var turns: bool = true
## Сверху — самые важные: звучит первый, который подходит.
@export var dialogues: Array[DialogueData]
## Человек здесь, только когда есть первый флаг и нет второго. Пусто — всегда.
@export var appears_with: StringName
@export var leaves_with: StringName
## И ещё один флаг, после которого его здесь нет.
@export var never_with: StringName
## Уходит с первым флагом и возвращается со вторым: ночью порт пуст.
@export var away_from: StringName
@export var away_until: StringName
## Что написано рядом, если это не разговор.
@export var hint: String

## Огонёк выше обычного: над головой бывшего босса.
@export var mark_y: float = 0.0

var _sprite: AnimatedSprite2D


func _ready() -> void:
	super()
	if not hint.is_empty():
		_hint.text = hint
	if frames != null:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = frames
		_sprite.position.y = -frames.get_frame_texture(animation, 0).get_size().y * 0.5
		_sprite.flip_h = facing < 0
		add_child(_sprite)
		_sprite.play(animation)
	_room.state.changed.connect(_update)
	_update()


func is_here() -> bool:
	var state := _room.state
	return (appears_with.is_empty() or state.has_flag(appears_with)) \
		and (leaves_with.is_empty() or not state.has_flag(leaves_with)) \
		and (never_with.is_empty() or not state.has_flag(never_with)) \
		and (away_from.is_empty() or not state.has_flag(away_from) or state.has_flag(away_until))


func get_dialogue() -> DialogueData:
	for dialogue in dialogues:
		if dialogue.fits(_room.state):
			return dialogue
	return null


func _update() -> void:
	visible = is_here()
	set_deferred(&"monitoring", is_here() and get_dialogue() != null)


func _use() -> void:
	var dialogue := get_dialogue()
	if dialogue != null and is_here():
		_room.dialogue_requested.emit(dialogue)


func _process(_delta: float) -> void:
	if turns and _sprite != null and _player != null and absf(_player.global_position.x - global_position.x) > 6.0:
		_sprite.flip_h = _player.global_position.x < global_position.x
	queue_redraw()


func _draw() -> void:
	var dialogue := get_dialogue()
	if dialogue == null or not dialogue.is_news(_room.state):
		return
	var y := (mark_y if mark_y != 0.0 else MARK_Y if frames != null else -24.0) + sin(Time.get_ticks_msec() * 0.004) * 2.0
	Glow.draw(self, Vector2(0.0, y), 16.0, Color(1.0, 0.7, 0.35, 0.6))
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, y - 6.0), Vector2(4.0, y), Vector2(0.0, y + 6.0), Vector2(-4.0, y)]),
		Color(1.0, 0.86, 0.55))
