class_name LedgerPanel extends Control

signal undo_pressed
signal reset_pressed
signal xray_pressed
signal practice_pressed
signal submit_pressed

const MARGIN := 24.0
const CHART_TOP := 82.0
const CHART_HEIGHT := 216.0
const LEGEND_Y := 320.0
const RISK_Y := 346.0
const WARNING_Y := 462.0
const GAUGES_Y := 476.0
const BUTTON_ROW_1 := 624.0
const BUTTON_ROW_2 := 672.0
const BUTTON_HEIGHT := 40.0

var observation: BenchObservation
var inspector_name := ""
var reset_pending := false
var result_line := ""
var heading_override := ""
var _locked := false

var _chart := OddsChart.new()
var _gauges := Gauges.new()
var _undo := Button.new()
var _reset := Button.new()
var _xray := Button.new()
var _practice := Button.new()
var _submit := Button.new()


func _ready() -> void:
	add_child(_chart)
	add_child(_gauges)
	var buttons: Array[Button] = [_undo, _reset, _xray, _practice, _submit]
	var labels: Array[String] = [Strings.BUTTON_UNDO, Strings.BUTTON_RESET, Strings.BUTTON_XRAY,
			Strings.BUTTON_PRACTICE, Strings.BUTTON_SUBMIT]
	for i in buttons.size():
		buttons[i].text = labels[i]
		UiStyle.style_button(buttons[i])
		add_child(buttons[i])
	_undo.pressed.connect(func() -> void: undo_pressed.emit())
	_reset.pressed.connect(func() -> void: reset_pressed.emit())
	_xray.pressed.connect(func() -> void: xray_pressed.emit())
	_practice.pressed.connect(func() -> void: practice_pressed.emit())
	_submit.pressed.connect(func() -> void: submit_pressed.emit())
	resized.connect(_layout)
	_layout()


func set_observation(obs: BenchObservation, pending_reset: bool) -> void:
	observation = obs
	reset_pending = pending_reset
	_chart.set_observation(obs)
	_gauges.set_observation(obs)
	_undo.disabled = _locked or not obs.can_undo
	_reset.text = Strings.BUTTON_RESET_CONFIRM if pending_reset else Strings.BUTTON_RESET
	queue_redraw()


func set_locked(locked: bool) -> void:
	_locked = locked
	for button: Button in [_undo, _reset, _xray, _practice, _submit]:
		button.disabled = locked
	if not locked and observation != null:
		_undo.disabled = not observation.can_undo
	mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP


func anchor_point(anchor: String) -> Vector2:
	var parts := anchor.split(":")
	var face := int(parts[1]) if parts.size() > 1 and parts[1].is_valid_int() else 0
	match parts[0]:
		"gauge":
			var row := _gauges.row_rect(StringName(parts[1]))
			return _gauges.position + row.position + Vector2(row.size.x * 0.5, row.size.y * 0.5) if row.size != Vector2.ZERO else Vector2.INF
		"bar", "paid_line", "hold_floor", "band":
			var point := _chart.anchor_point(parts[0], face)
			return _chart.position + point if point != Vector2.INF else Vector2.INF
	return Vector2.INF


func _layout() -> void:
	var inner := size.x - MARGIN * 2.0
	_chart.position = Vector2(8.0, CHART_TOP)
	_chart.size = Vector2(size.x - 16.0, CHART_HEIGHT)
	_gauges.position = Vector2(MARGIN, GAUGES_Y)
	_gauges.size = Vector2(inner, 138.0)
	var third := (inner - 16.0) / 3.0
	_place(_undo, MARGIN, BUTTON_ROW_1, third)
	_place(_reset, MARGIN + third + 8.0, BUTTON_ROW_1, third)
	_place(_xray, MARGIN + (third + 8.0) * 2.0, BUTTON_ROW_1, third)
	var half := (inner - 8.0) / 2.0
	_place(_practice, MARGIN, BUTTON_ROW_2, half)
	_place(_submit, MARGIN + half + 8.0, BUTTON_ROW_2, half)


