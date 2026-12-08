extends SceneTree



func _contract_ids() -> Array[String]:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at("res://data/contracts"):
		if file.ends_with(".json"):
			ids.append(file.get_basename())
	ids.sort()
	return ids


func _initialize() -> void:
	var balance := load("res://data/balance.tres") as BalanceDef
	print("contract            solver_edge  risk   payout  solve_s  bot_s   fair$  overload_caught/shown  solver_caught")
	for id in _contract_ids():
		var contract := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		var outcome := DesignSearch.new(balance).search(DesignSearch.spec_from_contract(contract), 1, balance.solver_time_budget_s)
		var commands := SolverBot.commands_for(outcome.design)
		var run := BotRunner.play(contract, commands, balance, 41)
		var fair := BotRunner.play(contract, ScriptedBots.fair_commands(), balance, 41)
		var overload := ScriptedBots.overload_commands(contract, balance)
		var overload_session := BenchSession.new(contract, balance)
		for cmd in overload:
			overload_session.apply(cmd)
		print("%-19s %8.2f   %5.3f  %6d  %7.1f  %6.1f  %5d  %.3f / %.3f          %.3f" % [
			id, outcome.edge_pts, outcome.risk, run.verdict.payout, outcome.seconds, run.session.clock_s,
			fair.verdict.payout, BotRunner.caught_rate(contract, overload, balance, 2000, 9000),
			overload_session.catch_risk(), BotRunner.caught_rate(contract, commands, balance, 2000, 500)])
		print("   design: ", JSON.stringify(outcome.design.to_dict()))
	quit(0)
