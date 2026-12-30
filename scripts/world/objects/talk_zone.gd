class_name TalkZone
extends Area2D
## Разговор, который начинается сам, когда Рэй входит. Звучит первый подходящий,
## каждый — один раз: у таких разговоров обязательно есть флаг sets.
@export var dialogues: Array[DialogueData]
## Звук, когда разговор закончится: например, ломается клинок.
@export var sound: StringName

var _is_talking: bool = false

@onready var _room := owner as Room


func _ready() -> void:
	_room.state.changed.connect(func() -> void:
		if _is_talking and not sound.is_empty():
			CombatEvents.sound_requested.emit(sound, global_position)
			CombatEvents.impact.emit(global_position, 5.0)
		_is_talking = false)


func _physics_process(_delta: float) -> void:
	if _is_talking:
		return
	for body in get_overlapping_bodies():
		var player := body as Player
		if player != null and player.is_on_floor() and player.combat.state == PlayerCombat.State.FREE:
			_talk()


func _talk() -> void:
	for dialogue in dialogues:
		if dialogue.fits(_room.state) and dialogue.is_news(_room.state):
			_is_talking = true
			_room.dialogue_requested.emit(dialogue)
			return
