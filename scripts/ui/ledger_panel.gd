class_name LedgerPanel extends Control

const BAR_COUNT := 6
const CHART_TOP := 130.0
const CHART_HEIGHT := 260.0
const MAX_PERCENT := 30.0

var percents: PackedFloat64Array = PackedFloat64Array([16.7, 16.7, 16.7, 16.7, 16.7, 16.7])
var band_low := 9.0
var band_high := 25.0
var favoured: Array[int] = [5]
var paid_lines: Dictionary = {5: 18.0}


func _draw() -> void:
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.PAPER)
	var rule_y := 24.0
	while rule_y < size.y:
		draw_line(Vector2(0, rule_y), Vector2(size.x, rule_y), UiStyle.RULE, 1.0)
		rule_y += 32.0
	draw_string(ledger, Vector2(24, 52), Strings.CHART_HEADING, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiStyle.INK)

	var left := 40.0
	var width := size.x - 80.0
	var slot := width / BAR_COUNT
	var base_y := CHART_TOP + CHART_HEIGHT
	var scale_y := CHART_HEIGHT / MAX_PERCENT

	var band_top := base_y - band_high * scale_y
	var band_bottom := base_y - band_low * scale_y
	draw_rect(Rect2(left, maxf(band_top, CHART_TOP), width, band_bottom - maxf(band_top, CHART_TOP)), UiStyle.BAND)
	draw_line(Vector2(left, base_y), Vector2(left + width, base_y), UiStyle.INK, 2.0)

	var fair_y := base_y - (100.0 / 6.0) * scale_y
	var x := left
	while x < left + width:
		draw_line(Vector2(x, fair_y), Vector2(minf(x + 8.0, left + width), fair_y), UiStyle.INK, 1.0)
		x += 14.0

	for i in BAR_COUNT:
		var face := i + 1
		var bar_h := percents[i] * scale_y
		var bar_rect := Rect2(left + slot * i + slot * 0.15, base_y - bar_h, slot * 0.7, bar_h)
		var is_favoured := favoured.has(face)
		draw_rect(bar_rect, UiStyle.INK_BLUE if is_favoured else Color("5a5a5a"))
		if paid_lines.has(face):
			var tick_y := base_y - float(paid_lines[face]) * scale_y
			draw_line(Vector2(bar_rect.position.x - 4.0, tick_y), Vector2(bar_rect.end.x + 4.0, tick_y), UiStyle.GOLD, 4.0)
		draw_string(bold, Vector2(bar_rect.position.x - 6.0, bar_rect.position.y - 8.0), "%.1f%%" % percents[i],
				HORIZONTAL_ALIGNMENT_CENTER, bar_rect.size.x + 12.0, 16, UiStyle.INK)
		draw_string(bold, Vector2(bar_rect.position.x, base_y + 26.0), str(face), HORIZONTAL_ALIGNMENT_CENTER,
				bar_rect.size.x, 18, UiStyle.INK)

	draw_string(figures, Vector2(left, base_y + 58.0), Strings.BAND_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.INK)
	draw_rect(Rect2(left + 190.0, base_y + 44.0, 28.0, 14.0), UiStyle.BAND)
	draw_line(Vector2(left + 250.0, base_y + 51.0), Vector2(left + 278.0, base_y + 51.0), UiStyle.INK, 1.0)
	draw_string(figures, Vector2(left + 286.0, base_y + 58.0), Strings.FAIR_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.INK)
	draw_string(ledger, Vector2(24, base_y + 110.0), Strings.CATCH_RISK, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.INK)
	draw_string(bold, Vector2(24, base_y + 156.0), "1.2%", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiStyle.INK)
	draw_string(ledger, Vector2(size.x * 0.5, base_y + 110.0), Strings.PAYOUT_LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.INK)
	draw_string(bold, Vector2(size.x * 0.5, base_y + 156.0), "$0", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiStyle.GOLD)
