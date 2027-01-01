extends TestSuite
## Блок 6: настройки, расположение кнопок, вырез экрана, вибрация, сборка.


func test_settings_survive_restart() -> void:
	var settings := _fresh_settings()
	settings.button_scale = 1.25
	settings.button_opacity = 0.4
	settings.volume = 0.3
	settings.vibration = false
	settings.shift_button(&"jump", Vector2(-30, -12))
	settings.save()
	GameSettings._current = null
	var loaded := GameSettings.get_current()
	_check(is_equal_approx(loaded.button_scale, 1.25) and is_equal_approx(loaded.button_opacity, 0.4), "размер или заметность")
	_check(is_equal_approx(loaded.volume, 0.3) and not loaded.vibration, "громкость или вибрация")
	_check(loaded.button_shifts.get(&"jump") == Vector2(-30, -12), "место кнопки")
	_fresh_settings()


func test_broken_settings_give_defaults() -> void:
	var file := FileAccess.open(GameSettings.path, FileAccess.WRITE)
	file.store_string("[touch]\nscale=\"огромный\"\nopacity=99.0\n[buttons]\njump=5\n")
	file.close()
	GameSettings._current = null
	var settings := GameSettings.get_current()
	_check(is_equal_approx(settings.button_scale, 1.0), "принят текст вместо числа")
	_check(settings.button_opacity <= 1.0, "значение не ограничено")
	_check(settings.button_shifts.get(&"jump") == Vector2.ZERO, "принято число вместо точки")
	_fresh_settings()


func test_new_game_keeps_settings() -> void:
	_fresh_settings().save()
	SaveStorage.delete(get_test_save())
	_check(FileAccess.file_exists(GameSettings.path), "новая игра стёрла настройки")


## Кнопки не пересекаются и помещаются на экранах 16:9 и 20:9 при любом размере.
func test_buttons_fit_every_screen() -> void:
	var settings := _fresh_settings()
	for screen: Vector2 in [Vector2(640, 360), Vector2(800, 360), Vector2(480, 360)]:
		for scale: float in [0.7, 1.0, 1.4]:
			settings.button_scale = scale
			var touch := _make_touch(screen)
			for a in TouchControls.BUTTONS:
				var center := touch.get_button_center(a)
				var radius := touch.get_button_radius(a)
				_check(Rect2(Vector2.ZERO, screen).grow(0.5 - radius).has_point(center), "%s за краем %s" % [a, screen])
				for b in TouchControls.BUTTONS:
					_check(a == b or center.distance_to(touch.get_button_center(b)) >= radius + touch.get_button_radius(b) - 0.5,
						"%s и %s пересеклись, размер %.1f" % [a, b, scale])
			touch.free()
	_fresh_settings()


func test_button_can_be_dragged() -> void:
	var settings := _fresh_settings()
	var editor := _make_touch(Vector2(800, 360))
	editor.editing = true
	var before := editor.get_button_center(&"jump")
	editor._edit(_touch(0, before, true))
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(-500, -100)
	editor._edit(drag)
	_check(editor.get_button_center(&"jump").distance_to(before + drag.relative) < 1.0, "кнопка не сдвинулась за пальцем")
	_check(not Input.is_action_pressed(&"jump"), "расстановка нажимает кнопку")
	drag.relative = Vector2(5000, 5000)
	editor._edit(drag)
	_check(Rect2(0, 0, 800, 360).has_point(editor.get_button_center(&"jump")), "кнопка ушла за экран")
	drag.relative = Vector2(-600, -40)
	editor._edit(drag)
	var moved := editor.get_button_center(&"jump")
	_check(moved.x < 400, "проверка: кнопка должна быть слева")
	editor.free()

	# Перенесённая на левую половину кнопка остаётся кнопкой, а не джойстиком.
	var touch := _make_touch(Vector2(800, 360))
	touch._input(_touch(0, moved, true))
	_check(Input.is_action_pressed(&"jump"), "кнопка слева не нажимается")
	touch.release_all()
	touch.free()
	settings.reset_buttons()
	_check(settings.button_shifts.is_empty(), "кнопки не вернулись")


func test_sensitivity_changes_stick() -> void:
	var settings := _fresh_settings()
	for sensitivity: float in [0.0, 1.0]:
		settings.stick_sensitivity = sensitivity
		var touch := _make_touch(Vector2(800, 360))
		touch._input(_touch(0, Vector2(150, 250), true))
		var drag := InputEventScreenDrag.new()
		drag.position = Vector2(165, 250)
		touch._input(drag)
		_check(Input.is_action_pressed(&"move_right") == (sensitivity == 1.0), "чувствительность %.0f" % sensitivity)
		touch.release_all()
		touch.free()
	_fresh_settings()


func test_notch_margins() -> void:
	# Телефон 2400×1080 с вырезом 90 px слева; ширина игры 800.
	var margins := SafeArea.convert_margins(Rect2i(90, 0, 2310, 1080), Vector2(2400, 1080), 800.0)
	_check(margins.is_equal_approx(Vector2(30, 0)), "вырез слева: %s" % margins)
	margins = SafeArea.convert_margins(Rect2i(0, 0, 2310, 1080), Vector2(2400, 1080), 800.0)
	_check(margins.is_equal_approx(Vector2(0, 30)), "вырез справа: %s" % margins)
	_check(SafeArea.convert_margins(Rect2i(), Vector2(2400, 1080), 800.0) == Vector2.ZERO, "нет данных о вырезе")


