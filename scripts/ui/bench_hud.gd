class_name BenchHud extends Control

var take := 0
var clock_s := 0.0
var xray := true
var gain := 10
var contract_line := ""


func _draw() -> void:
	var figures := UiStyle.font_figures()
	var bold := UiStyle.font_figures_bold()
	var minutes := int(clock_s) / 60
	var seconds := int(clock_s) % 60
	draw_string(bold, Vector2(16.0, 30.0), "%s $%d    %s %02d:%02d" % [Strings.TAKE, take, Strings.CLOCK, minutes, seconds],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.PAPER)
	if not contract_line.is_empty():
		draw_string(figures, Vector2(16.0, 54.0), contract_line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32.0, 16, UiStyle.PAPER)
	if xray:
		draw_string(figures, Vector2(16.0, 78.0), Strings.XRAY_NOTE % gain, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32.0, 16,
				UiStyle.PAPER.darkened(0.1))
