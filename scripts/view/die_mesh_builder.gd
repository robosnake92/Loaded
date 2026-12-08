class_name DieMeshBuilder extends RefCounted

const UNIT := 0.1
const ARC_SEGMENTS := 5
const PIP_RADIUS_MM := 1.2
const PIP_SEGMENTS := 14
const PIP_LIFT_MM := 0.03


# Builds the outside of the die: shaved planes (drawn exaggerated by `shave_visual_gain`), rounded
# edges and pips. One unit is one centimetre.
static func build_body(design: DieDesign, balance: BalanceDef, body_color: Color = UiStyle.DIE_IVORY) -> ArrayMesh:
	var half := _visual_half(design, balance)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(body_color)
	for face in range(1, 7):
		_add_face(tool, design, half, face)
	for edge in DieGeometry.EDGE_IDS:
		var faces := DieGeometry.edge_faces(edge)
		_add_edge_strip(tool, design, half, faces.x, faces.y)
	for sx in [1, 2]:
		for sy in [0, 1]:
			for sz in [0, 1]:
				_add_corner(tool, design, half, sx, sy, sz)
	tool.set_color(UiStyle.PIP_BLACK)
	for site in DieGeometry.site_ids():
		_add_pip(tool, half, site, balance)
	return tool.commit()


static func _visual_half(design: DieDesign, balance: BalanceDef) -> PackedFloat64Array:
	var half := PackedFloat64Array()
	for i in 6:
		half.append(balance.die_side_mm * 0.5 - design.shave[i] * balance.shave_visual_gain)
	return half


static func _point(values: Array[float]) -> Vector3:
	return Vector3(values[0], values[1], values[2]) * UNIT


# The face on the positive or negative side of an axis.
static func _face_on_axis(axis: int, positive: bool) -> int:
	for face in range(1, 7):
		if DieGeometry.FACE_AXIS[face - 1] == axis and (DieGeometry.FACE_SIGN[face - 1] > 0) == positive:
			return face
	return 0


static func _radius(design: DieDesign, a: int, b: int) -> float:
	return design.round_of(DieGeometry.edge_id(a, b))


# The corner of a face's flat region at one box corner: `signs` holds the corner's sign on each axis.
static func _face_corner(design: DieDesign, half: PackedFloat64Array, face: int, signs: Vector3i) -> Vector3:
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var out: Array[float] = [0.0, 0.0, 0.0]
	out[k] = float(DieGeometry.FACE_SIGN[face - 1]) * half[face - 1]
	for axis in 3:
		if axis == k:
			continue
		var other := _face_on_axis(axis, signs[axis] > 0)
		out[axis] = float(signs[axis]) * (half[other - 1] - _radius(design, face, other))
	return _point(out)


static func _add_face(tool: SurfaceTool, design: DieDesign, half: PackedFloat64Array, face: int) -> void:
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var u: int = DieGeometry.FACE_U_AXIS[face - 1]
	var v: int = DieGeometry.FACE_V_AXIS[face - 1]
	var normal := DieGeometry.face_normal(face)
	var corners: Array[Vector3] = []
	for su in [-1, 1]:
		for sv in [-1, 1]:
			var signs := Vector3i.ZERO
			signs[u] = su
			signs[v] = sv
			signs[k] = DieGeometry.FACE_SIGN[face - 1]
			corners.append(_face_corner(design, half, face, signs))
	# corners order: (-u,-v), (-u,+v), (+u,-v), (+u,+v)
	_quad(tool, corners[0], corners[2], corners[3], corners[1], normal)


static func _arc_point(design: DieDesign, half: PackedFloat64Array, f: int, g: int, w_sign: int, t: float) -> Vector3:
	var kf: int = DieGeometry.FACE_AXIS[f - 1]
	var kg: int = DieGeometry.FACE_AXIS[g - 1]
	var kw := 3 - kf - kg
	var sf: float = DieGeometry.FACE_SIGN[f - 1]
	var sg: float = DieGeometry.FACE_SIGN[g - 1]
	var rho := _radius(design, f, g)
	var angle := t * PI * 0.5
	var w_face := _face_on_axis(kw, w_sign > 0)
	var rho_w := lerpf(_radius(design, f, w_face), _radius(design, g, w_face), t)
	var out: Array[float] = [0.0, 0.0, 0.0]
	out[kf] = sf * (half[f - 1] - rho + rho * cos(angle))
	out[kg] = sg * (half[g - 1] - rho + rho * sin(angle))
	out[kw] = float(w_sign) * (half[w_face - 1] - rho_w)
	return _point(out)


static func _arc_normal(f: int, g: int, t: float) -> Vector3:
	var angle := t * PI * 0.5
	return (DieGeometry.face_normal(f) * cos(angle) + DieGeometry.face_normal(g) * sin(angle)).normalized()


static func _segments(design: DieDesign, f: int, g: int) -> int:
	return ARC_SEGMENTS if _radius(design, f, g) > 1e-6 else 1


