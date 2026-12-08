class_name OddsChart extends Control

const LEFT := 44.0
const RIGHT_MARGIN := 20.0
const TOP := 26.0
const LABEL_BAND := 30.0
const MIN_AXIS_MAX := 30.0
const MAX_BAND_AXIS := 40.0
const BAR_GREY := Color("5a5a5a")

var observation: BenchObservation


func set_observation(obs: BenchObservation) -> void:
	observation = obs
	queue_redraw()


func _axis_max() -> float:
	var top := MIN_AXIS_MAX
	if observation == null:
		return top
	for face in range(1, 7):
		top = maxf(top, observation.bar_percent(face) + 4.0)
		top = maxf(top, observation.favoured_line(face) + 3.0)
	top = maxf(top, minf(observation.band_high_pct + 3.0, MAX_BAND_AXIS))
	return ceilf(top / 5.0) * 5.0


# Where a chart element sits, in this control's coordinates: "bar", "paid_line", "hold_floor" for a
# face, or "band" (face 0). Used to anchor hints.
func anchor_point(kind: String, face: int) -> Vector2:
	if observation == null:
		return Vector2.INF
	var width := size.x - LEFT - RIGHT_MARGIN
	var base_y := size.y - LABEL_BAND
	var scale_y := (base_y - TOP) / _axis_max()
	var slot := width / 6.0
	var centre_x := LEFT + slot * (float(face) - 0.5)
	match kind:
		"bar":
			return Vector2(centre_x, base_y - observation.bar_percent(face) * scale_y)
		"paid_line":
			return Vector2(centre_x + slot * 0.31, base_y - observation.favoured_line(face) * scale_y)
		"hold_floor":
			return Vector2(centre_x + slot * 0.31, base_y - observation.hold_floor(face) * scale_y)
		"band":
			return Vector2(LEFT + width, base_y - (observation.band_high_pct + observation.band_low_pct) * 0.5 * scale_y)
	return Vector2.INF


func _draw() -> void:
	if observation == null:
		return
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	var width := size.x - LEFT - RIGHT_MARGIN
	var base_y := size.y - LABEL_BAND
	var plot_h := base_y - TOP
	var axis_max := _axis_max()
	var scale_y := plot_h / axis_max
	var slot := width / 6.0

	for tick in range(0, int(axis_max) + 1, 5):
		var y := base_y - float(tick) * scale_y
		draw_line(Vector2(LEFT, y), Vector2(LEFT + width, y), UiStyle.RULE, 1.0)
		draw_string(figures, Vector2(2.0, y + 6.0), "%d%%" % tick, HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 8.0, 16, UiStyle.INK)

	var band_top := base_y - observation.band_high_pct * scale_y
	var band_bottom := base_y - observation.band_low_pct * scale_y
	draw_rect(Rect2(LEFT, band_top, width, band_bottom - band_top), UiStyle.BAND)
	if observation.band_high_pct < axis_max:
		draw_line(Vector2(LEFT, band_top), Vector2(LEFT + width, band_top), UiStyle.INK, 2.0)
	if band_bottom < base_y - 1.0:
		draw_line(Vector2(LEFT, band_bottom), Vector2(LEFT + width, band_bottom), UiStyle.INK, 2.0)
	draw_line(Vector2(LEFT, base_y), Vector2(LEFT + width, base_y), UiStyle.INK, 2.0)

	var fair_y := base_y - (100.0 / 6.0) * scale_y
	var x := LEFT
	while x < LEFT + width:
		draw_line(Vector2(x, fair_y), Vector2(minf(x + 8.0, LEFT + width), fair_y), UiStyle.INK, 1.0)
		x += 14.0

	for i in 6:
		_draw_bar(i, slot, base_y, scale_y, bold)


