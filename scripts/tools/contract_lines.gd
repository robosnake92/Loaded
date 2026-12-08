extends SceneTree

# Prints, for each authored contract, the solver's best reachable probabilities at the risk cap
# with the contract's tools and with the tools before its new one, plus the paid line rule 5 gives.
# Usage: godot --headless --audio-driver Dummy -s scripts/tools/contract_lines.gd -- c02_ones c03_fives


func _initialize() -> void:
	var balance := load("res://data/balance.tres") as BalanceDef
	var ids: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		ids.append(arg)
	for id in ids:
		var contract := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		print("%s (%s, N %d)" % [id, contract.inspector, contract.rolls])
		_report(balance, contract, contract.tools, "all tools")
		if contract.new_item.begins_with("tool_"):
			var before: Array[StringName] = []
			for tool in contract.tools:
				if str(tool) != contract.new_item:
					before.append(tool)
			_report(balance, contract, before, "without " + contract.new_item)
	quit(0)


func _report(balance: BalanceDef, contract: ContractDef, tools: Array[StringName], label: String) -> void:
	var spec := DesignSearch.spec_from_contract(contract, tools)
	spec.lines = {}
	for entry in contract.hold:
		spec.lines[int(entry["face"])] = float(entry["floor"])
	var cells: Array[String] = []
	var outcome: DesignSearch.Outcome
	if contract.favour.size() == 1:
		outcome = DesignSearch.new(balance).search(spec, 1, balance.solver_time_budget_s)
		cells.append(_cell(contract, 0, outcome.probabilities[int(contract.favour[0]["face"]) - 1] * 100.0))
	else:
		# Several favoured faces: the highest common level every one of them can reach.
		var low := 16.7
		var high := 26.0
		while high - low > 0.1:
			var mid := (low + high) / 2.0
			for entry in contract.favour:
				spec.lines[int(entry["face"])] = mid
			var trial := DesignSearch.new(balance).search(spec, 1, balance.solver_time_budget_s)
			if trial.feasible:
				low = mid
				outcome = trial
			else:
				high = mid
		if outcome == null:
			print("  %-24s no common level above 16.7 is reachable" % label)
			return
		for i in contract.favour.size():
			cells.append(_cell(contract, i, outcome.probabilities[int(contract.favour[i]["face"]) - 1] * 100.0))
	for entry in contract.hold:
		cells.append("hold %d at %.2f (floor %.1f)" % [int(entry["face"]), outcome.probabilities[int(entry["face"]) - 1] * 100.0, float(entry["floor"])])
	print("  %-24s risk %.3f feasible %s | %s" % [label, outcome.risk, outcome.feasible, " | ".join(cells)])


func _cell(contract: ContractDef, index: int, best: float) -> String:
	var rule5 := floorf((best - 1.5) / 0.5) * 0.5
	return "face %d best %.2f -> rule 5 %.1f (line %.1f)" % [int(contract.favour[index]["face"]), best, rule5, float(contract.favour[index]["paid_line"])]
