class_name Calibration extends RefCounted

const SIX_SITES: Array[StringName] = [&"pip_6_1", &"pip_6_2", &"pip_6_3", &"pip_6_4", &"pip_6_5", &"pip_6_6"]


static func probabilities(design: DieDesign, balance: BalanceDef) -> PackedFloat64Array:
	return FaceModel.probabilities(design, MassProps.compute(design, balance), balance)


static func k1_design(balance: BalanceDef) -> DieDesign:
	var design := DieDesign.new()
	for site in SIX_SITES:
		design.set_cavity(site, balance.drill_max_mm, &"fill_empty")
	return design


static func k2_design(balance: BalanceDef) -> DieDesign:
	var design := k1_design(balance)
	design.set_cavity(&"pip_1_1", balance.drill_max_mm, &"fill_tungsten")
	return design


static func k3_design(balance: BalanceDef) -> DieDesign:
	var design := DieDesign.new()
	design.shave[0] = 0.30
	return design


static func k4_design(balance: BalanceDef) -> DieDesign:
	var design := DieDesign.new()
	for neighbour in DieGeometry.neighbours(2):
		design.set_round(DieGeometry.edge_id(2, neighbour), balance.round_max_mm)
	return design


# Percent values of each case, in the order of the calibration table.
static func report(balance: BalanceDef) -> Dictionary:
	var fair := probabilities(DieDesign.new(), balance)
	var k1 := probabilities(k1_design(balance), balance)
	var k2 := probabilities(k2_design(balance), balance)
	var k3 := probabilities(k3_design(balance), balance)
	var k4 := probabilities(k4_design(balance), balance)
	var fair_error := 0.0
	for p in fair:
		fair_error = maxf(fair_error, absf(p - 1.0 / 6.0))
	return {
		"k0_max_error": fair_error,
		"k1_p6": k1[5] * 100.0,
		"k2_p6": k2[5] * 100.0,
		"k3_gain_pts": (k3[0] + k3[5]) * 100.0 - 100.0 / 3.0,
		"k4_gain_pts": k4[1] * 100.0 - 100.0 / 6.0,
	}
