class_name TitleScreen extends PaperPanel

const SIZE := Vector2(520.0, 470.0)
const PAD := 40.0

var saved_line := ""
var has_save := false
var _confirming_new := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	_place()


func configure(save_available: bool, line: String) -> void:
	has_save = save_available
	saved_line = line
	_confirming_new = false
	_place()


# The first press on New game with a save present asks again; returns true when the game should start.
func new_game_pressed() -> bool:
	if has_save and not _confirming_new:
		_confirming_new = true
		var new_button := button(&"new")
		if new_button != null:
			new_button.text = Strings.BUTTON_CONFIRM_NEW
		return false
	return true


func _place() -> void:
	panel_rect = Rect2((size - SIZE) * 0.5, SIZE)
	clear_buttons()
	var y := 150.0
	if has_save:
		add_button(&"continue", Strings.BUTTON_CONTINUE, Rect2(PAD, y, SIZE.x - PAD * 2.0, BUTTON_HEIGHT + 6.0))
		y += 62.0
	add_button(&"new", Strings.BUTTON_NEW_GAME, Rect2(PAD, y, SIZE.x - PAD * 2.0, BUTTON_HEIGHT + 6.0))
	y += 62.0
	add_button(&"settings", Strings.BUTTON_SETTINGS, Rect2(PAD, y, SIZE.x - PAD * 2.0, BUTTON_HEIGHT + 6.0))
	y += 62.0
	if not OS.has_feature("web"):
		add_button(&"quit", Strings.QUIT, Rect2(PAD, y, SIZE.x - PAD * 2.0, BUTTON_HEIGHT + 6.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.FELT_SHADOW)
	draw_paper(false)
	text_at(UiStyle.font_ledger(), Vector2(PAD, 80.0), Strings.GAME_TITLE, 56, UiStyle.INK, SIZE.x - PAD * 2.0)
	text_at(UiStyle.font_ledger(), Vector2(PAD, 118.0), Strings.TITLE_TAGLINE, 18, UiStyle.INK_BLUE, SIZE.x - PAD * 2.0)
	if has_save and not saved_line.is_empty():
		text_at(UiStyle.font_figures(), Vector2(PAD, SIZE.y - 24.0), saved_line, 16, UiStyle.INK, SIZE.x - PAD * 2.0)
