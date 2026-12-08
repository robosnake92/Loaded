class_name EndingPanel extends PaperPanel

const SIZE := Vector2(640.0, 640.0)
const PAD := 32.0
const ROW_H := 28.0

var _titles: Array[String] = []
var _edges: Array[float] = []
var _payouts: Array[int] = []
var _take := 0
var _caught := 0
var _clock_s := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	resized.connect(_place)
	_place()


func _place() -> void:
	panel_rect = Rect2((size - SIZE) * 0.5, SIZE)
	queue_redraw()


func show_ledger(campaign: Campaign) -> void:
	clear_buttons()
	_titles.clear()
	_edges.clear()
	_payouts.clear()
	for id in campaign.order:
		_titles.append(str(Strings.CONTRACT_TITLES.get(str(id), str(id))))
		_edges.append(float(campaign.edges.get(id, 0.0)))
		_payouts.append(int(campaign.payouts.get(id, 0)))
	_take = campaign.take
	_caught = campaign.caught_total
	_clock_s = campaign.clock_s
	_place()
	add_button(&"continue", Strings.BUTTON_TITLE, Rect2(PAD, SIZE.y - 66.0, SIZE.x - PAD * 2.0, BUTTON_HEIGHT))
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func hide_panel() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not visible:
		return
	draw_paper(true)
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	var right := SIZE.x - PAD
	text_at(ledger, Vector2(PAD, 48.0), Strings.ENDING_HEADING, 28, UiStyle.INK_BLUE, SIZE.x - PAD * 2.0)
	var y := 84.0
	text_at(figures, Vector2(PAD, y), Strings.ENDING_COLUMN_CONTRACT, 15, UiStyle.INK)
	draw_string(figures, panel_rect.position + Vector2(right - 150.0, y), Strings.ENDING_COLUMN_EDGE, HORIZONTAL_ALIGNMENT_RIGHT, 100.0, 15, UiStyle.INK)
	draw_string(figures, panel_rect.position + Vector2(right - 70.0, y), Strings.ENDING_COLUMN_PAID, HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 15, UiStyle.INK)
	y += 10.0
	draw_line(panel_rect.position + Vector2(PAD, y), panel_rect.position + Vector2(right, y), UiStyle.INK, 2.0)
	y += ROW_H - 4.0
	for i in _titles.size():
		text_at(figures, Vector2(PAD, y), "%2d  %s" % [i + 1, _titles[i]], 18, UiStyle.INK)
		draw_string(figures, panel_rect.position + Vector2(right - 150.0, y), "+%.1f pts" % _edges[i], HORIZONTAL_ALIGNMENT_RIGHT, 100.0, 18, UiStyle.INK)
		draw_string(bold, panel_rect.position + Vector2(right - 70.0, y), "$%d" % _payouts[i], HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 18, UiStyle.INK_BLUE)
		y += ROW_H
	y += 2.0
	draw_line(panel_rect.position + Vector2(PAD, y - 18.0), panel_rect.position + Vector2(right, y - 18.0), UiStyle.INK, 2.0)
	text_at(bold, Vector2(PAD, y + 8.0), Strings.ENDING_TOTAL, 22, UiStyle.INK)
	draw_string(bold, panel_rect.position + Vector2(right - 120.0, y + 8.0), "$%d" % _take, HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 26, UiStyle.GOLD)
	text_at(figures, Vector2(PAD, y + 38.0), Strings.ENDING_CAUGHT % [_caught, _minutes_text()], 16, UiStyle.INK)


func _minutes_text() -> String:
	var total := int(_clock_s)
	return "%d:%02d" % [total / 60, total % 60]
