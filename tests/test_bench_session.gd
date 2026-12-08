extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _contract(tools: Array[StringName] = []) -> ContractDef:
	var contract := ContractDef.load_file("res://data/contracts/c00_test_scale.json", balance)
	if not tools.is_empty():
		contract.tools = tools
	return contract


func test_limits_clip() -> void:
	var session := BenchSession.new(_contract(), balance)
	var drill := session.apply(BenchCommand.drill(&"pip_1_1", 9.0))
	check(drill.ok, "drill accepted")
	check_near(drill.clipped_amount, 7.0, 1e-9, "drill clipped to 7.0")
	check_near(session.design.depth_of(&"pip_1_1"), 7.0, 1e-9, "stored depth")
	var shave := session.apply(BenchCommand.shave(&"face_2", 0.9))
	check_near(shave.clipped_amount, 0.40, 1e-9, "shave clipped to 0.40")
	var edge := session.apply(BenchCommand.round_edge(&"edge_1_2", 3.0))
	check_near(edge.clipped_amount, 1.0, 1e-9, "round clipped to 1.0")
	for i in 10:
		session.apply(BenchCommand.bead_add())
	check_eq(session.design.beads, 8, "beads clipped to 8")
	check(not session.apply(BenchCommand.bead_add()).ok, "ninth bead rejected")


func test_collision_names_blocker() -> void:
	var session := BenchSession.new(_contract(), balance)
	check(session.apply(BenchCommand.drill(&"pip_6_2", 7.0)).ok, "first bore")
	var result := session.apply(BenchCommand.drill(&"pip_5_3", 7.0))
	check(result.reason.begins_with("collision:"), "collision reported: %s" % result.reason)
	check_eq(result.reason, "collision:pip_6_2", "blocking site named")
	if result.ok:
		check(result.clipped_amount < 7.0, "depth clipped")
	check(BenchSession.first_blocker(session.design, &"pip_5_3", session.design.depth_of(&"pip_5_3"), balance) == &"",
			"clipped bore keeps the wall")
	var blocked := BenchSession.new(_contract(), balance)
	blocked.apply(BenchCommand.drill(&"pip_6_2", 7.0))
	blocked.apply(BenchCommand.drill(&"pip_5_3", 7.0))
	var again := blocked.apply(BenchCommand.drill(&"pip_5_3", 7.0))
	check(not again.ok, "no further progress once blocked")


func test_opposite_bores_may_meet_at_the_wall() -> void:
	var session := BenchSession.new(_contract(), balance)
	check(session.apply(BenchCommand.drill(&"pip_3_1", 7.0)).ok, "face 3 bore")
	var far := session.apply(BenchCommand.drill(&"pip_4_1", 7.0))
	check(far.ok and far.reason == "", "facing bores with a 2 mm web are legal")


func test_undo_restores_exact_design() -> void:
	var session := BenchSession.new(_contract(), balance)
	var before := session.design.duplicate()
	session.apply(BenchCommand.drill(&"pip_1_1", 3.0))
	var mid := session.design.duplicate()
	session.apply(BenchCommand.fill(&"pip_1_1", &"fill_lead"))
	session.apply(BenchCommand.shave(&"face_2", 0.2))
	check(session.apply(BenchCommand.undo()).ok, "undo shave")
	session.apply(BenchCommand.undo())
	check(session.design.is_equal(mid), "two undos return to the drill")
	session.apply(BenchCommand.undo())
	check(session.design.is_equal(before), "three undos return to blank")
	check(not session.apply(BenchCommand.undo()).ok, "nothing left to undo")


func test_group_is_one_undo_step() -> void:
	var session := BenchSession.new(_contract(), balance)
	session.begin_group()
	for depth in [0.5, 1.0, 1.5, 2.0]:
		check(session.apply(BenchCommand.drill(&"pip_1_1", depth)).ok, "hold step")
	session.end_group()
	check_near(session.clock_s, 2.0, 1e-9, "hold charged for the total depth")
	session.apply(BenchCommand.undo())
	check(session.design.is_equal(DieDesign.new()), "one undo removes the whole hold")


