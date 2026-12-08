class_name Campaign extends RefCounted

const ORDER_PATH := "res://data/contract_order.json"
const SECTION := "campaign"

# Inspectors of the planned contracts, used for sets whose data file does not exist yet.
const PLANNED_INSPECTORS := {
	&"c01_sixes": &"insp_floor", &"c02_ones": &"insp_floor", &"c03_fives": &"insp_floor",
	&"c04_caliper": &"insp_machinist", &"c05_pair": &"insp_machinist", &"c06_hold": &"insp_machinist",
	&"c07_float": &"insp_chemist", &"c08_corners": &"insp_chemist", &"c09_doubles": &"insp_chemist",
	&"c10_scale": &"insp_commissioner", &"c11_bead": &"insp_commissioner", &"c12_final": &"insp_commissioner",
}

enum Outcome { NONE, ADVANCED, KEPT, RESTARTED, COMPLETE }

var order: Array[StringName] = []
var inspectors: Array[StringName] = []
var index := 0
var take := 0
var payouts: Dictionary = {}
var edges: Dictionary = {}
var attempts: Dictionary = {}
var caught_total := 0
var save_seed := 0
var clock_s := 0.0
var complete := false
var forfeited := 0


static func load_order() -> Array[StringName]:
	var out: Array[StringName] = []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(ORDER_PATH)) == OK and typeof(json.data) == TYPE_ARRAY:
		for entry in json.data:
			out.append(StringName(str(entry)))
	return out


# A campaign over `order`; `inspector_of` maps a contract id to its inspector so sets (runs of
# contracts under one inspector) are known even for contracts without a data file.
static func create(order_in: Array[StringName], inspector_of: Dictionary, seed_in: int) -> Campaign:
	var campaign := Campaign.new()
	campaign.order = order_in.duplicate()
	for id in order_in:
		campaign.inspectors.append(StringName(str(inspector_of.get(id, ""))))
	campaign.save_seed = seed_in
	return campaign


func current_id() -> StringName:
	return order[index] if index < order.size() else &""


func set_start(i: int) -> int:
	var start := i
	while start > 0 and inspectors[start - 1] == inspectors[i] and inspectors[i] != &"":
		start -= 1
	return start


func attempts_for(id: StringName) -> int:
	return int(attempts.get(id, 0))


func note_attempt(id: StringName) -> void:
	attempts[id] = attempts_for(id) + 1


func set_take_at_risk() -> int:
	var total := 0
	for i in range(set_start(index), index):
		total += int(payouts.get(order[i], 0))
	return total


# Applies a verdict to the current contract and returns what happens next.
func record(verdict: Verdict.Result) -> Outcome:
	var id := current_id()
	if id == &"":
		return Outcome.NONE
	match verdict.kind:
		Verdict.PAID:
			payouts[id] = verdict.payout
			edges[id] = verdict.edge_pts
			take += verdict.payout
			index += 1
			if index >= order.size():
				complete = true
				return Outcome.COMPLETE
			return Outcome.ADVANCED
		Verdict.UNPAID:
			return Outcome.KEPT
	caught_total += 1
	forfeited = 0
	var start := set_start(index)
	for i in range(start, index):
		var cleared := order[i]
		forfeited += int(payouts.get(cleared, 0))
		payouts.erase(cleared)
		edges.erase(cleared)
	take -= forfeited
	index = start
	return Outcome.RESTARTED


func to_config(config: ConfigFile) -> void:
	config.set_value(SECTION, "index", index)
	config.set_value(SECTION, "take", take)
	config.set_value(SECTION, "payouts", payouts)
	config.set_value(SECTION, "edges", edges)
	config.set_value(SECTION, "attempts", attempts)
	config.set_value(SECTION, "caught", caught_total)
	config.set_value(SECTION, "save_seed", save_seed)
	config.set_value(SECTION, "clock_s", clock_s)
	config.set_value(SECTION, "complete", complete)


static func has_save(config: ConfigFile) -> bool:
	return config.has_section_key(SECTION, "index")


# Restores progress onto a fresh campaign built for the current order; ignores a save that
# does not fit the order.
func from_config(config: ConfigFile) -> bool:
	if not has_save(config):
		return false
	var saved_index := int(config.get_value(SECTION, "index", 0))
	if saved_index < 0 or saved_index > order.size():
		return false
	index = saved_index
	take = int(config.get_value(SECTION, "take", 0))
	payouts = _dictionary(config.get_value(SECTION, "payouts", {}))
	edges = _dictionary(config.get_value(SECTION, "edges", {}))
	attempts = _dictionary(config.get_value(SECTION, "attempts", {}))
	caught_total = int(config.get_value(SECTION, "caught", 0))
	save_seed = int(config.get_value(SECTION, "save_seed", save_seed))
	clock_s = float(config.get_value(SECTION, "clock_s", 0.0))
	complete = bool(config.get_value(SECTION, "complete", false))
	return true


static func _dictionary(value: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(value) == TYPE_DICTIONARY:
		for key in value:
			out[StringName(str(key))] = value[key]
	return out
