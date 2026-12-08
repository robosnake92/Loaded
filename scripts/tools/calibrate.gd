extends SceneTree


func _initialize() -> void:
	var balance := load("res://data/balance.tres") as BalanceDef
	var report := Calibration.report(balance)
	print("K0 fair   max abs(p - 1/6) = %s" % str(report["k0_max_error"]))
	print("K1 drill  p6 = %.2f %%   target [18.5, 20.5]" % report["k1_p6"])
	print("K2 fill   p6 = %.2f %%   target [24, 32]" % report["k2_p6"])
	print("K3 flat   p1 + p6 gain = %.2f pts   target [2.0, 4.0]" % report["k3_gain_pts"])
	print("K4 round  p2 gain = %.2f pts   target [1.5, 4.5]" % report["k4_gain_pts"])
	_measure(balance)
	quit(0)


func _measure(balance: BalanceDef) -> void:
	var design := Calibration.k2_design(balance)
	design.set_round(&"edge_2_3", 0.5)
	var runs := 500
	var started := Time.get_ticks_usec()
	var p := PackedFloat64Array()
	for i in runs:
		var mass := MassProps.compute(design, balance)
		p = FaceModel.probabilities(design, mass, balance)
	print("model (mass + faces): %.3f ms" % (float(Time.get_ticks_usec() - started) / 1000.0 / runs))
	started = Time.get_ticks_usec()
	var risk := 0.0
	for i in 50:
		risk = Inspection.roll_risk(p, 300, 3.0)
	print("catch risk at N = 300: %.2f ms (risk %.3f)" % [float(Time.get_ticks_usec() - started) / 1000.0 / 50.0, risk])
	started = Time.get_ticks_usec()
	for i in 50:
		Inspection.approx_roll_risk(p, 300, 3.0)
	print("approximate risk at N = 300: %.3f ms" % (float(Time.get_ticks_usec() - started) / 1000.0 / 50.0))
