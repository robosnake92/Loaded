class_name VerdictPanel extends PaperPanel

const SIZE := Vector2(560.0, 270.0)
const PAD := 28.0
const BENCH_SHARE := 0.6
const STAMP_IN_S := 0.35

var kind: StringName = &""
var lines: Array[String] = []
var stamp_age_s := 0.0
var restart_mode := false
var heading := ""
var restart_forfeited := 0
var continue_text := ""
var payout := 0
var count_up := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)
	_place()


func _place() -> void:
	var bench_width := size.x * BENCH_SHARE
	panel_rect = Rect2(Vector2((bench_width - SIZE.x) * 0.5, size.y - SIZE.y - 24.0), SIZE)
	queue_redraw()


func show_verdict(result: Verdict.Result, text_lines: Array[String], button_text: String, forfeited: int) -> void:
	_reset_buttons()
	restart_mode = false
	kind = result.kind
	lines = text_lines
	payout = result.payout
	stamp_age_s = 0.0
	count_up = 0.0
	restart_forfeited = forfeited
	continue_text = button_text
	var continue_button := add_button(&"continue", button_text, Rect2(PAD, SIZE.y - 66.0, SIZE.x - PAD * 2.0, BUTTON_HEIGHT))
	continue_button.disabled = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func show_restart(forfeited: int) -> void:
	_show_notice(Strings.RESTART_HEADING, [Strings.RESTART_BODY,
			Strings.FORFEIT_LINE % forfeited if forfeited > 0 else Strings.FORFEIT_NONE] as Array[String], "")


# A heading and text lines with an optional button (the id `continue`).
func show_notice(heading_in: String, text_lines: Array[String], button_text: String) -> void:
	_show_notice(heading_in, text_lines, button_text)


func _show_notice(heading_in: String, text_lines: Array[String], button_text: String) -> void:
	_reset_buttons()
	restart_mode = true
	heading = heading_in
	kind = Verdict.CAUGHT
	lines = text_lines
	if not button_text.is_empty():
		add_button(&"continue", button_text, Rect2(PAD, SIZE.y - 66.0, SIZE.x - PAD * 2.0, BUTTON_HEIGHT))
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func enable_continue(enabled: bool) -> void:
	var continue_button := button(&"continue")
	if continue_button != null:
		continue_button.disabled = not enabled


func hide_panel() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tick(delta: float) -> void:
	if not visible:
		return
	stamp_age_s += delta
	if kind == Verdict.PAID:
		count_up = minf(float(payout), count_up + float(payout) * delta / 1.5)
	queue_redraw()


func _reset_buttons() -> void:
	clear_buttons()


func _draw() -> void:
	if not visible:
		return
	draw_paper(false)
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	var colour := _stamp_colour()
	var label := _stamp_label()
	if restart_mode:
		text_at(ledger, Vector2(PAD, 52.0), heading, 26, UiStyle.RED_INK, SIZE.x - PAD * 2.0)
	else:
		var scale_in := clampf(stamp_age_s / STAMP_IN_S, 0.0, 1.0)
		var size_px := int(lerpf(72.0, 48.0, scale_in))
		var shake := Vector2(sin(stamp_age_s * 90.0), cos(stamp_age_s * 70.0)) * 3.0 * (1.0 - scale_in) if kind == Verdict.CAUGHT else Vector2.ZERO
		var origin := panel_rect.position + Vector2(PAD, 66.0) + shake
		draw_string(bold, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(colour, 0.35 + 0.65 * scale_in))
		var width := bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		draw_rect(Rect2(origin + Vector2(-10.0, -size_px * 0.85), Vector2(width + 20.0, size_px * 1.05)), colour, false, 4.0)
		if kind == Verdict.PAID:
			draw_string(bold, panel_rect.position + Vector2(SIZE.x - PAD - 160.0, 62.0), "+$%d" % int(count_up),
					HORIZONTAL_ALIGNMENT_RIGHT, 160.0, 40, UiStyle.GOLD)
	var y := 112.0
	for line in lines:
		y += wrapped_at(ledger if restart_mode else figures, Vector2(PAD, y), line, 18, UiStyle.INK, SIZE.x - PAD * 2.0) + 12.0


func _stamp_colour() -> Color:
	match kind:
		Verdict.PAID:
			return UiStyle.INK_BLUE
		Verdict.UNPAID:
			return UiStyle.INK
	return UiStyle.RED_INK


func _stamp_label() -> String:
	match kind:
		Verdict.PAID:
			return Strings.STAMP_PAID
		Verdict.UNPAID:
			return Strings.STAMP_UNPAID
	return Strings.STAMP_CAUGHT
