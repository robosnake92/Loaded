extends TestCase

const FIXTURES: Array[String] = ["c00_test_rolls", "c00_test_caliper", "c00_test_float", "c00_test_scale"]

var balance: BalanceDef = load("res://data/balance.tres")


func _contract(id: String) -> ContractDef:
	return ContractDef.load_file("res://data/contracts/%s.json" % id, balance)


func test_fair_bot_earns_nothing() -> void:
	for id in FIXTURES:
		var contract := _contract(id)
		var run := BotRunner.play(contract, ScriptedBots.fair_commands(), balance, 5)
		check_eq(run.verdict.payout, 0, "%s: fair die earns $0" % id)
		check(run.verdict.kind != Verdict.PAID, "%s: fair die is never paid" % id)


func test_overload_caught_rate_matches_displayed_risk() -> void:
	for id in FIXTURES:
		var contract := _contract(id)
		var commands := ScriptedBots.overload_commands(contract, balance)
		var session := BenchSession.new(contract, balance)
		for cmd in commands:
			session.apply(cmd)
		var shown := session.catch_risk()
		var rate := BotRunner.caught_rate(contract, commands, balance, 2000, 9000)
		check(absf(rate - shown) <= 0.03, "%s: caught %.3f vs displayed %.3f" % [id, rate, shown])


func test_solver_commands_rebuild_the_design() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var design := DieDesign.new()
	design.set_cavity(&"pip_6_1", 5.0, &"fill_empty")
	design.set_cavity(&"pip_1_1", 7.0, &"fill_tungsten")
	design.shave[1] = 0.15
	design.set_round(&"edge_2_3", 0.5)
	design.beads = 3
	var session := BenchSession.new(_contract("c00_test_scale"), balance)
	for cmd in SolverBot.commands_for(design):
		check(session.apply(cmd).ok, "command %s %s applies" % [cmd.kind, cmd.target])
	check(session.design.is_equal(design), "replayed design equals the original")


func test_run_clock_counts_forced_time() -> void:
	var contract := _contract("c00_test_rolls")
	var run := BotRunner.play(contract, ScriptedBots.fair_commands(), balance, 5)
	var expected_inspection := balance.roll_base_s + balance.roll_per_roll_s * contract.rolls + balance.verdict_s
	check_near(run.inspection_seconds, expected_inspection, 1e-9, "inspection and verdict seconds")
	check_near(run.session.clock_s, balance.action_s * 2.0 + balance.arrival_s + expected_inspection, 1e-9, "total clock")
