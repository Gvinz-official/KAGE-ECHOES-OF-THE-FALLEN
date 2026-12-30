class_name QuestData
extends Resource
## Задание. Прогресс отдельно не хранится: он виден по флагам WorldState.
## Лежат в resources/quests/.

const FOLDER := "res://resources/quests/"
## Порядок в журнале.
const ORDER: Array[StringName] = [&"smith", &"fields", &"sack", &"alive", &"letter"]

@export var id: StringName
@export var title: String
## Кто просит и где.
@export var giver: String
## Флаги по порядку: первый начинает задание, каждый следующий закрывает шаг.
@export var flags: Array[StringName]
## Что делать после каждого флага. Последняя строка — чем всё кончилось.
@export var steps: Array[String]


static func find(quest_id: StringName) -> QuestData:
	return load("%s%s.tres" % [FOLDER, quest_id]) as QuestData


## Сколько шагов пройдено; 0 — задание ещё не взято.
## Считаем по самому дальнему флагу: шаги можно сделать не по порядку.
func get_progress(state: WorldState) -> int:
	for i in range(flags.size() - 1, -1, -1):
		if state.has_flag(flags[i]):
			return i + 1
	return 0


func is_done(state: WorldState) -> bool:
	return get_progress(state) == flags.size()


func get_task(state: WorldState) -> String:
	return steps[get_progress(state) - 1]
