extends TestCase


func _scene_for(args: Dictionary) -> Control:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene: Control = (load("res://scenes/bench.tscn") as PackedScene).instantiate()
	scene.host = FlowHost.create(args, true)
	root.add_child(scene)
	return scene


func _release(scene: Control) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	root.remove_child(scene)
	scene.free()


func test_bench_scene_builds_and_runs_headless() -> void:
	var scene := _scene_for({"contract": "c00_test_scale", "screen": "bench"})
	var controller: BenchController = scene._flow.controller
	check(controller != null, "controller created")
	if controller != null:
		controller.select_tool(&"tool_drill")
		controller.set_target(&"pip_6_1")
		controller.hold_begin()
		for i in 30:
			scene._process(1.0 / 60.0)
		controller.hold_end()
		scene._process(1.0 / 60.0)
		check(controller.session.design.depth_of(&"pip_6_1") > 0.0, "the scene drove the drill")
		controller.practice_roll()
		scene._process(1.0 / 60.0)
		controller.toggle_xray()
		scene._process(1.0 / 60.0)
	_release(scene)


func test_scene_walks_card_bench_inspection_verdict() -> void:
	var scene := _scene_for({"contract": "c01_sixes", "screen": "card"})
	var flow: FlowMachine = scene._flow
	check_eq(flow.state, FlowMachine.State.CARD, "starts on the card")
	scene._process(0.016)
	check(scene._card.visible, "card panel shown")
	flow.confirm()
	scene._process(0.016)
	check_eq(flow.state, FlowMachine.State.BENCH, "bench after accept")
	check(not scene._card.visible, "card hidden on the bench")
	for i in 20:
		scene._process(0.1)
	check(not flow.in_arrival(), "die has arrived")
	check(scene.anchor_position("pip:pip_6_2") != Vector2.INF, "hint anchor on a pip resolves")
	check(scene.anchor_position("com_dot") != Vector2.INF, "hint anchor on the dot resolves")
	check(scene.anchor_position("paid_line:6") != Vector2.INF, "hint anchor on the paid line resolves")
	check(scene._hints.text == Strings.HINTS["c01_hint_1"], "first hint shows at the start")
	flow.controller.run_command(BenchCommand.drill(&"pip_6_1", 3.0))
	scene._process(0.1)
	check(flow.submit(), "submit from the bench")
	for i in 90:
		scene._process(0.1)
		if flow.state == FlowMachine.State.VERDICT:
			break
	check_eq(flow.state, FlowMachine.State.VERDICT, "verdict after the inspection")
	check(scene._verdict_panel.visible, "verdict panel shown")
	for i in 40:
		scene._process(0.1)
	check(flow.can_continue(), "continue enabled after the stamp time")
	_release(scene)


func test_title_scene_builds() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene: Control = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	scene.host = FlowHost.create({}, true)
	root.add_child(scene)
	scene._process(0.016)
	check(scene._title.visible, "title shown")
	check(scene._title.button(&"new") != null, "new game button")
	check_eq(scene._title.button(&"quit") != null, not OS.has_feature("web"), "quit hidden only on the web")
	root.remove_child(scene)
	scene.free()
