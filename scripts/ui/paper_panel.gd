class_name PaperPanel extends Control

signal pressed(id: StringName)

const BUTTON_HEIGHT := 44.0

var panel_rect := Rect2()
var _buttons: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


# Adds a button at `rect` (relative to the panel rectangle) that emits `pressed(id)`.
func add_button(id: StringName, text: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.text = text
	UiStyle.style_button(button, 18)
	button.position = panel_rect.position + rect.position
	button.size = rect.size
	button.pressed.connect(func() -> void:
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null:
			sfx.play(&"sfx_ui")
		pressed.emit(id))
	add_child(button)
	_buttons[id] = button
	return button


func clear_buttons() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_buttons.clear()


func button(id: StringName) -> Button:
	return _buttons.get(id)


func draw_paper(dim: bool = true) -> void:
	if dim:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.1, 0.07, 0.62))
	draw_rect(panel_rect, UiStyle.PAPER)
	draw_rect(panel_rect, UiStyle.INK, false, 3.0)
	var y := panel_rect.position.y + 32.0
	while y < panel_rect.end.y:
		draw_line(Vector2(panel_rect.position.x + 6.0, y), Vector2(panel_rect.end.x - 6.0, y), Color(UiStyle.RULE, 0.5), 1.0)
		y += 32.0


func text_at(font: Font, offset: Vector2, text: String, font_size: int, colour: Color, width: float = -1.0) -> void:
	draw_string(font, panel_rect.position + offset, text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, colour)


func wrapped_at(font: Font, offset: Vector2, text: String, font_size: int, colour: Color, width: float) -> float:
	var line_height := float(font_size) * 1.35
	var lines := UiStyle.wrap(font, text, font_size, width)
	for i in lines.size():
		draw_string(font, panel_rect.position + offset + Vector2(0.0, line_height * float(i)), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
	return line_height * float(lines.size())
