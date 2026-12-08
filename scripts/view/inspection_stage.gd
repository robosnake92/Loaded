class_name InspectionStage extends Node3D

const TRAY_Y_CM := -0.8
const TRAY_SIZE := Vector2(11.0, 7.0)
const RIM_CM := 0.35
const DIE_SLOTS := 3
const LAUNCH_EVERY_S := 0.3
const FLIGHT_S := 0.75
const HAND_REST := 6.2
const GLASS_RADIUS_CM := 2.1
const GLASS_HEIGHT_CM := 4.6
const LIQUID_HEIGHT_CM := 3.2
const NEEDLE_MAX_DEG := 38.0
const PAN_Y_CM := 1.2

var _balance: BalanceDef
var _design: DieDesign
var _mass: MassProps.Result
var _mesh: ArrayMesh
var _material: StandardMaterial3D
var _dice: Array[MeshInstance3D] = []
var _hands: Array[Node3D] = []
var _check_die: MeshInstance3D
var _tray: Node3D
var _caliper: Node3D
var _jaws: Array[MeshInstance3D] = []
var _glass: Node3D
var _scale: Node3D
var _needle: Node3D
var _pan: MeshInstance3D


func setup(balance: BalanceDef) -> void:
	_balance = balance
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.roughness = 0.45
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_build_tray()
	_build_hands()
	_build_caliper()
	_build_glass()
	_build_scale()
	for i in DIE_SLOTS:
		var die := MeshInstance3D.new()
		die.material_override = _material
		add_child(die)
		_dice.append(die)
	_check_die = MeshInstance3D.new()
	_check_die.material_override = _material
	add_child(_check_die)
	visible = false


func begin(design: DieDesign, mass: MassProps.Result) -> void:
	_design = design
	_mass = mass
	_mesh = DieMeshBuilder.build_body(design, _balance)
	for die in _dice:
		die.mesh = _mesh
	_check_die.mesh = _mesh
	visible = true
	_show_part(InspectionSequence.ROLLS)


func end() -> void:
	visible = false


# One frame of a roll phase: `elapsed_s` into `total_s`, landing on the faces in `rolls`.
func show_rolls(rolls: PackedInt32Array, elapsed_s: float, total_s: float) -> void:
	_show_part(InspectionSequence.ROLLS)
	var count := rolls.size()
	if count == 0:
		return
	var newest := int(floor(elapsed_s / LAUNCH_EVERY_S))
	for slot in DIE_SLOTS:
		var die := _dice[slot]
		var launch := newest - posmod(newest - slot, DIE_SLOTS)
		if launch < 0:
			die.visible = false
			continue
		die.visible = true
		var launch_time := float(launch) * LAUNCH_EVERY_S
		var roll_index := clampi(int(launch_time / total_s * float(count)), 0, count - 1)
		var u := (elapsed_s - launch_time) / FLIGHT_S
		var side := -1.0 if launch % 2 == 0 else 1.0
		var start := Vector3(side * HAND_REST * 0.8, 1.8, _jitter(launch, 1) * 1.2)
		var end := Vector3(_jitter(launch, 2) * 3.4, 0.0, _jitter(launch, 3) * 1.8)
		var yaw := _jitter(launch, 4) * PI
		var axis := Vector3(_jitter(launch, 5), 1.0, _jitter(launch, 6))
		die.transform = Tumble.pose(u, start, end, rolls[roll_index], yaw, axis)
	for h in 2:
		var side := -1.0 if h == 0 else 1.0
		var last := newest - posmod(newest - h, 2)
		var since := elapsed_s - float(last) * LAUNCH_EVERY_S
		var until_next := float(last + 2) * LAUNCH_EVERY_S - elapsed_s
		var reach := maxf(1.0 - clampf(since / 0.45, 0.0, 1.0), 1.0 - clampf(until_next / 0.12, 0.0, 1.0))
		if last < 0:
			reach = 0.0
		_hands[h].position = Vector3(side * (HAND_REST - 2.0 * reach), 1.6 + 0.5 * reach, 0.0)
		_hands[h].rotation = Vector3(0.0, 0.0, -side * 0.5 * reach)


