class_name Gauges extends Control

const ROW_HEIGHT := 46.0
const LABEL_WIDTH := 84.0
const READING_WIDTH := 150.0
const TRACK_HEIGHT := 12.0
const PASS_GREEN := Color("4f7a46")

var observation: BenchObservation


func set_observation(obs: BenchObservation) -> void:
	observation = obs
	custom_minimum_size.y = ROW_HEIGHT * float(obs.gauges.size())
	queue_redraw()


# The row of a gauge in this control's coordinates (empty when the gauge is not shown).
func row_rect(check: StringName) -> Rect2:
	if observation != null:
		for i in observation.gauges.size():
			if observation.gauges[i]["check"] == check:
				return Rect2(0.0, ROW_HEIGHT * float(i), size.x, ROW_HEIGHT)
	return Rect2()


func _draw() -> void:
	if observation == null:
		return
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	var track_x := LABEL_WIDTH + 8.0
	var track_w := size.x - track_x - READING_WIDTH
	for i in observation.gauges.size():
		var gauge: Dictionary = observation.gauges[i]
		var y := ROW_HEIGHT * float(i)
		var mid := y + 30.0
		var ok: bool = gauge["ok"]
		var colour := UiStyle.INK if ok else UiStyle.RED_INK
		draw_string(ledger, Vector2(0, mid + 6.0), str(Strings.GAUGE_NAMES[gauge["check"]]), HORIZONTAL_ALIGNMENT_LEFT, LABEL_WIDTH, 16, UiStyle.INK)
		var low: float = gauge["scale_min"]
		var high: float = gauge["scale_max"]
		var track := Rect2(track_x, mid - TRACK_HEIGHT * 0.5, track_w, TRACK_HEIGHT)
		draw_rect(track, Color(UiStyle.RULE, 0.55))
		var pass_a := track_x + track_w * (float(gauge["pass_min"]) - low) / (high - low)
		var pass_b := track_x + track_w * (minf(float(gauge["pass_max"]), high) - low) / (high - low)
		pass_a = clampf(pass_a, track_x, track_x + track_w)
		pass_b = clampf(pass_b, track_x, track_x + track_w)
		draw_rect(Rect2(pass_a, track.position.y, pass_b - pass_a, TRACK_HEIGHT), PASS_GREEN)
		draw_rect(track, UiStyle.INK, false, 1.0)
		var reading_x := track_x + track_w * clampf((float(gauge["reading"]) - low) / (high - low), 0.0, 1.0)
		draw_line(Vector2(reading_x, track.position.y - 6.0), Vector2(reading_x, track.end.y + 6.0), colour, 4.0)
		var decimals: int = gauge["decimals"]
		var text := "%s %s" % [_fmt(gauge["reading"], decimals), gauge["unit"]]
		var flag: String = gauge["flag"]
		if not flag.is_empty():
			text += " " + flag
		draw_string(bold, Vector2(track_x + track_w + 10.0, mid + 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, READING_WIDTH - 10.0, 16, colour)
		var limit_text := ""
		if gauge["check"] == &"check_caliper":
			limit_text = "min %s" % _fmt(gauge["pass_min"], 2)
		elif gauge["check"] == &"check_float":
			limit_text = "max %s" % _fmt(gauge["pass_max"], 2)
		else:
			limit_text = "%s-%s" % [_fmt(gauge["pass_min"], 3), _fmt(gauge["pass_max"], 3)]
		draw_string(figures, Vector2(track_x, y + 15.0), limit_text, HORIZONTAL_ALIGNMENT_LEFT, track_w, 16, UiStyle.PASS_TEXT)


static func _fmt(value: float, decimals: int) -> String:
	return ("%%.%df" % decimals) % value
