class_name MassProps extends RefCounted

const CORNER_CENTROID := 0.2234
const MM3_TO_CM3 := 0.001


class Result extends RefCounted:
	var mass_g := 0.0
	var com := Vector3.ZERO
	var centroid := Vector3.ZERO
	var widths := Vector3.ZERO
	var float_offset := 0.0


# A bore described independently of the site table: the face it enters, its in-plane offset from the
# face centre, depth and fill. Lets symmetry tests rotate cavities that the pip layout would not map.
static func cavity_parts(design: DieDesign, balance: BalanceDef) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for site in design.cavities:
		var cavity: Dictionary = design.cavities[site]
		parts.append({
			"face": DieGeometry.site_face(site),
			"tangent": DieGeometry.site_tangent(site, balance.pip_offset_mm),
			"depth": float(cavity["depth"]),
			"fill": cavity["fill"],
		})
	return parts


static func half_extents(shave: PackedFloat64Array, balance: BalanceDef) -> PackedFloat64Array:
	var half := PackedFloat64Array()
	for i in 6:
		half.append(balance.die_side_mm * 0.5 - shave[i])
	return half


static func compute(design: DieDesign, balance: BalanceDef) -> Result:
	return compute_parts(design.shave, design.rounds, cavity_parts(design, balance), design.beads, balance)


static func compute_parts(shave: PackedFloat64Array, rounds: Dictionary, parts: Array[Dictionary],
		beads: int, balance: BalanceDef) -> Result:
	var half := half_extents(shave, balance)
	var lo := Vector3(-half[4], -half[5], -half[3])
	var hi := Vector3(half[1], half[0], half[2])
	var size := hi - lo
	var centroid := (hi + lo) * 0.5
	var body_rho := balance.body_density * MM3_TO_CM3
	var mass := size.x * size.y * size.z * body_rho
	var moment := centroid * mass

	for edge in rounds:
		var radius: float = rounds[edge]
		if radius <= 0.0:
			continue
		var faces := DieGeometry.edge_faces(edge)
		var ka: int = DieGeometry.FACE_AXIS[faces.x - 1]
		var kb: int = DieGeometry.FACE_AXIS[faces.y - 1]
		var sa: float = DieGeometry.FACE_SIGN[faces.x - 1]
		var sb: float = DieGeometry.FACE_SIGN[faces.y - 1]
		var kw := 3 - ka - kb
		var removed := (1.0 - PI / 4.0) * radius * radius * size[kw] * body_rho
		var where := centroid
		where[ka] = sa * (half[faces.x - 1] - CORNER_CENTROID * radius)
		where[kb] = sb * (half[faces.y - 1] - CORNER_CENTROID * radius)
		mass -= removed
		moment -= where * removed

	var bore_radius := balance.bore_diameter_mm * 0.5
	for part in parts:
		var face: int = part["face"]
		var depth: float = part["depth"]
		var volume := PI * bore_radius * bore_radius * depth
		var fill_rho: float = float(balance.fill_density[part["fill"]]) * MM3_TO_CM3
		var delta := volume * (fill_rho - body_rho)
		var k: int = DieGeometry.FACE_AXIS[face - 1]
		var where: Vector3 = part["tangent"]
		where[k] = DieGeometry.FACE_SIGN[face - 1] * (half[face - 1] - depth * 0.5)
		mass += delta
		moment += where * delta

	mass += float(beads) * balance.bead_mass_g

	var result := Result.new()
	result.mass_g = mass
	result.com = moment / mass
	result.centroid = centroid
	result.widths = size
	result.float_offset = result.com.distance_to(centroid)
	return result
