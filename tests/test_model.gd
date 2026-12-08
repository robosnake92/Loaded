extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func test_k0_fair_die() -> void:
	var p := Calibration.probabilities(DieDesign.new(), balance)
	for i in 6:
		check_near(p[i], 1.0 / 6.0, 1e-9, "fair face %d" % (i + 1))


func test_k1_to_k4_targets() -> void:
	var report := Calibration.report(balance)
	check(report["k1_p6"] >= 18.5 and report["k1_p6"] <= 20.5, "K1 p6 %s" % report["k1_p6"])
	check(report["k2_p6"] >= 24.0 and report["k2_p6"] <= 32.0, "K2 p6 %s" % report["k2_p6"])
	check(report["k3_gain_pts"] >= 2.0 and report["k3_gain_pts"] <= 4.0, "K3 gain %s" % report["k3_gain_pts"])
	check(report["k4_gain_pts"] >= 1.5 and report["k4_gain_pts"] <= 4.5, "K4 gain %s" % report["k4_gain_pts"])


func _random_design(rng: RandomNumberGenerator) -> DieDesign:
	var design := DieDesign.new()
	for i in 6:
		design.shave[i] = snappedf(rng.randf_range(0.0, 0.4), 0.01)
	for edge in DieGeometry.EDGE_IDS:
		if rng.randf() < 0.5:
			design.set_round(edge, snappedf(rng.randf_range(0.1, 1.0), 0.01))
	for site in DieGeometry.site_ids():
		if rng.randf() < 0.3:
			var fill: StringName = [&"fill_empty", &"fill_lead", &"fill_tungsten"][rng.randi() % 3]
			design.set_cavity(site, snappedf(rng.randf_range(0.5, 3.0), 0.1), fill)
	design.beads = rng.randi() % 9
	return design


func test_k5_symmetry() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rotations := DieGeometry.rotations()
	check_eq(rotations.size(), 24, "rotation count")
	for trial in 5:
		var design := _random_design(rng)
		var mass := MassProps.compute(design, balance)
		var base := FaceModel.probabilities(design, mass, balance)
		var parts := MassProps.cavity_parts(design, balance)
		for basis in rotations:
			var shave := PackedFloat64Array([0, 0, 0, 0, 0, 0])
			var rounds: Dictionary = {}
			var moved_parts: Array[Dictionary] = []
			for face in range(1, 7):
				shave[DieGeometry.rotate_face(face, basis) - 1] = design.shave_of(face)
			for edge in design.rounds:
				var faces := DieGeometry.edge_faces(edge)
				var moved := DieGeometry.edge_id(DieGeometry.rotate_face(faces.x, basis), DieGeometry.rotate_face(faces.y, basis))
				rounds[moved] = design.rounds[edge]
			for part in parts:
				var copy: Dictionary = part.duplicate()
				copy["face"] = DieGeometry.rotate_face(part["face"], basis)
				copy["tangent"] = basis * (part["tangent"] as Vector3)
				moved_parts.append(copy)
			var rotated_mass := MassProps.compute_parts(shave, rounds, moved_parts, design.beads, balance)
			var rotated := FaceModel.probabilities_from(shave, rounds, rotated_mass.com, balance)
			check_near(rotated_mass.mass_g, mass.mass_g, 1e-9, "mass under rotation")
			for face in range(1, 7):
				var target := DieGeometry.rotate_face(face, basis)
				check_near(rotated[target - 1], base[face - 1], 1e-9, "trial %d face %d" % [trial, face])


func test_k6_monotone_drilling() -> void:
	for base_depth in [0.0, 3.5]:
		for site in Calibration.SIX_SITES:
			var design := DieDesign.new()
			for other in Calibration.SIX_SITES:
				if other != site and base_depth > 0.0:
					design.set_cavity(other, base_depth, &"fill_empty")
			var previous := -1.0
			var depth := 0.0
			while depth <= 7.0 + 1e-9:
				design.set_cavity(site, depth, &"fill_empty")
				var p6 := Calibration.probabilities(design, balance)[5]
				check(p6 >= previous - 1e-12, "%s base %.1f depth %.1f: p6 fell" % [site, base_depth, depth])
				previous = p6
				depth += 0.5


func test_blank_mass_and_bore_centre() -> void:
	var blank := MassProps.compute(DieDesign.new(), balance)
	check_near(blank.mass_g, 5.325, 0.001, "blank mass")
	check_near(blank.com.length(), 0.0, 1e-12, "blank com")
	var bored := DieDesign.new()
	bored.set_cavity(&"pip_1_1", 7.0, &"fill_empty")
	var result := MassProps.compute(bored, balance)
	check_near(result.com.y, -0.0479, 0.0005, "com y under one bore")
	check_near(result.com.x, 0.0, 1e-12, "com x")
	check_near(result.float_offset, 0.0479, 0.0005, "float offset")


func test_shaved_widths() -> void:
	var design := DieDesign.new()
	design.shave[1] = 0.2
	var result := MassProps.compute(design, balance)
	check_near(result.widths.x, 15.80, 1e-5, "width x")
	check_near(result.widths.y, 16.00, 1e-5, "width y")
	check_near(result.widths.z, 16.00, 1e-5, "width z")
	check_near(result.float_offset, 0.0, 1e-9, "shaving keeps com on the centroid")


func test_fill_and_round_mass() -> void:
	var filled := DieDesign.new()
	filled.set_cavity(&"pip_1_1", 7.0, &"fill_tungsten")
	var expected := 5.3248 + PI * 1.96 * 7.0 * (19.25 - 1.3) * 0.001
	check_near(MassProps.compute(filled, balance).mass_g, expected, 1e-6, "tungsten bore mass")
	var rounded := DieDesign.new()
	rounded.set_round(&"edge_2_3", 1.0)
	var removed := (1.0 - PI / 4.0) * 16.0 * 1.3 * 0.001
	check_near(MassProps.compute(rounded, balance).mass_g, 5.3248 - removed, 1e-6, "rounded edge mass")


func test_design_round_trip() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var design := _random_design(rng)
	var json := JSON.new()
	check_eq(json.parse(JSON.stringify(design.to_dict())), OK, "design serialises")
	var copy := DieDesign.from_dict(json.data)
	check(design.is_equal(copy), "design survives JSON")
	check(design.is_equal(design.duplicate()), "duplicate equals")
	copy.beads += 1
	check(not design.is_equal(copy), "difference detected")
