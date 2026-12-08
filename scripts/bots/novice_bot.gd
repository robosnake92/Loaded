class_name NoviceBot extends RefCounted

# Plays like a first-time player following the hints: it reads only what the screen draws (the
# BenchObservation, the tool tray and the die's visible pips, faces and edges) and acts through the
# controller's pointer and button calls. It never calls DesignSearch, FaceModel or Inspection.

const HOLD_SECONDS := {&"tool_drill": 4.0, &"tool_shave": 5.0, &"tool_round": 4.0}

var balance: BalanceDef
var attempt_cap := 5
var done := false

var _rng := RandomNumberGenerator.new()
var _queue: Array[Dictionary] = []
var _wait_s := 0.0
var _actions := 0
var _bad: Dictionary = {}
var _seeded_for: StringName = &""
var _last_submitted := -1
var _hold_left := 0.0
var _scores: Dictionary = {}


func _init(balance_in: BalanceDef) -> void:
	balance = balance_in


# One step of play: acts when it is the bot's turn. The caller ticks the flow afterwards.
func step(flow: FlowMachine, delta: float) -> void:
	if done:
		return
	if _hold_left > 0.0:
		_hold_left -= delta
		if _hold_left <= 0.0 and flow.controller != null:
			flow.controller.hold_end()
		return
	if _wait_s > 0.0:
		_wait_s -= delta
		return
	match flow.state:
		FlowMachine.State.CARD:
			if flow.card_is_locked():
				done = true
			else:
				_think()
				flow.confirm()
		FlowMachine.State.BENCH:
			if flow.in_arrival():
				return
			_bench(flow)
		FlowMachine.State.VERDICT:
			if flow.can_continue():
				_think()
				if flow.campaign.complete or _gave_up(flow):
					done = true
				else:
					flow.continue_after_verdict()
		FlowMachine.State.ENDING, FlowMachine.State.TITLE:
			done = true


func _gave_up(flow: FlowMachine) -> bool:
	return flow.verdict.kind != Verdict.PAID and flow.campaign.attempts_for(flow.contract.id) >= attempt_cap


func _think() -> void:
	_wait_s = _rng.randf_range(balance.novice_delay_s.x, balance.novice_delay_s.y)


func _bench(flow: FlowMachine) -> void:
	var controller := flow.controller
	var contract := flow.contract
	if _seeded_for != contract.id or _last_submitted != flow.campaign.attempts_for(contract.id):
		if _seeded_for != contract.id:
			_bad.clear()
		_seeded_for = contract.id
		_last_submitted = flow.campaign.attempts_for(contract.id)
		_rng.seed = hash("%s|%d|%d" % [contract.id, _last_submitted, flow.campaign.save_seed])
		_actions = 0
	if not _queue.is_empty():
		_run(flow, _queue.pop_front())
		return
	var obs := controller.observe()
	var risk := float(obs.risk_percent) / 100.0
	if _actions > 0 and _undo_needed(obs):
		_bad[_last_key] = true
		_queue.append({"kind": "undo"})
		return
	if (obs.lines_met and risk <= balance.novice_submit_risk) or _actions >= balance.novice_max_actions:
		_queue.append({"kind": "submit"})
		return
	var choice := _choose(controller, obs)
	if choice.is_empty():
		choice = _drill_and_fill(controller, obs)
	if choice.is_empty():
		_queue.append({"kind": "submit"})
		return
	_enqueue_candidate(choice)


var _last_key := ""


func _undo_needed(obs: BenchObservation) -> bool:
	for gauge in obs.gauges:
		if not gauge["ok"]:
			return true
	for entry in obs.hold:
		if obs.percents[int(entry["face"]) - 1] < float(entry["floor"]):
			return true
	return float(obs.risk_percent) / 100.0 > balance.novice_undo_risk


func _enqueue_candidate(choice: Dictionary) -> void:
	_last_key = "%s|%s" % [choice["tool"], choice["target"]]
	if choice.get("drill_first", false):
		_queue.append({"kind": "tool", "tool": &"tool_drill"})
		_queue.append({"kind": "point", "target": choice["target"]})
		_queue.append({"kind": "pause", "seconds": 0.4})
		var seconds: float = float(HOLD_SECONDS[&"tool_drill"]) * _rng.randf_range(1.0 - balance.novice_hold_jitter, 1.0 + balance.novice_hold_jitter)
		_queue.append({"kind": "hold", "seconds": seconds})
	_queue.append({"kind": "tool", "tool": choice["tool"]})
	_queue.append({"kind": "point", "target": choice["target"]})
	_queue.append({"kind": "pause", "seconds": 0.4})
	match choice["tool"]:
		&"tool_fill":
			_queue.append({"kind": "fill"})
		&"tool_counterweight":
			_queue.append({"kind": "bead"})
		_:
			var jitter := balance.novice_hold_jitter
			var seconds: float = float(HOLD_SECONDS[choice["tool"]]) * _rng.randf_range(1.0 - jitter, 1.0 + jitter)
			_queue.append({"kind": "hold", "seconds": seconds})
	_actions += 1