static func _add_edge_strip(tool: SurfaceTool, design: DieDesign, half: PackedFloat64Array, f: int, g: int) -> void:
	var segments := _segments(design, f, g)
	for i in segments:
		var t0 := float(i) / segments
		var t1 := float(i + 1) / segments
		var a0 := _arc_point(design, half, f, g, -1, t0)
		var a1 := _arc_point(design, half, f, g, -1, t1)
		var b0 := _arc_point(design, half, f, g, 1, t0)
		var b1 := _arc_point(design, half, f, g, 1, t1)
		_quad_smooth(tool, a0, b0, b1, a1, _arc_normal(f, g, t0), _arc_normal(f, g, t1))


static func _add_corner(tool: SurfaceTool, design: DieDesign, half: PackedFloat64Array, sx: int, sy: int, sz: int) -> void:
	var signs := Vector3i(1 if sx == 2 else -1, 1 if sy == 1 else -1, 1 if sz == 1 else -1)
	var faces: Array[int] = [_face_on_axis(0, signs.x > 0), _face_on_axis(1, signs.y > 0), _face_on_axis(2, signs.z > 0)]
	var ring: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for i in 3:
		var f := faces[i]
		var g := faces[(i + 1) % 3]
		var w_axis := 3 - DieGeometry.FACE_AXIS[f - 1] - DieGeometry.FACE_AXIS[g - 1]
		var w_sign := signs[w_axis]
		var segments := _segments(design, f, g)
		for step in segments:
			var t := float(step) / segments
			ring.append(_arc_point(design, half, f, g, w_sign, t))
			normals.append(_arc_normal(f, g, t))
	var centre := Vector3.ZERO
	for point in ring:
		centre += point
	centre /= float(ring.size())
	var outward := Vector3(signs.x, signs.y, signs.z).normalized()
	for i in ring.size():
		var j := (i + 1) % ring.size()
		_triangle(tool, centre, ring[i], ring[j], outward, normals[i], normals[j])


static func _add_pip(tool: SurfaceTool, half: PackedFloat64Array, site: StringName, balance: BalanceDef) -> void:
	var face := DieGeometry.site_face(site)
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var centre_mm := DieGeometry.site_tangent(site, balance.pip_offset_mm)
	centre_mm[k] = float(DieGeometry.FACE_SIGN[face - 1]) * (half[face - 1] + PIP_LIFT_MM)
	var u: int = DieGeometry.FACE_U_AXIS[face - 1]
	var v: int = DieGeometry.FACE_V_AXIS[face - 1]
	var normal := DieGeometry.face_normal(face)
	var centre := centre_mm * UNIT
	for i in PIP_SEGMENTS:
		var a0 := TAU * float(i) / PIP_SEGMENTS
		var a1 := TAU * float(i + 1) / PIP_SEGMENTS
		var p0 := centre
		var p1 := centre
		p0[u] += cos(a0) * PIP_RADIUS_MM * UNIT
		p0[v] += sin(a0) * PIP_RADIUS_MM * UNIT
		p1[u] += cos(a1) * PIP_RADIUS_MM * UNIT
		p1[v] += sin(a1) * PIP_RADIUS_MM * UNIT
		_triangle(tool, centre, p0, p1, normal, normal, normal)


static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	tool.set_normal(na)
	tool.add_vertex(a)
	tool.set_normal(nb)
	tool.add_vertex(b)
	tool.set_normal(nc)
	tool.add_vertex(c)


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_triangle(tool, a, b, c, normal, normal, normal)
	_triangle(tool, a, c, d, normal, normal, normal)


static func _quad_smooth(tool: SurfaceTool, a0: Vector3, b0: Vector3, b1: Vector3, a1: Vector3,
		n0: Vector3, n1: Vector3) -> void:
	_triangle(tool, a0, b0, b1, n0, n0, n1)
	_triangle(tool, a0, b1, a1, n0, n1, n1)


static func fill_color(fill: StringName) -> Color:
	match fill:
		&"fill_lead":
			return UiStyle.LEAD
		&"fill_tungsten":
			return UiStyle.TUNGSTEN
	return UiStyle.HOLLOW


# Cylinder for one bore in die space (x-ray view), with its transform relative to the die centre.
static func cavity_mesh(balance: BalanceDef, depth: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = balance.bore_diameter_mm * 0.5 * UNIT
	mesh.bottom_radius = mesh.top_radius
	mesh.height = depth * UNIT
	mesh.radial_segments = 16
	mesh.rings = 1
	return mesh


static func cavity_transform(design: DieDesign, site: StringName, balance: BalanceDef) -> Transform3D:
	var face := DieGeometry.site_face(site)
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var half := balance.die_side_mm * 0.5 - design.shave_of(face) * balance.shave_visual_gain
	var depth := design.depth_of(site)
	var centre := DieGeometry.site_tangent(site, balance.pip_offset_mm)
	centre[k] = float(DieGeometry.FACE_SIGN[face - 1]) * (half - depth * 0.5)
	var up := Vector3.UP
	var axis := DieGeometry.face_normal(face)
	var basis := Basis()
	if absf(axis.dot(up)) < 0.999:
		basis = Basis(Quaternion(up, axis))
	elif axis.y < 0.0:
		basis = Basis(Vector3.RIGHT, PI)
	return Transform3D(basis, centre * UNIT)
