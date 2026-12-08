extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _contract(id: String) -> ContractDef:
	return ContractDef.load_file("res://data/contracts/%s.json" % id, balance)


func _tally_rolls(counts: Array[int]) -> PackedInt32Array:
	var rolls := PackedInt32Array()
	for face in 6:
		for i in counts[face]:
			rolls.append(face + 1)
	return rolls


func test_fair_die_earns_nothing() -> void:
	var contract := _contract("c00_test_rolls")
	var rolls := _tally_rolls([8, 8, 8, 8, 9, 9])
	var out := Verdict.result(DieDesign.new(), contract, rolls, balance)
	check_eq(out.kind, Verdict.UNPAID, "a fair die misses the paid line")
	check_eq(out.cause, &"cause_paid_line", "cause")
	check_eq(out.payout, 0, "no payout")
	check_near(out.edge_pts, 0.0, 1e-9, "no edge")


func test_rolls_cause_first() -> void:
	var contract := _contract("c00_test_scale")
	var shaved := DieDesign.new()
	shaved.shave[0] = 0.4
	var rolls := _tally_rolls([100, 40, 40, 40, 40, 40])
	var out := Verdict.result(shaved, contract, rolls, balance)
	check_eq(out.kind, Verdict.CAUGHT, "caught")
	check_eq(out.cause, &"cause_rolls", "rolls outrank the caliper")
	check_eq(out.face, 1, "names the face")
	check_eq(out.detail["count"], 100, "reports the count")


func test_physical_causes_in_order() -> void:
	var contract := _contract("c00_test_scale")
	var even := _tally_rolls([50, 50, 50, 50, 50, 50])
	var shaved := DieDesign.new()
	shaved.shave[1] = 0.4
	var caliper := Verdict.result(shaved, contract, even, balance)
	check_eq(caliper.cause, &"cause_caliper", "caliper")
	check_eq(caliper.detail["axis"], 0, "short axis is X")

	var offset := DieDesign.new()
	offset.set_cavity(&"pip_1_1", 7.0, &"fill_empty")
	offset.set_cavity(&"pip_3_1", 7.0, &"fill_empty")
	offset.set_cavity(&"pip_3_2", 7.0, &"fill_empty")
	offset.set_cavity(&"pip_3_3", 7.0, &"fill_empty")
	offset.set_cavity(&"pip_5_1", 7.0, &"fill_empty")
	offset.set_cavity(&"pip_5_5", 7.0, &"fill_empty")
	var mass := MassProps.compute(offset, balance)
	check(mass.float_offset > balance.float_max_mm, "setup shifts the centre of mass: %s" % mass.float_offset)
	var floating := Verdict.result(offset, contract, even, balance)
	check_eq(floating.cause, &"cause_float", "float outranks the scale")

	var heavy := DieDesign.new()
	heavy.beads = 8
	var scale := Verdict.result(heavy, contract, even, balance)
	check_eq(scale.cause, &"cause_scale", "scale")
	check_eq(scale.detail["over"], true, "over the range")

	var light := DieDesign.new()
	light.set_cavity(&"pip_3_2", 7.0, &"fill_empty")
	light.set_cavity(&"pip_4_2", 7.0, &"fill_empty")
	light.set_cavity(&"pip_1_1", 7.0, &"fill_empty")
	light.set_cavity(&"pip_5_3", 7.0, &"fill_empty")
	var light_mass := MassProps.compute(light, balance)
	if absf(light_mass.mass_g - balance.scale_g) > balance.scale_tol_g and light_mass.float_offset <= balance.float_max_mm:
		check_eq(Verdict.result(light, contract, even, balance).detail["over"], false, "under the range")


func test_paid_payout_rounds() -> void:
	var contract := _contract("c00_test_rolls")
	var p := PackedFloat64Array([0.15, 0.15, 0.15, 0.15, 0.15, 0.25])
	var mass := MassProps.compute(DieDesign.new(), balance)
	var rolls := _tally_rolls([7, 7, 7, 7, 7, 15])
	var out := Verdict.result_for(p, mass, contract, rolls, balance)
	check_eq(out.kind, Verdict.PAID, "paid")
	check_near(out.edge_pts, (0.25 - 1.0 / 6.0) * 100.0, 1e-9, "edge")
	check_eq(out.payout, int(round(50.0 * out.edge_pts)), "payout = rate x edge, rounded")


func test_hold_floor_cause() -> void:
	var contract := _contract("c00_test_rolls")
	contract.hold.append({"face": 1, "floor": 16.0})
	var p := PackedFloat64Array([0.12, 0.15, 0.15, 0.15, 0.15, 0.28])
	var mass := MassProps.compute(DieDesign.new(), balance)
	var rolls := _tally_rolls([6, 8, 8, 8, 8, 12])
	var out := Verdict.result_for(p, mass, contract, rolls, balance)
	check_eq(out.kind, Verdict.UNPAID, "unpaid")
	check_eq(out.cause, &"cause_hold_floor", "hold floor named")
	check_eq(out.face, 1, "on the ones")


func test_lines_are_judged_on_the_displayed_percent() -> void:
	check(Verdict.meets(0.1796, 18.0), "17.96% is drawn as 18.0% and meets an 18.0% line")
	check(not Verdict.meets(0.1794, 18.0), "17.94% is drawn as 17.9% and misses it")
	check(Verdict.meets(0.18, 18.0), "exactly on the line")
	check(Verdict.meets(0.1750, 17.5), "a half-percent line")
