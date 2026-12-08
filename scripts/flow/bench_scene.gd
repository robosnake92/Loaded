extends Control

const SHADOW_BIAS := 0.05
const FELT_Y_CM := -0.83
const TRAY_HEIGHT := 104.0
const TICK_GAP_MSEC := 70
const BENCH_SHARE := 0.6
const PULL_BACK_DISTANCE_CM := 14.0
const PULL_BACK_PITCH_DEG := 52.0
const CAMERA_EASE := 5.0
const VERDICT_FOLLOW_S := 0.25
const PRESSED_ACTIONS: Array[StringName] = [
	&"apply_tool", &"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5", &"material_prev", &"material_next",
	&"undo", &"reset_die", &"toggle_xray", &"practice_roll", &"confirm", &"pause",
]

# Set before the scene enters the tree to run it on a private flow (tests); otherwise the
# GameFlow autoload's host is used.
var host: FlowHost
var balance: BalanceDef
var controller: BenchController

var _flow: FlowMachine
var _viewport: SubViewport
var _container: SubViewportContainer
var _camera: BenchCamera
var _die_pivot: Node3D
var _die_view: DieView
var _tool_fx: ToolFx
var _stage: InspectionStage
var _ledger: LedgerPanel
var _tray: ToolTray
var _hud: BenchHud
var _pointer: Control
var _card: ContractCard
var _verdict_panel: VerdictPanel
var _ending_panel: EndingPanel
var _pause_menu: PauseMenu
var _settings_menu: SettingsMenu
var _hints: HintLayer
var _bound: BenchController
var _seen_revision := -1
var _orbiting := false
var _bench_pose := Vector3(BenchCamera.DEFAULT_YAW_DEG, BenchCamera.DEFAULT_PITCH_DEG, BenchCamera.DEFAULT_DISTANCE_CM)
var _camera_returning := false
var _stage_on := false
var _shown_state := -1
var _sfx: Node
var _ticks_shown := 0
var _last_tick_msec := 0
var _loop_playing: StringName = &""


func _ready() -> void:
	if host == null:
		var autoload := get_node_or_null("/root/GameFlow")
		host = autoload.host if autoload != null else FlowHost.create(CliArgs.parse(), true)
	_flow = host.flow
	balance = host.balance
	_sfx = get_node_or_null("/root/Sfx")
	_build_bench()
	_build_ui()
	var args := host.args
	if args.has("camera"):
		var parts := str(args["camera"]).split(",")
		_camera.yaw_deg = float(parts[0])
		_camera.pitch_deg = float(parts[1])
		_camera.distance_cm = float(parts[2])
		_camera.orbit(0.0, 0.0)
		_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)
	_sync_state()


func _process(delta: float) -> void:
	if _flow == null:
		return
	_camera.poll_keys(delta)
	host.advance(delta)
	if host.wants_title() and get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	_sync_state()
	_verdict_panel.tick(delta)
	_ease_camera(delta)
	if controller != null:
		if controller.revision != _seen_revision or _flow.state == FlowMachine.State.INSPECTION:
			_refresh()
		else:
			_hud.clock_s = _flow.campaign.clock_s
			_hud.queue_redraw()
		_sync_fx()
		_update_stage()
		_update_hint()
		_play_cues()


func _exit_tree() -> void:
	if _sfx != null:
		_sfx.stop_all()


func _play_cue(id: StringName) -> void:
	if _sfx != null:
		_sfx.play(id)


func _play_cues() -> void:
	for id in controller.cues:
		_play_cue(id)
	controller.cues.clear()
	if _flow.state == FlowMachine.State.INSPECTION:
		var shown := _flow.sequence.rolls_shown()
		var now := Time.get_ticks_msec()
		if shown > _ticks_shown and now - _last_tick_msec >= TICK_GAP_MSEC:
			_play_cue(&"sfx_tick")
			_last_tick_msec = now
		_ticks_shown = shown
	else:
		_ticks_shown = 0


func _set_loop(id: StringName) -> void:
	if _sfx == null or id == _loop_playing:
		return
	if _loop_playing != &"":
		_sfx.stop_loop(_loop_playing)
	_loop_playing = id
	if id != &"":
		_sfx.start_loop(id)


