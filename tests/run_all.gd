extends SceneTree

const TEST_DIR := "res://tests/"


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args := CliArgs.parse()
	var only := str(args.get("only", ""))
	var include_slow := args.has("slow")
	var collector := ErrorCollector.new()
	OS.add_logger(collector)

	var files: Array[String] = []
	for file in DirAccess.get_files_at(TEST_DIR):
		if not file.begins_with("test_") or not file.ends_with(".gd"):
			continue
		if file.begins_with("test_slow_") and not include_slow:
			continue
		if not only.is_empty() and not file.contains(only):
			continue
		files.append(file)
	files.sort()

	var total_checks := 0
	var failed := 0
	for file in files:
		var script := load(TEST_DIR + file) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL %s: script did not load" % file)
			failed += 1
			continue
		var instance: TestCase = script.new()
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			instance.failures = PackedStringArray()
			collector.clear()
			instance.call(name)
			var problems := instance.failures.duplicate()
			for message in collector.messages:
				problems.append("engine error: " + message)
			if problems.is_empty():
				print("ok   %s::%s" % [file, name])
			else:
				failed += 1
				print("FAIL %s::%s" % [file, name])
				for problem in problems:
					print("       " + problem)
			total_checks += instance.checks
			instance.checks = 0
	OS.remove_logger(collector)
	print("%d test files, %d checks, %d failing tests" % [files.size(), total_checks, failed])
	quit(1 if failed > 0 else 0)
