class_name Verdict extends RefCounted

const PAID := &"verdict_paid"
const UNPAID := &"verdict_unpaid"
const CAUGHT := &"verdict_caught"


class Result extends RefCounted:
	var kind: StringName = &""
	var cause: StringName = &""
	var face := 0
	var detail: Dictionary = {}
	var edge_pts := 0.0
	var payout := 0
	var probabilities := PackedFloat64Array()


# A paid line or floor is met when the probability, rounded as the chart draws it (0.1 pt), reaches it.
static func meets(probability: float, line_percent: float) -> bool:
	return snappedf(probability * 100.0, 0.1) >= line_percent - 1e-9


static func edge_points(p: PackedFloat64Array, contract: ContractDef) -> float:
	var total := 0.0
	for entry in contract.favour:
		total += (p[int(entry["face"]) - 1] - 1.0 / 6.0) * 100.0
	return total


# Order: roll band, caliper, float, scale (first failure wins), then paid lines and hold floors.
static func result(design: DieDesign, contract: ContractDef, rolls: PackedInt32Array,
		balance: BalanceDef) -> Result:
	var mass := MassProps.compute(design, balance)
	var p := FaceModel.probabilities(design, mass, balance)
	return result_for(p, mass, contract, rolls, balance)


static func result_for(p: PackedFloat64Array, mass: MassProps.Result, contract: ContractDef,
		rolls: PackedInt32Array, balance: BalanceDef) -> Result:
	var out := Result.new()
	out.probabilities = p
	out.edge_pts = edge_points(p, contract)

	var counts := Inspection.tally(rolls)
	var limits := Inspection.band(contract.rolls, Inspection.band_z(contract.inspector, balance))
	for i in 6:
		if counts[i] < limits.x or counts[i] > limits.y:
			return _caught(out, &"cause_rolls", i + 1, {"count": counts[i], "lo": limits.x, "hi": limits.y})

	var readings := Inspection.readings(mass)
	var passes := Inspection.check_passes(contract.inspector, readings, balance)
	if passes.get(&"check_caliper", true) == false:
		var widths: Vector3 = readings["widths"]
		var short := 0
		for axis in 3:
			if widths[axis] < widths[short]:
				short = axis
		return _caught(out, &"cause_caliper", 0, {"axis": short, "width": widths[short], "limit": balance.caliper_min_mm})
	if passes.get(&"check_float", true) == false:
		return _caught(out, &"cause_float", 0, {"reading": readings["float_mm"], "limit": balance.float_max_mm})
	if passes.get(&"check_scale", true) == false:
		var grams: float = readings["mass_g"]
		return _caught(out, &"cause_scale", 0, {"reading": grams, "over": grams > balance.scale_g,
				"limit": balance.scale_tol_g})

	for entry in contract.favour:
		var face: int = entry["face"]
		if not meets(p[face - 1], float(entry["paid_line"])):
			out.kind = UNPAID
			out.cause = &"cause_paid_line"
			out.face = face
			return out
	for entry in contract.hold:
		var face: int = entry["face"]
		if not meets(p[face - 1], float(entry["floor"])):
			out.kind = UNPAID
			out.cause = &"cause_hold_floor"
			out.face = face
			return out

	out.kind = PAID
	out.payout = payout_for(out.edge_pts, contract, balance)
	return out


static func payout_for(edge_pts: float, contract: ContractDef, balance: BalanceDef) -> int:
	return int(round(float(balance.inspectors[contract.inspector]["rate_per_pt"]) * edge_pts))


static func _caught(out: Result, cause: StringName, face: int, detail: Dictionary) -> Result:
	out.kind = CAUGHT
	out.cause = cause
	out.face = face
	out.detail = detail
	return out
