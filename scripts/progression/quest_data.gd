class_name QuestData
extends Resource
## Задание. Прогресс отдельно не хранится: он виден по флагам WorldState.
## Лежат в resources/quests/.

const FOLDER := "res://resources/quests/"
## Порядок в журнале.
const ORDER: Array[StringName] = [&"journal", &"smith", &"fields", &"alive", &"names", &"port", &"rice", &"waiter", &"hills", &"chair", &"paper", &"name", &"well", &"night", &"dawn", &"spirits", &"tea",
	&"sack", &"letter", &"bride", &"archer", &"lantern", &"doll", &"silence", &"kite"]

@export var id: StringName
@export var title: String
## Кто просит и где.
@export var giver: String
## Флаги по порядку: первый начинает задание, каждый следующий закрывает шаг.
@export var flags: Array[StringName]
## Что делать после каждого флага. Последняя строка — чем всё кончилось.
@export var steps: Array[String]
@export_group("Развилка")
## Рэй выбрал иначе: с первым из этих флагов задание идёт по второму пути.
@export var other_flags: Array[StringName]
@export var other_steps: Array[String]


static func find(quest_id: StringName) -> QuestData:
	return load("%s%s.tres" % [FOLDER, quest_id]) as QuestData


## Сколько шагов пройдено; 0 — задание ещё не взято.
## Считаем по самому дальнему флагу: шаги можно сделать не по порядку.
func get_progress(state: WorldState) -> int:
	var path := get_flags(state)
	for i in range(path.size() - 1, -1, -1):
		if state.has_flag(path[i]):
			return i + 1
	return 0


func is_done(state: WorldState) -> bool:
	return get_progress(state) == get_flags(state).size()


func is_other(state: WorldState) -> bool:
	return not other_flags.is_empty() and state.has_flag(other_flags[0])


func get_flags(state: WorldState) -> Array[StringName]:
	return other_flags if is_other(state) else flags


func get_task(state: WorldState) -> String:
	return (other_steps if is_other(state) else steps)[get_progress(state) - 1]


## Шаги, которые уже позади. Пропущенных здесь нет: шаги можно сделать не по порядку.
func get_past_tasks(state: WorldState) -> Array[String]:
	var path := get_flags(state)
	var result: Array[String] = []
	for i in get_progress(state) - 1:
		if state.has_flag(path[i]):
			result.append((other_steps if is_other(state) else steps)[i])
	return result
