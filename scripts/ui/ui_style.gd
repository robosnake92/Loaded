class_name UiStyle extends RefCounted

const FELT := Color("1f5a3a")
const FELT_SHADOW := Color("16432b")
const PAPER := Color("efe6cf")
const RULE := Color("c9b991")
const INK := Color("2a2a2a")
const INK_BLUE := Color("2c4a7a")
const RED_INK := Color("b03a2e")
const GOLD := Color("b8902f")
const AMBER := Color("e0a030")
const DIE_IVORY := Color("f4efe4")
const PIP_BLACK := Color("1b1b1b")
const LEAD := Color("8a8f96")
const TUNGSTEN := Color("5d6f86")
const HOLLOW := Color("3b3b3b")
const BAND := Color(0.478, 0.478, 0.478, 0.25)
const PASS_TEXT := Color("4f7a46")
const BUTTON_FACE := Color("e4d8b8")
const BUTTON_HOVER := Color("efe0b0")
const BUTTON_DOWN := Color("d1c08c")
const TRAY_FACE := Color(0.08, 0.2, 0.13, 0.86)

const FONT_LEDGER_PATH := "res://assets/fonts/LibreBaskerville[wght].ttf"
const FONT_FIGURES_PATH := "res://assets/fonts/CourierPrime-Regular.ttf"
const FONT_FIGURES_BOLD_PATH := "res://assets/fonts/CourierPrime-Bold.ttf"

static var _ledger: Font
static var _figures: Font
static var _figures_bold: Font


static func font_ledger() -> Font:
	if _ledger == null:
		_ledger = load(FONT_LEDGER_PATH) as Font
	return _ledger


static func font_figures() -> Font:
	if _figures == null:
		_figures = load(FONT_FIGURES_PATH) as Font
	return _figures


static func font_figures_bold() -> Font:
	if _figures_bold == null:
		_figures_bold = load(FONT_FIGURES_BOLD_PATH) as Font
	return _figures_bold


# Greedy word wrap into lines no wider than `width`.
static func wrap(font: Font, text: String, font_size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		var candidate := word if line.is_empty() else line + " " + word
		if not line.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
			lines.append(line)
			line = word
		else:
			line = candidate
	lines.append(line)
	return lines


static func style_button(button: Button, size_px: int = 16) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", font_ledger())
	button.add_theme_font_size_override("font_size", size_px)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color(INK, 0.4))
	button.add_theme_stylebox_override("normal", _box(BUTTON_FACE))
	button.add_theme_stylebox_override("hover", _box(BUTTON_HOVER))
	button.add_theme_stylebox_override("pressed", _box(BUTTON_DOWN))
	button.add_theme_stylebox_override("disabled", _box(Color(BUTTON_FACE, 0.5)))


static func _box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = INK
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	return box