# One frame of a physical check: `progress` runs 0 to 1 through the check's duration.
func show_check(check: StringName, progress: float) -> void:
	_show_part(check)
	match check:
		&"check_caliper":
			_animate_caliper(progress)
		&"check_float":
			_animate_float(progress)
		&"check_scale":
			_animate_scale(progress)


func _show_part(kind: StringName) -> void:
	var rolling := kind == InspectionSequence.ROLLS
	_tray.visible = rolling or kind == &"check_caliper"
	for die in _dice:
		if not rolling:
			die.visible = false
	for hand in _hands:
		hand.visible = rolling
	_caliper.visible = kind == &"check_caliper"
	_glass.visible = kind == &"check_float"
	_scale.visible = kind == &"check_scale"
	_check_die.visible = not rolling


func _animate_caliper(progress: float) -> void:
	var axis := mini(2, int(progress * 3.0))
	var local := progress * 3.0 - float(axis)
	var orientations: Array[Basis] = [Basis(), Basis(Vector3.BACK, -PI * 0.5), Basis(Vector3.UP, PI * 0.5)]
	_check_die.transform = Transform3D(orientations[axis], Vector3.ZERO)
	var width_cm: float = _mass.widths[axis] * DieMeshBuilder.UNIT
	var closing := clampf(local / 0.6, 0.0, 1.0)
	var gap := lerpf(width_cm + 1.6, width_cm, closing * closing * (3.0 - 2.0 * closing))
	for side in 2:
		var sign := -1.0 if side == 0 else 1.0
		_jaws[side].position = Vector3(sign * (gap * 0.5 + 0.3), 0.0, 0.0)


func _animate_float(progress: float) -> void:
	var settle := 1.0 - exp(-progress * 5.0)
	var wobble := cos(progress * 22.0) * exp(-progress * 4.0)
	var surface := TRAY_Y_CM + LIQUID_HEIGHT_CM
	var bob := sin(progress * 14.0) * 0.12 * exp(-progress * 3.0)
	var heavy := Vector3(_mass.com.x - _mass.centroid.x, 0.0, _mass.com.z - _mass.centroid.z)
	var tilt := deg_to_rad(_balance.float_visual_deg_per_mm * _mass.float_offset) * (settle + 0.35 * wobble)
	var basis := Basis()
	if heavy.length() > 1e-6:
		basis = Basis(Vector3.UP.cross(heavy.normalized()).normalized(), tilt)
	_check_die.transform = Transform3D(basis, Vector3(0.0, surface + bob, 0.0))


func _animate_scale(progress: float) -> void:
	var deviation := clampf((_mass.mass_g - _balance.scale_g) / (_balance.scale_tol_g * 3.0), -1.0, 1.0)
	var swing := deviation * (1.0 - exp(-progress * 6.0)) + 0.4 * exp(-progress * 3.0) * sin(progress * 26.0)
	_needle.rotation = Vector3(0.0, 0.0, -deg_to_rad(NEEDLE_MAX_DEG) * clampf(swing, -1.2, 1.2))
	var sink := -0.12 * clampf(swing, 0.0, 1.0)
	_pan.position.y = PAN_Y_CM + sink
	_check_die.transform = Transform3D(Basis(), Vector3(0.0, PAN_Y_CM + sink + 0.075 + 0.8, 0.0))


func _jitter(launch: int, salt: int) -> float:
	return float(hash("%d|%d" % [launch, salt]) % 2001) / 1000.0 - 1.0


