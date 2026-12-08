class_name DesignSearch extends RefCounted

const DEPTH_STEPS: Array[float] = [1.0, 0.25, -0.25, -1.0]
const SHAVE_STEPS: Array[float] = [0.15, 0.05, -0.05, -0.15]
const ROUND_STEPS: Array[float] = [0.25, 0.125, -0.125, -0.25]
const FILLS: Array[StringName] = [&"fill_empty", &"fill_lead", &"fill_tungsten"]


# What a search optimises: favoured faces (edge to maximise), lines every design must meet, the
# inspector whose checks it must pass, and the tools it may use.
class Spec extends RefCounted:
	var favour: Array[int] = []
	var lines: Dictionary = {}
	var inspector: StringName = &"insp_floor"
	var rolls := 30
	var tools: Array[StringName] = []
	var max_risk := 0.08


class Outcome extends RefCounted:
	var design: DieDesign
	var probabilities := PackedFloat64Array()
	var risk := 1.0
	var edge_pts := 0.0
	var feasible := false
	var evaluations := 0
	var seconds := 0.0


var balance: BalanceDef
var _spec: Spec
var _band_z := 3.0
var _risk_cap := 0.08
var _evaluations := 0
var _rng := RandomNumberGenerator.new()


func _init(balance_in: BalanceDef) -> void:
	balance = balance_in


static func spec_from_contract(contract: ContractDef, tools: Array[StringName] = []) -> Spec:
	var spec := Spec.new()
	for entry in contract.favour:
		spec.favour.append(int(entry["face"]))
		spec.lines[int(entry["face"])] = float(entry["paid_line"])
	for entry in contract.hold:
		spec.lines[int(entry["face"])] = float(entry["floor"])
	spec.inspector = contract.inspector
	spec.rolls = contract.rolls
	spec.tools = contract.tools.duplicate() if tools.is_empty() else tools
	return spec


func search(spec: Spec, seed_value: int, budget_s: float) -> Outcome:
	var started := Time.get_ticks_msec()
	_spec = spec
	_band_z = Inspection.band_z(spec.inspector, balance)
	_rng.seed = seed_value
	_evaluations = 0
	_risk_cap = spec.max_risk

	var best: DieDesign = null
	var best_score := -INF
	var restart := 0
	while true:
		var start := DieDesign.new()
		if restart > 0:
			_perturb(start, restart)
		var found := _climb(start, started, budget_s)
		var score := _score(found)
		if score > best_score:
			best_score = score
			best = found
		restart += 1
		if restart >= 10 or float(Time.get_ticks_msec() - started) / 1000.0 > budget_s * 0.6:
			break

	var outcome := _outcome(best)
	var tighten := 0
	while outcome.risk > spec.max_risk and tighten < 6 and float(Time.get_ticks_msec() - started) / 1000.0 < budget_s:
		_risk_cap *= clampf(spec.max_risk / outcome.risk, 0.5, 0.95)
		best = _climb(best, started, budget_s)
		outcome = _outcome(best)
		tighten += 1
	outcome.evaluations = _evaluations
	outcome.seconds = float(Time.get_ticks_msec() - started) / 1000.0
	return outcome


func _outcome(design: DieDesign) -> Outcome:
	var out := Outcome.new()
	out.design = design
	var mass := MassProps.compute(design, balance)
	out.probabilities = FaceModel.probabilities(design, mass, balance)
	out.risk = Inspection.catch_risk(out.probabilities, _spec.rolls, _spec.inspector, Inspection.readings(mass), balance)
	for face in _spec.favour:
		out.edge_pts += (out.probabilities[face - 1] - 1.0 / 6.0) * 100.0
	out.feasible = out.risk <= _spec.max_risk
	for face in _spec.lines:
		if out.probabilities[face - 1] * 100.0 < float(_spec.lines[face]):
			out.feasible = false
	return out


func _score(design: DieDesign) -> float:
	_evaluations += 1
	var mass := MassProps.compute(design, balance)
	var p := FaceModel.probabilities(design, mass, balance)
	var score := 0.0
	for face in _spec.favour:
		score += (p[face - 1] - 1.0 / 6.0) * 100.0
	for face in _spec.lines:
		score -= maxf(0.0, float(_spec.lines[face]) - p[face - 1] * 100.0) * 20.0
	var checks: Array = balance.inspectors[_spec.inspector]["checks"]
	if checks.has(&"check_caliper"):
		var widths := mass.widths
		score -= maxf(0.0, balance.caliper_min_mm - minf(widths.x, minf(widths.y, widths.z))) * 1000.0
	if checks.has(&"check_float"):
		score -= maxf(0.0, mass.float_offset - balance.float_max_mm) * 1000.0
	if checks.has(&"check_scale"):
		score -= maxf(0.0, absf(mass.mass_g - balance.scale_g) - balance.scale_tol_g) * 2000.0
	var risk := Inspection.approx_roll_risk(p, _spec.rolls, _band_z)
	score -= maxf(0.0, risk - _risk_cap) * 100.0
	return score


func _climb(start: DieDesign, started_ms: int, budget_s: float) -> DieDesign:
	var current := start
	var current_score := _score(current)
	for step in 400:
		if float(Time.get_ticks_msec() - started_ms) / 1000.0 > budget_s:
			break
		var best: DieDesign = null
		var best_score := current_score + 1e-7
		for candidate in _neighbours(current):
			var score := _score(candidate)
			if score > best_score:
				best_score = score
				best = candidate
		if best == null:
			break
		current = best
		current_score = best_score
	return current


