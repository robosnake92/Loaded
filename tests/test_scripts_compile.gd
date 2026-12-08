extends TestCase

const ROOTS: Array[String] = ["res://scripts", "res://data", "res://tests"]


func test_every_script_compiles() -> void:
	var paths: Array[String] = []
	for root in ROOTS:
		_collect(root, paths)
	check(paths.size() > 0, "no scripts found")
	for path in paths:
		var script := load(path) as GDScript
		check(script != null, "%s failed to load" % path)
		if script != null:
			check(script.can_instantiate(), "%s does not compile" % path)


func _collect(dir: String, out: Array[String]) -> void:
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(sub), out)
