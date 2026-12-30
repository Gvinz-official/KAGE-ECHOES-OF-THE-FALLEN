class_name HarvestMotherVisual
extends EnemyVisual
## Рисует босса и тех, кого он отпускает: человек выпрыгивает из соломы,
## кланяется, благодарит и убегает домой. На бой не влияет.
const WORDS: Array[String] = ["Спасибо!", "Я дома?", "Светло…", "Можно отдохнуть?", "Спасибо, господин.", "Уходите из неё!"]
const RUN_SPEED := 120.0
const BOW_TIME := 1.1
const LIFE := 3.4

@export var villager_frames: SpriteFrames


func _ready() -> void:
	(enemy as HarvestMother).villager_freed.connect(_show_villager)


func _pick_animation() -> StringName:
	return &"roar" if (enemy as HarvestMother).is_roaring else super()


func _show_villager(index: int) -> void:
	var side := -1.0 if index % 2 == 0 else 1.0
	var person := AnimatedSprite2D.new()
	person.sprite_frames = villager_frames
	person.flip_h = side < 0.0
	person.z_index = 1
	enemy.add_sibling(person)
	var half := villager_frames.get_frame_texture(&"idle", 0).get_size().y * 0.5
	person.global_position = enemy.global_position + Vector2(side * 30.0, -half - 40.0)
	person.play(&"bow")
	var words := Label.new()
	words.text = WORDS[index % WORDS.size()]
	words.add_theme_font_size_override(&"font_size", 8)
	words.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.75))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.z_index = 3
	words.size = Vector2(120.0, 12.0)
	words.position = Vector2(-60.0, -half - 4.0 - (index % 3) * 11.0) # трое сразу не сливаются
	person.add_child(words)
	var ground := enemy.global_position.y - half
	var tween := person.create_tween()
	tween.tween_property(person, ^"global_position:y", ground, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(BOW_TIME)
	tween.tween_callback(person.play.bind(&"run"))
	tween.tween_property(person, ^"global_position:x", side * RUN_SPEED * (LIFE - BOW_TIME), LIFE - BOW_TIME).as_relative()
	tween.parallel().tween_property(person, ^"modulate:a", 0.0, LIFE - BOW_TIME)
	tween.tween_callback(person.queue_free)
	CombatEvents.sound_requested.emit(&"straw", enemy.global_position)
