class_name MemoryData
extends Resource
## Воспоминание: короткая сцена из прошлого. Сами воспоминания — в resources/memories/.

const FIRST_LINE := 1.8
const LINE_TIME := 4.4
const LAST_PAUSE := 1.2

@export var title: String
## Название места: его видно в комнате воспоминаний, пока сцена не найдена.
@export var place: String
## Ключ находки в сохранении: «комната/имя узла».
@export var flag: StringName
## По одной строке на реплику. Помещается около 38 букв.
@export var lines: Array[String]
## Первый силуэт рисуется на свитке в комнате воспоминаний.
@export var actors: Array[MemoryActor]


func get_duration() -> float:
	return FIRST_LINE + LINE_TIME * lines.size() + LAST_PAUSE


## Номер реплики в этот момент или -1.
func get_line_index(time: float) -> int:
	if time < FIRST_LINE:
		return -1
	return mini(int((time - FIRST_LINE) / LINE_TIME), lines.size() - 1)
