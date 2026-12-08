class_name DieDesign extends RefCounted

var shave: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var rounds: Dictionary = {}
var cavities: Dictionary = {}
var beads: int = 0


func duplicate() -> DieDesign:
	var copy := DieDesign.new()
	copy.shave = shave.duplicate()
	copy.rounds = rounds.duplicate()
	for site in cavities:
		copy.cavities[site] = (cavities[site] as Dictionary).duplicate()
	copy.beads = beads
	return copy


func is_equal(other: DieDesign) -> bool:
	if beads != other.beads or shave != other.shave:
		return false
	if rounds.size() != other.rounds.size() or cavities.size() != other.cavities.size():
		return false
	for edge in rounds:
		if not other.rounds.has(edge) or not is_equal_approx(float(rounds[edge]), float(other.rounds[edge])):
			return false
	for site in cavities:
		if not other.cavities.has(site):
			return false
		var mine: Dictionary = cavities[site]
		var theirs: Dictionary = other.cavities[site]
		if not is_equal_approx(float(mine["depth"]), float(theirs["depth"])) or mine["fill"] != theirs["fill"]:
			return false
	return true


func depth_of(site: StringName) -> float:
	return float((cavities[site] as Dictionary)["depth"]) if cavities.has(site) else 0.0


func fill_of(site: StringName) -> StringName:
	return (cavities[site] as Dictionary)["fill"] if cavities.has(site) else &"fill_empty"


func round_of(edge: StringName) -> float:
	return float(rounds.get(edge, 0.0))


func shave_of(face: int) -> float:
	return shave[face - 1]


func set_cavity(site: StringName, depth: float, fill: StringName) -> void:
	if depth <= 0.0:
		cavities.erase(site)
	else:
		cavities[site] = {"depth": depth, "fill": fill}


func set_round(edge: StringName, radius: float) -> void:
	if radius <= 0.0:
		rounds.erase(edge)
	else:
		rounds[edge] = radius


func to_dict() -> Dictionary:
	var cav: Dictionary = {}
	for site in cavities:
		cav[String(site)] = {"depth": cavities[site]["depth"], "fill": String(cavities[site]["fill"])}
	var rnd: Dictionary = {}
	for edge in rounds:
		rnd[String(edge)] = rounds[edge]
	var sh: Array = []
	for value in shave:
		sh.append(value)
	return {"shave": sh, "rounds": rnd, "cavities": cav, "beads": beads}


static func from_dict(data: Dictionary) -> DieDesign:
	var design := DieDesign.new()
	var sh: Array = data.get("shave", [])
	for i in mini(sh.size(), 6):
		design.shave[i] = float(sh[i])
	var rnd: Dictionary = data.get("rounds", {})
	for edge in rnd:
		design.rounds[StringName(edge)] = float(rnd[edge])
	var cav: Dictionary = data.get("cavities", {})
	for site in cav:
		design.cavities[StringName(site)] = {"depth": float(cav[site]["depth"]), "fill": StringName(cav[site]["fill"])}
	design.beads = int(data.get("beads", 0))
	return design
