class_name CoopChapter
extends Resource
## Глава на двоих: несколько комнат подряд, последняя — с боссом.
## Это своя история: с Рэем и Императором она не связана.

const PATHS: PackedStringArray = [
	"res://resources/coop/gate.tres",
	"res://resources/coop/chains.tres",
	"res://resources/coop/seals.tres",
]

enum Who { STORY = -1, AKIRA = 0, SEN = 1 }

@export var id: StringName
@export var title: String
@export_multiline var about: String
@export var rooms: Array[PackedScene]
@export var music: AudioStream
## Разговор в начале и в конце. who — кто говорит: -1 рассказчик, 0 Акира, 1 Сэн.
@export_multiline var intro: Array[String]
@export var intro_who: PackedInt32Array
@export_multiline var outro: Array[String]
@export var outro_who: PackedInt32Array

## Пройденные главы помнит устройство, а не сохранение истории.
static var path: String = "user://coop.cfg"


## Глава по номеру. Загружается по пути, а не заранее: файлы глав сами
## ссылаются на этот скрипт.
static func find(index: int) -> CoopChapter:
	return load(PATHS[clampi(index, 0, PATHS.size() - 1)])


static func is_done(chapter_id: StringName) -> bool:
	var config := ConfigFile.new()
	return config.load(path) == OK and config.get_value("done", chapter_id, false)


static func mark_done(chapter_id: StringName) -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("done", chapter_id, true)
	config.save(path)
