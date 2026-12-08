class_name BenchCommand extends RefCounted

const DRILL := &"drill"
const FILL := &"fill"
const SHAVE := &"shave"
const ROUND := &"round"
const BEAD_ADD := &"bead_add"
const BEAD_REMOVE := &"bead_remove"
const UNDO := &"undo"
const RESET := &"reset"

var kind: StringName = &""
var target: StringName = &""
var amount := 0.0
var material: StringName = &"fill_empty"


static func _make(kind_in: StringName, target_in: StringName = &"", amount_in: float = 0.0,
		material_in: StringName = &"fill_empty") -> BenchCommand:
	var cmd := BenchCommand.new()
	cmd.kind = kind_in
	cmd.target = target_in
	cmd.amount = amount_in
	cmd.material = material_in
	return cmd


static func drill(site: StringName, to_depth: float) -> BenchCommand:
	return _make(DRILL, site, to_depth)


static func fill(site: StringName, material_in: StringName) -> BenchCommand:
	return _make(FILL, site, 0.0, material_in)


static func shave(face: StringName, to_amount: float) -> BenchCommand:
	return _make(SHAVE, face, to_amount)


static func round_edge(edge: StringName, to_radius: float) -> BenchCommand:
	return _make(ROUND, edge, to_radius)


static func bead_add() -> BenchCommand:
	return _make(BEAD_ADD)


static func bead_remove() -> BenchCommand:
	return _make(BEAD_REMOVE)


static func undo() -> BenchCommand:
	return _make(UNDO)


static func reset() -> BenchCommand:
	return _make(RESET)


func tool_id() -> StringName:
	match kind:
		DRILL:
			return &"tool_drill"
		FILL:
			return &"tool_fill"
		SHAVE:
			return &"tool_shave"
		ROUND:
			return &"tool_round"
		BEAD_ADD, BEAD_REMOVE:
			return &"tool_counterweight"
	return &""
