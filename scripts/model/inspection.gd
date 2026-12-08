class_name Inspection extends RefCounted

static var _log_factorial: PackedFloat64Array = PackedFloat64Array([0.0])


static func band(n: int, z: float) -> Vector2i:
	var mean := float(n) / 6.0
	var spread := z * sqrt(float(n) * 5.0 / 36.0)
	return Vector2i(maxi(0, int(ceil(mean - spread - 1e-9))), int(floor(mean + spread + 1e-9)))


static func _factorials(upto: int) -> PackedFloat64Array:
	while _log_factorial.size() <= upto:
		_log_factorial.append(_log_factorial[_log_factorial.size() - 1] + log(float(_log_factorial.size())))
	return _log_factorial


# P(every face count lies in [lo, hi]) for a multinomial, via independent Poisson counts conditioned
# on the total: the convolution of the truncated Poisson masses at n, divided by P(Poisson(n) = n).
static func pass_probability(p: PackedFloat64Array, n: int, lo: int, hi: int) -> float:
	var logf := _factorials(n)
	var acc := PackedFloat64Array()
	acc.resize(n + 1)
	var next := PackedFloat64Array()
	next.resize(n + 1)
	var width := hi - lo + 1
	if width <= 0:
		return 0.0
	for i in 6:
		var mean := float(n) * p[i]
		var log_mean := log(mean)
		var mass := PackedFloat64Array()
		mass.resize(width)
		for x in range(lo, hi + 1):
			mass[x - lo] = exp(-mean + float(x) * log_mean - logf[x]) if x <= n else 0.0
		if i == 0:
			for x in range(lo, mini(hi, n) + 1):
				acc[x] = mass[x - lo]
			continue
		next.fill(0.0)
		for s in range(n + 1):
			var base := acc[s]
			if base == 0.0:
				continue
			var top := mini(hi, n - s)
			for x in range(lo, top + 1):
				next[s + x] += base * mass[x - lo]
		var swap := acc
		acc = next
		next = swap
	var denominator := exp(-float(n) + float(n) * log(float(n)) - logf[n])
	return clampf(acc[n] / denominator, 0.0, 1.0)


static func readings(mass: MassProps.Result) -> Dictionary:
	return {"widths": mass.widths, "float_mm": mass.float_offset, "mass_g": mass.mass_g}


# One entry per physical check the inspector runs; true when the reading is inside its limit.
static func check_passes(inspector: StringName, readings_in: Dictionary, balance: BalanceDef) -> Dictionary:
	var out: Dictionary = {}
	var checks: Array = balance.inspectors[inspector]["checks"]
	if checks.has(&"check_caliper"):
		var widths: Vector3 = readings_in["widths"]
		out[&"check_caliper"] = minf(widths.x, minf(widths.y, widths.z)) >= balance.caliper_min_mm - 1e-9
	if checks.has(&"check_float"):
		out[&"check_float"] = float(readings_in["float_mm"]) <= balance.float_max_mm + 1e-9
	if checks.has(&"check_scale"):
		out[&"check_scale"] = absf(float(readings_in["mass_g"]) - balance.scale_g) <= balance.scale_tol_g + 1e-9
	return out


static func physical_ok(inspector: StringName, readings_in: Dictionary, balance: BalanceDef) -> bool:
	var passes := check_passes(inspector, readings_in, balance)
	for check in passes:
		if not passes[check]:
			return false
	return true


static func band_z(inspector: StringName, balance: BalanceDef) -> float:
	return float(balance.inspectors[inspector]["band_z"])


static func roll_risk(p: PackedFloat64Array, n: int, z: float) -> float:
	var limits := band(n, z)
	return 1.0 - pass_probability(p, n, limits.x, limits.y)


static func catch_risk(p: PackedFloat64Array, n: int, inspector: StringName, readings_in: Dictionary,
		balance: BalanceDef) -> float:
	if not physical_ok(inspector, readings_in, balance):
		return 1.0
	return roll_risk(p, n, band_z(inspector, balance))


# Normal approximation of the roll risk, cheap enough for search loops.
static func approx_roll_risk(p: PackedFloat64Array, n: int, z: float) -> float:
	var limits := band(n, z)
	var keep := 1.0
	for i in 6:
		var mean := float(n) * p[i]
		var sd := sqrt(mean * (1.0 - p[i]))
		var tail := 0.0
		if limits.x > 0:
			tail += 0.5 * _erfc(-(float(limits.x) - 0.5 - mean) / sd * 0.70710678)
		tail += 0.5 * _erfc((float(limits.y) + 0.5 - mean) / sd * 0.70710678)
		keep *= 1.0 - minf(tail, 1.0)
	return 1.0 - keep


static func _erfc(x: float) -> float:
	var ax := absf(x)
	var t := 1.0 / (1.0 + 0.3275911 * ax)
	var poly := t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429))))
	var value := poly * exp(-ax * ax)
	return value if x >= 0.0 else 2.0 - value


# Face (1-6) of each roll, drawn from p with a seeded generator. The only randomness in the model.
static func roll(p: PackedFloat64Array, n: int, seed_value: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cumulative := PackedFloat64Array()
	var running := 0.0
	for i in 6:
		running += p[i]
		cumulative.append(running)
	var out := PackedInt32Array()
	out.resize(n)
	for r in n:
		var u := rng.randf() * running
		var face := 1
		while face < 6 and u >= cumulative[face - 1]:
			face += 1
		out[r] = face
	return out


static func tally(rolls: PackedInt32Array) -> PackedInt32Array:
	var counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for face in rolls:
		counts[face - 1] += 1
	return counts


static func inspection_seed(contract_id: StringName, attempt: int, save_seed: int, practice: int = -1) -> int:
	var text := "%s|%d|%d" % [contract_id, attempt, save_seed]
	if practice >= 0:
		text += "|practice|%d" % practice
	return text.hash()


# Game seconds the inspection sequence takes; stops after the first failing check when given.
static func sequence_seconds(inspector: StringName, n: int, balance: BalanceDef, readings_in: Dictionary,
		rolls_failed: bool) -> float:
	var total := balance.roll_base_s + balance.roll_per_roll_s * float(n)
	if rolls_failed:
		return total
	var passes := check_passes(inspector, readings_in, balance)
	for check in [&"check_caliper", &"check_float", &"check_scale"]:
		if not passes.has(check):
			continue
		total += {&"check_caliper": balance.caliper_s, &"check_float": balance.float_s, &"check_scale": balance.scale_s}[check]
		if not passes[check]:
			return total
	return total
