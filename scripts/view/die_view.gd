class_name DieView extends Node3D

const UNIT := DieMeshBuilder.UNIT
const BODY_ALPHA := 0.30
const DOT_RADIUS_CM := 0.06
const CROSS_ARM_CM := 0.14
const LINK_MIN_MM := 0.05
const MAX_DOT_OFFSET_MM := 6.0
const HOVER_LIFT_MM := 0.08
const RING_INNER_MM := 1.55
const RING_OUTER_MM := 2.15
const STRIP_WIDTH_MM := 0.8
const FRAME_INSET_MM := 0.5
const FRAME_WIDTH_MM := 0.55

var xray := true

var _balance: BalanceDef
var _body: MeshInstance3D
var _shadow: MeshInstance3D
var _solid_material: StandardMaterial3D
var _xray_material: StandardMaterial3D
var _cavity_root: Node3D
var _cavities: Dictionary = {}
var _cavity_materials: Dictionary = {}
var _x_ray_marks: Node3D
var _dot: MeshInstance3D
var _cross: MeshInstance3D
var _link: MeshInstance3D
var _cross_mesh := ImmediateMesh.new()
var _link_mesh := ImmediateMesh.new()
var _hover: MeshInstance3D
var _hover_material: StandardMaterial3D
var _pulse_root: Node3D
var _pulse_material: StandardMaterial3D
var _pulse_targets: Array[StringName] = []
var _hover_target: StringName = &""
var _hover_blocked := false
var _design: DieDesign
var _time := 0.0


func setup(balance: BalanceDef) -> void:
	_balance = balance
	_solid_material = StandardMaterial3D.new()
	_solid_material.vertex_color_use_as_albedo = true
	_solid_material.roughness = 0.45
	_solid_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_xray_material = StandardMaterial3D.new()
	_xray_material.vertex_color_use_as_albedo = true
	_xray_material.albedo_color = Color(1, 1, 1, BODY_ALPHA)
	_xray_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_xray_material.roughness = 0.4
	_xray_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_body = MeshInstance3D.new()
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	_shadow = MeshInstance3D.new()
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_shadow)

	_cavity_root = Node3D.new()
	add_child(_cavity_root)
	_x_ray_marks = Node3D.new()
	add_child(_x_ray_marks)

	_cross = _line_instance(_cross_mesh, UiStyle.INK)
	_x_ray_marks.add_child(_cross)
	_link = _line_instance(_link_mesh, Color(UiStyle.RED_INK, 0.8))
	_x_ray_marks.add_child(_link)
	var dot_material := StandardMaterial3D.new()
	dot_material.albedo_color = UiStyle.RED_INK
	dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_material.no_depth_test = true
	dot_material.render_priority = 10
	_dot = MeshInstance3D.new()
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = DOT_RADIUS_CM
	dot_mesh.height = DOT_RADIUS_CM * 2.0
	_dot.mesh = dot_mesh
	_dot.material_override = dot_material
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_x_ray_marks.add_child(_dot)

	_hover_material = _glow_material(UiStyle.AMBER)
	_hover = MeshInstance3D.new()
	_hover.material_override = _hover_material
	_hover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hover)
	_pulse_material = _glow_material(UiStyle.AMBER)
	_pulse_root = Node3D.new()
	add_child(_pulse_root)
	set_xray(true)


func _process(delta: float) -> void:
	_time += delta
	if not _pulse_targets.is_empty():
		var wave := 0.5 + 0.5 * sin(_time * 5.0)
		_pulse_material.albedo_color = UiStyle.AMBER.lerp(UiStyle.DIE_IVORY, wave * 0.8)


func show_design(design: DieDesign, mass: MassProps.Result) -> void:
	_design = design
	var mesh := DieMeshBuilder.build_body(design, _balance)
	_body.mesh = mesh
	_shadow.mesh = mesh
	_sync_cavities(design)
	_place_marks(design, mass)
	_rebuild_highlight()
	_rebuild_pulses()


func set_xray(on: bool) -> void:
	xray = on
	_body.material_override = _xray_material if on else _solid_material
	_cavity_root.visible = on
	_x_ray_marks.visible = on


func set_hover(target: StringName, blocked: bool) -> void:
	if target == _hover_target and blocked == _hover_blocked:
		return
	_hover_target = target
	_hover_blocked = blocked
	_rebuild_highlight()


func set_pulse(targets: Array[StringName]) -> void:
	if targets == _pulse_targets:
		return
	_pulse_targets = targets.duplicate()
	_rebuild_pulses()


# World position of the weight dot.
func dot_position() -> Vector3:
	return _dot.global_position


