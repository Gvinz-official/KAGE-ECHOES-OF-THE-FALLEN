class_name CursedMinerVisual
extends EnemyVisual
## Когда кристаллы сбиты, каторжник выглядит иначе.

@export var bare_frames: SpriteFrames


func _physics_process(delta: float) -> void:
	if (enemy as CursedMiner).is_bare and sprite_frames != bare_frames:
		var current := animation
		sprite_frames = bare_frames
		play(current)
	super(delta)
