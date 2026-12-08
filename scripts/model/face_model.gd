class_name FaceModel extends RefCounted


static func probabilities(design: DieDesign, mass: MassProps.Result, balance: BalanceDef) -> PackedFloat64Array:
	return probabilities_from(design.shave, design.rounds, mass.com, balance)


# Soft minimum over the four edge barriers of each resting face, then a softmax over faces.
static func probabilities_from(shave: PackedFloat64Array, rounds: Dictionary, com: Vector3,
		balance: BalanceDef) -> PackedFloat64Array:
	var half := MassProps.half_extents(shave, balance)
	var gamma := balance.gamma_per_mm
	var stability := PackedFloat64Array()
	stability.resize(6)
	for up in range(1, 7):
		var rest := DieGeometry.opposite(up)
		var k: int = DieGeometry.FACE_AXIS[rest - 1]
		var sigma: float = DieGeometry.FACE_SIGN[rest - 1]
		var h_rest: float = half[rest - 1] - sigma * com[k]
		var acc := 0.0
		for neighbour in DieGeometry.neighbours(rest):
			var j: int = DieGeometry.FACE_AXIS[neighbour - 1]
			var tau: float = DieGeometry.FACE_SIGN[neighbour - 1]
			var radius: float = rounds.get(DieGeometry.edge_id(rest, neighbour), 0.0)
			var dk := sigma * (half[rest - 1] - radius) - com[k]
			var dj := tau * (half[neighbour - 1] - radius) - com[j]
			var barrier := sqrt(dk * dk + dj * dj) + radius - h_rest
			acc += exp(-gamma * barrier)
		stability[up - 1] = -log(acc * 0.25) / gamma
	var top := stability[0]
	for s in stability:
		top = maxf(top, s)
	var out := PackedFloat64Array()
	out.resize(6)
	var total := 0.0
	for i in 6:
		out[i] = exp(balance.beta_per_mm * (stability[i] - top))
		total += out[i]
	for i in 6:
		out[i] /= total
	return out
