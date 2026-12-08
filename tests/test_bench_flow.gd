extends TestCase

const STEP := 1.0 / 60.0

var balance: BalanceDef = load("res://data/balance.tres")


func _controller(contract_id: String = "c00_test_scale") -> BenchController:
	var contract := ContractDef.load_file("res://data/contracts/%s.json" % contract_id, balance)
	return BenchController.new(contract, balance)


func _hold(controller: BenchController, target: StringName, seconds: float) -> void:
	controller.set_target(target)
	controller.handle_action(&"apply_tool", true)
	for i in int(round(seconds / STEP)):
		controller.tick(STEP)
	controller.handle_action(&"apply_tool", false)


func test_scripted_input_sequence() -> void:
	var controller := _controller()
	controller.select_tool(&"tool_drill")
	_hold(controller, &"pip_6_1", 3.0)
	check_near(controller.session.design.depth_of(&"pip_6_1"), 3.0, 1e-6, "drilled for 3 s at 1 mm/s")
	controller.select_tool(&"tool_fill")
	controller.select_material(&"fill_tungsten")
	controller.set_target(&"pip_6_1")
	controller.handle_action(&"apply_tool", true)
	controller.handle_action(&"apply_tool", false)
	check_eq(controller.session.design.fill_of(&"pip_6_1"), &"fill_tungsten", "poured tungsten")
	controller.select_tool(&"tool_shave")
	_hold(controller, &"face_2", 5.0)
	check_near(controller.session.design.shave_of(2), 0.1, 1e-6, "shaved 5 s at 0.02 mm/s")
	controller.select_tool(&"tool_round")
	_hold(controller, &"edge_1_2", 2.0)
	check_near(controller.session.design.round_of(&"edge_1_2"), 0.3, 1e-6, "rounded 2 s at 0.15 mm/s")
	controller.select_tool(&"tool_counterweight")
	for i in 3:
		controller.bead(1)
	check_eq(controller.session.design.beads, 3, "three beads")
	var expected_clock := 3.0 + balance.pour_s + 5.0 + 2.0 + 3.0 * balance.bead_s
	check_near(controller.session.clock_s, expected_clock, 1e-6, "game time charged by the tool rates")
	check_near(controller.clock_s, 3.0 + 5.0 + 2.0, 1e-6, "display clock counts only ticks")

	controller.undo()
	check_eq(controller.session.design.beads, 2, "undo removes one bead")
	controller.undo()
	controller.undo()
	check_eq(controller.session.design.beads, 0, "beads undone")
	controller.undo()
	check_near(controller.session.design.round_of(&"edge_1_2"), 0.0, 1e-9, "the whole round hold is one undo step")
	controller.undo()
	check_near(controller.session.design.shave_of(2), 0.0, 1e-9, "the whole shave hold is one undo step")
	controller.undo()
	check_eq(controller.session.design.fill_of(&"pip_6_1"), &"fill_empty", "pour undone")
	check_near(controller.session.design.depth_of(&"pip_6_1"), 3.0, 1e-6, "bore still there")

	controller.reset_request()
	check_near(controller.session.design.depth_of(&"pip_6_1"), 3.0, 1e-6, "first reset press only arms it")
	check(controller.reset_pending(), "reset waits for confirmation")
	controller.reset_request()
	check(controller.session.design.is_equal(DieDesign.new()), "second press resets to a blank")
	controller.undo()
	check_near(controller.session.design.depth_of(&"pip_6_1"), 3.0, 1e-6, "reset can be undone")


func test_reset_confirmation_expires() -> void:
	var controller := _controller()
	controller.session.apply(BenchCommand.drill(&"pip_1_1", 2.0))
	controller.reset_request()
	for i in int((balance.reset_confirm_s + 0.5) / STEP):
		controller.tick(STEP)
	check(not controller.reset_pending(), "armed reset times out")
	controller.reset_request()
	check_near(controller.session.design.depth_of(&"pip_1_1"), 2.0, 1e-9, "a late second press only re-arms")


func test_collision_stops_the_hold_and_names_the_cause() -> void:
	var controller := _controller()
	controller.select_tool(&"tool_drill")
	_hold(controller, &"pip_6_2", 7.5)
	check_near(controller.session.design.depth_of(&"pip_6_2"), 7.0, 1e-6, "limit clips at 7 mm")
	check_eq(controller.message, Strings.MSG_DRILL_LIMIT, "limit line shown")
	check_eq(controller.blocked_target, &"pip_6_2", "target flagged blocked")
	controller.set_target(&"pip_5_3")
	check_eq(controller.blocked_target, &"", "moving the pointer clears the block")
	_hold(controller, &"pip_5_3", 7.0)
	check_eq(controller.message, Strings.MSG_DRILL_BLOCKED, "collision line shown")
	check_eq(controller.blocked_target, &"pip_5_3", "colliding target flagged")
	check(controller.session.design.depth_of(&"pip_5_3") < 7.0, "depth clipped by the collision")
	check(BenchSession.first_blocker(controller.session.design, &"pip_5_3",
			controller.session.design.depth_of(&"pip_5_3"), balance) == &"", "clipped bore keeps its wall")


