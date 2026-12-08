extends Control

const DEFAULT_CONTRACT := "c00_test_scale"
const BALANCE_PATH := "res://data/balance.tres"
const CONTRACT_DIR := "res://data/contracts/"
const SHADOW_BIAS := 0.05
const FELT_Y_CM := -0.83
const TRAY_HEIGHT := 104.0
const BENCH_SHARE := 0.6
const PRESSED_ACTIONS: Array[StringName] = [
	&"apply_tool", &"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5", &"material_prev", &"material_next",
	&"undo", &"reset_die", &"toggle_xray", &"practice_roll", &"confirm",
]

var balance: BalanceDef
var contract: ContractDef
var controller: BenchController

var _camera: BenchCamera
var _die_pivot: Node3D
var _die_view: DieView
var _tool_fx: ToolFx
var _ledger: LedgerPanel
var _tray: ToolTray
var _hud: BenchHud
var _pointer: Control
var _seen_revision := -1
var _orbiting := false


func _ready() -> void:
	balance = load(BALANCE_PATH) as BalanceDef
	var args := CliArgs.parse()
	contract = ContractDef.load_file("%s%s.json" % [CONTRACT_DIR, str(args.get("contract", DEFAULT_CONTRACT))], balance)
	if not contract.errors.is_empty():
		push_error("contract failed to load: %s" % ", ".join(contract.errors))
		return
	controller = BenchController.new(contract, balance)
	_build_bench()
	_build_ui()
	CaptureSetup.apply(controller, args)
	if args.has("camera"):
		var parts := str(args["camera"]).split(",")
		_camera.yaw_deg = float(parts[0])
		_camera.pitch_deg = float(parts[1])
		_camera.distance_cm = float(parts[2])
		_camera.orbit(0.0, 0.0)
	_refresh()


func _process(delta: float) -> void:
	if controller == null:
		return
	_camera.poll_keys(delta)
	controller.tick(delta)
	_sync_fx()
	if controller.revision != _seen_revision:
		_refresh()
	else:
		_hud.clock_s = controller.clock_s
		_hud.queue_redraw()


func _input(event: InputEvent) -> void:
	if controller == null or not event is InputEventKey or (event as InputEventKey).echo:
		return
	for action in PRESSED_ACTIONS:
		if event.is_action(action):
			controller.handle_action(action, event.is_pressed())
			get_viewport().set_input_as_handled()
			return
	if event.is_pressed():
		if event.is_action(&"target_prev", true):
			controller.handle_action(&"target_prev", true)
		elif event.is_action(&"target_next", true):
			controller.handle_action(&"target_next", true)
		else:
			return
		get_viewport().set_input_as_handled()


func _build_bench() -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.anchor_right = BENCH_SHARE
	container.anchor_bottom = 1.0
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiStyle.FELT_SHADOW
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff1d6")
	environment.ambient_light_energy = 0.45
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var felt_material := StandardMaterial3D.new()
	felt_material.albedo_color = UiStyle.FELT
	felt_material.roughness = 1.0
	var felt := MeshInstance3D.new()
	var felt_mesh := PlaneMesh.new()
	felt_mesh.size = Vector2(40, 40)
	felt.mesh = felt_mesh
	felt.material_override = felt_material
	felt.position.y = FELT_Y_CM
	viewport.add_child(felt)

	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("fff0d8")
	lamp.light_energy = 0.8
	lamp.shadow_enabled = true
	lamp.shadow_bias = SHADOW_BIAS
	lamp.shadow_normal_bias = 1.0
	lamp.directional_shadow_max_distance = 30.0
	lamp.rotation_degrees = Vector3(-55, 35, 0)
	viewport.add_child(lamp)

	_die_pivot = Node3D.new()
	var face := int(contract.bench_start.get("face_toward_camera", 6))
	_die_pivot.basis = BenchCamera.die_basis_for_face(face)
	viewport.add_child(_die_pivot)
	_die_view = DieView.new()
	_die_pivot.add_child(_die_view)
	_die_view.setup(balance)

	_tool_fx = ToolFx.new()
	viewport.add_child(_tool_fx)
	_camera = BenchCamera.new()
	viewport.add_child(_camera)


