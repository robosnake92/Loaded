extends Control

var host: FlowHost

var _flow: FlowMachine
var _title: TitleScreen
var _settings: SettingsMenu


func _ready() -> void:
	if host == null:
		var autoload := get_node_or_null("/root/GameFlow")
		host = autoload.host if autoload != null else FlowHost.create(CliArgs.parse(), true)
	_flow = host.flow
	_title = TitleScreen.new()
	add_child(_title)
	_title.configure(_flow.has_save, host.saved_line())
	_title.pressed.connect(_on_title_button)
	_settings = SettingsMenu.new()
	_settings.bind(_flow.settings)
	add_child(_settings)
	_settings.pressed.connect(_on_settings_button)
	_sync()


func _process(delta: float) -> void:
	host.advance(delta)
	if not host.wants_title() and get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/bench.tscn")
		return
	_sync()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or (event as InputEventKey).echo or not event.is_pressed():
		return
	for action: StringName in [&"confirm", &"pause"]:
		if event.is_action(action):
			_flow.handle_action(action, true)
			get_viewport().set_input_as_handled()
			return


func _sync() -> void:
	_title.visible = _flow.state == FlowMachine.State.TITLE
	_settings.visible = _flow.state == FlowMachine.State.SETTINGS


func _on_title_button(id: StringName) -> void:
	match id:
		&"continue":
			_flow.continue_saved()
		&"new":
			if _title.new_game_pressed():
				_flow.start_new()
		&"settings":
			_flow.open_settings()
		&"quit":
			_flow.request_quit()


func _on_settings_button(id: StringName) -> void:
	if id == &"back":
		_flow.close_settings()
		return
	_settings.apply_button(id)
	host.apply_display_settings(get_window())
	_flow.save_pending = true
