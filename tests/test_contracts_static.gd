extends TestCase

# id, inspector, rolls, favoured faces, held faces, new item
const CATALOG := [
	["c01_sixes", &"insp_floor", 30, [6], [], "tool_drill"],
	["c02_ones", &"insp_floor", 40, [1], [], "tool_fill"],
	["c03_fives", &"insp_floor", 50, [5], [], ""],
	["c04_caliper", &"insp_machinist", 60, [4], [], "check_caliper"],
	["c05_pair", &"insp_machinist", 80, [1, 6], [], "tool_shave"],
	["c06_hold", &"insp_machinist", 100, [6], [1], "hold"],
	["c07_float", &"insp_chemist", 120, [3], [], "check_float"],
	["c08_corners", &"insp_chemist", 150, [2], [], "tool_round"],
	["c09_doubles", &"insp_chemist", 180, [1, 6], [], ""],
	["c10_scale", &"insp_commissioner", 200, [4], [], "check_scale"],
	["c11_bead", &"insp_commissioner", 250, [5], [], "tool_counterweight"],
	["c12_final", &"insp_commissioner", 300, [6], [1], ""],
]
const ORDER: Array[String] = ["c01_sixes", "c02_ones", "c03_fives", "c04_caliper", "c05_pair", "c06_hold",
		"c07_float", "c08_corners", "c09_doubles", "c10_scale", "c11_bead", "c12_final"]

var balance: BalanceDef = load("res://data/balance.tres")


func test_order_lists_the_twelve_contracts() -> void:
	var order := Campaign.load_order()
	check_eq(order.size(), ORDER.size(), "twelve ids")
	for i in mini(order.size(), ORDER.size()):
		check_eq(str(order[i]), ORDER[i], "order slot %d" % i)


func test_authored_contracts_match_the_catalog() -> void:
	for row in CATALOG:
		var id: String = row[0]
		var def := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		check(def.errors.is_empty(), "%s loads clean: %s" % [id, "; ".join(def.errors)])
		check_eq(def.id, StringName(id), "%s id" % id)
		check_eq(def.inspector, row[1], "%s inspector" % id)
		check_eq(def.rolls, row[2], "%s rolls" % id)
		var favoured: Array = []
		for entry in def.favour:
			favoured.append(int(entry["face"]))
			check(float(entry["paid_line"]) >= 100.0 / 6.0 + 1.0, "%s paid line at least a point over fair" % id)
		check_eq(favoured, row[3], "%s favoured faces" % id)
		var held: Array = []
		for entry in def.hold:
			held.append(int(entry["face"]))
		check_eq(held, row[4], "%s held faces" % id)
		check_eq(def.new_item, row[5], "%s new item" % id)
		if row[5].begins_with("tool_"):
			check(def.has_tool(StringName(row[5])), "%s has its new tool" % id)
		check(Strings.NEW_ITEM_NAMES.has(row[5]) or row[5] == "", "%s new-item name" % id)


func test_cards_and_hints_are_valid() -> void:
	for row in CATALOG:
		var def := ContractDef.load_file("res://data/contracts/%s.json" % row[0], balance)
		check(Strings.CLIENT_LINES.has(def.client_key), "%s client line exists" % def.id)
		check(str(Strings.CLIENT_LINES.get(def.client_key, "")).length() < 70, "%s client line under 70" % def.id)
		check(def.hints.size() <= 3, "%s at most three hints" % def.id)
		for hint in def.hints:
			check(Strings.HINTS.has(hint["key"]), "%s text for %s" % [def.id, hint["key"]])
			check(str(Strings.HINTS.get(hint["key"], "")).length() < 60, "%s under 60 characters" % hint["key"])
			check(ContractDef.valid_anchor(str(hint["anchor"])), "%s anchor %s" % [def.id, hint["anchor"]])
		for target in def.bench_start.get("pulse", []):
			check(DieGeometry.is_site(StringName(target)) or str(target).begins_with("face_") or DieGeometry.EDGE_IDS.has(StringName(target)),
					"%s pulse target %s" % [def.id, target])


func test_each_new_gauge_or_floor_is_anchored() -> void:
	var caliper := ContractDef.load_file("res://data/contracts/c04_caliper.json", balance)
	check_eq(str(caliper.hints[0]["anchor"]), "gauge:check_caliper", "c04 hint sits on the caliper gauge")
	var hold := ContractDef.load_file("res://data/contracts/c06_hold.json", balance)
	check_eq(str(hold.hints[0]["anchor"]), "hold_floor:1", "c06 hint sits on the one's floor")