func _input(event: InputEvent) -> void:
	if _flow == null or not event is InputEventKey or (event as InputEventKey).echo:
		return
	for action in PRESSED_ACTIONS:
		if event.is_action(action):
			_flow.handle_action(action, event.is_pressed())
			get_viewport().set_input_as_handled()
			return
	if event.is_pressed():
		if event.is_action(&"target_prev", true):
			_flow.handle_action(&"target_prev", true)
		elif event.is_action(&"target_next", true):
			_flow.handle_action(&"target_next", true)
		else:
			return
		get_viewport().set_input_as_handled()


func _build_bench() -> void:
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.anchor_right = BENCH_SHARE
	_container.anchor_bottom = 1.0
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.msaa_3d = Viewport.MSAA_4X
	_container.add_child(_viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiStyle.FELT_SHADOW
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff1d6")
	environment.ambient_light_energy = 0.45
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_viewport.add_child(world_environment)

	var felt_material := StandardMaterial3D.new()
	felt_material.albedo_color = UiStyle.FELT
	felt_material.roughness = 1.0
	var felt := MeshInstance3D.new()
	var felt_mesh := PlaneMesh.new()
	felt_mesh.size = Vector2(40, 40)
	felt.mesh = felt_mesh
	felt.material_override = felt_material
	felt.position.y = FELT_Y_CM
	_viewport.add_child(felt)

	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("fff0d8")
	lamp.light_energy = 0.8
	lamp.shadow_enabled = true
	lamp.shadow_bias = SHADOW_BIAS
	lamp.shadow_normal_bias = 1.0
	lamp.directional_shadow_max_distance = 30.0
	lamp.rotation_degrees = Vector3(-55, 35, 0)
	_viewport.add_child(lamp)

	_die_pivot = Node3D.new()
	_viewport.add_child(_die_pivot)
	_die_view = DieView.new()
	_die_pivot.add_child(_die_view)
	_die_view.setup(balance)

	_stage = InspectionStage.new()
	_viewport.add_child(_stage)
	_stage.setup(balance)
	_tool_fx = ToolFx.new()
	_viewport.add_child(_tool_fx)
	_camera = BenchCamera.new()
	_viewport.add_child(_camera)


func _build_ui() -> void:
	_pointer = Control.new()
	_pointer.anchor_right = BENCH_SHARE
	_pointer.anchor_bottom = 1.0
	_pointer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pointer.gui_input.connect(_on_pointer_input)
	_pointer.mouse_exited.connect(func() -> void:
		if controller != null:
			controller.set_target(&""))
	add_child(_pointer)

	_hud = BenchHud.new()
	_hud.anchor_right = BENCH_SHARE
	_hud.anchor_bottom = 1.0
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.gain = int(balance.com_visual_gain)
	add_child(_hud)

	_ledger = LedgerPanel.new()
	_ledger.anchor_left = BENCH_SHARE
	_ledger.anchor_right = 1.0
	_ledger.anchor_bottom = 1.0
	add_child(_ledger)
	_ledger.undo_pressed.connect(func() -> void: _on_bench(&"undo"))
	_ledger.reset_pressed.connect(func() -> void: _on_bench(&"reset_die"))
	_ledger.xray_pressed.connect(func() -> void: _on_bench(&"toggle_xray"))
	_ledger.practice_pressed.connect(func() -> void: _on_bench(&"practice_roll"))
	_ledger.submit_pressed.connect(func() -> void:
		_play_cue(&"sfx_ui")
		_flow.submit())

	_hints = HintLayer.new()
	add_child(_hints)

	_card = ContractCard.new()
	add_child(_card)
	_card.pressed.connect(_on_card_button)
	_verdict_panel = VerdictPanel.new()
	add_child(_verdict_panel)
	_verdict_panel.visible = false
	_verdict_panel.pressed.connect(_on_verdict_button)
	_ending_panel = EndingPanel.new()
	add_child(_ending_panel)
	_ending_panel.pressed.connect(_on_verdict_button)
	_pause_menu = PauseMenu.new()
	add_child(_pause_menu)
	_pause_menu.pressed.connect(_on_pause_button)
	_settings_menu = SettingsMenu.new()
	_settings_menu.bind(_flow.settings)
	add_child(_settings_menu)
	_settings_menu.pressed.connect(_on_settings_button)


func _on_bench(action: StringName) -> void:
	if _flow.state == FlowMachine.State.BENCH and not _flow.in_arrival():
		_play_cue(&"sfx_ui")
		_flow.handle_action(action, true)


func _on_card_button(id: StringName) -> void:
	if id == &"accept":
		_flow.confirm()
	elif _flow.card_is_locked():
		_flow.to_title()
	else:
		_flow.pause()


func _on_verdict_button(id: StringName) -> void:
	if id != &"continue":
		return
	if _flow.state == FlowMachine.State.ENDING:
		_flow.to_title()
	else:
		_flow.continue_after_verdict()


func _on_pause_button(id: StringName) -> void:
	match id:
		&"resume":
			_flow.resume()
		&"restart":
			_flow.restart_contract()
		&"settings":
			_flow.open_settings()
		&"title":
			_flow.to_title()


func _on_settings_button(id: StringName) -> void:
	if id == &"back":
		_flow.close_settings()
		return
	_settings_menu.apply_button(id)
	host.apply_display_settings(get_window())
	_flow.save_pending = true


func _inspector_name() -> String:
	return str(Strings.INSPECTOR_NAMES.get(_flow.contract.inspector, "")) if _flow.contract != null else ""


# Rebuilds what depends on the contract when the flow hands the scene a new controller.
func _bind(next: BenchController) -> void:
	_bound = next
	controller = next
	_seen_revision = -1
	if _tray != null:
		remove_child(_tray)
		_tray.free()
		_tray = null
	if next == null:
		return
	var contract := next.contract
	_die_pivot.basis = BenchCamera.die_basis_for_face(int(contract.bench_start.get("face_toward_camera", 6)))
	_hud.contract_line = "%s, %d rolls" % [_inspector_name(), contract.rolls]
	_ledger.inspector_name = _inspector_name()
	_tray = ToolTray.new()
	_tray.anchor_right = BENCH_SHARE
	_tray.anchor_top = 1.0
	_tray.anchor_bottom = 1.0
	_tray.offset_top = -TRAY_HEIGHT
	add_child(_tray)
	move_child(_tray, _ledger.get_index())
	_tray.setup(contract)
	_tray.tool_pressed.connect(next.select_tool)
	_tray.material_pressed.connect(next.select_material)
	_tray.bead_pressed.connect(_on_bead_pressed)
	_tray.bead_hovered.connect(next.set_bead_hover)
	_camera.frame_default()
	_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)