func _build_ui() -> void:
	_pointer = Control.new()
	_pointer.anchor_right = BENCH_SHARE
	_pointer.anchor_bottom = 1.0
	_pointer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pointer.gui_input.connect(_on_pointer_input)
	_pointer.mouse_exited.connect(func() -> void: controller.set_target(&""))
	add_child(_pointer)

	_hud = BenchHud.new()
	_hud.anchor_right = BENCH_SHARE
	_hud.anchor_bottom = 1.0
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.gain = int(balance.com_visual_gain)
	_hud.contract_line = "%s, %d rolls" % [_inspector_name(), contract.rolls]
	add_child(_hud)

	_tray = ToolTray.new()
	_tray.anchor_right = BENCH_SHARE
	_tray.anchor_top = 1.0
	_tray.anchor_bottom = 1.0
	_tray.offset_top = -TRAY_HEIGHT
	add_child(_tray)
	_tray.setup(contract)
	_tray.tool_pressed.connect(controller.select_tool)
	_tray.material_pressed.connect(controller.select_material)
	_tray.bead_pressed.connect(_on_bead_pressed)
	_tray.bead_hovered.connect(controller.set_bead_hover)

	_ledger = LedgerPanel.new()
	_ledger.anchor_left = BENCH_SHARE
	_ledger.anchor_right = 1.0
	_ledger.anchor_bottom = 1.0
	_ledger.inspector_name = _inspector_name()
	add_child(_ledger)
	_ledger.undo_pressed.connect(controller.undo)
	_ledger.reset_pressed.connect(controller.reset_request)
	_ledger.xray_pressed.connect(controller.toggle_xray)
	_ledger.practice_pressed.connect(controller.practice_roll)
	_ledger.submit_pressed.connect(func() -> void: controller.submit())


func _inspector_name() -> String:
	return str(Strings.INSPECTOR_NAMES.get(contract.inspector, ""))


func _on_bead_pressed(step: int) -> void:
	controller.bead(step)
	if step > 0 and controller.message.is_empty():
		_tool_fx.drop_bead(_die_view.to_global(Vector3.ZERO))


func _refresh() -> void:
	_seen_revision = controller.revision
	var session := controller.session
	_die_view.show_design(session.design, session.mass())
	_die_view.set_xray(controller.xray)
	var shown := controller.blocked_target if controller.blocked_target != &"" else controller.target
	_die_view.set_hover(shown, controller.blocked_target != &"")
	_die_view.set_pulse(controller.pulse)
	var obs := controller.observe()
	_ledger.result_line = controller.result_line
	_ledger.set_observation(obs, controller.reset_pending())
	_tray.refresh(controller.tool, controller.material, controller.status_line())
	_hud.take = obs.take
	_hud.clock_s = controller.clock_s
	_hud.xray = controller.xray
	_hud.queue_redraw()


func _sync_fx() -> void:
	if controller.holding and controller.target != &"":
		var point := _die_view.to_global(_die_view.target_point(controller.target))
		var normal := (_die_pivot.global_transform.basis * _die_view.target_normal(controller.target)).normalized()
		_tool_fx.begin(controller.tool, point, normal)
	elif _tool_fx.is_working():
		_tool_fx.end()


func _on_pointer_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _orbiting:
			_camera.drag(motion.relative)
		else:
			_hover_at(motion.position)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_hover_at(button.position)
					controller.handle_action(&"apply_tool", true)
				else:
					controller.handle_action(&"apply_tool", false)
			MOUSE_BUTTON_RIGHT:
				_orbiting = button.pressed
			MOUSE_BUTTON_WHEEL_UP:
				_camera.wheel(1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_camera.wheel(-1)


func _hover_at(position_px: Vector2) -> void:
	var origin_world := _camera.project_ray_origin(position_px)
	var direction_world := _camera.project_ray_normal(position_px)
	var to_local := _die_view.global_transform.affine_inverse()
	var origin_mm := (to_local * origin_world) / DieMeshBuilder.UNIT
	var direction := (to_local.basis * direction_world).normalized()
	controller.set_target(Picker.pick(controller.tool, origin_mm, direction, controller.session.design, balance))
