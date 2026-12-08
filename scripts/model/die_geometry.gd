class_name DieGeometry extends RefCounted

const AXIS_X := 0
const AXIS_Y := 1
const AXIS_Z := 2

# Indexed by face number - 1.
const FACE_AXIS: Array[int] = [1, 0, 2, 2, 0, 1]
const FACE_SIGN: Array[int] = [1, 1, 1, -1, -1, -1]
const FACE_U_AXIS: Array[int] = [0, 2, 0, 0, 2, 0]
const FACE_V_AXIS: Array[int] = [2, 1, 1, 1, 1, 2]

const SITE_LAYOUT := {
	1: [[0, 0]],
	2: [[-1, -1], [1, 1]],
	3: [[-1, -1], [0, 0], [1, 1]],
	4: [[-1, -1], [1, -1], [-1, 1], [1, 1]],
	5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]],
	6: [[-1, -1], [-1, 0], [-1, 1], [1, -1], [1, 0], [1, 1]],
}

const EDGE_IDS: Array[StringName] = [
	&"edge_1_2", &"edge_1_3", &"edge_1_4", &"edge_1_5", &"edge_2_3", &"edge_2_4",
	&"edge_2_6", &"edge_3_5", &"edge_3_6", &"edge_4_5", &"edge_4_6", &"edge_5_6",
]

static var _site_ids: Array[StringName] = []
static var _site_info: Dictionary = {}
static var _edge_by_pair: Dictionary = {}


static func _ensure_tables() -> void:
	if not _site_ids.is_empty():
		return
	for face in range(1, 7):
		var layout: Array = SITE_LAYOUT[face]
		for i in layout.size():
			var id := StringName("pip_%d_%d" % [face, i + 1])
			_site_ids.append(id)
			_site_info[id] = {"face": face, "u": int(layout[i][0]), "v": int(layout[i][1])}
	for edge in EDGE_IDS:
		var parts := String(edge).split("_")
		var a := int(parts[1])
		var b := int(parts[2])
		_edge_by_pair[a * 10 + b] = edge
		_edge_by_pair[b * 10 + a] = edge


static func site_ids() -> Array[StringName]:
	_ensure_tables()
	return _site_ids


static func is_site(id: StringName) -> bool:
	_ensure_tables()
	return _site_info.has(id)


static func site_face(id: StringName) -> int:
	_ensure_tables()
	return int(_site_info[id]["face"])


static func sites_of_face(face: int) -> Array[StringName]:
	_ensure_tables()
	var out: Array[StringName] = []
	for id in _site_ids:
		if int(_site_info[id]["face"]) == face:
			out.append(id)
	return out


# In-plane position of a site relative to its face centre, as a 3D vector with the normal axis zero.
static func site_tangent(id: StringName, pip_offset_mm: float) -> Vector3:
	_ensure_tables()
	var info: Dictionary = _site_info[id]
	var face: int = info["face"]
	var out := Vector3.ZERO
	out[FACE_U_AXIS[face - 1]] = float(info["u"]) * pip_offset_mm
	out[FACE_V_AXIS[face - 1]] = float(info["v"]) * pip_offset_mm
	return out


static func is_edge(id: StringName) -> bool:
	return EDGE_IDS.has(id)


static func edge_faces(id: StringName) -> Vector2i:
	var parts := String(id).split("_")
	return Vector2i(int(parts[1]), int(parts[2]))


static func edge_id(a: int, b: int) -> StringName:
	_ensure_tables()
	return _edge_by_pair[a * 10 + b]


static func face_id(face: int) -> StringName:
	return StringName("face_%d" % face)


static func is_face_id(id: StringName) -> bool:
	var text := String(id)
	return text.begins_with("face_") and text.length() == 6 and text[5] >= "1" and text[5] <= "6"


static func face_from_id(id: StringName) -> int:
	return int(String(id).substr(5))


static func opposite(face: int) -> int:
	return 7 - face


static func neighbours(face: int) -> Array[int]:
	var out: Array[int] = []
	for f in range(1, 7):
		if f != face and f != opposite(face):
			out.append(f)
	return out


static func face_normal(face: int) -> Vector3:
	var out := Vector3.ZERO
	out[FACE_AXIS[face - 1]] = float(FACE_SIGN[face - 1])
	return out


static func face_of_normal(normal: Vector3) -> int:
	for face in range(1, 7):
		if face_normal(face).distance_to(normal) < 0.01:
			return face
	return 0


# The 24 proper rotations of the cube as signed permutation matrices.
static func rotations() -> Array[Basis]:
	var out: Array[Basis] = []
	var perms := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	for perm in perms:
		for signs in range(8):
			var columns: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			for i in 3:
				columns[i][perm[i]] = -1.0 if (signs >> i) & 1 == 1 else 1.0
			var basis := Basis(columns[0], columns[1], columns[2])
			if basis.determinant() > 0.0:
				out.append(basis)
	return out


static func rotate_face(face: int, basis: Basis) -> int:
	return face_of_normal(basis * face_normal(face))
