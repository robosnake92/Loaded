extends Control

# Development capture: three dice side by side (blank, x-ray with cavities, shaved and rounded).
# Run windowed with `-- --capture <png>`.

var balance: BalanceDef = load("res://data/balance.tres")


func _ready() -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	_build(viewport)
	var labels := ["Blank", "X-ray: bores, fills, centre of mass (dot offset x4)", "Shaved x5 and rounded"]
	for i in 3:
		var label := Label.new()
		label.text = labels[i]
		label.add_theme_font_override("font", UiStyle.font_ledger())
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", UiStyle.PAPER)
		label.position = Vector2(60.0 + 400.0 * i, 20.0)
		add_child(label)


func _build(root: Node) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiStyle.FELT_SHADOW
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff1d6")
	environment.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)
	var lamp := DirectionalLight3D.new()
	lamp.light_energy = 0.9
	lamp.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(lamp)
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.position = Vector3(0, 2.2, 10.5)
	root.add_child(camera)
	camera.look_at(Vector3(0, 0, 0), Vector3.UP)

	var blank := DieDesign.new()
	var xray := DieDesign.new()
	for site in Calibration.SIX_SITES:
		xray.set_cavity(site, 6.0, &"fill_empty")
	xray.set_cavity(&"pip_6_2", 6.0, &"fill_lead")
	xray.set_cavity(&"pip_1_1", 7.0, &"fill_tungsten")
	xray.set_cavity(&"pip_2_1", 4.0, &"fill_tungsten")
	var shaped := DieDesign.new()
	shaped.shave[0] = 0.3
	shaped.shave[5] = 0.3
	shaped.shave[1] = 0.2
	for neighbour in DieGeometry.neighbours(3):
		shaped.set_round(DieGeometry.edge_id(3, neighbour), 1.0)
	shaped.set_round(&"edge_2_6", 0.6)

	var started := Time.get_ticks_usec()
	for design in [blank, xray, shaped]:
		DieMeshBuilder.build_body(design, balance)
	print("mesh build: %.2f ms each" % (float(Time.get_ticks_usec() - started) / 3000.0))

	_add_die(root, blank, -3.3, false)
	_add_die(root, xray, 0.0, true)
	_add_die(root, shaped, 3.3, false)


func _add_die(root: Node, design: DieDesign, x: float, see_through: bool) -> void:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 0, 0)
	pivot.rotation_degrees = Vector3(32, -35, 0)
	root.add_child(pivot)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.45
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if see_through:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(1, 1, 1, 0.28)
	var body := MeshInstance3D.new()
	body.mesh = DieMeshBuilder.build_body(design, balance)
	body.material_override = material
	pivot.add_child(body)
	if not see_through:
		return
	for site in design.cavities:
		var bore := MeshInstance3D.new()
		bore.mesh = DieMeshBuilder.cavity_mesh(balance, design.depth_of(site))
		var bore_material := StandardMaterial3D.new()
		bore_material.albedo_color = DieMeshBuilder.fill_color(design.fill_of(site))
		bore_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bore_material.no_depth_test = true
		bore_material.render_priority = 5
		bore.material_override = bore_material
		bore.transform = DieMeshBuilder.cavity_transform(design, site, balance)
		pivot.add_child(bore)
	var mass := MassProps.compute(design, balance)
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
	dot.position = mass.com * DieMeshBuilder.UNIT * 4.0
	pivot.add_child(dot)
	var cross_material := StandardMaterial3D.new()
	cross_material.albedo_color = UiStyle.INK
	cross_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cross_material.no_depth_test = true
	cross_material.render_priority = 9
	for axis in 3:
		var bar := MeshInstance3D.new()
		var bar_mesh := BoxMesh.new()
		var size := Vector3.ONE * 0.025
		size[axis] = 0.4
		bar_mesh.size = size
		bar.mesh = bar_mesh
		bar.material_override = cross_material
		bar.position = mass.centroid * DieMeshBuilder.UNIT
		pivot.add_child(bar)
