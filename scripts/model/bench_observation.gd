class_name BenchObservation extends RefCounted

const RISK_INK := 0
const RISK_AMBER := 1
const RISK_RED := 2

# Everything below is rounded exactly as the screen draws it.
var percents: PackedFloat64Array = PackedFloat64Array()
var band_low_pct := 0.0
var band_high_pct := 0.0
var band_low_rolls := 0
var band_high_rolls := 0
var rolls := 0
var favoured: Array[Dictionary] = []
var hold: Array[Dictionary] = []
var gauges: Array[Dictionary] = []
var risk_percent := 0
var risk_text := ""
var risk_level := RISK_INK
var edge_pts := 0.0
var payout := 0
var take := 0
var lines_met := false
var warning := ""
var ghost: PackedFloat64Array = PackedFloat64Array()
var arrows: Array[int] = []
var tally_active := false
var tally_counts: PackedInt32Array = PackedInt32Array()
var tally_shown := 0
var tally_done := false
var tally_out: Array[int] = []
var can_undo := false
var xray := true
var miss_face := 0
var cavity_sites: Array[StringName] = []


static func round_pct(fraction: float) -> float:
	return snappedf(fraction * 100.0, 0.1)


static func from_session(session: BenchSession, take_in: int = 0, ghost_probs: PackedFloat64Array = PackedFloat64Array()) -> BenchObservation:
	var obs := BenchObservation.new()
	var balance := session.balance
	var contract := session.contract
	var p := session.probabilities()
	obs.rolls = contract.rolls
	obs.take = take_in
	obs.can_undo = session.can_undo()
	for site in session.design.cavities:
		obs.cavity_sites.append(StringName(site))
	for i in 6:
		obs.percents.append(round_pct(p[i]))
	var limits := Inspection.band(contract.rolls, Inspection.band_z(contract.inspector, balance))
	obs.band_low_rolls = limits.x
	obs.band_high_rolls = limits.y
	obs.band_low_pct = snappedf(float(limits.x) / float(contract.rolls) * 100.0, 0.1)
	obs.band_high_pct = snappedf(float(limits.y) / float(contract.rolls) * 100.0, 0.1)
	for entry in contract.favour:
		obs.favoured.append({"face": int(entry["face"]), "paid_line": float(entry["paid_line"])})
	for entry in contract.hold:
		obs.hold.append({"face": int(entry["face"]), "floor": float(entry["floor"])})
	obs._fill_gauges(session)
	obs._fill_risk(session)
	obs._fill_payout(session, p)
	if not ghost_probs.is_empty():
		for i in 6:
			obs.ghost.append(round_pct(ghost_probs[i]))
			var delta := obs.ghost[i] - obs.percents[i]
			obs.arrows.append(0 if absf(delta) < 0.1 - 1e-9 else (1 if delta > 0.0 else -1))
	return obs


# Switches the chart to a practice roll in progress: `counts` are the faces rolled so far.
func set_tally(counts: PackedInt32Array, shown: int, done: bool) -> void:
	tally_active = true
	tally_counts = counts
	tally_shown = shown
	tally_done = done
	tally_out.clear()
	if done:
		for i in 6:
			if counts[i] < band_low_rolls or counts[i] > band_high_rolls:
				tally_out.append(i + 1)


func bar_percent(face: int) -> float:
	if tally_active:
		return snappedf(float(tally_counts[face - 1]) / float(rolls) * 100.0, 0.1)
	return percents[face - 1]


func favoured_line(face: int) -> float:
	for entry in favoured:
		if int(entry["face"]) == face:
			return float(entry["paid_line"])
	return 0.0


func hold_floor(face: int) -> float:
	for entry in hold:
		if int(entry["face"]) == face:
			return float(entry["floor"])
	return 0.0


func gauge(check: StringName) -> Dictionary:
	for entry in gauges:
		if entry["check"] == check:
			return entry
	return {}


