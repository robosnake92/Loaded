extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func test_targets_by_tool() -> void:
	var design := DieDesign.new()
	check_eq(Picker.targets(&"tool_drill", design).size(), 21, "21 pip sites")
	check_eq(Picker.targets(&"tool_fill", design).size(), 0, "nothing to fill yet")
	design.set_cavity(&"pip_6_2", 2.0, &"fill_empty")
	check_eq(Picker.targets(&"tool_fill", design), [&"pip_6_2"] as Array[StringName], "drilled sites only")
	check_eq(Picker.targets(&"tool_shave", design).size(), 6, "six faces")
	check_eq(Picker.targets(&"tool_round", design).size(), 12, "twelve edges")
	check_eq(Picker.targets(&"tool_counterweight", design).size(), 0, "no pointer targets for beads")
	check_eq(Picker.targets(&"tool_drill", design)[0], &"pip_1_1", "catalogue order")


func test_pick_pip_face_edge() -> void:
	var design := DieDesign.new()
	var down := Vector3(0, 0, -1)
	check_eq(Picker.pick(&"tool_drill", Vector3(4.0, 4.0, 100.0), down, design, balance), &"pip_3_3", "pip on face 3")
	check_eq(Picker.pick(&"tool_drill", Vector3(0.2, 0.3, 100.0), down, design, balance), &"pip_3_2", "centre pip")
	check_eq(Picker.pick(&"tool_drill", Vector3(0.0, 7.0, 100.0), down, design, balance), &"", "no pip within 2 mm")
	check_eq(Picker.pick(&"tool_shave", Vector3(1.0, 1.0, 100.0), down, design, balance), &"face_3", "face 3")
	check_eq(Picker.pick(&"tool_round", Vector3(7.5, 0.0, 100.0), down, design, balance), &"edge_2_3", "edge 2-3")
	check_eq(Picker.pick(&"tool_round", Vector3(0.0, 0.0, 100.0), down, design, balance), &"", "face middle has no edge")
	check_eq(Picker.pick(&"tool_drill", Vector3(40.0, 40.0, 100.0), down, design, balance), &"", "ray misses the die")
	check_eq(Picker.pick(&"tool_counterweight", Vector3(0.0, 0.0, 100.0), down, design, balance), &"", "bead tool picks nothing")


func test_pick_from_the_other_side_and_oblique() -> void:
	var design := DieDesign.new()
	var origin := Vector3(-100.0, 4.0, 4.0)
	check_eq(Picker.pick(&"tool_shave", origin, Vector3(1, 0, 0), design, balance), &"face_5", "face 5 (-X)")
	var oblique := (Vector3(0, 0, 0) - Vector3(30, 40, 50)).normalized()
	var hit := Picker.ray_hit(Vector3(30, 40, 50), oblique, DieMeshBuilder.visual_half(design, balance))
	check(not hit.is_empty(), "oblique ray hits")
	check_eq(int(hit["face"]), 3, "enters through the face reached last (+Z)")


func test_shaved_face_moves_the_hit_plane() -> void:
	var design := DieDesign.new()
	design.shave[2] = 0.4
	var half := DieMeshBuilder.visual_half(design, balance)
	var hit := Picker.ray_hit(Vector3(0, 0, 100), Vector3(0, 0, -1), half)
	check_near((hit["point"] as Vector3).z, 8.0 - 0.4 * balance.shave_visual_gain, 1e-6, "drawn plane, with the visual gain")
