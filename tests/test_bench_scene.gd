extends TestCase


func test_bench_scene_builds_and_runs_headless() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := (load("res://scenes/bench.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	check(scene.controller != null, "controller created")
	if scene.controller != null:
		var controller: BenchController = scene.controller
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
	root.remove_child(scene)
	scene.free()