func _fill_gauges(session: BenchSession) -> void:
	var balance := session.balance
	var checks: Array = balance.inspectors[session.contract.inspector]["checks"]
	var readings := session.readings()
	var passes := Inspection.check_passes(session.contract.inspector, readings, balance)
	if checks.has(&"check_caliper"):
		var widths: Vector3 = readings["widths"]
		var narrowest := minf(widths.x, minf(widths.y, widths.z))
		var ok: bool = passes[&"check_caliper"]
		var shown := snappedf(narrowest, 0.01)
		if not ok and shown >= balance.caliper_min_mm:
			shown = snappedf(balance.caliper_min_mm - 0.01, 0.01)
		gauges.append({"check": &"check_caliper", "reading": shown, "unit": "mm", "decimals": 2,
				"scale_min": 15.5, "scale_max": 16.1, "pass_min": balance.caliper_min_mm,
				"pass_max": balance.die_side_mm, "ok": ok, "flag": "" if ok else "SHORT"})
	if checks.has(&"check_float"):
		var ok: bool = passes[&"check_float"]
		var shown := snappedf(float(readings["float_mm"]), 0.01)
		if not ok and shown <= balance.float_max_mm:
			shown = snappedf(balance.float_max_mm + 0.01, 0.01)
		gauges.append({"check": &"check_float", "reading": shown, "unit": "mm", "decimals": 2,
				"scale_min": 0.0, "scale_max": balance.float_max_mm * 2.0, "pass_min": 0.0,
				"pass_max": balance.float_max_mm, "ok": ok, "flag": "" if ok else "OVER"})
	if checks.has(&"check_scale"):
		var ok: bool = passes[&"check_scale"]
		var grams: float = readings["mass_g"]
		var shown := snappedf(grams, 0.001)
		var low := balance.scale_g - balance.scale_tol_g
		var high := balance.scale_g + balance.scale_tol_g
		var flag := ""
		if not ok:
			flag = "OVER" if grams > balance.scale_g else "UNDER"
			if flag == "OVER" and shown <= high:
				shown = snappedf(high + 0.001, 0.001)
			elif flag == "UNDER" and shown >= low:
				shown = snappedf(low - 0.001, 0.001)
		gauges.append({"check": &"check_scale", "reading": shown, "unit": "g", "decimals": 3,
				"scale_min": balance.scale_g - balance.scale_tol_g * 3.0,
				"scale_max": balance.scale_g + balance.scale_tol_g * 3.0, "pass_min": low,
				"pass_max": high, "ok": ok, "flag": flag})


func _fill_risk(session: BenchSession) -> void:
	var balance := session.balance
	var physical_ok := true
	for entry in gauges:
		if not entry["ok"]:
			physical_ok = false
	var risk := session.catch_risk()
	if not physical_ok:
		risk_percent = 100
		risk_text = "100%"
	else:
		risk_percent = int(round(risk * 100.0))
		if risk < 0.005:
			risk_text = "under 1%"
		elif risk > 0.995:
			risk_text = "over 99%"
		else:
			risk_text = "%d%%" % risk_percent
	if risk >= balance.risk_red:
		risk_level = RISK_RED
	elif risk >= balance.risk_amber:
		risk_level = RISK_AMBER
	else:
		risk_level = RISK_INK


func _fill_payout(session: BenchSession, p: PackedFloat64Array) -> void:
	var contract := session.contract
	edge_pts = snappedf(Verdict.edge_points(p, contract), 0.1)
	lines_met = true
	var missed := ""
	for entry in contract.favour:
		if not Verdict.meets(p[int(entry["face"]) - 1], float(entry["paid_line"])):
			lines_met = false
			missed = Strings.WARN_PAID_LINE % int(entry["face"])
	for entry in contract.hold:
		if not Verdict.meets(p[int(entry["face"]) - 1], float(entry["floor"])):
			lines_met = false
			missed = Strings.WARN_FLOOR % int(entry["face"])
	payout = Verdict.payout_for(Verdict.edge_points(p, contract), contract, session.balance) if lines_met else 0
	if risk_percent >= 100:
		warning = Strings.WARN_GAUGE
	elif not lines_met:
		warning = missed
	else:
		warning = ""
