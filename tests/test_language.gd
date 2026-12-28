extends TestSuite
## Перевод: у каждого русского текста игры есть английский, и он помещается.

const PO := "res://translations/en.po"
## Эти строки видит только разработчик.
const SERVICE: Array[String] = ["assert(", "push_error(", "push_warning(", "@export", "RegEx"]


func test_every_text_is_translated() -> void:
	var english := load(PO) as Translation
	_check(english != null and english.locale == "en", "перевод не загрузился")
	var used: Dictionary[String, bool] = {}
	for path in _find_files("res://scenes", "tscn") + _find_files("res://resources", "tres"):
		for text in _get_strings(FileAccess.get_file_as_string(path)):
			used[text] = true
			if text in GameSettings.LANGUAGES.values():
				continue
			_check(not english.get_message(text).is_empty(), "%s: нет перевода «%s»" % [path.get_file(), text])
	for path in _find_files("res://scripts", "gd"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#") or SERVICE.any(func(word: String) -> bool: return word in line):
				continue
			for text in _get_strings(line.get_slice(" # ", 0)):
				used[text] = true
				if text in GameSettings.LANGUAGES.values():
					continue
				_check(not english.get_message(text).is_empty(), "%s: нет перевода «%s»" % [path.get_file(), text])
	_check(used.size() > 350, "найдено мало текстов: %d" % used.size())
	for text in english.get_message_list():
		_check(text in used or _get_strings("\"%s\"" % text).is_empty(), "лишний перевод: «%s»" % text)


## Переставленный %d уронит сборку строки, потерянная {jump} — подсказку.
func test_translations_keep_placeholders() -> void:
	var english := load(PO) as Translation
	var font := _get_font()
	var places := RegEx.create_from_string("%[.0-9]*[a-z%]|\\{[a-z_]+\\}")
	var russian := RegEx.create_from_string("[А-Яа-яЁё]")
	for source in english.get_message_list():
		var text := String(english.get_message(source))
		var before := places.search_all(source).map(func(found: RegExMatch) -> String: return found.get_string())
		var after := places.search_all(text).map(func(found: RegExMatch) -> String: return found.get_string())
		if not "{" in source:
			_check(before == after, "подстановки не совпали: «%s»" % text)
		else:
			before.sort()
			after.sort()
			_check(before == after, "кнопки не совпали: «%s»" % text)
		_check(russian.search(text) == null, "русские буквы в переводе: «%s»" % text)
		for i in text.length():
			_check(text[i] == "\n" or font.has_char(text.unicode_at(i)), "нет буквы %s в шрифте" % text[i])


func test_language_setting() -> void:
	var settings := GameSettings.get_current()
	var label := Label.new()
	label.text = "Продолжить"
	add_child(label)
	settings.language = "en"
	_check(label.atr(label.text) == "Continue", "надпись не перевелась: %s" % label.atr(label.text))
	InputNames.device = InputNames.Device.TOUCH
	_check(InputNames.fill("Идти — {move}") == "Move — stick on the left", InputNames.fill("Идти — {move}"))
	InputNames.device = InputNames.Device.KEYBOARD
	settings.save()
	GameSettings._current = null
	_check(GameSettings.get_current().language == "en", "язык не сохранился")
	GameSettings.get_current().next_language()
	_check(TranslationServer.get_locale() == "ru" and label.atr(label.text) == "Продолжить", "русский не вернулся")
	GameSettings.get_current().language = "??"
	_check(GameSettings.get_current().language == "ru", "неизвестный язык из файла")
	GameSettings.get_current().save()
	label.free()


## Камень у края комнаты сдвигает надпись внутрь.
func test_stone_text_stays_in_room() -> void:
	for path in _find_files("res://scenes/rooms", "tscn"):
		var room := (load(path) as PackedScene).instantiate() as Room
		var stones := room.find_children("*", "MemoryStone", true, false)
		if not stones.is_empty():
			add_child(room)
			for stone: MemoryStone in stones:
				var left := stone._label.global_position.x
				_check(left >= 0.0 and left + stone._label.size.x <= room.size.x, "%s: надпись за краем" % path.get_file())
		room.free()


## В любой сцене английская надпись не шире места, которое ей дали.
func test_english_fits() -> void:
	TranslationServer.set_locale("ru")
	for path in _find_files("res://scenes", "tscn"):
		if not "text = \"" in FileAccess.get_file_as_string(path):
			continue
		var scene := (load(path) as PackedScene).instantiate()
		for label: Label in scene.find_children("*", "Label", true, false):
			if label.text.is_empty():
				continue
			TranslationServer.set_locale("ru")
			var russian := _measure(label)
			TranslationServer.set_locale("en")
			var english := _measure(label)
			var is_wide := label.anchor_right - label.anchor_left == 1.0 # на весь экран
			_check(english.x <= maxf(maxf(russian.x, label.size.x), 600.0 if is_wide else 160.0) and english.y <= maxf(russian.y, label.size.y),
				"%s/%s: %s вместо %s" % [path.get_file(), label.name, english, russian])
		for stone: MemoryStone in scene.find_children("*", "MemoryStone", true, false):
			_check_wrap(stone.text, 360.0, 8, 4)
		scene.free()
	for path in _find_files("res://resources/memories", "tres") + _find_files("res://resources/endings", "tres"):
		var story := load(path)
		if story is MemoryData:
			for line in (story as MemoryData).lines:
				_check_wrap(line, 600.0, 16, 2)
		elif story is EndingData:
			for line in (story as EndingData).words:
				_check_wrap(line, 600.0, 16, 5)
	# Стойка оружия на экране 16:9: рядом с картинкой помещается 68 букв.
	for id in WeaponArsenal.ORDER:
		for locale: String in GameSettings.LANGUAGES:
			TranslationServer.set_locale(locale)
			for line in String(TranslationServer.translate(WeaponData.find(id).description)).split("\n"):
				_check(line.length() <= 68, "%s: описание не помещается: «%s»" % [id, line])
	TranslationServer.set_locale("ru")


func _check_wrap(text: String, width: float, font_size: int, lines: int) -> void:
	TranslationServer.set_locale("en")
	var english := String(TranslationServer.translate(text))
	var height := _get_font().get_multiline_string_size(english, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	_check(height <= lines * _get_font().get_height(font_size), "не помещается: «%s»" % english)


func _get_font() -> Font:
	var label := Label.new()
	add_child(label)
	var font := label.get_theme_default_font()
	label.free()
	return font


func _measure(label: Label) -> Vector2:
	var font := _get_font()
	var width := -1.0 if label.autowrap_mode == TextServer.AUTOWRAP_OFF else label.size.x
	return font.get_multiline_string_size(TranslationServer.translate(label.text), HORIZONTAL_ALIGNMENT_LEFT, width, 8)


func _get_strings(source: String) -> PackedStringArray:
	var result: PackedStringArray = []
	var pattern := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var russian := RegEx.create_from_string("[А-Яа-яЁё]")
	for found in pattern.search_all(source):
		if russian.search(found.get_string(1)) != null:
			result.append(found.get_string(1).c_unescape())
	return result


func _find_files(folder: String, extension: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == extension:
			result.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		result.append_array(_find_files(folder.path_join(child), extension))
	return result
