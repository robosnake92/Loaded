extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func test_fixtures_load_clean() -> void:
	for id in ["c00_test_rolls", "c00_test_caliper", "c00_test_float", "c00_test_scale"]:
		var def := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		check(def.errors.is_empty(), "%s: %s" % [id, "; ".join(def.errors)])
		check_eq(def.id, StringName(id), "id")
		check_eq(def.tools.size(), 5, "%s has all five tools" % id)
	var scale := ContractDef.load_file("res://data/contracts/c00_test_scale.json", balance)
	check_eq(scale.inspector, &"insp_commissioner", "scale fixture inspector")
	check_eq(scale.rolls, 300, "scale fixture rolls")


func _valid() -> Dictionary:
	return {"id": "c_x", "inspector": "insp_floor", "rolls": 30, "favour": [{"face": 6, "paid_line": 18.0}],
			"hold": [], "tools": ["tool_drill"], "hints": []}


func test_validation_reports_errors_as_values() -> void:
	check(ContractDef.from_dict(_valid(), balance).errors.is_empty(), "baseline is valid")
	var bad_inspector := _valid()
	bad_inspector["inspector"] = "insp_nobody"
	check(not ContractDef.from_dict(bad_inspector, balance).errors.is_empty(), "unknown inspector")
	var bad_face := _valid()
	bad_face["favour"] = [{"face": 7, "paid_line": 18.0}]
	check(not ContractDef.from_dict(bad_face, balance).errors.is_empty(), "face 7")
	var low_line := _valid()
	low_line["favour"] = [{"face": 6, "paid_line": 16.0}]
	check(not ContractDef.from_dict(low_line, balance).errors.is_empty(), "paid line under 16.67")
	var high_line := _valid()
	high_line["favour"] = [{"face": 6, "paid_line": 41.0}]
	check(not ContractDef.from_dict(high_line, balance).errors.is_empty(), "paid line over 40")
	var no_favour := _valid()
	no_favour["favour"] = []
	check(not ContractDef.from_dict(no_favour, balance).errors.is_empty(), "no favoured face")
	var bad_tool := _valid()
	bad_tool["tools"] = ["tool_hammer"]
	check(not ContractDef.from_dict(bad_tool, balance).errors.is_empty(), "unknown tool")
	check(not ContractDef.load_file("res://data/contracts/missing.json", balance).errors.is_empty(), "missing file")


func test_hint_validation() -> void:
	var good := _valid()
	good["hints"] = [{"key": "h1", "anchor": "pip:pip_6_1", "trigger": "start", "dismiss": "hold_ended"},
			{"key": "h2", "anchor": "com_dot", "trigger": "after_first:tool_drill", "dismiss": "dot_moved"}]
	check(ContractDef.from_dict(good, balance).errors.is_empty(), "good hints")
	for bad_anchor in ["pip:pip_9_9", "gauge:check_rolls", "wheel", "face:7", "edge:edge_1_6"]:
		var data := _valid()
		data["hints"] = [{"key": "h", "anchor": bad_anchor, "trigger": "start", "dismiss": "timeout"}]
		check(not ContractDef.from_dict(data, balance).errors.is_empty(), "anchor %s rejected" % bad_anchor)
	var bad_trigger := _valid()
	bad_trigger["hints"] = [{"key": "h", "anchor": "band", "trigger": "later", "dismiss": "timeout"}]
	check(not ContractDef.from_dict(bad_trigger, balance).errors.is_empty(), "bad trigger")
	var bad_dismiss := _valid()
	bad_dismiss["hints"] = [{"key": "h", "anchor": "band", "trigger": "start", "dismiss": "never"}]
	check(not ContractDef.from_dict(bad_dismiss, balance).errors.is_empty(), "bad dismissal")