func _run(flow: FlowMachine, item: Dictionary) -> void:
	var controller := flow.controller
	match item["kind"]:
		"tool":
			controller.select_tool(item["tool"])
			_think()
		"point":
			controller.set_target(item["target"])
			_wait_s = balance.novice_hover_s * 0.5
		"pause":
			_wait_s = float(item["seconds"])
		"hold":
			controller.hold_begin()
			_hold_left = float(item["seconds"])
		"fill":
			controller.select_material(&"fill_tungsten")
			controller.hold_begin()
			_think()
		"bead":
			controller.bead(1)
			_think()
		"undo":
			controller.undo()
			_think()
		"submit":
			flow.submit()
			_queue.clear()


# Hovers up to `novice_hover_max` candidates and keeps the one whose preview raises the
# favoured bars most. Each hover costs reading time.
func _choose(controller: BenchController, obs: BenchObservation) -> Dictionary:
	var candidates := _candidates(controller, obs)
	var best := {}
	var best_score := 0.05
	var looked := 0
	for candidate in candidates:
		if looked >= balance.novice_hover_max:
			break
		var key := "%s|%s" % [candidate["tool"], candidate["target"]]
		if _bad.has(key):
			continue
		looked += 1
		controller.select_tool(candidate["tool"])
		controller.set_target(candidate["target"])
		_wait_s += balance.novice_hover_s
		var preview := controller.observe()
		var gain := _preview_gain(obs, preview)
		if gain > best_score:
			best_score = gain
			best = candidate
	return best


# When no single move raises a favoured bar, a player who has been told to fill a cavity drills the
# pips on the opposite face and pours metal into them: the heavy side lands face-down.
func _drill_and_fill(controller: BenchController, obs: BenchObservation) -> Dictionary:
	if not (controller.contract.has_tool(&"tool_fill") and controller.contract.has_tool(&"tool_drill")):
		return {}
	for entry in obs.favoured:
		var face := int(entry["face"])
		if obs.percents[face - 1] >= float(entry["paid_line"]):
			continue
		for site in DieGeometry.sites_of_face(DieGeometry.opposite(face)):
			var key := "tool_fill|%s" % site
			if controller.session.design.depth_of(site) <= 0.0 and not _bad.has(key):
				return {"tool": &"tool_fill", "target": site, "drill_first": true}
	return {}


func _preview_gain(now: BenchObservation, preview: BenchObservation) -> float:
	if preview.ghost.is_empty():
		return 0.0
	var gain := 0.0
	for entry in now.favoured:
		var face := int(entry["face"]) - 1
		gain += preview.ghost[face] - now.percents[face]
	for entry in now.hold:
		var face := int(entry["face"]) - 1
		if preview.ghost[face] < float(entry["floor"]):
			return 0.0
	return gain


# Things the hints point at: pips on a favoured face, metal for the pips opposite it, a flat on
# the face, rounded edges around it, a bead when the scale reads low.
func _candidates(controller: BenchController, obs: BenchObservation) -> Array[Dictionary]:
	var contract := controller.contract
	var out: Array[Dictionary] = []
	for entry in obs.favoured:
		var face := int(entry["face"])
		if obs.percents[face - 1] >= float(entry["paid_line"]):
			continue
		if contract.has_tool(&"tool_drill"):
			for site in DieGeometry.sites_of_face(face):
				out.append({"tool": &"tool_drill", "target": site})
		if contract.has_tool(&"tool_fill"):
			for site in DieGeometry.sites_of_face(DieGeometry.opposite(face)):
				if controller.session.design.depth_of(site) > 0.0:
					out.append({"tool": &"tool_fill", "target": site})
		if contract.has_tool(&"tool_shave"):
			out.append({"tool": &"tool_shave", "target": DieGeometry.face_id(face)})
		if contract.has_tool(&"tool_round"):
			for edge in DieGeometry.EDGE_IDS:
				var faces := DieGeometry.edge_faces(edge)
				if faces.x == face or faces.y == face:
					out.append({"tool": &"tool_round", "target": edge})
	var scale := obs.gauge(&"check_scale")
	if contract.has_tool(&"tool_counterweight") and not scale.is_empty() and scale["flag"] == "UNDER":
		out.append({"tool": &"tool_counterweight", "target": &""})
	return out