func _sync_state() -> void:
	if _flow.controller != _bound:
		_bind(_flow.controller)
	var state := _flow.state
	var benching := state == FlowMachine.State.BENCH
	_card.visible = state == FlowMachine.State.CARD
	_pause_menu.visible = state == FlowMachine.State.PAUSE
	_settings_menu.visible = state == FlowMachine.State.SETTINGS
	_pointer.mouse_filter = Control.MOUSE_FILTER_STOP if benching and not _flow.in_arrival() else Control.MOUSE_FILTER_IGNORE
	if _tray != null:
		_tray.visible = benching or state == FlowMachine.State.PAUSE
	_hud.visible = state != FlowMachine.State.CARD
	_ledger.visible = controller != null
	_ledger.set_locked(not benching or _flow.in_arrival())
	if state != _shown_state:
		_shown_state = state
		_on_state_entered(state)
	if state == FlowMachine.State.VERDICT:
		_verdict_panel.enable_continue(_flow.can_continue())
	_die_view.visible = controller != null and not _stage_on
	if controller == null:
		_show_blank_die()
	_die_pivot.position.y = 0.0
	if benching and _flow.arrival_left > 0.0:
		var fall := _flow.arrival_left / maxf(balance.arrival_s, 0.01)
		_die_pivot.position.y = fall * fall * 4.0


