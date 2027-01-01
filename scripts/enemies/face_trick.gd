class_name FaceTrick
extends Node2D
## «Три лица»: перед Рэем трое друзей, но один из них — Чистый лист.
## Настоящие зовут Рэя по имени, лист имени не знает. Бить нужно того, кто молчит.
##
## Кто фальшивый, решает номер попытки, а не случай. Время считается тиками.

signal guessed(is_right: bool, point: Vector2)

const APPEAR_TICKS := 34
const CALL_TICKS := 54
const LIMIT_TICKS := 560
const GAP := 132.0
const GROUP := &"face_tricks"

var faces: Array[SpriteFrames] = []
var false_index: int = 0

var _tick: int = 0
var _is_over: bool = false
var _sprites: Array[AnimatedSprite2D] = []
var _labels: Array[Label] = []


static func launch(source: Node2D, center: Vector2, new_faces: Array[SpriteFrames], index: int) -> FaceTrick:
	var trick := FaceTrick.new()
	trick.faces = new_faces
	trick.false_index = index
	source.add_sibling(trick)
	trick.global_position = center
	return trick


func _ready() -> void:
	add_to_group(GROUP)
	for i in faces.size():
		var x := get_offset_of(i)
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = faces[i]
		sprite.position = Vector2(x, -faces[i].get_frame_texture(&"idle", 0).get_size().y * 0.5)
		sprite.play(&"idle")
		add_child(sprite)
		_sprites.append(sprite)
		var label := Label.new()
		label.z_index = 3
		label.size = Vector2(80.0, 16.0)
		label.position = Vector2(x - 40.0, -78.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", 16)
		label.add_theme_constant_override(&"outline_size", 6)
		label.add_theme_color_override(&"font_outline_color", Color(0.04, 0.04, 0.09))
		label.hide()
		add_child(label)
		_labels.append(label)
		add_child(_make_hurtbox(x, i))
	CombatEvents.sound_requested.emit(&"face_change", global_position)


func get_offset_of(index: int) -> float:
	return (index - (faces.size() - 1) * 0.5) * GAP


func _make_hurtbox(x: float, index: int) -> Hurtbox:
	var box := RectangleShape2D.new()
	box.size = Vector2(24.0, 44.0)
	var shape := CollisionShape2D.new()
	shape.shape = box
	var hurtbox := Hurtbox.new()
	hurtbox.collision_layer = 32 # enemy_hurtbox
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	hurtbox.position = Vector2(x, -22.0)
	hurtbox.add_child(shape)
	hurtbox.handler = func(_hit: HitInfo) -> HitInfo.Result: return _on_struck(index)
	return hurtbox


func _on_struck(index: int) -> HitInfo.Result:
	if _is_over or _tick < APPEAR_TICKS:
		return HitInfo.Result.IGNORED
	_finish(index == false_index)
	return HitInfo.Result.HIT


func _physics_process(_delta: float) -> void:
	_tick += 1
	var player := get_tree().get_first_node_in_group(&"player") as Player
	for i in _sprites.size():
		_sprites[i].modulate.a = clampf(float(_tick) / APPEAR_TICKS, 0.0, 1.0)
		if player != null:
			_sprites[i].flip_h = player.global_position.x < _sprites[i].global_position.x
	if _tick >= APPEAR_TICKS:
		_call_out(_tick - APPEAR_TICKS)
	if _tick >= LIMIT_TICKS and not _is_over:
		_finish(false)


## Зовут по очереди, снова и снова.
func _call_out(tick: int) -> void:
	@warning_ignore("integer_division")
	var index := tick / CALL_TICKS % faces.size()
	for i in _labels.size():
		_labels[i].visible = i == index
	if tick % CALL_TICKS == 0:
		_labels[index].text = "…" if index == false_index else "Рэй!"
		_labels[index].modulate = Color(0.75, 0.7, 0.8) if index == false_index else Color(1.0, 0.9, 0.66)
		if index != false_index:
			CombatEvents.sound_requested.emit(&"biwa" if index == 2 else &"ui_confirm", global_position)


func _finish(is_right: bool) -> void:
	_is_over = true
	guessed.emit(is_right, global_position + Vector2(get_offset_of(false_index), 0.0))
	queue_free()
