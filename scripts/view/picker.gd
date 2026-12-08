class_name Picker extends RefCounted

const SITE_RADIUS_MM := 2.0
const EDGE_RADIUS_MM := 3.0


# Valid targets of a tool in catalogue order (the Tab cycle).
static func targets(tool: StringName, design: DieDesign) -> Array[StringName]:
	var out: Array[StringName] = []
	match tool:
		&"tool_drill":
			out.assign(DieGeometry.site_ids())
		&"tool_fill":
			for site in DieGeometry.site_ids():
				if design.cavities.has(site):
					out.append(site)
		&"tool_shave":
			for face in range(1, 7):
				out.append(DieGeometry.face_id(face))
		&"tool_round":
			out.assign(DieGeometry.EDGE_IDS)
	return out


# Where a ray (die space, millimetres) enters the box with the given half extents per face.
# Returns {} on a miss, else {point, face}.
static func ray_hit(origin: Vector3, direction: Vector3, half: PackedFloat64Array) -> Dictionary:
	var lo := Vector3(-half[4], -half[5], -half[3])
	var hi := Vector3(half[1], half[0], half[2])
	var t_enter := -INF
	var t_exit := INF
	var enter_axis := -1
	var enter_sign := 0
	for axis in 3:
		var d := direction[axis]
		if absf(d) < 1e-12:
			if origin[axis] < lo[axis] or origin[axis] > hi[axis]:
				return {}
			continue
		var t0 := (lo[axis] - origin[axis]) / d
		var t1 := (hi[axis] - origin[axis]) / d
		var sign_in := -1 if d > 0.0 else 1
		if t0 > t1:
			var swap := t0
			t0 = t1
			t1 = swap
		if t0 > t_enter:
			t_enter = t0
			enter_axis = axis
			enter_sign = sign_in
		t_exit = minf(t_exit, t1)
	if enter_axis < 0 or t_enter > t_exit or t_exit < 0.0:
		return {}
	var normal := Vector3.ZERO
	normal[enter_axis] = float(enter_sign)
	return {"point": origin + direction * t_enter, "face": DieGeometry.face_of_normal(normal)}


# The target the tool would act on for a pointer ray in die space (millimetres), or &"".
static func pick(tool: StringName, origin: Vector3, direction: Vector3, design: DieDesign,
		balance: BalanceDef) -> StringName:
	var half := DieMeshBuilder.visual_half(design, balance)
	var hit := ray_hit(origin, direction, half)
	if hit.is_empty():
		return &""
	var point: Vector3 = hit["point"]
	var face: int = hit["face"]
	match tool:
		&"tool_drill", &"tool_fill":
			return _nearest_site(face, point, balance)
		&"tool_shave":
			return DieGeometry.face_id(face)
		&"tool_round":
			return _nearest_edge(point, half)
	return &""


static func _nearest_site(face: int, point: Vector3, balance: BalanceDef) -> StringName:
	var best: StringName = &""
	var best_distance := SITE_RADIUS_MM
	for site in DieGeometry.sites_of_face(face):
		var tangent := DieGeometry.site_tangent(site, balance.pip_offset_mm)
		var distance := 0.0
		for axis in 3:
			if axis != DieGeometry.FACE_AXIS[face - 1]:
				distance += (point[axis] - tangent[axis]) * (point[axis] - tangent[axis])
		distance = sqrt(distance)
		if distance < best_distance:
			best_distance = distance
			best = site
	return best


static func _nearest_edge(point: Vector3, half: PackedFloat64Array) -> StringName:
	var best: StringName = &""
	var best_distance := EDGE_RADIUS_MM
	for edge in DieGeometry.EDGE_IDS:
		var distance := edge_distance(edge, point, half)
		if distance < best_distance:
			best_distance = distance
			best = edge
	return best


static func edge_distance(edge: StringName, point: Vector3, half: PackedFloat64Array) -> float:
	var faces := DieGeometry.edge_faces(edge)
	var ka: int = DieGeometry.FACE_AXIS[faces.x - 1]
	var kb: int = DieGeometry.FACE_AXIS[faces.y - 1]
	var da := point[ka] - float(DieGeometry.FACE_SIGN[faces.x - 1]) * half[faces.x - 1]
	var db := point[kb] - float(DieGeometry.FACE_SIGN[faces.y - 1]) * half[faces.y - 1]
	return sqrt(da * da + db * db)
