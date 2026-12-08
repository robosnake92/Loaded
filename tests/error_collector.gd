class_name ErrorCollector extends Logger

var messages: PackedStringArray = PackedStringArray()
var _mutex := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	_mutex.lock()
	var text := rationale if not rationale.is_empty() else code
	messages.append("%s (%s:%d in %s)" % [text, file, line, function])
	_mutex.unlock()


func clear() -> void:
	_mutex.lock()
	messages.clear()
	_mutex.unlock()
