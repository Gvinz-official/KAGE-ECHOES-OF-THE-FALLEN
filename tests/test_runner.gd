extends Node
## Автотесты. Запуск:
##   godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn
## Один набор:  ... res://tests/test_runner.tscn -- world
## Один тест:   ... res://tests/test_runner.tscn -- coop:test_seals_must_break_together
## Код выхода 0 — всё прошло.

const SUITES: Dictionary[String, GDScript] = {
	"foundation": preload("res://tests/test_foundation.gd"),
	"combat": preload("res://tests/test_combat.gd"),
	"echo": preload("res://tests/test_echo.gd"),
	"world": preload("res://tests/test_world.gd"),
	"slice": preload("res://tests/test_slice.gd"),
	"mobile": preload("res://tests/test_mobile.gd"),
	"look": preload("res://tests/test_look.gd"),
	"forest": preload("res://tests/test_forest.gd"),
	"city": preload("res://tests/test_city.gd"),
	"mines": preload("res://tests/test_mines.gd"),
	"mountain": preload("res://tests/test_mountain.gd"),
	"empire": preload("res://tests/test_empire.gd"),
	"finale": preload("res://tests/test_finale.gd"),
	"story": preload("res://tests/test_story.gd"),
	"weapons": preload("res://tests/test_weapons.gd"),
	"relics": preload("res://tests/test_relics.gd"),
	"guide": preload("res://tests/test_guide.gd"),
	"spam": preload("res://tests/test_spam.gd"),
	"versus": preload("res://tests/test_versus.gd"),
	"net": preload("res://tests/test_net.gd"),
	"coop": preload("res://tests/test_coop.gd"),
	"quests": preload("res://tests/test_quests.gd"),
	"fields": preload("res://tests/test_fields.gd"),
	"harbor": preload("res://tests/test_harbor.gd"),
	"ink": preload("res://tests/test_ink.gd"),
	"asagiri": preload("res://tests/test_asagiri.gd"),
	"hills": preload("res://tests/test_hills.gd"),
	"paper": preload("res://tests/test_paper.gd"),
	"well": preload("res://tests/test_well.gd"),
	"dawn": preload("res://tests/test_dawn.gd"),
	"language": preload("res://tests/test_language.gd"),
}


func _ready() -> void:
	GameSettings.default_language = "ru" # тесты сверяют русские тексты
	TranslationServer.set_locale("ru")
	GameSettings.path = "user://test_settings_%d.cfg" % OS.get_process_id()
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		names = PackedStringArray(SUITES.keys())
	var failures := 0
	var errors := ErrorCatcher.new()
	OS.add_logger(errors)
	for full_name in names:
		var suite_name := full_name.get_slice(":", 0)
		if not SUITES.has(suite_name):
			print("Нет набора тестов: %s" % suite_name)
			failures += 1
			continue
		var suite := SUITES[suite_name].new() as TestSuite
		suite.only = full_name.trim_prefix(suite_name).trim_prefix(":")
		suite.errors = errors
		add_child(suite)
		failures += await suite.run_all()
		suite.free()
	OS.remove_logger(errors)
	SaveStorage.delete(TestSuite.get_test_save())
	if FileAccess.file_exists(GameSettings.path):
		DirAccess.remove_absolute(GameSettings.path)
	print("Ошибок: %d" % failures)
	get_tree().quit(1 if failures > 0 else 0)