# Die-space position (centimetres) of the middle of a target on the drawn surface.
func target_point(target: StringName) -> Vector3:
	var half := DieMeshBuilder.visual_half(_design, _balance)
	if DieGeometry.is_site(target):
		var face := DieGeometry.site_face(target)
		var point := DieGeometry.site_tangent(target, _balance.pip_offset_mm)
		point[DieGeometry.FACE_AXIS[face - 1]] = float(DieGeometry.FACE_SIGN[face - 1]) * half[face - 1]
		return point * UNIT
	if DieGeometry.is_face_id(target):
		var face := DieGeometry.face_from_id(target)
		var point := Vector3.ZERO
		point[DieGeometry.FACE_AXIS[face - 1]] = float(DieGeometry.FACE_SIGN[face - 1]) * half[face - 1]
		return point * UNIT
	if DieGeometry.is_edge(target):
		var faces := DieGeometry.edge_faces(target)
		var point := Vector3.ZERO
		point[DieGeometry.FACE_AXIS[faces.x - 1]] = float(DieGeometry.FACE_SIGN[faces.x - 1]) * half[faces.x - 1]
		point[DieGeometry.FACE_AXIS[faces.y - 1]] = float(DieGeometry.FACE_SIGN[faces.y - 1]) * half[faces.y - 1]
		return point * UNIT
	return Vector3.ZERO


# Outward direction at a target in die space.
func target_normal(target: StringName) -> Vector3:
	if DieGeometry.is_site(target):
		return DieGeometry.face_normal(DieGeometry.site_face(target))
	if DieGeometry.is_face_id(target):
		return DieGeometry.face_normal(DieGeometry.face_from_id(target))
	if DieGeometry.is_edge(target):
		var faces := DieGeometry.edge_faces(target)
		return (DieGeometry.face_normal(faces.x) + DieGeometry.face_normal(faces.y)).normalized()
	return Vector3.UP


func _line_instance(mesh: ImmediateMesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	material.render_priority = 9
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _glow_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _sync_cavities(design: DieDesign) -> void:
	for site in _cavities.keys():
		if not design.cavities.has(site):
			(_cavities[site] as Node).queue_free()
			_cavities.erase(site)
	for site in design.cavities:
		var instance: MeshInstance3D = _cavities.get(site)
		if instance == null:
			instance = MeshInstance3D.new()
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_cavity_root.add_child(instance)
			_cavities[site] = instance
		instance.mesh = DieMeshBuilder.cavity_mesh(_balance, design.depth_of(site))
		instance.transform = DieMeshBuilder.cavity_transform(design, site, _balance)
		instance.material_override = _cavity_material(design.fill_of(site))


func _cavity_material(fill: StringName) -> StandardMaterial3D:
	if not _cavity_materials.has(fill):
		var material := StandardMaterial3D.new()
		material.albedo_color = DieMeshBuilder.fill_color(fill)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cavity_materials[fill] = material
	return _cavity_materials[fill]


func _place_marks(design: DieDesign, mass: MassProps.Result) -> void:
	var half := DieMeshBuilder.visual_half(design, _balance)
	var centre := Vector3(half[1] - half[4], half[0] - half[5], half[2] - half[3]) * 0.5
	var offset := (mass.com - mass.centroid) * _balance.com_visual_gain
	if offset.length() > MAX_DOT_OFFSET_MM:
		offset = offset.normalized() * MAX_DOT_OFFSET_MM
	var dot_at := (centre + offset) * UNIT
	var cross_at := centre * UNIT
	_dot.position = dot_at
	_cross_mesh.clear_surfaces()
	_cross_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis in 3:
		var arm := Vector3.ZERO
		arm[axis] = CROSS_ARM_CM
		_cross_mesh.surface_add_vertex(cross_at - arm)
		_cross_mesh.surface_add_vertex(cross_at + arm)
	_cross_mesh.surface_end()
	_link_mesh.clear_surfaces()
	_link.visible = mass.float_offset > LINK_MIN_MM
	if _link.visible:
		_link_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		_link_mesh.surface_add_vertex(cross_at)
		_link_mesh.surface_add_vertex(dot_at)
		_link_mesh.surface_end()


func _rebuild_highlight() -> void:
	if _design == null:
		return
	if _hover_target == &"":
		_hover.mesh = null
		return
	_hover.mesh = _highlight_mesh(_hover_target)
	_hover_material.albedo_color = UiStyle.RED_INK if _hover_blocked else UiStyle.AMBER


func _rebuild_pulses() -> void:
	if _design == null:
		return
	for child in _pulse_root.get_children():
		child.queue_free()
	for target in _pulse_targets:
		var instance := MeshInstance3D.new()
		instance.mesh = _highlight_mesh(target)
		instance.material_override = _pulse_material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pulse_root.add_child(instance)


func _highlight_mesh(target: StringName) -> ArrayMesh:
	var half := DieMeshBuilder.visual_half(_design, _balance)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if DieGeometry.is_site(target):
		_add_ring(tool, target, half)
	elif DieGeometry.is_face_id(target):
		_add_frame(tool, DieGeometry.face_from_id(target), half)
	elif DieGeometry.is_edge(target):
		_add_strip(tool, target, half)
	return tool.commit()


func _add_ring(tool: SurfaceTool, site: StringName, half: PackedFloat64Array) -> void:
	var face := DieGeometry.site_face(site)
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var u: int = DieGeometry.FACE_U_AXIS[face - 1]
	var v: int = DieGeometry.FACE_V_AXIS[face - 1]
	var centre := DieGeometry.site_tangent(site, _balance.pip_offset_mm)
	centre[k] = float(DieGeometry.FACE_SIGN[face - 1]) * (half[face - 1] + HOVER_LIFT_MM)
	var segments := 28
	for i in segments:
		var a0 := TAU * float(i) / segments
		var a1 := TAU * float(i + 1) / segments
		var inner0 := centre
		var inner1 := centre
		var outer0 := centre
		var outer1 := centre
		inner0[u] += cos(a0) * RING_INNER_MM
		inner0[v] += sin(a0) * RING_INNER_MM
		inner1[u] += cos(a1) * RING_INNER_MM
		inner1[v] += sin(a1) * RING_INNER_MM
		outer0[u] += cos(a0) * RING_OUTER_MM
		outer0[v] += sin(a0) * RING_OUTER_MM
		outer1[u] += cos(a1) * RING_OUTER_MM
		outer1[v] += sin(a1) * RING_OUTER_MM
		_tri(tool, inner0, outer0, outer1)
		_tri(tool, inner0, outer1, inner1)


func _add_frame(tool: SurfaceTool, face: int, half: PackedFloat64Array) -> void:
	var k: int = DieGeometry.FACE_AXIS[face - 1]
	var u: int = DieGeometry.FACE_U_AXIS[face - 1]
	var v: int = DieGeometry.FACE_V_AXIS[face - 1]
	var lo := Vector3(-half[4], -half[5], -half[3])
	var hi := Vector3(half[1], half[0], half[2])
	var plane := float(DieGeometry.FACE_SIGN[face - 1]) * (half[face - 1] + HOVER_LIFT_MM)
	var outer_lo := Vector2(lo[u] + FRAME_INSET_MM, lo[v] + FRAME_INSET_MM)
	var outer_hi := Vector2(hi[u] - FRAME_INSET_MM, hi[v] - FRAME_INSET_MM)
	var inner_lo := outer_lo + Vector2.ONE * FRAME_WIDTH_MM
	var inner_hi := outer_hi - Vector2.ONE * FRAME_WIDTH_MM
	var rects: Array[Array] = [
		[Vector2(outer_lo.x, outer_lo.y), Vector2(outer_hi.x, inner_lo.y)],
		[Vector2(outer_lo.x, inner_hi.y), Vector2(outer_hi.x, outer_hi.y)],
		[Vector2(outer_lo.x, inner_lo.y), Vector2(inner_lo.x, inner_hi.y)],
		[Vector2(inner_hi.x, inner_lo.y), Vector2(outer_hi.x, inner_hi.y)],
	]
	for rect in rects:
		var a: Vector2 = rect[0]
		var b: Vector2 = rect[1]
		var corners: Array[Vector3] = []
		for pair in [Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y), Vector2(a.x, b.y)]:
			var point := Vector3.ZERO
			point[k] = plane
			point[u] = pair.x
			point[v] = pair.y
			corners.append(point)
		_tri(tool, corners[0], corners[1], corners[2])
		_tri(tool, corners[0], corners[2], corners[3])