func test_reset_and_its_undo() -> void:
	var session := BenchSession.new(_contract(), balance)
	session.apply(BenchCommand.shave(&"face_1", 0.2))
	var worked := session.design.duplicate()
	check(session.apply(BenchCommand.reset()).ok, "reset")
	check(session.design.is_equal(DieDesign.new()), "blank after reset")
	check(not session.apply(BenchCommand.reset()).ok, "reset of a blank die is a no-op")
	session.apply(BenchCommand.undo())
	check(session.design.is_equal(worked), "undo brings the work back")


func test_durations_follow_rates() -> void:
	var session := BenchSession.new(_contract(), balance)
	check_near(session.apply(BenchCommand.drill(&"pip_1_1", 4.0)).duration_s, 4.0 / balance.drill_rate_mm_s, 1e-9, "drill")
	check_near(session.apply(BenchCommand.fill(&"pip_1_1", &"fill_tungsten")).duration_s, balance.pour_s, 1e-9, "pour")
	check_near(session.apply(BenchCommand.shave(&"face_2", 0.1)).duration_s, 0.1 / balance.shave_rate_mm_s, 1e-9, "shave")
	check_near(session.apply(BenchCommand.round_edge(&"edge_2_3", 0.6)).duration_s, 0.6 / balance.round_rate_mm_s, 1e-9, "round")
	check_near(session.apply(BenchCommand.bead_add()).duration_s, balance.bead_s, 1e-9, "bead")
	var total := 4.0 + balance.pour_s + 0.1 / balance.shave_rate_mm_s + 0.6 / balance.round_rate_mm_s + balance.bead_s
	check_near(session.clock_s, total, 1e-9, "clock is the sum")
	var before := session.clock_s
	session.apply(BenchCommand.undo())
	check_near(session.clock_s, before, 1e-9, "undo is free")


func test_locked_tools_rejected() -> void:
	var tools: Array[StringName] = [&"tool_drill"]
	var session := BenchSession.new(_contract(tools), balance)
	check(session.apply(BenchCommand.drill(&"pip_1_1", 1.0)).ok, "drill unlocked")
	var shave := session.apply(BenchCommand.shave(&"face_1", 0.1))
	check(not shave.ok and shave.reason == "locked", "shave locked")
	check(not session.apply(BenchCommand.fill(&"pip_1_1", &"fill_lead")).ok, "fill locked")
	check(not session.apply(BenchCommand.bead_add()).ok, "beads locked")
	check(not session.apply(BenchCommand.round_edge(&"edge_1_2", 0.5)).ok, "round locked")


func test_fill_rules() -> void:
	var session := BenchSession.new(_contract(), balance)
	check(not session.apply(BenchCommand.fill(&"pip_1_1", &"fill_lead")).ok, "cannot fill an undrilled site")
	session.apply(BenchCommand.drill(&"pip_1_1", 2.0))
	check(session.apply(BenchCommand.fill(&"pip_1_1", &"fill_lead")).ok, "fill drilled site")
	check(not session.apply(BenchCommand.drill(&"pip_1_1", 4.0)).ok, "a filled cavity cannot be drilled deeper")
	check(session.apply(BenchCommand.fill(&"pip_1_1", &"fill_tungsten")).ok, "refill with another material")


func test_preview_does_not_change_the_die() -> void:
	var session := BenchSession.new(_contract(), balance)
	var base := session.probabilities().duplicate()
	var preview := session.preview(BenchCommand.drill(&"pip_6_2", 3.0))
	check(session.design.is_equal(DieDesign.new()), "design untouched")
	check_near(session.clock_s, 0.0, 1e-12, "clock untouched")
	check(preview[5] > base[5], "drilling under the six raises the six")
	session.apply(BenchCommand.drill(&"pip_6_2", 3.0))
	for i in 6:
		check_near(session.probabilities()[i], preview[i], 1e-12, "preview equals result for face %d" % (i + 1))
