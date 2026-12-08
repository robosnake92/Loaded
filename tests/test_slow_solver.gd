extends TestCase

const FIXTURES: Array[String] = ["c00_test_rolls", "c00_test_caliper", "c00_test_float", "c00_test_scale"]

var balance: BalanceDef = load("res://data/balance.tres")


func test_solver_meets_every_fixture() -> void:
	for id in FIXTURES:
		var contract := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		var spec := DesignSearch.spec_from_contract(contract)
		var outcome := DesignSearch.new(balance).search(spec, 1, balance.solver_time_budget_s)
		check(outcome.seconds <= balance.solver_time_budget_s + 1.0, "%s: took %.1f s" % [id, outcome.seconds])
		check(outcome.feasible, "%s: feasible (risk %.3f, p %s)" % [id, outcome.risk, outcome.probabilities])
		check(outcome.risk <= 0.08, "%s: exact risk %.3f" % [id, outcome.risk])

		var commands := SolverBot.commands_for(outcome.design)
		var run := BotRunner.play(contract, commands, balance, 41)
		check_eq(run.command_failures, 0, "%s: every command applies" % id)
		check(run.session.design.is_equal(outcome.design), "%s: replay matches the searched design" % id)
		check_near(run.risk, outcome.risk, 1e-9, "%s: session risk equals the search's" % id)

		var rate := BotRunner.caught_rate(contract, commands, balance, 2000, 500)
		check(absf(rate - outcome.risk) <= 0.03, "%s: solver design caught %.3f vs displayed %.3f" % [id, rate, outcome.risk])


func test_solver_designs_are_paid_most_of_the_time() -> void:
	for id in FIXTURES:
		var contract := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		var outcome := DesignSearch.new(balance).search(DesignSearch.spec_from_contract(contract), 1, balance.solver_time_budget_s)
		var commands := SolverBot.commands_for(outcome.design)
		var paid := 0
		for seed_value in 200:
			if BotRunner.play(contract, commands, balance, 7000 + seed_value).verdict.kind == Verdict.PAID:
				paid += 1
		check(paid >= 200 - 2 - int(ceil(200.0 * outcome.risk * 2.0)), "%s paid %d/200 at risk %.3f" % [id, paid, outcome.risk])


func test_dp_matches_monte_carlo_at_300_rolls() -> void:
	var p := Calibration.probabilities(Calibration.k2_design(balance), balance)
	var limits := Inspection.band(300, 3.0)
	var exact := Inspection.pass_probability(p, 300, limits.x, limits.y)
	var passes := 0
	var trials := 5000
	for trial in trials:
		var tally := Inspection.tally(Inspection.roll(p, 300, 31 + trial))
		var inside := true
		for count in tally:
			if count < limits.x or count > limits.y:
				inside = false
				break
		if inside:
			passes += 1
	check_near(exact * 100.0, float(passes) / float(trials) * 100.0, 1.5, "N=300 pass probability")
