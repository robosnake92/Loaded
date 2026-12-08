extends Control

const DIE_HALF_CM := 0.8
const SHADOW_BIAS := 0.05

var _die_pivot: Node3D


func _ready() -> void:
	var viewport_container := SubViewportContainer.new()
	viewport_container.stretch = true
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.anchor_right = 0.6
	add_child(viewport_container)

	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = true
	viewport_container.add_child(viewport)
	_build_scene(viewport)

	var ledger := LedgerPanel.new()
	ledger.anchor_left = 0.6
	ledger.anchor_right = 1.0
	ledger.anchor_bottom = 1.0
	add_child(ledger)


func _build_scene(root: Node) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiStyle.FELT_SHADOW
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff1d6")
	environment.ambient_light_energy = 0.45
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	root.add_child(world_environment)

	var felt_material := StandardMaterial3D.new()
	felt_material.albedo_color = UiStyle.FELT
	felt_material.roughness = 1.0
	var felt := MeshInstance3D.new()
	var felt_mesh := PlaneMesh.new()
	felt_mesh.size = Vector2(40, 40)
	felt.mesh = felt_mesh
	felt.material_override = felt_material
	felt.position.y = -DIE_HALF_CM
	root.add_child(felt)

	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("fff0d8")
	lamp.light_energy = 0.8
	lamp.shadow_enabled = true
	lamp.shadow_bias = SHADOW_BIAS
	lamp.shadow_normal_bias = 1.0
	lamp.directional_shadow_max_distance = 30.0
	lamp.rotation_degrees = Vector3(-55, 35, 0)
	root.add_child(lamp)

	_die_pivot = Node3D.new()
	_die_pivot.rotation_degrees = Vector3(0, 25, 0)
	root.add_child(_die_pivot)

	var die_material := StandardMaterial3D.new()
	die_material.albedo_color = Color(UiStyle.DIE_IVORY, 0.30)
	die_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	die_material.roughness = 0.4
	var die := MeshInstance3D.new()
	var die_mesh := BoxMesh.new()
	die_mesh.size = Vector3.ONE * DIE_HALF_CM * 2.0
	die.mesh = die_mesh
	die.material_override = die_material
	die.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_die_pivot.add_child(die)

	var shadow_caster := MeshInstance3D.new()
	shadow_caster.mesh = die_mesh
	shadow_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_die_pivot.add_child(shadow_caster)

	var cavity_material := StandardMaterial3D.new()
	cavity_material.albedo_color = UiStyle.TUNGSTEN
	var cavity := MeshInstance3D.new()
	var cavity_mesh := CylinderMesh.new()
	cavity_mesh.top_radius = 0.14
	cavity_mesh.bottom_radius = 0.14
	cavity_mesh.height = 0.7
	cavity.mesh = cavity_mesh
	cavity.material_override = cavity_material
	cavity.position = Vector3(0.0, -0.45, 0.0)
	_die_pivot.add_child(cavity)

	var dot_material := StandardMaterial3D.new()
	dot_material.albedo_color = UiStyle.RED_INK
	dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_material.no_depth_test = true
	dot_material.render_priority = 10
	var dot := MeshInstance3D.new()
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.07
	dot_mesh.height = 0.14
	dot.mesh = dot_mesh
	dot.material_override = dot_material
	dot.position = Vector3(0.0, -0.1, 0.0)
	_die_pivot.add_child(dot)

	var camera := Camera3D.new()
	camera.fov = 35.0
	camera.position = Vector3(0, 5.4, 5.9)
	root.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
