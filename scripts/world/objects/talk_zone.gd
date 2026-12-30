class_name TalkZone
extends Area2D
## Разговор, который начинается сам, когда Рэй входит. Звучит первый подходящий,
## каждый — один раз: у таких разговоров обязательно есть флаг sets.
@export var dialogues: Array[DialogueData]
## Звук, когда разговор закончится: например, ломается клинок.
@export var sound: StringName
## Сколько тиков постоять внутри до разговора: после боя нужна пауза.
@export var delay: int = 0
## Разговор начнётся, только если рядом стоит Эхо.
@export var needs_echo: bool = false

var _is_talking: bool = false
var _waited: int = 0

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
		if player != null and player.is_on_floor() and player.combat.state == PlayerCombat.State.FREE \
				and (not needs_echo or player.echo.echo.is_present()):
			_talk()


func _talk() -> void:
	for dialogue in dialogues:
		if dialogue.fits(_room.state) and dialogue.is_news(_room.state):
			_waited += 1
			if _waited <= delay:
				return
			_waited = 0
			_is_talking = true
			_room.dialogue_requested.emit(dialogue)
			return
