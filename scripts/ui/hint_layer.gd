class_name HintLayer extends Control

const FONT_SIZE := 18
const PAD := Vector2(12.0, 8.0)
const MAX_WIDTH := 300.0

var text := ""
var anchor_px := Vector2.INF
# Hints for things on the ledger panel sit to the left of this x so they never cover the chart.
var panel_left := INF
# Hints for the tool tray sit above this y so they never cover its status line or labels.
var keep_above := INF
var _age := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_hint(hint_text: String, anchor: Vector2) -> void:
	if hint_text != text:
		_age = 0.0
	text = hint_text
	anchor_px = anchor
	queue_redraw()


func clear() -> void:
	if not text.is_empty():
		text = ""
		anchor_px = Vector2.INF
		queue_redraw()


func _process(delta: float) -> void:
	if not text.is_empty():
		_age += delta
		queue_redraw()


func _draw() -> void:
	if text.is_empty() or anchor_px == Vector2.INF:
		return
	var font := UiStyle.font_ledger()
	var lines := UiStyle.wrap(font, text, FONT_SIZE, MAX_WIDTH)
	var line_height := float(FONT_SIZE) * 1.35
	var widest := 0.0
	for line in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var box_size := Vector2(widest, line_height * float(lines.size())) + PAD * 2.0
	var side := 1.0 if anchor_px.x < size.x * 0.55 else -1.0
	var origin := anchor_px + Vector2(34.0, -box_size.y - 26.0)
	if side < 0.0:
		origin = anchor_px + Vector2(-34.0 - box_size.x, -box_size.y * 0.5)
		origin.x = minf(origin.x, panel_left - 14.0 - box_size.x)
	origin.x = clampf(origin.x, 8.0, size.x - box_size.x - 8.0)
	origin.y = clampf(minf(origin.y, keep_above - box_size.y - 8.0), 8.0, size.y - box_size.y - 8.0)
	var box := Rect2(origin, box_size)
	var pulse := 0.5 + 0.5 * sin(_age * 5.0)
	var leader_end := Vector2(clampf(anchor_px.x, box.position.x, box.end.x), clampf(anchor_px.y, box.position.y, box.end.y))
	draw_line(leader_end, anchor_px, UiStyle.INK, 2.0)
	draw_arc(anchor_px, 10.0 + 3.0 * pulse, 0.0, TAU, 24, UiStyle.AMBER, 3.0)
	draw_rect(box, UiStyle.PAPER)
	draw_rect(box, UiStyle.INK, false, 2.0)
	for i in lines.size():
		draw_string(font, origin + Vector2(PAD.x, PAD.y + FONT_SIZE + line_height * float(i)), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, UiStyle.INK)
