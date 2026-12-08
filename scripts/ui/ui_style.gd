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