func _place(button: Button, x: float, y: float, width: float) -> void:
	button.position = Vector2(x, y)
	button.size = Vector2(width, BUTTON_HEIGHT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.PAPER)
	var rule_y := 24.0
	while rule_y < size.y:
		draw_line(Vector2(0, rule_y), Vector2(size.x, rule_y), Color(UiStyle.RULE, 0.5), 1.0)
		rule_y += 32.0
	if observation == null:
		return
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	var heading := Strings.CHART_HEADING
	var subline := "%s, %d rolls" % [inspector_name, observation.rolls]
	if observation.tally_active:
		heading = Strings.PRACTICE_HEADING if heading_override.is_empty() else heading_override
		subline = Strings.ROLL_COUNT % [observation.tally_shown, observation.rolls]
		if observation.tally_done and not observation.tally_out.is_empty():
			var face: int = observation.tally_out[0]
			subline = Strings.OUT_OF_BAND % [face, observation.tally_counts[face - 1],
					observation.band_low_rolls, observation.band_high_rolls]
	draw_string(ledger, Vector2(MARGIN, 40.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiStyle.INK)
	draw_string(figures, Vector2(MARGIN, 68.0), subline, HORIZONTAL_ALIGNMENT_LEFT, size.x - MARGIN * 2.0, 18,
			UiStyle.RED_INK if (observation.tally_done and not observation.tally_out.is_empty()) else UiStyle.INK)
	_draw_legend(figures)
	_draw_risk(ledger, bold, figures)
	var line := result_line if not result_line.is_empty() else observation.warning
	if not line.is_empty():
		draw_string(ledger, Vector2(MARGIN, WARNING_Y), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - MARGIN * 2.0, 16,
				UiStyle.INK if not result_line.is_empty() else UiStyle.RED_INK)


func _draw_legend(figures: Font) -> void:
	var x := MARGIN
	var y := LEGEND_Y
	var gap := 8.0
	draw_rect(Rect2(x, y - 12.0, 20.0, 14.0), UiStyle.BAND)
	draw_rect(Rect2(x, y - 12.0, 20.0, 14.0), UiStyle.RULE, false, 1.0)
	x = _legend_text(figures, x + 24.0, y, Strings.BAND_LABEL) + gap
	draw_line(Vector2(x, y - 5.0), Vector2(x + 7.0, y - 5.0), UiStyle.INK, 1.0)
	draw_line(Vector2(x + 11.0, y - 5.0), Vector2(x + 18.0, y - 5.0), UiStyle.INK, 1.0)
	x = _legend_text(figures, x + 22.0, y, Strings.FAIR_LABEL) + gap
	if not observation.favoured.is_empty():
		draw_line(Vector2(x, y - 5.0), Vector2(x + 16.0, y - 5.0), UiStyle.GOLD, 4.0)
		x = _legend_text(figures, x + 21.0, y, Strings.PAID_LINE_LABEL) + gap
	if not observation.hold.is_empty():
		draw_line(Vector2(x, y - 5.0), Vector2(x + 16.0, y - 5.0), UiStyle.RED_INK, 4.0)
		_legend_text(figures, x + 21.0, y, Strings.FLOOR_LABEL)


# Draws one legend entry and returns the x where it ends.
func _legend_text(font: Font, x: float, y: float, text: String) -> float:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiStyle.INK)
	return x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x


func _draw_risk(ledger: Font, bold: Font, figures: Font) -> void:
	var risk_colour := UiStyle.INK
	if observation.risk_level == BenchObservation.RISK_AMBER:
		risk_colour = UiStyle.AMBER.darkened(0.2)
	elif observation.risk_level == BenchObservation.RISK_RED:
		risk_colour = UiStyle.RED_INK
	draw_string(ledger, Vector2(MARGIN, RISK_Y + 14.0), Strings.CATCH_RISK, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.INK)
	draw_string(bold, Vector2(MARGIN, RISK_Y + 58.0), observation.risk_text, HORIZONTAL_ALIGNMENT_LEFT, 200.0, 40, risk_colour)
	var right := size.x * 0.5 + 8.0
	draw_string(ledger, Vector2(right, RISK_Y + 14.0), Strings.PAYOUT_LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.INK)
	draw_string(bold, Vector2(right, RISK_Y + 58.0), "$%d" % observation.payout, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiStyle.GOLD)
	var edge_text := "%+.1f pts" % observation.edge_pts
	draw_string(figures, Vector2(right + 130.0, RISK_Y + 58.0), edge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.INK)
	draw_string(figures, Vector2(MARGIN, RISK_Y + 86.0), "%s $%d" % [Strings.TAKE, observation.take], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.INK)
