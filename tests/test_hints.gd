extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _controller() -> BenchController:
	return BenchController.new(ContractDef.load_file("res://data/contracts/c01_sixes.json", balance), balance)


func _drill(controller: BenchController, site: StringName, seconds: float) -> void:
	controller.select_tool(&"tool_drill")
	controller.set_target(site)
	controller.hold_begin()
	controller.tick(seconds)
	controller.hold_end()


func test_c01_hints_arrive_one_at_a_time() -> void:
	var controller := _controller()
	var tracker := HintTracker.new(controller.contract)
	tracker.update(controller, 0.1)
	check_eq(tracker.active_hint().get("key", ""), "c01_hint_1", "first hint at the start")
	tracker.update(controller, 0.1)
	check_eq(tracker.active_hint().get("key", ""), "c01_hint_1", "stays until its dismissal")
	_drill(controller, &"pip_6_2", 2.0)
	tracker.update(controller, 0.1)
	check_eq(tracker.active_hint().get("key", ""), "c01_hint_2", "second hint after the first hold")
	_drill(controller, &"pip_6_2", 2.0)
	tracker.update(controller, 0.1)
	check(tracker.active_hint().is_empty() or tracker.active_hint()["key"] != "c01_hint_1", "first hint never returns")


func test_dot_hint_is_dismissed_when_the_dot_moves() -> void:
	var controller := _controller()
	var tracker := HintTracker.new(controller.contract)
	tracker.update(controller, 0.1)
	_drill(controller, &"pip_6_2", 1.0)
	tracker.update(controller, 0.1)
	check_eq(tracker.active_hint().get("key", ""), "c01_hint_2", "dot hint shown")
	for site in [&"pip_6_1", &"pip_6_3", &"pip_6_4", &"pip_6_5", &"pip_6_6"]:
		_drill(controller, site, 7.0)
	tracker.update(controller, 0.1)
	check_eq(tracker.active_hint().get("key", ""), "c01_hint_3", "crossing the paid line replaces the dot hint")
	controller.run_command(BenchCommand.undo())
	tracker.update(controller, 0.1)
	check(tracker.active_hint().is_empty(), "the last hint fades once the die changes")
	tracker.update(controller, 0.1)
	check(tracker.active_hint().is_empty(), "no hint is shown twice")


func test_timeout_dismissal() -> void:
	var controller := _controller()
	var contract := ContractDef.from_dict({"id": "c_x", "inspector": "insp_floor", "rolls": 30,
			"favour": [{"face": 6, "paid_line": 18.0}], "hold": [], "tools": ["tool_drill"],
			"hints": [{"key": "h", "anchor": "band", "trigger": "start", "dismiss": "timeout"}]}, balance)
	var tracker := HintTracker.new(contract)
	tracker.update(controller, 0.1)
	check(not tracker.active_hint().is_empty(), "shown")
	tracker.update(controller, HintTracker.TIMEOUT_S + 0.1)
	check(tracker.active_hint().is_empty(), "timed out")
