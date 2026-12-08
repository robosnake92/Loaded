extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _fair() -> PackedFloat64Array:
	return PackedFloat64Array([1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0, 1.0 / 6.0])


func test_bands() -> void:
	check_eq(Inspection.band(30, 3.0), Vector2i(0, 11), "band 30")
	check_eq(Inspection.band(300, 3.0), Vector2i(31, 69), "band 300")


func test_fair_die_catch_risk() -> void:
	check_near(Inspection.roll_risk(_fair(), 30, 3.0) * 100.0, 1.2, 0.1, "risk at 30")
	check_near(Inspection.roll_risk(_fair(), 300, 3.0) * 100.0, 1.5, 0.1, "risk at 300")



func test_pass_probability_edge_cases() -> void:
	check_near(Inspection.pass_probability(_fair(), 30, 0, 30), 1.0, 1e-9, "wide band always passes")
	var log_factorial := func(k: int) -> float:
		var total := 0.0
		for i in range(2, k + 1):
			total += log(float(i))
		return total
	var exact := exp(log_factorial.call(12) - 6.0 * log_factorial.call(2) - 12.0 * log(6.0))
	check_near(Inspection.pass_probability(_fair(), 12, 2, 2), exact, 1e-9, "every face exactly twice")


func test_dp_matches_monte_carlo() -> void:
	var designs: Array[DieDesign] = []
	var counts: Array[int] = [60, 90, 120, 60, 100]
	var blank := DieDesign.new()
	designs.append(blank)
	designs.append(Calibration.k1_design(balance))
	designs.append(Calibration.k2_design(balance))
	designs.append(Calibration.k3_design(balance))
	designs.append(Calibration.k4_design(balance))
	for i in designs.size():
		var p := Calibration.probabilities(designs[i], balance)
		var n := counts[i]
		var limits := Inspection.band(n, 3.0)
		var exact := Inspection.pass_probability(p, n, limits.x, limits.y)
		var passes := 0
		var trials := 20000
		for trial in trials:
			var tally := Inspection.tally(Inspection.roll(p, n, 1000 + trial))
			var inside := true
			for count in tally:
				if count < limits.x or count > limits.y:
					inside = false
					break
			if inside:
				passes += 1
		check_near(exact * 100.0, float(passes) / float(trials) * 100.0, 1.0, "design %d pass probability" % i)


func test_approximation_tracks_exact() -> void:
	var p := Calibration.probabilities(Calibration.k2_design(balance), balance)
	var exact := Inspection.roll_risk(p, 150, 3.0)
	var approx := Inspection.approx_roll_risk(p, 150, 3.0)
	check(absf(exact - approx) < 0.25 * exact + 0.002, "approx %s vs exact %s" % [approx, exact])


func test_roll_is_seeded() -> void:
	var p := Calibration.probabilities(Calibration.k1_design(balance), balance)
	var a := Inspection.roll(p, 200, 77)
	var b := Inspection.roll(p, 200, 77)
	var c := Inspection.roll(p, 200, 78)
	check(a == b, "same seed gives identical rolls")
	check(a != c, "different seeds differ")
	check_eq(Inspection.tally(a), Inspection.tally(b), "same tallies")
	var total := 0
	for count in Inspection.tally(a):
		total += count
	check_eq(total, 200, "tally sums to n")


func test_seed_derivation() -> void:
	check_eq(Inspection.inspection_seed(&"c01", 1, 5), Inspection.inspection_seed(&"c01", 1, 5), "stable")
	check(Inspection.inspection_seed(&"c01", 1, 5) != Inspection.inspection_seed(&"c01", 2, 5), "attempt matters")
	check(Inspection.inspection_seed(&"c01", 1, 5, 0) != Inspection.inspection_seed(&"c01", 1, 5), "practice differs")


func test_physical_checks() -> void:
	var shaved := DieDesign.new()
	shaved.shave[0] = 0.4
	var readings := Inspection.readings(MassProps.compute(shaved, balance))
	var machinist := Inspection.check_passes(&"insp_machinist", readings, balance)
	check_eq(machinist.get(&"check_caliper"), false, "0.4 mm flat fails the caliper")
	check(not machinist.has(&"check_float"), "machinist has no float check")
	check_near(Inspection.catch_risk(_fair(), 100, &"insp_machinist", readings, balance), 1.0, 1e-12, "failed gauge = 100%")
	var floor_checks := Inspection.check_passes(&"insp_floor", readings, balance)
	check(floor_checks.is_empty(), "floor man has no physical checks")
	var blank := Inspection.readings(MassProps.compute(DieDesign.new(), balance))
	for check_id in Inspection.check_passes(&"insp_commissioner", blank, balance).values():
		check(check_id, "blank passes every check")
