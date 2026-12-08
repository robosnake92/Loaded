class_name PauseMenu extends PaperPanel

const SIZE := Vector2(420.0, 380.0)
const PAD := 32.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	_place()


func _place() -> void:
	panel_rect = Rect2((size - SIZE) * 0.5, SIZE)
	clear_buttons()
	var ids: Array[StringName] = [&"resume", &"restart", &"settings", &"title"]
	var labels: Array[String] = [Strings.BUTTON_RESUME, Strings.BUTTON_RESTART_CONTRACT, Strings.BUTTON_SETTINGS, Strings.BUTTON_TITLE]
	for i in ids.size():
		add_button(ids[i], labels[i], Rect2(PAD, 84.0 + float(i) * 62.0, SIZE.x - PAD * 2.0, BUTTON_HEIGHT + 6.0))
	queue_redraw()


func _draw() -> void:
	draw_paper()
	text_at(UiStyle.font_ledger(), Vector2(PAD, 52.0), Strings.PAUSE_HEADING, 30, UiStyle.INK)
