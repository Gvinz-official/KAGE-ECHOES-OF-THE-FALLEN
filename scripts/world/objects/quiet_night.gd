class_name QuietNight
extends Node
## Последний вечер деревни. Рэй здесь — палач в маске, и меч не вынимается:
## пока узел в комнате, удары, блок и Эхо не работают.
@export var frames: SpriteFrames

const MUTED := InputFrame.Btn.LIGHT | InputFrame.Btn.HEAVY | InputFrame.Btn.BLOCK | InputFrame.Btn.ECHO | InputFrame.Btn.RECORD


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.wear(frames, MUTED)