func _neighbours(design: DieDesign) -> Array[DieDesign]:
	var out: Array[DieDesign] = []
	var can_drill := _spec.tools.has(&"tool_drill")
	var can_fill := _spec.tools.has(&"tool_fill")
	if can_drill:
		for site in DieGeometry.site_ids():
			var depth := design.depth_of(site)
			var fill := design.fill_of(site)
			for delta in DEPTH_STEPS:
				var target := snappedf(clampf(depth + delta, 0.0, balance.drill_max_mm), 1e-6)
				if absf(target - depth) < 1e-9:
					continue
				var next := _with_depth(design, site, target, fill)
				if next != null:
					out.append(next)
			if can_fill:
				for material in FILLS:
					if material == fill or material == &"fill_empty" and depth == 0.0:
						continue
					if depth > 0.0:
						var swapped := design.duplicate()
						swapped.cavities[site]["fill"] = material
						out.append(swapped)
					elif material != &"fill_empty":
						var both := _with_depth(design, site, 1.0, material)
						if both != null:
							out.append(both)
						var deep := _with_depth(design, site, balance.drill_max_mm, material)
						if deep != null:
							out.append(deep)
	if _spec.tools.has(&"tool_shave"):
		for face in range(1, 7):
			for delta in SHAVE_STEPS:
				var target := snappedf(clampf(design.shave_of(face) + delta, 0.0, balance.shave_max_mm), 1e-6)
				if absf(target - design.shave_of(face)) < 1e-9:
					continue
				var next := design.duplicate()
				next.shave[face - 1] = target
				out.append(next)
	if _spec.tools.has(&"tool_round"):
		for edge in DieGeometry.EDGE_IDS:
			for delta in ROUND_STEPS:
				var target := snappedf(clampf(design.round_of(edge) + delta, 0.0, balance.round_max_mm), 1e-6)
				if absf(target - design.round_of(edge)) < 1e-9:
					continue
				var next := design.duplicate()
				next.set_round(edge, target)
				out.append(next)
	_group_moves(design, out)
	if _spec.tools.has(&"tool_counterweight"):
		for delta in [1, -1, 3, -3]:
			var count := clampi(design.beads + delta, 0, balance.bead_max)
			if count != design.beads:
				var next := design.duplicate()
				next.beads = count
				out.append(next)
	return out


# Moves that change a whole face, a face pair or a ring of edges at once, so a search can cross the
# plateaus single steps leave.
func _group_moves(design: DieDesign, out: Array[DieDesign]) -> void:
	if _spec.tools.has(&"tool_round"):
		for face in range(1, 7):
			for delta in [0.25, -0.25]:
				var next := design.duplicate()
				var changed := false
				for neighbour in DieGeometry.neighbours(face):
					var edge := DieGeometry.edge_id(face, neighbour)
					var target := snappedf(clampf(design.round_of(edge) + delta, 0.0, balance.round_max_mm), 1e-6)
					changed = changed or absf(target - design.round_of(edge)) > 1e-9
					next.set_round(edge, target)
				if changed:
					out.append(next)
	if _spec.tools.has(&"tool_shave"):
		for face in range(1, 4):
			for delta in [0.1, -0.1]:
				var next := design.duplicate()
				var target := snappedf(clampf(design.shave_of(face) + delta, 0.0, balance.shave_max_mm), 1e-6)
				var other := snappedf(clampf(design.shave_of(7 - face) + delta, 0.0, balance.shave_max_mm), 1e-6)
				if absf(target - design.shave_of(face)) < 1e-9 and absf(other - design.shave_of(7 - face)) < 1e-9:
					continue
				next.shave[face - 1] = target
				next.shave[6 - face] = other
				out.append(next)
	if _spec.tools.has(&"tool_drill"):
		for face in range(1, 7):
			var sites := DieGeometry.sites_of_face(face)
			for delta in [1.0, -1.0]:
				var next := design.duplicate()
				var changed := false
				for site in sites:
					if design.fill_of(site) != &"fill_empty":
						continue
					var depth := design.depth_of(site)
					var target := snappedf(clampf(depth + delta, 0.0, balance.drill_max_mm), 1e-6)
					if absf(target - depth) < 1e-9:
						continue
					next.set_cavity(site, target, &"fill_empty")
					changed = true
				if changed and _legal(next):
					out.append(next)


func _legal(design: DieDesign) -> bool:
	for site in design.cavities:
		if BenchSession.first_blocker(design, site, design.depth_of(site), balance) != &"":
			return false
	return true


# A drilled site with a filled cavity must keep its fill, and a legal depth must clear every wall.
func _with_depth(design: DieDesign, site: StringName, depth: float, fill: StringName) -> DieDesign:
	var next := design.duplicate()
	next.cavities.erase(site)
	if depth <= 0.0:
		return next
	if BenchSession.first_blocker(next, site, depth, balance) != &"":
		return null
	next.set_cavity(site, depth, fill)
	return next


func _perturb(design: DieDesign, restart: int) -> void:
	if _spec.tools.has(&"tool_drill") and restart % 2 == 1:
		for face in _spec.favour:
			var site_list := DieGeometry.sites_of_face(DieGeometry.opposite(face))
			if not site_list.is_empty():
				var site: StringName = site_list[_rng.randi() % site_list.size()]
				design.set_cavity(site, float(_rng.randi_range(1, 5)), &"fill_empty")
	if _spec.tools.has(&"tool_shave") and restart % 3 != 0:
		design.shave[_rng.randi() % 6] = 0.05 * float(_rng.randi_range(0, 4))
	if _spec.tools.has(&"tool_round") and restart % 3 == 0:
		for face in _spec.favour:
			for neighbour in DieGeometry.neighbours(face):
				design.set_round(DieGeometry.edge_id(face, neighbour), 0.25 * float(_rng.randi_range(1, 4)))
