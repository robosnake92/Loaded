extends TestCase

const KEYBOARD_ACTIONS: Array[StringName] = [
	&"apply_tool", &"orbit_left", &"orbit_right", &"orbit_up", &"orbit_down", &"zoom_in", &"zoom_out",
	&"target_next", &"target_prev", &"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5",
	&"material_prev", &"material_next", &"undo", &"reset_die", &"toggle_xray", &"practice_roll",
	&"confirm", &"pause",
]

var balance: BalanceDef = load("res://data/balance.tres")


func _has_key(action: StringName, keycode: Key, shift: bool = false, ctrl: bool = false) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			if key.physical_keycode == keycode and key.shift_pressed == shift and key.ctrl_pressed == ctrl:
				return true
	return false


func test_every_action_has_a_key() -> void:
	for action in KEYBOARD_ACTIONS:
		var has_key := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				has_key = true
		check(has_key, "%s has no keyboard binding" % action)


func test_documented_keys() -> void:
	check(_has_key(&"apply_tool", KEY_SPACE), "Space applies the tool")
	check(_has_key(&"target_next", KEY_TAB), "Tab")
	check(_has_key(&"target_prev", KEY_TAB, true), "Shift+Tab")
	check(_has_key(&"undo", KEY_Z), "Z")
	check(_has_key(&"undo", KEY_Z, false, true), "Ctrl+Z")
	check(_has_key(&"reset_die", KEY_R), "R")
	check(_has_key(&"toggle_xray", KEY_X), "X")
	check(_has_key(&"practice_roll", KEY_T), "T")
	check(_has_key(&"confirm", KEY_ENTER), "Enter")
	for slot in 5:
		check(_has_key(StringName("tool_%d" % (slot + 1)), KEY_1 + slot), "tool %d on key %d" % [slot + 1, slot + 1])


func test_controller_handles_every_bench_action() -> void:
	var contract := ContractDef.load_file("res://data/contracts/c00_test_scale.json", balance)
	var controller := BenchController.new(contract, balance)
	for action in [&"apply_tool", &"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5", &"target_next",
			&"target_prev", &"material_prev", &"material_next", &"undo", &"reset_die", &"toggle_xray",
			&"practice_roll", &"confirm"]:
		check(controller.handle_action(action, true), "controller ignores %s" % action)
	check(not controller.handle_action(&"orbit_left", true), "orbit belongs to the camera")


func test_keyboard_session_runs_a_whole_bench() -> void:
	var contract := ContractDef.load_file("res://data/contracts/c00_test_scale.json", balance)
	var controller := BenchController.new(contract, balance)
	controller.handle_action(&"tool_1", true)
	controller.handle_action(&"target_next", true)
	check_eq(controller.target, &"pip_1_1", "Tab selects the first pip")
	controller.handle_action(&"apply_tool", true)
	for i in 60:
		controller.tick(1.0 / 60.0)
	controller.handle_action(&"apply_tool", false)
	check_near(controller.session.design.depth_of(&"pip_1_1"), 1.0, 0.02, "Space held for a second drills 1 mm")
	controller.handle_action(&"tool_3", true)
	check_eq(controller.tool, &"tool_shave", "key 3 selects shave")
	controller.handle_action(&"undo", true)
	check_near(controller.session.design.depth_of(&"pip_1_1"), 0.0, 1e-9, "Z undoes the hold")
	controller.handle_action(&"toggle_xray", true)
	check(not controller.xray, "X toggles x-ray")
	controller.handle_action(&"practice_roll", true)
	check(controller.practice_active(), "T starts a practice roll")
	controller.handle_action(&"confirm", true)
	check(not controller.result_line.is_empty(), "Enter submits")


func test_keyboard_seats_and_removes_beads() -> void:
	var contract := ContractDef.load_file("res://data/contracts/c00_test_scale.json", balance)
	var controller := BenchController.new(contract, balance)
	var base_mass := controller.session.mass().mass_g
	controller.handle_action(&"tool_5", true)
	check_eq(controller.tool, &"tool_counterweight", "key 5 selects the bead tool")
	controller.handle_action(&"material_next", true)
	controller.handle_action(&"material_next", true)
	check_eq(controller.session.design.beads, 2, "E seats beads")
	check(controller.session.mass().mass_g > base_mass, "beads add mass")
	controller.handle_action(&"material_prev", true)
	check_eq(controller.session.design.beads, 1, "Q removes a bead")
	check_eq(controller.material, &"fill_lead", "bead keys leave the fill material alone")
