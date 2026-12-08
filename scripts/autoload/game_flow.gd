extends Node

var host: FlowHost


func _ready() -> void:
	host = FlowHost.create(CliArgs.parse(), DisplayServer.get_name() == "headless")
	host.apply_display_settings(get_window())


func _process(_delta: float) -> void:
	if host != null and host.flow.quit_requested:
		host.flow.quit_requested = false
		host.save()
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null:
			sfx.quit_gracefully()
		else:
			get_tree().quit()
