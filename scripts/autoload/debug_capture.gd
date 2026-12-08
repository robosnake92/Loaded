extends Node

const DEFAULT_FRAMES := 30

var _frames := 0
var _target_frames := DEFAULT_FRAMES
var _out_path := ""
var _every_s := 0.0
var _until_s := 0.0
var _started_ms := 0
var _shots := 0


func _ready() -> void:
	var args := CliArgs.parse()
	if not args.has("capture"):
		set_process(false)
		return
	_out_path = str(args["capture"])
	if _out_path == "true":
		_out_path = ".orch/shots/capture.png"
	_target_frames = int(args.get("frames", DEFAULT_FRAMES))
	_every_s = float(str(args.get("every", "0")))
	_until_s = float(str(args.get("until", "0")))
	_started_ms = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if _every_s > 0.0:
		_process_series()
		return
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


# `--every <s> --until <s>`: numbered captures at real-time intervals, for watching a bot play.
func _process_series() -> void:
	var elapsed := float(Time.get_ticks_msec() - _started_ms) / 1000.0
	if elapsed < _every_s * float(_shots + 1):
		return
	_shots += 1
	var base := _out_path.trim_suffix(".png")
	var path := "%s_%03d.png" % [base, int(round(elapsed))]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("capture %s (%d)" % [path, err])
	if elapsed >= _until_s:
		set_process(false)
		get_tree().quit(0)
