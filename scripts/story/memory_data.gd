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
@export_group("Не воспоминание, а явь")
## Задники от дальнего к ближнему. Есть хоть один — люди видны в цвете, а не силуэтами.
@export var backdrop: Array[Texture2D]
## Насколько ниже верха экрана стоит каждый задник.
@export var backdrop_y: PackedInt32Array
## Предмет посередине, за людьми.
@export var prop: Texture2D
@export var ground: Color = Color(0.2, 0.14, 0.2)


func get_duration() -> float:
	return FIRST_LINE + LINE_TIME * lines.size() + LAST_PAUSE


## Номер реплики в этот момент или -1.
func get_line_index(time: float) -> int:
	if time < FIRST_LINE:
		return -1
	return mini(int((time - FIRST_LINE) / LINE_TIME), lines.size() - 1)