func _add_strip(tool: SurfaceTool, edge: StringName, half: PackedFloat64Array) -> void:
	var faces := DieGeometry.edge_faces(edge)
	var ka: int = DieGeometry.FACE_AXIS[faces.x - 1]
	var kb: int = DieGeometry.FACE_AXIS[faces.y - 1]
	var free := 3 - ka - kb
	var lo := Vector3(-half[4], -half[5], -half[3])
	var hi := Vector3(half[1], half[0], half[2])
	var centre := Vector3.ZERO
	centre[ka] = float(DieGeometry.FACE_SIGN[faces.x - 1]) * half[faces.x - 1]
	centre[kb] = float(DieGeometry.FACE_SIGN[faces.y - 1]) * half[faces.y - 1]
	var reach := STRIP_WIDTH_MM
	var box_lo := centre
	var box_hi := centre
	box_lo[ka] -= reach
	box_hi[ka] += reach
	box_lo[kb] -= reach
	box_hi[kb] += reach
	box_lo[free] = lo[free]
	box_hi[free] = hi[free]
	_add_box(tool, box_lo, box_hi)


func _add_box(tool: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var p: Array[Vector3] = []
	for i in 8:
		p.append(Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
	var quads: Array[Array] = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for q in quads:
		_tri(tool, p[q[0]], p[q[1]], p[q[2]])
		_tri(tool, p[q[0]], p[q[2]], p[q[3]])


# Vertices come in millimetres; the mesh is in centimetres.
func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a * UNIT)
	tool.add_vertex(b * UNIT)
	tool.add_vertex(c * UNIT)
