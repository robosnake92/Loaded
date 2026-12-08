extends TestCase

const INPUT_ACTIONS: Array[StringName] = [
	&"apply_tool", &"orbit_left", &"orbit_right", &"orbit_up", &"orbit_down", &"zoom_in", &"zoom_out",
	&"target_next", &"target_prev", &"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5",
	&"material_prev", &"material_next", &"undo", &"reset_die", &"toggle_xray", &"practice_roll",
	&"confirm", &"pause",
]

const BALANCE_FIELDS: Array[StringName] = [
	&"die_side_mm", &"pip_offset_mm", &"bore_diameter_mm", &"body_density", &"fill_density",
	&"beta_per_mm", &"gamma_per_mm",
	&"drill_rate_mm_s", &"drill_max_mm", &"drill_wall_mm", &"pour_s", &"shave_rate_mm_s",
	&"shave_max_mm", &"round_rate_mm_s", &"round_max_mm", &"bead_mass_g", &"bead_s", &"bead_max",
	&"preview_step",
	&"band_z", &"caliper_min_mm", &"float_max_mm", &"scale_g", &"scale_tol_g", &"inspectors",
	&"arrival_s", &"roll_base_s", &"roll_per_roll_s", &"caliper_s", &"float_s", &"scale_s",
	&"verdict_s", &"set_restart_s",
	&"action_s", &"novice_delay_s", &"novice_hover_s", &"novice_hold_jitter", &"novice_max_actions",
	&"novice_hover_max", &"novice_submit_risk", &"novice_undo_risk",
	&"solver_max_risk", &"solver_time_budget_s",
	&"risk_amber", &"risk_red", &"shave_visual_gain", &"float_visual_deg_per_mm",
	&"com_visual_gain", &"practice_linger_s", &"reset_confirm_s",
]


func test_input_actions_exist() -> void:
	check_eq(INPUT_ACTIONS.size(), 22, "action list size")
	for action in INPUT_ACTIONS:
		check(InputMap.has_action(action), "missing input action %s" % action)
		if InputMap.has_action(action):
			check(not InputMap.action_get_events(action).is_empty(), "no events for %s" % action)


func test_balance_fields_load() -> void:
	var balance := load("res://data/balance.tres") as BalanceDef
	check(balance != null, "balance.tres loads as BalanceDef")
	if balance == null:
		return
	var declared: Array[StringName] = []
	for property in balance.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property["usage"]) & PROPERTY_USAGE_STORAGE:
			declared.append(StringName(property["name"]))
	for field in BALANCE_FIELDS:
		check(declared.has(field), "balance field %s missing" % field)
		check(balance.get(field) != null, "balance field %s is null" % field)
	for field in declared:
		check(BALANCE_FIELDS.has(field), "balance field %s is not covered by the test" % field)
	var stored := FileAccess.get_file_as_string("res://data/balance.tres")
	var defaults := BalanceDef.new()
	for field in BALANCE_FIELDS:
		check(stored.contains("\n%s = " % field), "balance.tres does not store %s" % field)
		check_eq(balance.get(field), defaults.get(field), "balance.tres value of %s differs from the script default" % field)
	check_near(balance.die_side_mm, 16.0, 1e-9, "die side")
	check_eq(balance.inspectors.size(), 4, "inspector count")


func test_display_settings() -> void:
	check_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 1280, "width")
	check_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 720, "height")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "stretch mode")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect")), "expand", "stretch aspect")
	check_eq(str(ProjectSettings.get_setting("rendering/renderer/rendering_method.web")), "gl_compatibility", "web renderer")


func test_fonts_vendored() -> void:
	for path in ["res://assets/fonts/LibreBaskerville[wght].ttf", "res://assets/fonts/CourierPrime-Regular.ttf",
			"res://assets/fonts/CourierPrime-Bold.ttf", "res://assets/fonts/OFL-LibreBaskerville.txt",
			"res://assets/fonts/OFL-CourierPrime.txt"]:
		check(FileAccess.file_exists(path), "missing %s" % path)
