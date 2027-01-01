class_name ErrorCatcher
extends Logger
## Слушает ошибки движка во время тестов. Без него тест проходил бы, даже если
## скрипт игры сломался на полпути: Godot пишет ошибку в журнал и идёт дальше.

var _errors: PackedStringArray = []
var _mutex := Mutex.new() # ошибка может прийти из другого потока


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var place := "%s:%d %s" % [file, line, function]
	if not backtraces.is_empty() and backtraces[0].get_frame_count() > 0:
		place = "%s:%d" % [backtraces[0].get_frame_file(0), backtraces[0].get_frame_line(0)]
	_mutex.lock()
	_errors.append("%s (%s)" % [rationale if not rationale.is_empty() else code, place])
	_mutex.unlock()


## Забрать накопленное.
func take() -> PackedStringArray:
	_mutex.lock()
	var result := _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return result
