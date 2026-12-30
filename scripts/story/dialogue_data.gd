class_name DialogueData
extends Resource
## Один короткий разговор: 2–6 строк. Лежат в resources/dialogues/.

@export var speakers: Array[SpeakerData]
## Чья строка: номер в speakers. Чисел столько же, сколько строк.
@export var voices: PackedInt32Array
@export var lines: Array[String]

@export_group("Когда звучит")
## Все эти флаги должны быть в прогрессе.
@export var requires: Array[StringName]
## Ни одного из этих быть не должно.
@export var forbids: Array[StringName]
## Флаг, который появится, когда разговор закончится. Он и двигает задания.
@export var sets: StringName


func fits(state: WorldState) -> bool:
	return requires.all(state.has_flag) and not forbids.any(state.has_flag)


## Разговор сдвинет историю, а не просто повторится.
func is_news(state: WorldState) -> bool:
	return not sets.is_empty() and not state.has_flag(sets)


func get_speaker(index: int) -> SpeakerData:
	return speakers[voices[index]]
