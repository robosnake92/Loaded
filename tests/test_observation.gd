extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _session(contract_id: String = "c00_test_scale") -> BenchSession:
	return BenchSession.new(ContractDef.load_file("res://data/contracts/%s.json" % contract_id, balance), balance)


func _is_tenth(value: float) -> bool:
	return absf(value * 10.0 - round(value * 10.0)) < 1e-6


func test_numbers_equal_model_rounded() -> void:
	var session := _session()
	session.apply(BenchCommand.drill(&"pip_6_1", 5.0))
	session.apply(BenchCommand.fill(&"pip_6_1", &"fill_lead"))
	session.apply(BenchCommand.shave(&"face_2", 0.2))
	session.apply(BenchCommand.round_edge(&"edge_1_2", 0.6))
	var obs := BenchObservation.from_session(session, 75)
	var p := session.probabilities()
	for i in 6:
		check_eq(obs.percents[i], snappedf(p[i] * 100.0, 0.1), "bar %d as drawn" % (i + 1))
	var limits := Inspection.band(300, 3.0)
	check_eq(obs.band_low_pct, snappedf(limits.x / 3.0, 0.1), "band low")
	check_eq(obs.band_high_pct, snappedf(limits.y / 3.0, 0.1), "band high")
	check_eq(obs.take, 75, "take")
	check_eq(obs.risk_percent, int(round(session.catch_risk() * 100.0)), "risk percent")
	check_near(obs.edge_pts, snappedf(Verdict.edge_points(p, session.contract), 0.1), 1e-9, "edge points")


func test_nothing_unrounded_or_hidden_is_exposed() -> void:
	var session := _session()
	session.apply(BenchCommand.drill(&"pip_3_2", 6.3))
	var ghost := session.preview(BenchCommand.drill(&"pip_3_1", 1.0))
	var obs := BenchObservation.from_session(session, 0, ghost)
	for value in obs.percents:
		check(_is_tenth(value), "percent %s is a tenth" % value)
	for value in obs.ghost:
		check(_is_tenth(value), "ghost %s is a tenth" % value)
	check(_is_tenth(obs.band_low_pct) and _is_tenth(obs.band_high_pct), "band in tenths")
	for entry in obs.gauges:
		var decimals: int = entry["decimals"]
		var scale := pow(10.0, decimals)
		check(absf(float(entry["reading"]) * scale - round(float(entry["reading"]) * scale)) < 1e-6,
				"%s reading rounded to %d decimals" % [entry["check"], decimals])
	for property in obs.get_property_list():
		if not int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var name := String(property["name"])
		check(not (name.contains("seed") or name.contains("design") or name.contains("prob")), "field %s leaks state" % name)
		check(typeof(obs.get(name)) != TYPE_OBJECT, "field %s holds an object" % name)


func test_gauges_follow_the_inspector() -> void:
	check_eq(BenchObservation.from_session(_session("c00_test_rolls")).gauges.size(), 0, "floor man has no gauges")
	check_eq(BenchObservation.from_session(_session("c00_test_caliper")).gauges.size(), 1, "machinist: caliper")
	check_eq(BenchObservation.from_session(_session("c00_test_float")).gauges.size(), 2, "chemist: caliper, float")
	check_eq(BenchObservation.from_session(_session("c00_test_scale")).gauges.size(), 3, "commissioner: all three")


func test_failing_gauge_reads_100_percent_and_flags() -> void:
	var session := _session()
	session.apply(BenchCommand.shave(&"face_1", 0.4))
	var obs := BenchObservation.from_session(session)
	var caliper := obs.gauge(&"check_caliper")
	check(not caliper["ok"], "caliper fails")
	check_eq(caliper["flag"], "SHORT", "caliper flag")
	check(float(caliper["reading"]) < balance.caliper_min_mm, "displayed reading is under the limit")
	check_eq(obs.risk_percent, 100, "risk 100")
	check_eq(obs.risk_text, "100%", "risk text")
	check_eq(obs.risk_level, BenchObservation.RISK_RED, "risk colour")
	check(not obs.warning.is_empty(), "warning line")


func test_scale_flags_and_risk_text() -> void:
	var session := _session()
	for site in [&"pip_6_1", &"pip_6_3", &"pip_5_1"]:
		session.apply(BenchCommand.drill(site, 7.0))
	var obs := BenchObservation.from_session(session)
	var scale := obs.gauge(&"check_scale")
	check(not scale["ok"], "scale fails")
	check_eq(scale["flag"], "UNDER", "under flag")
	check(float(scale["reading"]) < balance.scale_g - balance.scale_tol_g, "reading shown under the range")
	var blank := BenchObservation.from_session(_session())
	check_eq(blank.risk_text, "2%", "fair die at N=300 reads 2%")
	check_eq(blank.payout, 0, "blank pays nothing")


func test_ghost_arrows_mark_moves_of_a_tenth() -> void:
	var session := _session()
	var ghost := session.preview(BenchCommand.drill(&"pip_6_1", 7.0))
	var obs := BenchObservation.from_session(session, 0, ghost)
	check_eq(obs.ghost.size(), 6, "ghost bars")
	for i in 6:
		var moved := obs.ghost[i] - obs.percents[i]
		var expected := 0 if absf(moved) < 0.1 - 1e-9 else (1 if moved > 0.0 else -1)
		check_eq(obs.arrows[i], expected, "arrow on bar %d" % (i + 1))
	check(obs.arrows.has(1) or obs.arrows.has(-1), "a 7 mm bore moves some bar by 0.1 pt")
	check_eq(BenchObservation.from_session(session).ghost.size(), 0, "no ghost without a preview")


func test_tally_mode_marks_out_of_band_faces() -> void:
	var session := _session("c00_test_rolls")
	var obs := BenchObservation.from_session(session)
	obs.set_tally(PackedInt32Array([8, 8, 8, 8, 8, 10]), 50, true)
	check(obs.tally_active and obs.tally_done, "tally state")
	check_near(obs.bar_percent(6), 20.0, 1e-9, "bar shows count share")
	var limits := Inspection.band(50, 3.0)
	obs.set_tally(PackedInt32Array([8, 8, 8, 8, 8, limits.y + 1]), 50, true)
	check_eq(obs.tally_out, [6] as Array[int], "face over the band is flagged")
	obs.set_tally(PackedInt32Array([8, 8, 8, 8, 8, limits.y + 1]), 20, false)
	check(obs.tally_out.is_empty(), "nothing flagged while the tally is running")