func _on_state_entered(state: int) -> void:
	if state != FlowMachine.State.ENDING:
		_ending_panel.hide_panel()
	match state:
		FlowMachine.State.CARD:
			_card.show_contract(_flow.contract, balance, _flow.campaign.index + 1, _flow.campaign.order.size(),
					_flow.locked_id, _flow.campaign.take)
			_verdict_panel.hide_panel()
		FlowMachine.State.BENCH:
			_verdict_panel.hide_panel()
			_ledger.result_line = ""
		FlowMachine.State.INSPECTION:
			_verdict_panel.hide_panel()
			_play_cue(&"sfx_clatter")
			_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)
		FlowMachine.State.VERDICT:
			_show_verdict()
			_play_verdict_cues(_flow.verdict.kind)
		FlowMachine.State.RESTART:
			_verdict_panel.show_restart(_flow.restart_forfeited)
		FlowMachine.State.ENDING:
			_verdict_panel.hide_panel()
			_ending_panel.show_ledger(_flow.campaign)
		FlowMachine.State.TITLE:
			_verdict_panel.hide_panel()
	if state != FlowMachine.State.INSPECTION and state != FlowMachine.State.VERDICT:
		_stage.end()
		_stage_on = false


func _play_verdict_cues(kind: StringName) -> void:
	_play_cue(&"sfx_stamp")
	if _sfx == null or kind == Verdict.UNPAID:
		return
	var follow: StringName = &"sfx_till" if kind == Verdict.PAID else &"sfx_caught"
	var sfx := _sfx
	get_tree().create_timer(VERDICT_FOLLOW_S).timeout.connect(func() -> void:
		if is_instance_valid(sfx):
			sfx.play(follow))


func _show_blank_die() -> void:
	if _die_view.get_meta("blank", false):
		return
	_die_view.set_meta("blank", true)
	var blank := DieDesign.new()
	_die_view.show_design(blank, MassProps.compute(blank, balance))
	_die_view.set_xray(false)


func _show_verdict() -> void:
	var result := _flow.verdict
	var lines: Array[String] = []
	var button_text := Strings.BUTTON_NEXT
	var forfeited := 0
	match result.kind:
		Verdict.PAID:
			lines.append(Strings.VERDICT_PAID_LINE % [result.payout, result.edge_pts])
			if _flow.outcome == Campaign.Outcome.COMPLETE:
				button_text = Strings.BUTTON_NEXT
		Verdict.UNPAID:
			lines.append(Strings.VERDICT_UNPAID)
			lines.append(_unpaid_detail(result))
			button_text = Strings.BUTTON_BACK_TO_BENCH
		_:
			lines.append(_caught_detail(result))
			forfeited = _flow.campaign.forfeited
			lines.append(Strings.FORFEIT_LINE % forfeited if forfeited > 0 else Strings.FORFEIT_NONE)
			button_text = Strings.BUTTON_RESTART_SET
	_verdict_panel.show_verdict(result, lines, button_text, forfeited)


func _unpaid_detail(result: Verdict.Result) -> String:
	var percent := snappedf(result.probabilities[result.face - 1] * 100.0, 0.1)
	if result.cause == &"cause_hold_floor":
		return Strings.VERDICT_UNPAID_FLOOR % [result.face, percent, _flow.contract.floor_for(result.face)]
	return Strings.VERDICT_UNPAID_LINE % [result.face, percent, _flow.contract.line_for(result.face)]


func _caught_detail(result: Verdict.Result) -> String:
	var detail := result.detail
	match result.cause:
		&"cause_rolls":
			return Strings.VERDICT_CAUGHT_ROLLS % [result.face, int(detail["count"]), int(detail["lo"]), int(detail["hi"])]
		&"cause_caliper":
			return Strings.VERDICT_CAUGHT_CALIPER % [Strings.AXIS_NAMES[int(detail["axis"])], float(detail["width"]), float(detail["limit"])]
		&"cause_float":
			return Strings.VERDICT_CAUGHT_FLOAT % [float(detail["reading"]), float(detail["limit"])]
	return Strings.VERDICT_CAUGHT_SCALE % [float(detail["reading"]),
			Strings.SCALE_OVER if bool(detail["over"]) else Strings.SCALE_UNDER]


func _on_bead_pressed(step: int) -> void:
	if controller == null:
		return
	controller.bead(step)
	if step > 0 and controller.message.is_empty():
		_tool_fx.drop_bead(_die_view.to_global(Vector3.ZERO))


