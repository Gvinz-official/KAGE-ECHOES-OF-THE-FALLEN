extends Node
## Автотесты. Запуск:
##   godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn
## Код выхода 0 — всё прошло.

const SUITES: Array[GDScript] = [
	preload("res://tests/test_foundation.gd"),
	preload("res://tests/test_combat.gd"),
	preload("res://tests/test_echo.gd"),
]


func _ready() -> void:
	var failures := 0
	for script in SUITES:
		var suite := script.new() as TestSuite
		add_child(suite)
		failures += await suite.run_all()
		suite.free()
	print("Ошибок: %d" % failures)
	get_tree().quit(1 if failures > 0 else 0)
