class_name GameSettings
extends RefCounted
## Настройки устройства: управление, звук, вибрация. Хранятся отдельно от
## прогресса, поэтому «Новая игра» их не сбрасывает.
##
## Нужны и на начальном экране, и в игре, поэтому один общий экземпляр:
##   GameSettings.get_current()

signal changed

const LANGUAGES: Dictionary[String, String] = {"ru": "Русский", "en": "English"}
## Где русский обычно понимают: там игра начинается на нём, в остальных местах — на английском.
const RUSSIAN_SPEAKING: Array[String] = ["ru", "uk", "be", "kk", "ky", "uz", "tg", "hy", "az", "ka"]

## Тесты подменяют путь, чтобы не трогать настоящие настройки.
static var path: String = "user://settings.cfg"
static var _current: GameSettings
## Язык, пока игрок не выбрал сам. Тесты ставят русский.
static var default_language: String = _guess_language()

var button_scale: float = 1.0: ## 0.7–1.4
	set(value): button_scale = clampf(value, 0.7, 1.4); changed.emit()
var button_opacity: float = 0.7: ## 0.2–1
	set(value): button_opacity = clampf(value, 0.2, 1.0); changed.emit()
## Больше — джойстик срабатывает от меньшего движения пальца. 0–1.
var stick_sensitivity: float = 0.6:
	set(value): stick_sensitivity = clampf(value, 0.0, 1.0); changed.emit()
var volume: float = 0.8: ## 0–1
	set(value): volume = clampf(value, 0.0, 1.0); _apply_volume(); changed.emit()
var music_volume: float = 0.8: ## 0–1, поверх общей громкости
	set(value): music_volume = clampf(value, 0.0, 1.0); _apply_volume(); changed.emit()
var vibration: bool = true:
	set(value): vibration = value; changed.emit()
## Бойцы вдвое подробнее, экран в родном разрешении. Слабому телефону можно выключить.
var fine_art: bool = true:
	set(value): fine_art = value; FineArt.set_enabled(value); changed.emit()
var show_fps: bool = false:
	set(value): show_fps = value; changed.emit()
var fullscreen: bool = false:
	set(value): fullscreen = value; WindowKeys.set_fullscreen(value); changed.emit()
## Сложность основной истории: номер из Difficulty.Level.
var difficulty: int = Difficulty.Level.NORMAL:
	set(value): difficulty = clampi(value, 0, Difficulty.NAMES.size() - 1); changed.emit()
## Русские тексты записаны прямо в сценах и коде, остальные языки — в translations/.
var language: String = "ru":
	set(value):
		language = value if value in LANGUAGES else default_language
		TranslationServer.set_locale(language)
		changed.emit()
## На сколько игрок сдвинул кнопки от обычных мест.
var button_shifts: Dictionary[StringName, Vector2] = {}
## Клавиши и кнопки геймпада, которые игрок сменил. Накладывает их KeyBindings.
var keys: Dictionary[StringName, int] = {}
var pads: Dictionary[StringName, int] = {}


static func get_current() -> GameSettings:
	if _current == null:
		_current = GameSettings.new()
		_current._load()
		KeyBindings.apply()
		WindowKeys.install()
	return _current


func shift_button(action: StringName, shift: Vector2) -> void:
	button_shifts[action] = shift
	changed.emit()


func reset_buttons() -> void:
	button_shifts.clear()
	changed.emit()


func next_language() -> void:
	var codes := LANGUAGES.keys()
	language = codes[(codes.find(language) + 1) % codes.size()]


static func _guess_language() -> String:
	return "ru" if OS.get_locale_language() in RUSSIAN_SPEAKING else "en"


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("touch", "scale", button_scale)
	file.set_value("touch", "opacity", button_opacity)
	file.set_value("touch", "sensitivity", stick_sensitivity)
	file.set_value("game", "volume", volume)
	file.set_value("game", "music_volume", music_volume)
	file.set_value("game", "vibration", vibration)
	file.set_value("game", "show_fps", show_fps)
	file.set_value("game", "fine_art", fine_art)
	file.set_value("game", "language", language)
	file.set_value("game", "fullscreen", fullscreen)
	file.set_value("game", "difficulty", difficulty)
	for action in keys:
		file.set_value("keys", action, keys[action])
	for action in pads:
		file.set_value("pads", action, pads[action])
	for action in button_shifts:
		file.set_value("buttons", action, button_shifts[action])
	var error := file.save(path)
	if error != OK:
		push_warning("Настройки не сохранились: %s" % error_string(error))


func _load() -> void:
	language = default_language
	var file := ConfigFile.new()
	var fine := fine_art
	if file.load(path) == OK:
		button_scale = _read(file, "touch", "scale", button_scale)
		button_opacity = _read(file, "touch", "opacity", button_opacity)
		stick_sensitivity = _read(file, "touch", "sensitivity", stick_sensitivity)
		volume = _read(file, "game", "volume", volume)
		music_volume = _read(file, "game", "music_volume", music_volume)
		vibration = _read(file, "game", "vibration", vibration)
		show_fps = _read(file, "game", "show_fps", show_fps)
		language = _read(file, "game", "language", language)
		fine = _read(file, "game", "fine_art", fine)
		difficulty = _read(file, "game", "difficulty", difficulty)
		if _read(file, "game", "fullscreen", fullscreen):
			fullscreen = true # обычное окно и так открыто, его не трогаем
		if file.has_section("keys"):
			for action in file.get_section_keys("keys"):
				keys[StringName(action)] = _read(file, "keys", action, 0)
		if file.has_section("pads"):
			for action in file.get_section_keys("pads"):
				pads[StringName(action)] = _read(file, "pads", action, -1)
		if file.has_section("buttons"):
			for action in file.get_section_keys("buttons"):
				button_shifts[StringName(action)] = _read(file, "buttons", action, Vector2.ZERO)
	fine_art = fine
	_apply_volume()


## Значение другого типа (файл правили руками) заменяется обычным.
func _read(file: ConfigFile, section: String, key: String, default: Variant) -> Variant:
	var value: Variant = file.get_value(section, key, default)
	return value if typeof(value) == typeof(default) else default


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	AudioServer.set_bus_mute(0, is_zero_approx(volume))
	var music_bus := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_volume_db(music_bus, linear_to_db(music_volume))
	AudioServer.set_bus_mute(music_bus, is_zero_approx(music_volume))