func _flat_material(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color, alpha)
	material.roughness = 0.7
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _box(parent: Node3D, size: Vector3, position_in: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = _flat_material(color)
	instance.position = position_in
	parent.add_child(instance)
	return instance


func _build_tray() -> void:
	_tray = Node3D.new()
	add_child(_tray)
	_box(_tray, Vector3(TRAY_SIZE.x, 0.1, TRAY_SIZE.y), Vector3(0.0, TRAY_Y_CM - 0.05, 0.0), UiStyle.FELT_SHADOW)
	var brass := UiStyle.GOLD
	_box(_tray, Vector3(TRAY_SIZE.x + RIM_CM * 2.0, RIM_CM, RIM_CM), Vector3(0.0, TRAY_Y_CM + RIM_CM * 0.5, TRAY_SIZE.y * 0.5 + RIM_CM * 0.5), brass)
	_box(_tray, Vector3(TRAY_SIZE.x + RIM_CM * 2.0, RIM_CM, RIM_CM), Vector3(0.0, TRAY_Y_CM + RIM_CM * 0.5, -TRAY_SIZE.y * 0.5 - RIM_CM * 0.5), brass)
	_box(_tray, Vector3(RIM_CM, RIM_CM, TRAY_SIZE.y), Vector3(TRAY_SIZE.x * 0.5 + RIM_CM * 0.5, TRAY_Y_CM + RIM_CM * 0.5, 0.0), brass)
	_box(_tray, Vector3(RIM_CM, RIM_CM, TRAY_SIZE.y), Vector3(-TRAY_SIZE.x * 0.5 - RIM_CM * 0.5, TRAY_Y_CM + RIM_CM * 0.5, 0.0), brass)


func _build_hands() -> void:
	for h in 2:
		var hand := Node3D.new()
		var palm := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.7
		capsule.height = 3.2
		palm.mesh = capsule
		palm.rotation = Vector3(0.0, 0.0, PI * 0.5)
		palm.material_override = _flat_material(Color("c9b18f"))
		hand.add_child(palm)
		_box(hand, Vector3(1.4, 0.5, 0.9), Vector3(0.0, 0.0, 0.0), Color("8a7a60")).position.x = 2.0 * (-1.0 if h == 0 else 1.0)
		add_child(hand)
		_hands.append(hand)


func _build_caliper() -> void:
	_caliper = Node3D.new()
	add_child(_caliper)
	for side in 2:
		var jaw := _box(_caliper, Vector3(0.3, 2.6, 2.6), Vector3.ZERO, Color("a9adb3"))
		_jaws.append(jaw)
	_box(_caliper, Vector3(7.0, 0.3, 0.5), Vector3(0.0, 1.5, 0.0), Color("a9adb3"))


func _build_glass() -> void:
	_glass = Node3D.new()
	add_child(_glass)
	var cup := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = GLASS_RADIUS_CM
	cylinder.bottom_radius = GLASS_RADIUS_CM
	cylinder.height = GLASS_HEIGHT_CM
	cup.mesh = cylinder
	cup.material_override = _flat_material(Color("dfeaf2"), 0.18)
	cup.position = Vector3(0.0, TRAY_Y_CM + GLASS_HEIGHT_CM * 0.5, 0.0)
	_glass.add_child(cup)
	var liquid := MeshInstance3D.new()
	var water := CylinderMesh.new()
	water.top_radius = GLASS_RADIUS_CM - 0.05
	water.bottom_radius = GLASS_RADIUS_CM - 0.05
	water.height = LIQUID_HEIGHT_CM
	liquid.mesh = water
	liquid.material_override = _flat_material(Color("7fb5d6"), 0.35)
	liquid.position = Vector3(0.0, TRAY_Y_CM + LIQUID_HEIGHT_CM * 0.5, 0.0)
	_glass.add_child(liquid)


func _build_scale() -> void:
	_scale = Node3D.new()
	add_child(_scale)
	_box(_scale, Vector3(5.0, 0.5, 3.4), Vector3(0.0, TRAY_Y_CM + 0.25, 0.0), Color("6b5a3c"))
	_box(_scale, Vector3(0.5, 2.0, 0.5), Vector3(0.0, TRAY_Y_CM + 1.2, -1.0), Color("6b5a3c"))
	_pan = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.5
	disc.bottom_radius = 1.5
	disc.height = 0.15
	_pan.mesh = disc
	_pan.material_override = _flat_material(UiStyle.GOLD)
	_pan.position = Vector3(0.0, PAN_Y_CM, 0.0)
	_scale.add_child(_pan)
	_needle = Node3D.new()
	_needle.position = Vector3(2.9, TRAY_Y_CM + 0.7, 0.0)
	_scale.add_child(_needle)
	_box(_needle, Vector3(0.12, 2.0, 0.12), Vector3(0.0, 1.0, 0.0), UiStyle.RED_INK)
