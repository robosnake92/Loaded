class_name BenchSession extends RefCounted

class ApplyResult extends RefCounted:
	var ok := false
	var reason := ""
	var clipped_amount := 0.0
	var duration_s := 0.0


var balance: BalanceDef
var contract: ContractDef
var design := DieDesign.new()
var clock_s := 0.0

var _undo: Array[DieDesign] = []
var _group_open := false
var _group_snapshot: DieDesign = null
var _mass: MassProps.Result = null
var _probs := PackedFloat64Array()


func _init(contract_in: ContractDef, balance_in: BalanceDef) -> void:
	contract = contract_in
	balance = balance_in


func tool_unlocked(tool: StringName) -> bool:
	return contract.has_tool(tool)


func can_undo() -> bool:
	return not _undo.is_empty() or (_group_open and _group_snapshot != null)


# Replaces the die outright (capture setups and saved designs); the undo history starts empty.
func load_design(loaded: DieDesign) -> void:
	design = loaded
	_undo.clear()
	_group_open = false
	_group_snapshot = null
	_mass = null
	_probs = PackedFloat64Array()


func advance(seconds: float) -> void:
	clock_s += seconds


func mass() -> MassProps.Result:
	if _mass == null:
		_mass = MassProps.compute(design, balance)
	return _mass


func probabilities() -> PackedFloat64Array:
	if _probs.is_empty():
		_probs = FaceModel.probabilities(design, mass(), balance)
	return _probs


func readings() -> Dictionary:
	return Inspection.readings(mass())


func catch_risk() -> float:
	return Inspection.catch_risk(probabilities(), contract.rolls, contract.inspector, readings(), balance)


# Probabilities after the command, without changing the die or the clock.
func preview(cmd: BenchCommand) -> PackedFloat64Array:
	var trial := BenchSession.new(contract, balance)
	trial.design = design.duplicate()
	var outcome := trial.apply(cmd)
	return trial.probabilities() if outcome.ok else probabilities()


# A hold from the UI: every command inside one group is a single undo step.
func begin_group() -> void:
	_group_open = true
	_group_snapshot = null


func end_group() -> void:
	_group_open = false
	_group_snapshot = null


func apply(cmd: BenchCommand) -> ApplyResult:
	match cmd.kind:
		BenchCommand.UNDO:
			return _undo_last()
		BenchCommand.RESET:
			return _reset()
	var tool := cmd.tool_id()
	if tool == &"" or not tool_unlocked(tool):
		return _reject("locked")
	var before := design.duplicate()
	var outcome: ApplyResult
	match cmd.kind:
		BenchCommand.DRILL:
			outcome = _drill(cmd)
		BenchCommand.FILL:
			outcome = _fill(cmd)
		BenchCommand.SHAVE:
			outcome = _shave(cmd)
		BenchCommand.ROUND:
			outcome = _round(cmd)
		BenchCommand.BEAD_ADD, BenchCommand.BEAD_REMOVE:
			outcome = _bead(cmd)
		_:
			return _reject("unknown_command")
	if outcome.ok:
		_record(before)
		clock_s += outcome.duration_s
		_mass = null
		_probs = PackedFloat64Array()
	return outcome


func _record(before: DieDesign) -> void:
	if _group_open:
		if _group_snapshot == null:
			_group_snapshot = before
			_undo.append(before)
	else:
		_undo.append(before)


func _reject(reason: String) -> ApplyResult:
	var out := ApplyResult.new()
	out.reason = reason
	return out


func _undo_last() -> ApplyResult:
	if _undo.is_empty():
		return _reject("nothing_to_undo")
	design = _undo.pop_back()
	_group_snapshot = null
	_mass = null
	_probs = PackedFloat64Array()
	var out := ApplyResult.new()
	out.ok = true
	return out


func _reset() -> ApplyResult:
	var blank := DieDesign.new()
	if design.is_equal(blank):
		return _reject("no_change")
	_undo.append(design)
	design = blank
	_group_snapshot = null
	_mass = null
	_probs = PackedFloat64Array()
	var out := ApplyResult.new()
	out.ok = true
	return out


func _drill(cmd: BenchCommand) -> ApplyResult:
	if not DieGeometry.is_site(cmd.target):
		return _reject("bad_target")
	var current := design.depth_of(cmd.target)
	if design.fill_of(cmd.target) != &"fill_empty":
		return _reject("site_filled")
	var wanted := minf(cmd.amount, balance.drill_max_mm)
	var reason := "limit" if cmd.amount > balance.drill_max_mm else ""
	if wanted <= current + 1e-9:
		return _reject("no_change" if reason.is_empty() else "limit")
	var legal := legal_depth(design, cmd.target, wanted, balance)
	var depth: float = legal["depth"]
	if legal["blocker"] != &"":
		reason = "collision:%s" % legal["blocker"]
	if depth <= current + 1e-9:
		return _reject(reason)
	design.set_cavity(cmd.target, depth, design.fill_of(cmd.target))
	return _accept(depth, (depth - current) / balance.drill_rate_mm_s, reason)


