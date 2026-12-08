extends SceneTree

# Prints, for each fixture contract, the best reachable edge at risk <= 8% with no paid line.


func _initialize() -> void:
	var balance := load("res://data/balance.tres") as BalanceDef
	for id in ["c00_test_rolls", "c00_test_caliper", "c00_test_float", "c00_test_scale"]:
		var contract := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		var spec := DesignSearch.spec_from_contract(contract)
		spec.lines.clear()
		var outcome := DesignSearch.new(balance).search(spec, 1, balance.solver_time_budget_s)
		var shown := PackedStringArray()
		for p in outcome.probabilities:
			shown.append("%.2f" % (p * 100.0))
		print("%s edge %.2f risk %.3f p [%s] evals %d %.1fs" % [id, outcome.edge_pts, outcome.risk,
				", ".join(shown), outcome.evaluations, outcome.seconds])
		print("   ", JSON.stringify(outcome.design.to_dict()))
	quit(0)
