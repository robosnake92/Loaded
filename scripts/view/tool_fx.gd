class_name ToolFx extends Node3D

const REST_OFFSET_CM := 0.35
const SPIN_RAD_S := 38.0
const STROKE_CM := 0.22
const STROKE_HZ := 3.2
const DUST_AMOUNT := 24
const BEAD_DROP_S := 0.45
const BEAD_DROP_HEIGHT_CM := 1.2

var _rig := Node3D.new()
var _bit := MeshInstance3D.new()
var _file := MeshInstance3D.new()
var _dust := CPUParticles3D.new()
var _bead := MeshInstance3D.new()
var _active: StringName = &""
var _time := 0.0
var _bead_age := -1.0
var _bead_end := Vector3.ZERO


func _ready() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("9aa3ad")
	steel.metallic = 0.8
	steel.roughness = 0.35
	var bit_mesh := CylinderMesh.new()
	bit_mesh.top_radius = 0.12
	bit_mesh.bottom_radius = 0.02
	bit_mesh.height = 0.7
	_bit.mesh = bit_mesh
	_bit.material_override = steel
	_bit.position = Vector3(0, 0.35, 0)
	_rig.add_child(_bit)
	var file_mesh := BoxMesh.new()
	file_mesh.size = Vector3(0.9, 0.06, 0.3)
	_file.mesh = file_mesh
	_file.material_override = steel
	_file.position = Vector3(0, 0.05, 0)
	_rig.add_child(_file)
	add_child(_rig)

	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.012
	dust_mesh.height = 0.024
	var dust_material := StandardMaterial3D.new()
	dust_material.albedo_color = UiStyle.DIE_IVORY
	dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_material
	_dust.mesh = dust_mesh
	_dust.amount = DUST_AMOUNT
	_dust.lifetime = 0.5
	_dust.direction = Vector3.UP
	_dust.spread = 55.0
	_dust.initial_velocity_min = 0.4
	_dust.initial_velocity_max = 0.9
	_dust.gravity = Vector3(0, -1.6, 0)
	_dust.emitting = false
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_dust)

	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.05
	bead_mesh.height = 0.1
	var bead_material := StandardMaterial3D.new()
	bead_material.albedo_color = UiStyle.TUNGSTEN
	bead_material.metallic = 0.7
	_bead.mesh = bead_mesh
	_bead.material_override = bead_material
	_bead.visible = false
	add_child(_bead)
	_rig.visible = false


# Shows the tool working at a world position with the given outward normal.
func begin(tool: StringName, point: Vector3, normal: Vector3) -> void:
	_active = tool
	_rig.visible = true
	_bit.visible = tool == &"tool_drill"
	_file.visible = tool == &"tool_shave" or tool == &"tool_round"
	_rig.global_transform = Transform3D(_basis_up(normal), point)
	_dust.emitting = true


func end() -> void:
	_active = &""
	_rig.visible = false
	_dust.emitting = false


func is_working() -> bool:
	return _active != &""


func drop_bead(end_point: Vector3) -> void:
	_bead_end = end_point
	_bead_age = 0.0
	_bead.visible = true
	_bead.global_position = end_point + Vector3.UP * BEAD_DROP_HEIGHT_CM


func _process(delta: float) -> void:
	_time += delta
	if _active == &"tool_drill":
		_bit.rotation.y += SPIN_RAD_S * delta
		_bit.position.y = 0.35 + 0.03 * sin(_time * 40.0)
	elif _active != &"":
		_file.position.x = sin(_time * TAU * STROKE_HZ) * STROKE_CM
	if _bead_age >= 0.0:
		_bead_age += delta
		var t := clampf(_bead_age / BEAD_DROP_S, 0.0, 1.0)
		_bead.global_position = _bead_end + Vector3.UP * BEAD_DROP_HEIGHT_CM * (1.0 - t * t)
		if t >= 1.0:
			_bead_age = -1.0
			_bead.visible = false


static func _basis_up(normal: Vector3) -> Basis:
	var up := normal.normalized()
	if up.length() < 0.5:
		return Basis()
	var helper := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := helper.cross(up).normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up, z)