func test_vibration_rules() -> void:
	await _setup_stage()
	var hit := HitInfo.new()
	hit.attack = load("res://resources/attacks/katana/light_1.tres")
	hit.attacker = _player
	_check(Haptics.get_duration(hit, HitInfo.Result.HIT) == 0, "лёгкий удар вибрирует")
	hit.attack = load("res://resources/attacks/katana/heavy.tres")
	_check(Haptics.get_duration(hit, HitInfo.Result.HIT) > 0, "тяжёлый удар молчит")
	hit.attacker = _stage
	_check(Haptics.get_duration(hit, HitInfo.Result.HIT) > Haptics.get_duration(hit, HitInfo.Result.BLOCKED), "рана слабее блока")


func test_volume_reaches_audio() -> void:
	var settings := _fresh_settings()
	settings.volume = 0.0
	_check(AudioServer.is_bus_mute(0), "ноль громкости не выключает звук")
	settings.volume = 0.5
	_check(not AudioServer.is_bus_mute(0) and AudioServer.get_bus_volume_db(0) < -5.0, "громкость не применилась")
	_fresh_settings()


## «Назад» закрывает по одному экрану: расстановка -> настройки -> карта -> игра.
func test_back_steps_through_screens() -> void:
	await _setup_game()
	var map := _stage.find_child("MapScreen", true, false) as MapScreen
	var settings := map.get_node("SettingsScreen") as SettingsScreen
	map.open()
	(map.get_node("Buttons/Settings") as Button).pressed.emit()
	(settings.get_node("Panel/List/Buttons/Layout") as Button).pressed.emit()
	var editor := settings.get_node("Editor") as Control
	_check(settings.visible and editor.visible, "расстановка не открылась")
	await _back()
	_check(settings.visible and not editor.visible and map.visible, "шаг 1")
	await _back()
	_check(not settings.visible and map.visible and get_tree().paused, "шаг 2")
	await _back()
	_check(not map.visible and not get_tree().paused, "шаг 3")


func test_minimizing_pauses_and_saves() -> void:
	var manager := await _setup_game()
	manager.state.add_shards(9)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	_check(get_tree().paused, "свёрнутая игра не на паузе")
	_check(int(SaveStorage.read(get_test_save()).get("shards", 0)) == 9, "прогресс не сохранён при сворачивании")
	(_stage.find_child("MapScreen", true, false) as MapScreen).close()


func test_android_preset() -> void:
	var preset := ConfigFile.new()
	_check(preset.load("res://export_presets.cfg") == OK, "нет настроек экспорта")
	_check(preset.get_value("preset.0", "platform") == "Android", "первый экспорт не Android")
	_check(preset.get_value("preset.0.options", "permissions/vibrate") == true, "нет разрешения на вибрацию")
	# Без этих разрешений Android не даст ни найти, ни услышать второго игрока.
	for permission in ["internet", "access_network_state", "access_wifi_state", "change_wifi_multicast_state"]:
		_check(preset.get_value("preset.0.options", "permissions/" + permission, false), "игре по сети нужно разрешение " + permission)
	for key: String in ["keystore/release_password", "keystore/debug_password"]:
		_check(str(preset.get_value("preset.0.options", key, "")).is_empty(), "пароль попал в репозиторий")


# --- Помощники --------------------------------------------------------------

func _fresh_settings() -> GameSettings:
	if FileAccess.file_exists(GameSettings.path):
		DirAccess.remove_absolute(GameSettings.path)
	GameSettings._current = null
	return GameSettings.get_current()


func _make_touch(screen: Vector2) -> TouchControls:
	var touch := TouchControls.new()
	add_child(touch)
	touch.size = screen
	touch.has_journal = true
	return touch


func _back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 3:
		await get_tree().process_frame


## Лицензии движка и шрифта обязаны быть в игре.
func test_about_screen_shows_licenses() -> void:
	_stage = Node2D.new()
	add_child(_stage)
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate() as TitleScreen
	_stage.add_child(title)
	(title.get_node("Menu/About") as Button).pressed.emit()
	var about := title.get_node("AboutScreen") as AboutScreen
	_check(about.visible, "«Об игре» не открылось")
	_check("Godot Engine contributors" in about._text.text, "нет лицензии Godot")
	_check("SIL OPEN FONT LICENSE" in about._text.text.to_upper(), "нет лицензии шрифта")
	_check("FreeType" in about._text.text, "нет лицензий частей движка")
	about.hide()


## Оба способа сборки обязаны отличаться только форматом файла.
func test_export_presets_agree() -> void:
	var file := ConfigFile.new()
	_check(file.load("res://export_presets.cfg") == OK, "нет настроек сборки")
	for key in file.get_section_keys("preset.0.options"):
		if not key.begins_with("gradle_build/"):
			_check(file.get_value("preset.0.options", key) == file.get_value("preset.1.options", key, null), "расходится %s" % key)
	for preset: String in ["preset.1", "preset.2", "preset.3"]:
		for key: String in ["include_filter", "exclude_filter", "export_filter"]:
			_check(file.get_value("preset.0", key) == file.get_value(preset, key), "%s: расходится %s" % [preset, key])