func _draw_bar(index: int, slot: float, base_y: float, scale_y: float, bold: Font) -> void:
	var face := index + 1
	var value := observation.bar_percent(face)
	var bar_w := slot * 0.62
	var bar_x := LEFT + slot * float(index) + (slot - bar_w) * 0.5
	var bar_h := value * scale_y
	var rect := Rect2(bar_x, base_y - bar_h, bar_w, bar_h)
	var favoured := observation.favoured_line(face) > 0.0
	var floor_value := observation.hold_floor(face)
	var colour := UiStyle.INK_BLUE if favoured else BAR_GREY
	var out_of_band := observation.tally_out.has(face)
	if out_of_band:
		colour = UiStyle.RED_INK
	draw_rect(rect, colour)

	var ghost_top := INF
	if observation.ghost.size() == 6 and not observation.tally_active:
		var ghost_h := observation.ghost[index] * scale_y
		var ghost_rect := Rect2(bar_x - 3.0, base_y - ghost_h, bar_w + 6.0, ghost_h)
		draw_rect(ghost_rect, Color(UiStyle.AMBER, 0.28))
		draw_rect(ghost_rect, UiStyle.AMBER, false, 2.0)
		ghost_top = base_y - ghost_h

	var missed := observation.miss_face == face
	if favoured:
		var tick_y := base_y - observation.favoured_line(face) * scale_y
		draw_line(Vector2(bar_x - 6.0, tick_y), Vector2(bar_x + bar_w + 6.0, tick_y), UiStyle.RED_INK if missed else UiStyle.GOLD, 4.0)
		if missed:
			_draw_miss_marker(Vector2(bar_x + bar_w * 0.5, tick_y), bar_w)
	if floor_value > 0.0:
		var floor_y := base_y - floor_value * scale_y
		draw_line(Vector2(bar_x - 6.0, floor_y), Vector2(bar_x + bar_w + 6.0, floor_y), UiStyle.RED_INK, 4.0)
		if missed:
			_draw_miss_marker(Vector2(bar_x + bar_w * 0.5, floor_y), bar_w)

	var label := "%.1f%%" % value
	var label_top := rect.position.y
	for mark: float in [observation.favoured_line(face), floor_value]:
		if mark > 0.0:
			var mark_y: float = base_y - mark * scale_y
			if mark_y < label_top + 4.0 and mark_y > label_top - 24.0:
				label_top = mark_y
	var label_y := label_top - 8.0
	draw_string(bold, Vector2(bar_x - 10.0, label_y), label, HORIZONTAL_ALIGNMENT_CENTER, bar_w + 20.0, 16, UiStyle.RED_INK if out_of_band else UiStyle.INK)
	if ghost_top < INF and observation.arrows[index] != 0:
		var arrow_y := minf(ghost_top, label_y - 18.0) - 16.0
		_draw_arrow(Vector2(bar_x + bar_w * 0.5, arrow_y), observation.arrows[index])
	_draw_pips(face, Vector2(bar_x + bar_w * 0.5, base_y + 16.0))


func _draw_miss_marker(at: Vector2, bar_w: float) -> void:
	var box := Rect2(at - Vector2(bar_w * 0.5 + 8.0, 12.0), Vector2(bar_w + 16.0, 24.0))
	draw_rect(box, UiStyle.RED_INK, false, 3.0)
	var label := Rect2(at + Vector2(-bar_w * 0.5 - 12.0, 16.0), Vector2(bar_w + 24.0, 22.0))
	draw_rect(label, UiStyle.PAPER)
	draw_rect(label, UiStyle.RED_INK, false, 2.0)
	draw_string(UiStyle.font_figures_bold(), label.position + Vector2(0.0, 17.0), Strings.MISSED, HORIZONTAL_ALIGNMENT_CENTER,
			label.size.x, 16, UiStyle.RED_INK)


func _draw_arrow(centre: Vector2, direction: int) -> void:
	var points := PackedVector2Array()
	if direction > 0:
		points = PackedVector2Array([centre + Vector2(0, -8), centre + Vector2(-7, 5), centre + Vector2(7, 5)])
	else:
		points = PackedVector2Array([centre + Vector2(0, 8), centre + Vector2(-7, -5), centre + Vector2(7, -5)])
	draw_colored_polygon(points, UiStyle.AMBER.darkened(0.25))


func _draw_pips(face: int, centre: Vector2) -> void:
	var spacing := 6.0
	for site in DieGeometry.SITE_LAYOUT[face]:
		var offset := Vector2(float(site[0]), float(site[1])) * spacing
		draw_circle(centre + offset, 2.6, UiStyle.INK)
