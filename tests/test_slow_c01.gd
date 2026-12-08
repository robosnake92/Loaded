extends TestCase

const ID := "c01_sixes"

var balance: BalanceDef = load("res://data/balance.tres")


func _contract() -> ContractDef:
	return ContractDef.load_file("res://data/contracts/%s.json" % ID, balance)


func test_solver_pays_c01_through_the_campaign() -> void:
	var result := CampaignRunner.run_solver(balance, 1)
	check(result.payouts.has(StringName(ID)), "the solver is paid c01")
	check(result.take > 0, "a real payout: $%d" % result.take)
	check_eq(result.stopped_at, &"c07_float", "stops at the first contract without a data file")
	var contract := _contract()
	check(result.seconds >= balance.arrival_s + balance.roll_base_s + balance.roll_per_roll_s * contract.rolls + balance.verdict_s,
			"the clock includes the forced durations (%.1f s)" % result.seconds)
	print("solver c01: $%d in %.1f s, %d attempt(s), caught %d" % [result.take, result.seconds, result.attempts, result.caught])


func test_fair_die_is_never_paid() -> void:
	var contract := _contract()
	for seed_value in 100:
		var run := BotRunner.play(contract, ScriptedBots.fair_commands(), balance, 500 + seed_value)
		check_eq(run.verdict.payout, 0, "seed %d: fair die earns $0" % seed_value)


func test_overload_caught_rate_matches_displayed_risk() -> void:
	var contract := _contract()
	var commands := ScriptedBots.overload_commands(contract, balance)
	var session := BenchSession.new(contract, balance)
	for cmd in commands:
		session.apply(cmd)
	var shown := session.catch_risk()
	var rate := BotRunner.caught_rate(contract, commands, balance, 2000, 9000)
	check(absf(rate - shown) <= 0.03, "caught %.3f vs displayed %.3f" % [rate, shown])


func test_a_design_over_the_band_is_caught_on_the_rolls() -> void:
	var contract := _contract()
	var commands := ScriptedBots.overload_commands(contract, balance)
	var caught_on_rolls := 0
	for seed_value in 200:
		var run := BotRunner.play(contract, commands, balance, 1200 + seed_value)
		if run.verdict.kind == Verdict.CAUGHT:
			check_eq(run.verdict.cause, &"cause_rolls", "the Floor Man only checks rolls")
			caught_on_rolls += 1
	check(caught_on_rolls > 0, "the overloaded die is caught at least once in 200 inspections")
	var heavy := DieDesign.new()
	for site in DieGeometry.sites_of_face(1):
		heavy.set_cavity(site, 7.0, &"fill_tungsten")
	heavy.beads = 8
	var session := BenchSession.new(contract, balance)
	session.load_design(heavy)
	var p := session.probabilities()
	var rolls := PackedInt32Array()
	for i in 30:
		rolls.append(1)
	var verdict := Verdict.result_for(p, session.mass(), contract, rolls, balance)
	check_eq(verdict.kind, Verdict.CAUGHT, "thirty ones are over the band")
	check_eq(verdict.cause, &"cause_rolls", "cause is the rolls")
	check_eq(verdict.face, 1, "the face that left the band")


func test_novice_result() -> void:
	var rows: Array[String] = []
	var cleared := 0
	var runs := 6
	for seed_value in runs:
		var result := CampaignRunner.run_novice_unit(balance, StringName(ID), 10 + seed_value)
		rows.append("seed %d: %s in %d attempt(s), %.0f s, caught %d" % [10 + seed_value,
				"cleared" if result.cleared else "NOT cleared", result.attempts, result.seconds, result.caught])
		if result.cleared:
			cleared += 1
	print("novice c01 (not tuned, reported only):\n  " + "\n  ".join(rows))
	check(cleared > 0, "the novice bot clears c01 at least once in %d tries" % runs)