func _refresh() -> void:
	_seen_revision = controller.revision
	var session := controller.session
	_die_view.set_xray(controller.xray)
	_die_view.set_meta("blank", false)
	_die_view.show_design(session.design, session.mass())
	var shown := controller.blocked_target if controller.blocked_target != &"" else controller.target
	_die_view.set_hover(shown, controller.blocked_target != &"")
	_die_view.set_pulse(controller.pulse_sites())
	var obs := controller.observe()
	_apply_flow_to_observation(obs)
	_ledger.result_line = controller.result_line
	var inspected := _flow.state == FlowMachine.State.INSPECTION or _flow.state == FlowMachine.State.VERDICT
	_ledger.heading_override = Strings.INSPECTING if inspected else ""
	_ledger.set_observation(obs, controller.reset_pending())
	if _tray != null:
		_tray.refresh(controller.tool, controller.material, controller.status_line())
		_tray.pulse_tool = controller.pulsing_tool()
	_hud.take = _flow.shown_take()
	_hud.clock_s = _flow.campaign.clock_s
	_hud.xray = controller.xray
	_hud.queue_redraw()


# During the inspection the chart shows the tally of the inspector's rolls; after a roll-band
# catch it keeps that tally, and an unpaid verdict marks the bar that missed its line.
func _apply_flow_to_observation(obs: BenchObservation) -> void:
	var state := _flow.state
	if state == FlowMachine.State.INSPECTION:
		var shown := _flow.sequence.rolls_shown()
		obs.set_tally(_flow.sequence.tally_now(), shown, _flow.sequence.part_index() > 0 or _flow.sequence.finished())
	elif state == FlowMachine.State.VERDICT:
		if _flow.verdict.kind == Verdict.CAUGHT and _flow.verdict.cause == &"cause_rolls":
			obs.set_tally(Inspection.tally(_flow.sequence.rolls), _flow.contract.rolls, true)
		elif _flow.verdict.kind == Verdict.UNPAID:
			obs.miss_face = _flow.verdict.face


func _sync_fx() -> void:
	if controller.holding and controller.target != &"":
		var point := _die_view.to_global(_die_view.target_point(controller.target))
		var normal := (_die_pivot.global_transform.basis * _die_view.target_normal(controller.target)).normalized()
		_tool_fx.begin(controller.tool, point, normal)
		_set_loop(&"sfx_drill" if controller.tool == &"tool_drill" else &"sfx_rasp")
	else:
		if _tool_fx.is_working():
			_tool_fx.end()
		_set_loop(&"")


# The inspection (and a practice roll's roll phase) plays on the stage; the bench die is hidden.
func _update_stage() -> void:
	var session := controller.session
	if _flow.state == FlowMachine.State.INSPECTION or _flow.state == FlowMachine.State.VERDICT:
		var sequence := _flow.sequence
		var kind := sequence.current_kind()
		if _flow.state == FlowMachine.State.VERDICT:
			kind = sequence.parts[sequence.parts.size() - 1]["kind"]
		var in_rolls := kind == InspectionSequence.ROLLS
		var keep_stage := _flow.state == FlowMachine.State.INSPECTION or (_flow.verdict.kind == Verdict.CAUGHT and not in_rolls)
		if not keep_stage:
			_stage.end()
			_stage_on = false
			return
		_begin_stage(session)
		if in_rolls:
			_stage.show_rolls(sequence.rolls, sequence.time_s, sequence.parts[0]["seconds"])
		else:
			_stage.show_check(kind, 1.0 if _flow.state == FlowMachine.State.VERDICT else sequence.part_progress())
	elif _flow.state == FlowMachine.State.BENCH and controller.practice_active() \
			and controller.practice_progress_s() < controller.practice_total_s():
		_begin_stage(session)
		_stage.show_rolls(controller.practice_rolls(), controller.practice_progress_s(), controller.practice_total_s())
	elif _stage_on and _flow.state == FlowMachine.State.BENCH:
		_stage.end()
		_stage_on = false


func _begin_stage(session: BenchSession) -> void:
	if not _stage_on:
		_stage.begin(session.design, session.mass())
		_stage_on = true
		_die_view.visible = false


