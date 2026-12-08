extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _contract(id: String) -> ContractDef:
	return ContractDef.load_file("res://data/contracts/%s.json" % id, balance)


func test_c01_sequence_lasts_six_and_a_half_seconds() -> void:
	var contract := _contract("c01_sixes")
	var session := BenchSession.new(contract, balance)
	var rolls := Inspection.roll(session.probabilities(), contract.rolls, 5)
	var sequence := InspectionSequence.build(contract, rolls, session.readings(), balance)
	check_near(sequence.total_s, 6.5, 1e-9, "N = 30 inspection")
	check_near(sequence.total_s + balance.verdict_s, 9.5, 1e-9, "plus the verdict stamp time")
	check_eq(sequence.parts.size(), 1, "rolls only for the Floor Man")


func test_parts_follow_the_inspectors_checks() -> void:
	var expected := {"c00_test_rolls": 1, "c00_test_caliper": 2, "c00_test_float": 3, "c00_test_scale": 4}
	for id in expected:
		var contract := _contract(id)
		var session := BenchSession.new(contract, balance)
		var rolls := PackedInt32Array()
		var per_face := contract.rolls / 6
		for face in range(1, 7):
			for i in per_face:
				rolls.append(face)
		var sequence := InspectionSequence.build(contract, rolls, session.readings(), balance)
		check_eq(sequence.parts.size(), expected[id], "%s parts" % id)
		check_eq(sequence.failed_check, &"", "%s fair die passes" % id)


func test_first_failing_check_ends_the_sequence() -> void:
	var contract := _contract("c00_test_scale")
	var design := DieDesign.new()
	design.shave[0] = 0.4
	var session := BenchSession.new(contract, balance)
	session.load_design(design)
	var rolls := PackedInt32Array()
	for face in range(1, 7):
		for i in 50:
			rolls.append(face)
	var sequence := InspectionSequence.build(contract, rolls, session.readings(), balance)
	check_eq(sequence.failed_check, &"check_caliper", "caliper fails first")
	check_eq(sequence.parts.size(), 2, "roll phase then the caliper only")
	var tail: Dictionary = sequence.parts[1]
	check_near(sequence.total_s, balance.roll_base_s + balance.roll_per_roll_s * 300.0 + balance.caliper_s, 1e-9, "total")
	check_eq(tail["kind"], &"check_caliper", "last part")


func test_failed_rolls_skip_the_checks() -> void:
	var contract := _contract("c00_test_scale")
	var session := BenchSession.new(contract, balance)
	var rolls := PackedInt32Array()
	for i in 300:
		rolls.append(6)
	var sequence := InspectionSequence.build(contract, rolls, session.readings(), balance)
	check_eq(sequence.failed_check, &"check_rolls", "rolls fail")
	check_eq(sequence.parts.size(), 1, "stops after the roll phase")


func test_tally_climbs_evenly_and_matches_the_rolls() -> void:
	var contract := _contract("c01_sixes")
	var session := BenchSession.new(contract, balance)
	var rolls := Inspection.roll(session.probabilities(), contract.rolls, 9)
	var sequence := InspectionSequence.build(contract, rolls, session.readings(), balance)
	check_eq(sequence.rolls_shown(), 0, "nothing at the start")
	sequence.advance(sequence.total_s * 0.5)
	check_eq(sequence.rolls_shown(), 15, "half the rolls at half time")
	check_eq(sequence.tally_now(), Inspection.tally(rolls.slice(0, 15)), "tally of the first rolls")
	sequence.advance(sequence.total_s)
	check(sequence.finished(), "finished")
	check_eq(sequence.rolls_shown(), 30, "all rolls at the end")
