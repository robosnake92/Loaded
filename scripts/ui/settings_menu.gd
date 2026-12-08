class_name SettingsMenu extends PaperPanel

signal changed

const SIZE := Vector2(560.0, 360.0)
const PAD := 32.0

var settings: GameSettings


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_place)
	_place()


func _place() -> void:
	panel_rect = Rect2((size - SIZE) * 0.5, SIZE)
	clear_buttons()
	if settings == null:
		return
	add_button(&"volume_down", "-", Rect2(SIZE.x - 190.0, 84.0, 44.0, 40.0))
	add_button(&"volume_up", "+", Rect2(SIZE.x - 140.0, 84.0, 44.0, 40.0))
	if not OS.has_feature("web"):
		add_button(&"fullscreen", Strings.ON_OFF[int(settings.fullscreen)], Rect2(SIZE.x - 190.0, 144.0, 150.0, 40.0))
	add_button(&"xray", Strings.ON_OFF[int(settings.xray_default)], Rect2(SIZE.x - 190.0, 204.0, 150.0, 40.0))
	add_button(&"back", Strings.BUTTON_BACK, Rect2(PAD, SIZE.y - 70.0, SIZE.x - PAD * 2.0, BUTTON_HEIGHT))
	queue_redraw()


func bind(settings_in: GameSettings) -> void:
	settings = settings_in
	_place()


func apply_button(id: StringName) -> void:
	match id:
		&"volume_down":
			settings.volume = clampf(snappedf(settings.volume - 0.1, 0.1), 0.0, 1.0)
		&"volume_up":
			settings.volume = clampf(snappedf(settings.volume + 0.1, 0.1), 0.0, 1.0)
		&"fullscreen":
			settings.fullscreen = not settings.fullscreen
		&"xray":
			settings.xray_default = not settings.xray_default
		_:
			return
	changed.emit()
	_place()


func _draw() -> void:
	draw_paper()
	if settings == null:
		return
	var ledger := UiStyle.font_ledger()
	var figures := UiStyle.font_figures_bold()
	text_at(ledger, Vector2(PAD, 52.0), Strings.SETTINGS_HEADING, 30, UiStyle.INK)
	text_at(ledger, Vector2(PAD, 112.0), Strings.SETTINGS_VOLUME, 18, UiStyle.INK)
	text_at(figures, Vector2(SIZE.x - 270.0, 112.0), "%d%%" % int(round(settings.volume * 100.0)), 18, UiStyle.INK, 70.0)
	if not OS.has_feature("web"):
		text_at(ledger, Vector2(PAD, 172.0), Strings.SETTINGS_FULLSCREEN, 18, UiStyle.INK)
	wrapped_at(ledger, Vector2(PAD, 232.0), Strings.SETTINGS_XRAY, 18, UiStyle.INK, SIZE.x - 260.0)