func _fill(cmd: BenchCommand) -> ApplyResult:
	if not DieGeometry.is_site(cmd.target) or not design.cavities.has(cmd.target):
		return _reject("not_drilled")
	if not balance.fill_density.has(cmd.material):
		return _reject("bad_material")
	if design.fill_of(cmd.target) == cmd.material:
		return _reject("no_change")
	design.cavities[cmd.target]["fill"] = cmd.material
	return _accept(0.0, balance.pour_s, "")


func _shave(cmd: BenchCommand) -> ApplyResult:
	if not DieGeometry.is_face_id(cmd.target):
		return _reject("bad_target")
	var face := DieGeometry.face_from_id(cmd.target)
	var current := design.shave_of(face)
	var wanted := minf(cmd.amount, balance.shave_max_mm)
	var reason := "limit" if cmd.amount > balance.shave_max_mm else ""
	if wanted <= current + 1e-9:
		return _reject("limit" if not reason.is_empty() else "no_change")
	design.shave[face - 1] = wanted
	return _accept(wanted, (wanted - current) / balance.shave_rate_mm_s, reason)


func _round(cmd: BenchCommand) -> ApplyResult:
	if not DieGeometry.is_edge(cmd.target):
		return _reject("bad_target")
	var current := design.round_of(cmd.target)
	var wanted := minf(cmd.amount, balance.round_max_mm)
	var reason := "limit" if cmd.amount > balance.round_max_mm else ""
	if wanted <= current + 1e-9:
		return _reject("limit" if not reason.is_empty() else "no_change")
	design.set_round(cmd.target, wanted)
	return _accept(wanted, (wanted - current) / balance.round_rate_mm_s, reason)


func _bead(cmd: BenchCommand) -> ApplyResult:
	if cmd.kind == BenchCommand.BEAD_ADD:
		if design.beads >= balance.bead_max:
			return _reject("limit")
		design.beads += 1
	else:
		if design.beads <= 0:
			return _reject("no_change")
		design.beads -= 1
	return _accept(float(design.beads), balance.bead_s, "")


func _accept(amount: float, duration: float, reason: String) -> ApplyResult:
	var out := ApplyResult.new()
	out.ok = true
	out.clipped_amount = amount
	out.duration_s = duration
	out.reason = reason
	return out


# Largest depth up to `to_depth` at which the bore keeps the wall to every other cavity; names the
# first cavity that blocks the requested depth.
static func legal_depth(design: DieDesign, site: StringName, to_depth: float, balance: BalanceDef) -> Dictionary:
	var blocker := first_blocker(design, site, to_depth, balance)
	if blocker == &"":
		return {"depth": to_depth, "blocker": &""}
	var low := design.depth_of(site)
	var high := to_depth
	for i in 20:
		var mid := (low + high) * 0.5
		if first_blocker(design, site, mid, balance) == &"":
			low = mid
		else:
			high = mid
	return {"depth": floorf(low * 1000.0) / 1000.0, "blocker": blocker}


static func first_blocker(design: DieDesign, site: StringName, depth: float, balance: BalanceDef) -> StringName:
	var half := MassProps.half_extents(design.shave, balance)
	var mine := _bore_segment(site, depth, half, balance)
	var radius := balance.bore_diameter_mm * 0.5
	for other in design.cavities:
		if other == site:
			continue
		var theirs := _bore_segment(other, design.depth_of(other), half, balance)
		if _wall(mine, theirs, radius) < balance.drill_wall_mm:
			return other
	return &""


static func _bore_segment(site: StringName, depth: float, half: PackedFloat64Array, balance: BalanceDef) -> Array[Vector3]:
	var face := DieGeometry.site_face(site)
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var sigma: float = DieGeometry.FACE_SIGN[face - 1]
	var start := DieGeometry.site_tangent(site, balance.pip_offset_mm)
	start[k] = sigma * half[face - 1]
	var end := start
	end[k] = sigma * (half[face - 1] - depth)
	return [start, end]


# Solid distance between two bores treated as cylinders of equal radius.
static func _wall(a: Array[Vector3], b: Array[Vector3], radius: float) -> float:
	var da := a[1] - a[0]
	var db := b[1] - b[0]
	if da.cross(db).length_squared() < 1e-12:
		var axis := da.normalized() if da.length() > 1e-9 else db.normalized()
		if axis == Vector3.ZERO:
			return a[0].distance_to(b[0]) - 2.0 * radius
		var offset := b[0] - a[0]
		var lateral := (offset - axis * offset.dot(axis)).length()
		var t0 := offset.dot(axis)
		var t1 := (b[1] - a[0]).dot(axis)
		var lo := minf(t0, t1)
		var hi := maxf(t0, t1)
		var gap := maxf(maxf(lo - da.length(), -hi), 0.0)
		var side := maxf(lateral - 2.0 * radius, 0.0)
		return sqrt(side * side + gap * gap)
	return _segment_distance(a[0], a[1], b[0], b[1]) - 2.0 * radius


static func _segment_distance(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-12 and e <= 1e-12:
		return p1.distance_to(p2)
	if a <= 1e-12:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-12:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom > 1e-12:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return (p1 + d1 * s).distance_to(p2 + d2 * t)
