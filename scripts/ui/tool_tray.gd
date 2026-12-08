class_name ToolTray extends Control

signal tool_pressed(tool: StringName)
signal material_pressed(material: StringName)
signal bead_pressed(step: int)
signal bead_hovered(step: int)

const STATUS_HEIGHT := 40.0
const BUTTON_HEIGHT := 48.0
const PAD := 8.0
const TOOL_WIDTH := 86.0
const MATERIAL_WIDTH := 88.0
const BEAD_WIDTH := 100.0

var status_text := ""
var pulse_tool: StringName = &""

var _tool_buttons: Dictionary = {}
var _material_buttons: Dictionary = {}
var _material_group := Control.new()
var _bead_group := Control.new()


func setup(contract: ContractDef) -> void:
	var x := PAD
	var y := STATUS_HEIGHT
	for slot in BenchController.TOOL_ORDER.size():
		var id := BenchController.TOOL_ORDER[slot]
		if not contract.has_tool(id):
			continue
		var button := Button.new()
		button.text = "%d %s" % [slot + 1, Strings.TOOL_NAMES[id]]
		button.toggle_mode = true
		UiStyle.style_button(button, 18)
		button.position = Vector2(x, y)
		button.size = Vector2(TOOL_WIDTH, BUTTON_HEIGHT)
		button.pressed.connect(func() -> void: tool_pressed.emit(id))
		add_child(button)
		_tool_buttons[id] = button
		x += TOOL_WIDTH + 6.0
	x += 14.0
	for group in [_material_group, _bead_group]:
		group.position = Vector2(x, y)
		group.visible = false
		add_child(group)
	if contract.has_tool(&"tool_fill"):
		var gx := 0.0
		for id in BenchController.MATERIALS:
			var swatch := Button.new()
			swatch.text = str(Strings.MATERIAL_NAMES[id])
			swatch.toggle_mode = true
			_style_swatch(swatch, id)
			swatch.position = Vector2(gx, 0.0)
			swatch.size = Vector2(MATERIAL_WIDTH, BUTTON_HEIGHT)
			swatch.pressed.connect(func() -> void: material_pressed.emit(id))
			_material_group.add_child(swatch)
			_material_buttons[id] = swatch
			gx += MATERIAL_WIDTH + 4.0
	if contract.has_tool(&"tool_counterweight"):
		var gx := 0.0
		for entry in [[Strings.BUTTON_BEAD_ADD, 1], [Strings.BUTTON_BEAD_REMOVE, -1]]:
			var button := Button.new()
			button.text = entry[0]
			var step: int = entry[1]
			UiStyle.style_button(button, 16)
			button.position = Vector2(gx, 0.0)
			button.size = Vector2(BEAD_WIDTH, BUTTON_HEIGHT)
			button.pressed.connect(func() -> void: bead_pressed.emit(step))
			button.mouse_entered.connect(func() -> void: bead_hovered.emit(step))
			button.mouse_exited.connect(func() -> void: bead_hovered.emit(0))
			_bead_group.add_child(button)
			gx += BEAD_WIDTH + 4.0


func _process(_delta: float) -> void:
	var wave := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	for id in _tool_buttons:
		var button: Button = _tool_buttons[id]
		button.modulate = UiStyle.AMBER.lerp(Color.WHITE, wave * 0.6) if id == pulse_tool else Color.WHITE


func refresh(active_tool: StringName, material: StringName, status: String) -> void:
	for id in _tool_buttons:
		(_tool_buttons[id] as Button).set_pressed_no_signal(id == active_tool)
	for id in _material_buttons:
		(_material_buttons[id] as Button).set_pressed_no_signal(id == material)
	_material_group.visible = active_tool == &"tool_fill"
	_bead_group.visible = active_tool == &"tool_counterweight"
	status_text = status
	queue_redraw()


func tool_button_rect(id: StringName) -> Rect2:
	var button: Button = _tool_buttons.get(id)
	return Rect2(button.position, button.size) if button != null else Rect2()


func bead_button_rect() -> Rect2:
	return Rect2(_bead_group.position, Vector2(BEAD_WIDTH * 2.0 + 4.0, BUTTON_HEIGHT))


func _style_swatch(button: Button, id: StringName) -> void:
	UiStyle.style_button(button, 16)
	var colour := DieMeshBuilder.fill_color(id)
	var light := Color("f4efe4")
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = colour.lightened(0.12) if state == "hover" else colour
		box.border_color = UiStyle.AMBER if state == "pressed" else UiStyle.INK
		box.set_border_width_all(4 if state == "pressed" else 2)
		box.set_corner_radius_all(3)
		button.add_theme_stylebox_override(state, box)
	for name in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(name, light)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.TRAY_FACE)
	draw_string(UiStyle.font_ledger(), Vector2(PAD + 4.0, 27.0), status_text, HORIZONTAL_ALIGNMENT_LEFT,
			size.x - PAD * 2.0, 18, UiStyle.PAPER)