func _ease_camera(delta: float) -> void:
	var pulled := _stage_on
	var target := _bench_pose
	if pulled:
		target = Vector3(_bench_pose.x, PULL_BACK_PITCH_DEG, PULL_BACK_DISTANCE_CM)
		_camera_returning = true
	elif _flow.state != FlowMachine.State.BENCH:
		_camera_returning = true
	if not _camera_returning:
		_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)
		return
	var weight := clampf(delta * CAMERA_EASE, 0.0, 1.0)
	_camera.yaw_deg = lerpf(_camera.yaw_deg, target.x, weight)
	_camera.pitch_deg = lerpf(_camera.pitch_deg, target.y, weight)
	_camera.distance_cm = lerpf(_camera.distance_cm, target.z, weight)
	_camera.orbit(0.0, 0.0)
	var close := absf(_camera.yaw_deg - target.x) < 0.2 and absf(_camera.pitch_deg - target.y) < 0.2 \
			and absf(_camera.distance_cm - target.z) < 0.02
	if close and not pulled and _flow.state == FlowMachine.State.BENCH:
		_camera_returning = false


func _update_hint() -> void:
	var hint := _flow.hints.active_hint() if _flow.hints != null else {}
	if hint.is_empty() or _flow.state != FlowMachine.State.BENCH or _flow.in_arrival() or _stage_on:
		_hints.clear()
		return
	var point := anchor_position(str(hint.get("anchor", "")))
	if point == Vector2.INF:
		_hints.clear()
		return
	_hints.panel_left = _ledger.position.x
	_hints.keep_above = _tray.position.y if _tray != null and anchor_in_tray(str(hint.get("anchor", ""))) else INF
	_hints.show_hint(str(Strings.HINTS.get(hint["key"], "")), point)


func anchor_in_tray(anchor: String) -> bool:
	return anchor.begins_with("tool:") or anchor == "bead_button"


# Screen position of a hint anchor, or Vector2.INF when it is not on screen.
func anchor_position(anchor: String) -> Vector2:
	var parts := anchor.split(":")
	match parts[0]:
		"pip", "face", "edge":
			return _project(_die_view.to_global(_die_view.target_point(StringName(parts[1] if parts[0] != "face" else "face_" + parts[1]))))
		"com_dot":
			return _project(_die_view.dot_position())
		"tool":
			if _tray == null:
				return Vector2.INF
			return _tray.position + _tray.tool_button_rect(StringName(parts[1])).get_center()
		"bead_button":
			if _tray == null:
				return Vector2.INF
			var rect := _tray.bead_button_rect()
			return _tray.position + Vector2(rect.get_center().x, rect.position.y)
	var point := _ledger.anchor_point(anchor)
	return _ledger.position + point if point != Vector2.INF else Vector2.INF


func _project(world: Vector3) -> Vector2:
	if _camera.is_position_behind(world):
		return Vector2.INF
	var pixels := _camera.unproject_position(world)
	return pixels * (_container.size / Vector2(_viewport.size))


func _on_pointer_input(event: InputEvent) -> void:
	if controller == null or _flow.state != FlowMachine.State.BENCH:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _orbiting:
			_camera.drag(motion.relative)
			_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)
		else:
			_hover_at(motion.position)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_hover_at(button.position)
				_flow.handle_action(&"apply_tool", button.pressed)
			MOUSE_BUTTON_RIGHT:
				_orbiting = button.pressed
			MOUSE_BUTTON_WHEEL_UP:
				_camera.wheel(1)
				_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)
			MOUSE_BUTTON_WHEEL_DOWN:
				_camera.wheel(-1)
				_bench_pose = Vector3(_camera.yaw_deg, _camera.pitch_deg, _camera.distance_cm)


func _hover_at(position_px: Vector2) -> void:
	var view_px := position_px * (Vector2(_viewport.size) / _container.size)
	var origin_world := _camera.project_ray_origin(view_px)
	var direction_world := _camera.project_ray_normal(view_px)
	var to_local := _die_view.global_transform.affine_inverse()
	var origin_mm := (to_local * origin_world) / DieMeshBuilder.UNIT
	var direction := (to_local.basis * direction_world).normalized()
	controller.set_target(Picker.pick(controller.tool, origin_mm, direction, controller.session.design, balance))
