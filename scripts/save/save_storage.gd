class_name SaveStorage
extends RefCounted
## Чтение и запись файла сохранения.
##
## Запись: новый файл -> проверка -> прошлый становится .bak -> замена.
## Если питание пропадёт в любой момент, целым останется файл или .bak.

const VERSION := 2

const BACKUP := ".bak"
const TEMP := ".tmp"
## Сюда переносится файл, который не удалось прочитать: стирать его нельзя.
const BROKEN := ".broken"


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP)


static func write(path: String, data: Dictionary) -> bool:
	var body := JSON.stringify(data)
	var text := JSON.stringify({"version": VERSION, "checksum": body.md5_text(), "data": body})
	var file := FileAccess.open(path + TEMP, FileAccess.WRITE)
	if file == null:
		push_error("Не удалось сохранить: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(text)
	file.close()
	if _read_file(path + TEMP).is_empty():
		push_error("Сохранение записалось с ошибкой, прошлое не тронуто")
		return false
	# Прошлый файл уходит в запас, только если он сам целый.
	if not _read_file(path).is_empty():
		DirAccess.rename_absolute(path, path + BACKUP)
	return DirAccess.rename_absolute(path + TEMP, path) == OK


## Пустой словарь — сохранения нет или оно не читается.
static func read(path: String) -> Dictionary:
	var data := _read_file(path)
	if not data.is_empty():
		return data
	if FileAccess.file_exists(path):
		push_warning("Сохранение повреждено, пробую запасное")
		DirAccess.rename_absolute(path, path + BROKEN)
	return _read_file(path + BACKUP)


static func delete(path: String) -> void:
	for suffix: String in ["", BACKUP, TEMP]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


static func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var wrapper: Dictionary = json.data
	var body: Variant = wrapper.get("data")
	var version: Variant = wrapper.get("version")
	if not body is String or not (version is float or version is int) or wrapper.get("checksum") != (body as String).md5_text():
		return {}
	if int(version) > VERSION:
		return {} # файл из более новой игры: мы не знаем, как его читать
	if json.parse(body) != OK or not json.data is Dictionary:
		return {}
	return _migrate(json.data, int(version))


## Когда смысл старых полей изменится: увеличить VERSION и добавить здесь
## шаг  if version < 2: ...  Просто новые поля миграции не требуют.
static func _migrate(data: Dictionary, version: int) -> Dictionary:
	# До 0.36 выбор в Сердце клинков открывался сразу после Императора. Кто там уже
	# был, у того он и остаётся открытым.
	if version < 2 and data.get("rooms") is Dictionary and data.get("flags") is Array:
		var rooms: Dictionary = data["rooms"]
		if int(rooms.get("heart_of_blades", 0)) >= WorldState.RoomStatus.VISITED:
			(data["flags"] as Array).append("heart/open")
	return data
