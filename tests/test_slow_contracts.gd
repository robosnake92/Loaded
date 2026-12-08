extends TestCase

const IDS: Array[String] = ["c01_sixes", "c02_ones", "c03_fives", "c04_caliper", "c05_pair", "c06_hold",
		"c07_float", "c08_corners", "c09_doubles", "c10_scale", "c11_bead", "c12_final"]
const NEEDS_NEW_TOOL: Array[String] = ["c02_ones", "c05_pair", "c08_corners"]
const BITES_ON_PREVIOUS: Dictionary = {"c07_float": ["c06_hold", &"check_float"], "c10_scale": ["c09_doubles", &"check_scale"]}

var balance: BalanceDef = load("res://data/balance.tres")
var _rows: Array[String] = []


func _contract(id: String) -> ContractDef:
	return ContractDef.load_file("res://data/contracts/%s.json" % id, balance)


func _solve(contract: ContractDef, tools: Array[StringName] = []) -> DesignSearch.Outcome:
	return DesignSearch.new(balance).search(DesignSearch.spec_from_contract(contract, tools), 1, balance.solver_time_budget_s)


func test_rules_hold_for_every_authored_contract() -> void:
	print("contract      edge   risk  payout solve_s bot_s fair$ overload(caught/shown) solver_caught novice(attempts)")
	for id in IDS:
		var contract := _contract(id)
		var outcome := _solve(contract)
		check(outcome.feasible, "%s rule 1: the solver meets every line at risk %.3f" % [id, outcome.risk])
		check(outcome.risk <= 0.08, "%s rule 1: risk %.3f within 8%%" % [id, outcome.risk])

		var commands := SolverBot.commands_for(outcome.design)
		var run := BotRunner.play(contract, commands, balance, 41)
		check(run.verdict.payout > 0 or run.verdict.kind == Verdict.CAUGHT, "%s solver is paid or unlucky" % id)
		var paid := 0
		for seed_value in 20:
			if BotRunner.play(contract, commands, balance, 300 + seed_value).verdict.payout > 0:
				paid += 1
		check(paid >= 16, "%s the solver design is paid in %d of 20 inspections" % [id, paid])

		if NEEDS_NEW_TOOL.has(id):
			var before: Array[StringName] = []
			for tool in contract.tools:
				if str(tool) != contract.new_item:
					before.append(tool)
			check(not _solve(contract, before).feasible, "%s rule 3: infeasible without %s" % [id, contract.new_item])

		var fair := BotRunner.play(contract, ScriptedBots.fair_commands(), balance, 41)
		check_eq(fair.verdict.payout, 0, "%s rule 6: the fair die earns $0" % id)
		for seed_value in 30:
			check_eq(BotRunner.play(contract, ScriptedBots.fair_commands(), balance, 700 + seed_value).verdict.payout, 0, "%s fair $0, seed %d" % [id, seed_value])

		var overload := ScriptedBots.overload_commands(contract, balance)
		var overload_session := BenchSession.new(contract, balance)
		for cmd in overload:
			overload_session.apply(cmd)
		var shown := overload_session.catch_risk()
		var rate := BotRunner.caught_rate(contract, overload, balance, 2000, 9000)
		check(absf(rate - shown) <= 0.03, "%s rule 7: overload caught %.3f vs shown %.3f" % [id, rate, shown])
		var solver_session := BenchSession.new(contract, balance)
		for cmd in commands:
			solver_session.apply(cmd)
		var solver_rate := BotRunner.caught_rate(contract, commands, balance, 2000, 500)
		check(absf(solver_rate - solver_session.catch_risk()) <= 0.03,
				"%s rule 7: solver caught %.3f vs shown %.3f" % [id, solver_rate, solver_session.catch_risk()])

		var attempts: Array[String] = []
		for seed_value in 3:
			var novice := CampaignRunner.run_novice_unit(balance, StringName(id), 10 + seed_value)
			attempts.append("%d%s" % [novice.attempts, "" if novice.cleared else "x"])
		print("%-13s %5.2f  %5.3f  %6d  %6.1f %6.1f %5d  %.3f / %.3f      %.3f        %s" % [id, outcome.edge_pts, outcome.risk,
				run.verdict.payout, outcome.seconds, run.session.clock_s, fair.verdict.payout, rate, shown, solver_rate, ",".join(attempts)])


func test_new_check_fails_the_previous_solver_design() -> void:
	for id in BITES_ON_PREVIOUS:
		var previous := _contract(BITES_ON_PREVIOUS[id][0])
		var contract := _contract(id)
		var design := _solve(previous).design
		var readings := Inspection.readings(MassProps.compute(design, balance))
		var passes := Inspection.check_passes(contract.inspector, readings, balance)
		check_eq(passes.get(BITES_ON_PREVIOUS[id][1], true), false, "%s rule 4: the design for %s fails %s" % [id, previous.id, BITES_ON_PREVIOUS[id][1]])


func test_solver_campaign_reaches_the_ending() -> void:
	var result := CampaignRunner.run_solver(balance, 1)
	for id in IDS:
		check(result.payouts.has(StringName(id)), "the solver is paid %s" % id)
	check(result.cleared, "the solver campaign reaches the ending")
	print("solver campaign: $%d in %.0f s, %d attempts, caught %d" % [result.take, result.seconds, result.attempts, result.caught])
