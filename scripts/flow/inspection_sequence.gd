class_name InspectionSequence extends RefCounted

const ROLLS := &"rolls"

var parts: Array[Dictionary] = []
var rolls := PackedInt32Array()
var roll_count := 0
var time_s := 0.0
var total_s := 0.0
var failed_check: StringName = &""


# The forced sequence for one inspection: the roll phase, then each active physical check in
# order, stopping after the first failing one (or straight after a failed roll phase).
static func build(contract: ContractDef, rolls_in: PackedInt32Array, readings: Dictionary,
		balance: BalanceDef) -> InspectionSequence:
	var sequence := InspectionSequence.new()
	sequence.rolls = rolls_in
	sequence.roll_count = contract.rolls
	sequence._add(ROLLS, roll_seconds(contract.rolls, balance))
	var limits := Inspection.band(contract.rolls, Inspection.band_z(contract.inspector, balance))
	var counts := Inspection.tally(rolls_in)
	for count in counts:
		if count < limits.x or count > limits.y:
			sequence.failed_check = &"check_rolls"
			return sequence
	var passes := Inspection.check_passes(contract.inspector, readings, balance)
	var durations := {&"check_caliper": balance.caliper_s, &"check_float": balance.float_s, &"check_scale": balance.scale_s}
	for check in [&"check_caliper", &"check_float", &"check_scale"]:
		if not passes.has(check):
			continue
		sequence._add(check, float(durations[check]))
		if not passes[check]:
			sequence.failed_check = check
			break
	return sequence


static func roll_seconds(n: int, balance: BalanceDef) -> float:
	return balance.roll_base_s + balance.roll_per_roll_s * float(n)


func _add(kind: StringName, seconds: float) -> void:
	parts.append({"kind": kind, "seconds": seconds, "start": total_s})
	total_s += seconds


func advance(delta: float) -> void:
	time_s = minf(total_s, time_s + delta)


func finished() -> bool:
	return time_s >= total_s - 1e-9


func part_index() -> int:
	for i in parts.size():
		if time_s < float(parts[i]["start"]) + float(parts[i]["seconds"]) - 1e-9:
			return i
	return parts.size() - 1


func current_kind() -> StringName:
	return parts[part_index()]["kind"]


# 0..1 through the current part.
func part_progress() -> float:
	var part := parts[part_index()]
	return clampf((time_s - float(part["start"])) / float(part["seconds"]), 0.0, 1.0)


# Rolls revealed so far, at an even rate across the roll phase.
func rolls_shown() -> int:
	if part_index() > 0:
		return roll_count
	return mini(roll_count, int(float(roll_count) * part_progress()))


func tally_now() -> PackedInt32Array:
	return Inspection.tally(rolls.slice(0, rolls_shown()))
