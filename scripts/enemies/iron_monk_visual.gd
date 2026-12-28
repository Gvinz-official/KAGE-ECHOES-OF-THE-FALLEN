class_name IronMonkVisual
extends EnemyVisual
## Меняет облик монаха: целая кожа или раскалённые трещины.

@export var whole_frames: SpriteFrames
@export var cracked_frames: SpriteFrames


func _physics_process(delta: float) -> void:
	var frames := cracked_frames if (enemy as IronMonk).is_cracked else whole_frames
	if sprite_frames != frames:
		var current := animation
		sprite_frames = frames
		play(current)
	super(delta)


func _pick_animation() -> StringName:
	var monk := enemy as IronMonk
	if monk.is_roaring:
		return &"roar"
	if not monk.is_awake:
		return &"rest"
	if monk.is_fallen and monk.state == Enemy.State.STAGGER:
		return &"fallen"
	return super()


func _draw() -> void:
	super()
	var monk := enemy as IronMonk
	if monk.is_reforging(): # кожа раскаляется: пора бить
		var part := monk.runner.get_phase_progress()
		Glow.draw(self, Vector2(0.0, 20.0), 40.0 + part * 40.0, Color(1.0, 0.5, 0.2, 0.15 + part * 0.35))