func test_filled_site_cannot_be_drilled_deeper() -> void:
	var controller := _controller()
	controller.session.apply(BenchCommand.drill(&"pip_6_1", 2.0))
	controller.session.apply(BenchCommand.fill(&"pip_6_1", &"fill_lead"))
	controller.select_tool(&"tool_drill")
	_hold(controller, &"pip_6_1", 1.0)
	check_eq(controller.message, Strings.MSG_SITE_FILLED, "filled line shown")
	check_near(controller.session.design.depth_of(&"pip_6_1"), 2.0, 1e-9, "depth unchanged")
	controller.select_tool(&"tool_fill")
	controller.set_target(&"pip_1_1")
	controller.handle_action(&"apply_tool", true)
	controller.handle_action(&"apply_tool", false)
	check_eq(controller.message, Strings.MSG_NOT_DRILLED, "undrilled site cannot be filled")


func test_only_the_contract_tools_are_selectable() -> void:
	var controller := _controller()
	var contract := controller.contract
	contract.tools = [&"tool_drill"] as Array[StringName]
	controller.select_tool(&"tool_shave")
	check_eq(controller.tool, &"tool_drill", "locked tool is refused")
	check_eq(controller.message, Strings.MSG_LOCKED, "locked line shown")


func test_tab_cycles_the_tool_targets() -> void:
	var controller := _controller()
	controller.select_tool(&"tool_fill")
	controller.cycle_target(1)
	check_eq(controller.target, &"", "nothing to fill, nothing to pick")
	controller.select_tool(&"tool_round")
	controller.cycle_target(1)
	check_eq(controller.target, &"edge_1_2", "first edge")
	controller.cycle_target(-1)
	check_eq(controller.target, &"edge_5_6", "wraps backwards to the last edge")
	controller.select_tool(&"tool_drill")
	check_eq(controller.target, &"", "a target of another kind is dropped on tool change")


func test_ghost_follows_the_hover() -> void:
	var controller := _controller()
	controller.select_tool(&"tool_drill")
	check_eq(controller.observe().ghost.size(), 0, "no ghost without a target")
	controller.set_target(&"pip_6_1")
	var obs := controller.observe()
	check_eq(obs.ghost.size(), 6, "ghost bars on hover")
	controller.session.apply(BenchCommand.drill(&"pip_6_1", 7.0))
	controller.set_target(&"pip_6_1")
	controller.bead_hover = 0
	check_eq(controller.observe().ghost.size(), 0, "a maxed bore previews nothing")
	controller.select_tool(&"tool_counterweight")
	controller.set_bead_hover(1)
	check_eq(controller.observe().ghost.size(), 6, "bead button previews a bead")


func test_practice_roll_tally_and_return_to_live_odds() -> void:
	var controller := _controller("c00_test_rolls")
	controller.session.apply(BenchCommand.drill(&"pip_1_1", 7.0))
	var before := controller.session.probabilities().duplicate()
	controller.practice_roll()
	check(controller.practice_active(), "practice running")
	var total := balance.roll_base_s + balance.roll_per_roll_s * float(controller.contract.rolls)
	var last_shown := -1
	for i in int((total * 0.5) / STEP):
		controller.tick(STEP)
		var obs := controller.observe()
		check(obs.tally_active and not obs.tally_done, "tally in progress")
		check(obs.tally_shown >= last_shown, "rolls only accumulate")
		last_shown = obs.tally_shown
	check(last_shown > 0 and last_shown < controller.contract.rolls, "half way through the rolls: %d" % last_shown)
	for i in int((total * 0.5 + 0.2) / STEP):
		controller.tick(STEP)
	var done := controller.observe()
	check(done.tally_done and done.tally_shown == controller.contract.rolls, "all rolls shown")
	var counted := 0
	for count in done.tally_counts:
		counted += count
	check_eq(counted, controller.contract.rolls, "tally adds up")
	for i in int((balance.practice_linger_s + 0.5) / STEP):
		controller.tick(STEP)
	check(not controller.practice_active(), "back to live odds after the linger")
	check_eq(controller.session.probabilities(), before, "practice never touches the die")

	controller.practice_roll()
	controller.session.apply(BenchCommand.shave(&"face_1", 0.1))
	controller.undo()
	check(not controller.practice_active(), "changing the die ends the practice roll")


func test_practice_rolls_use_new_seeds_but_reproduce() -> void:
	var a := _controller("c00_test_rolls")
	var b := _controller("c00_test_rolls")
	a.practice_roll()
	b.practice_roll()
	var settled := balance.roll_base_s + balance.roll_per_roll_s * float(a.contract.rolls) + 0.5
	a.tick(settled)
	b.tick(settled)
	check_eq(a.observe().tally_counts.size(), 6, "tally available")
	check_eq(a.observe().tally_counts, b.observe().tally_counts, "same seed, same practice tally")
	a.practice_roll()
	a.tick(settled)
	check(a.observe().tally_counts != b.observe().tally_counts, "the next practice roll uses a new seed")


func test_submit_is_seeded() -> void:
	var a := _controller("c00_test_rolls")
	var b := _controller("c00_test_rolls")
	for controller in [a, b]:
		controller.session.apply(BenchCommand.drill(&"pip_1_1", 7.0))
		controller.session.apply(BenchCommand.drill(&"pip_1_1", 7.0))
	var first := a.submit()
	var second := b.submit()
	check_eq(first.kind, second.kind, "same verdict for the same seed")
	check(not a.result_line.is_empty(), "result line set")
	check_eq(a.result_line, b.result_line, "same line")
