extends Node

const DEFAULT_FRAMES := 30

var _frames := 0
var _target_frames := DEFAULT_FRAMES
var _out_path := ""


func _ready() -> void:
	var args := CliArgs.parse()
	if not args.has("capture"):
		set_process(false)
		return
	_out_path = str(args["capture"])
	if _out_path == "true":
		_out_path = ".orch/shots/capture.png"
	_target_frames = int(args.get("frames", DEFAULT_FRAMES))
	var screen := str(args.get("screen", "bench"))
	if screen != "bench":
		push_warning("unknown screen '%s'; only 'bench' exists" % screen)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < _target_frames:
		return
	set_process(false)
	var dir := _out_path.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var err := get_viewport().get_texture().get_image().save_png(_out_path)
	print("capture %s (%d)" % [_out_path, err])
	get_tree().quit(0 if err == OK else 1)
