class_name ContractCard extends PaperPanel

const SIZE := Vector2(760.0, 560.0)
const PAD := 32.0

var contract: ContractDef
var balance: BalanceDef
var position_text := ""
var locked_id: StringName = &""
var take := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	_place()


func show_contract(def: ContractDef, balance_in: BalanceDef, number: int, total: int, locked: StringName, take_in: int) -> void:
	contract = def
	balance = balance_in
	locked_id = locked
	take = take_in
	position_text = Strings.CARD_SET % [number, total]
	clear_buttons()
	if def != null:
		add_button(&"accept", Strings.BUTTON_ACCEPT, Rect2(SIZE.x - 260.0 - PAD, SIZE.y - 70.0, 260.0, BUTTON_HEIGHT))
	add_button(&"pause", Strings.BUTTON_TITLE if def == null else Strings.BUTTON_MENU,
			Rect2(PAD, SIZE.y - 70.0, 200.0, BUTTON_HEIGHT))
	queue_redraw()


func _place() -> void:
	panel_rect = Rect2((size - SIZE) * 0.5, SIZE)
	queue_redraw()


func _draw() -> void:
	draw_paper()
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	text_at(ledger, Vector2(PAD, 52.0), Strings.CARD_HEADING, 30, UiStyle.INK)
	text_at(figures, Vector2(SIZE.x - PAD - 260.0, 52.0), position_text, 18, UiStyle.INK, 260.0)
	if contract == null:
		text_at(ledger, Vector2(PAD, 130.0), Strings.CARD_LOCKED, 22, UiStyle.RED_INK, SIZE.x - PAD * 2.0)
		text_at(ledger, Vector2(PAD, 176.0), Strings.CARD_LOCKED_NOTE, 18, UiStyle.INK, SIZE.x - PAD * 2.0)
		return
	var y := 104.0
	y += wrapped_at(ledger, Vector2(PAD, y), str(Strings.CLIENT_LINES.get(contract.client_key, "")), 26, UiStyle.INK_BLUE, SIZE.x - PAD * 2.0) + 18.0
	var badge: String = str(Strings.NEW_ITEM_NAMES.get(contract.new_item, ""))
	if not badge.is_empty():
		var width := ledger.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 24.0
		var box := Rect2(panel_rect.position + Vector2(PAD, y - 22.0), Vector2(width, 32.0))
		draw_rect(box, Color(UiStyle.GOLD, 0.25))
		draw_rect(box, UiStyle.GOLD, false, 2.0)
		draw_string(ledger, box.position + Vector2(12.0, 22.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.INK)
		y += 46.0
	for entry in contract.favour:
		text_at(figures, Vector2(PAD, y), Strings.CARD_FAVOUR % [int(entry["face"]), float(entry["paid_line"])], 18, UiStyle.INK, SIZE.x - PAD * 2.0)
		y += 30.0
	for entry in contract.hold:
		text_at(figures, Vector2(PAD, y), Strings.CARD_HOLD % [int(entry["face"]), float(entry["floor"])], 18, UiStyle.RED_INK, SIZE.x - PAD * 2.0)
		y += 30.0
	var inspector := str(Strings.INSPECTOR_NAMES.get(contract.inspector, ""))
	text_at(figures, Vector2(PAD, y), Strings.CARD_INSPECTOR % [inspector, contract.rolls], 18, UiStyle.INK, SIZE.x - PAD * 2.0)
	y += 30.0
	var rate := int(balance.inspectors[contract.inspector]["rate_per_pt"])
	text_at(figures, Vector2(PAD, y), Strings.CARD_RATE % rate, 18, UiStyle.INK, SIZE.x - PAD * 2.0)
	y += 30.0
	y += wrapped_at(figures, Vector2(PAD, y), Strings.CARD_CHECKS % _check_text(), 18, UiStyle.INK, SIZE.x - PAD * 2.0) + 12.0
	var tools: Array[String] = []
	for tool in BenchController.TOOL_ORDER:
		if contract.has_tool(tool):
			tools.append(str(Strings.TOOL_NAMES[tool]))
	text_at(figures, Vector2(PAD, y), Strings.CARD_TOOLS % ", ".join(tools), 18, UiStyle.INK, SIZE.x - PAD * 2.0)
	text_at(bold, Vector2(PAD, SIZE.y - 90.0), "%s $%d" % [Strings.TAKE, take], 18, UiStyle.GOLD)


func _check_text() -> String:
	var parts: Array[String] = []
	for check: StringName in balance.inspectors[contract.inspector]["checks"]:
		var text := str(Strings.CARD_CHECK_NAMES[check])
		match check:
			&"check_caliper":
				text = text % balance.caliper_min_mm
			&"check_float":
				text = text % balance.float_max_mm
			&"check_scale":
				text = text % [balance.scale_g - balance.scale_tol_g, balance.scale_g + balance.scale_tol_g]
		parts.append(text)
	return ", ".join(parts)
