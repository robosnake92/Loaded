class_name BenchController extends RefCounted

const TOOL_ORDER: Array[StringName] = [
	&"tool_drill", &"tool_fill", &"tool_shave", &"tool_round", &"tool_counterweight",
]
const MATERIALS: Array[StringName] = [&"fill_empty", &"fill_lead", &"fill_tungsten"]
const HELD_TOOLS: Array[StringName] = [&"tool_drill", &"tool_shave", &"tool_round"]
const FIT_TOLERANCE := 1e-9

var balance: BalanceDef
var contract: ContractDef
var session: BenchSession
var tool: StringName = &"tool_drill"
var material: StringName = &"fill_lead"
var target: StringName = &""
var xray := true
var message := ""
var blocked_target: StringName = &""
var clock_s := 0.0
var take := 0
var attempt := 0
var save_seed := 0
var result_line := ""
var revision := 0
var pulse: Array[StringName] = []
var bead_hover := 0
var hold_count := 0
var design_changes := 0
# Sound cue ids raised by bench actions; the scene plays and clears them.
var cues: Array[StringName] = []
var _uses: Dictionary = {}
var _hold_started_amount := 0.0

var holding := false
var hold_amount := 0.0
var _hold_target: StringName = &""
var _hold_stalled := false
var _reset_pending_s := 0.0

var practice_count := 0
var _practice_rolls := PackedInt32Array()
var _practice_s := 0.0
var _practice_total_s := 0.0
var _practice_active := false


func _init(contract_in: ContractDef, balance_in: BalanceDef) -> void:
	contract = contract_in
	balance = balance_in
	session = BenchSession.new(contract, balance)
	var start_tool := StringName(str(contract.bench_start.get("tool", "")))
	if contract.has_tool(start_tool):
		tool = start_tool
	elif not contract.tools.is_empty():
		tool = contract.tools[0]
	for entry in contract.bench_start.get("pulse", []):
		pulse.append(StringName(str(entry)))


# True from the first drilled cavity until the first pour, when the contract introduces Fill.
func fill_prompt() -> bool:
	return contract.new_item == "tool_fill" and use_count(&"tool_fill") == 0 and not session.design.cavities.is_empty()


func bead_prompt() -> bool:
	return contract.new_item == "tool_counterweight" and use_count(&"tool_counterweight") == 0 \
			and use_count(&"tool_shave") + use_count(&"tool_round") > 0


func pulsing_tool() -> StringName:
	if fill_prompt():
		return &"tool_fill"
	return &"tool_counterweight" if bead_prompt() else &""


func pulse_sites() -> Array[StringName]:
	if fill_prompt() and tool == &"tool_fill":
		var sites: Array[StringName] = []
		for site in session.design.cavities:
			sites.append(site)
		return sites
	return pulse


# How many times the tool has changed the die (a hold that moved something, a pour, a bead).
func use_count(id: StringName) -> int:
	return int(_uses.get(id, 0))


func practice_active() -> bool:
	return _practice_active


func reset_pending() -> bool:
	return _reset_pending_s > 0.0


func select_tool(id: StringName) -> void:
	if not contract.has_tool(id):
		_say(Strings.MSG_LOCKED)
		return
	hold_end()
	if tool != id:
		_cue(&"sfx_ui")
	tool = id
	if not _target_fits(target):
		target = &""
	message = ""
	blocked_target = &""
	_touch()


func select_tool_slot(slot: int) -> void:
	if slot >= 1 and slot <= TOOL_ORDER.size():
		select_tool(TOOL_ORDER[slot - 1])


func set_bead_hover(step: int) -> void:
	if step != bead_hover:
		bead_hover = step
		_touch()


func cycle_material(step: int) -> void:
	var index := MATERIALS.find(material)
	material = MATERIALS[posmod(index + step, MATERIALS.size())]
	_touch()


func _material_or_bead(step: int) -> void:
	if tool == &"tool_counterweight":
		bead(step)
	else:
		cycle_material(step)


func select_material(id: StringName) -> void:
	if MATERIALS.has(id):
		material = id
		_touch()


func set_target(id: StringName) -> void:
	if holding:
		return
	var next := id if _target_fits(id) else &""
	if next != target:
		target = next
		blocked_target = &""
		message = ""
		_touch()


func cycle_target(step: int) -> void:
	if holding:
		return
	var list := Picker.targets(tool, session.design)
	if list.is_empty():
		return
	var index := list.find(target)
	if index < 0:
		index = 0 if step > 0 else list.size() - 1
	else:
		index = posmod(index + step, list.size())
	target = list[index]
	blocked_target = &""
	message = ""
	_touch()


func hold_begin() -> void:
	if holding or not _target_fits(target):
		return
	if tool == &"tool_fill":
		_apply_fill()
		return
	if not HELD_TOOLS.has(tool):
		return
	holding = true
	_hold_target = target
	_hold_stalled = false
	blocked_target = &""
	message = ""
	hold_amount = _current_amount(_hold_target)
	_hold_started_amount = hold_amount
	session.begin_group()
	end_practice()
	_touch()


func hold_end() -> void:
	if not holding:
		return
	holding = false
	session.end_group()
	hold_count += 1
	if absf(_current_amount(_hold_target) - _hold_started_amount) > FIT_TOLERANCE:
		_note_use(tool)
	_touch()


func tick(delta: float) -> void:
	clock_s += delta
	if _reset_pending_s > 0.0:
		_reset_pending_s = maxf(0.0, _reset_pending_s - delta)
		if _reset_pending_s == 0.0:
			_touch()
	if holding:
		_hold_step(delta)
	if _practice_active:
		_practice_s += delta
		if _practice_s >= _practice_total_s + balance.practice_linger_s:
			end_practice()
		_touch()


func bead(step: int) -> void:
	hold_end()
	var outcome := session.apply(BenchCommand.bead_add() if step > 0 else BenchCommand.bead_remove())
	if outcome.ok:
		_note_use(&"tool_counterweight")
		_after_change()
		_cue(&"sfx_bead")
		message = ""
	else:
		blocked_target = &""
		_say(Strings.MSG_BEADS_FULL if step > 0 else Strings.MSG_NO_BEADS)
	_touch()


# Applies a whole command at once (bots), as one undo step.
func run_command(cmd: BenchCommand) -> BenchSession.ApplyResult:
	hold_end()
	var outcome := session.apply(cmd)
	if outcome.ok:
		_after_change()
	_touch()
	return outcome


func practice_progress_s() -> float:
	return _practice_s


func practice_total_s() -> float:
	return _practice_total_s


func practice_rolls() -> PackedInt32Array:
	return _practice_rolls


func undo() -> void:
	hold_end()
	if session.apply(BenchCommand.undo()).ok:
		_after_change()
		message = ""
	_touch()


# The first call arms the reset, a second call within `reset_confirm_s` performs it.
func reset_request() -> void:
	hold_end()
	if _reset_pending_s > 0.0:
		_reset_pending_s = 0.0
		if session.apply(BenchCommand.reset()).ok:
			_after_change()
			_say(Strings.MSG_RESET_DONE)
	else:
		_reset_pending_s = balance.reset_confirm_s
	_touch()


func toggle_xray() -> void:
	xray = not xray
	_touch()


func practice_roll() -> void:
	hold_end()
	var seed_value := Inspection.inspection_seed(contract.id, attempt, save_seed, practice_count)
	practice_count += 1
	_practice_rolls = Inspection.roll(session.probabilities(), contract.rolls, seed_value)
	_practice_s = 0.0
	_practice_total_s = balance.roll_base_s + balance.roll_per_roll_s * float(contract.rolls)
	_practice_active = true
	_cue(&"sfx_clatter")
	_touch()


func submit() -> Verdict.Result:
	hold_end()
	end_practice()
	var seed_value := Inspection.inspection_seed(contract.id, attempt, save_seed)
	attempt += 1
	var rolls := Inspection.roll(session.probabilities(), contract.rolls, seed_value)
	var verdict := Verdict.result_for(session.probabilities(), session.mass(), contract, rolls, balance)
	match verdict.kind:
		Verdict.PAID:
			result_line = Strings.RESULT_PAID % verdict.payout
		Verdict.UNPAID:
			result_line = Strings.RESULT_UNPAID
		_:
			result_line = Strings.RESULT_CAUGHT % str(Strings.CAUSE_NAMES.get(verdict.cause, ""))
	_touch()
	return verdict


# Routes an input action to the bench. Returns true when the action belongs to the bench.
func handle_action(action: StringName, pressed: bool) -> bool:
	if action == &"apply_tool":
		if pressed:
			hold_begin()
		else:
			hold_end()
		return true
	if not pressed:
		return false
	match action:
		&"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5":
			select_tool_slot(int(String(action).substr(5)))
		&"target_next":
			cycle_target(1)
		&"target_prev":
			cycle_target(-1)
		&"material_next":
			_material_or_bead(1)
		&"material_prev":
			_material_or_bead(-1)
		&"undo":
			undo()
		&"reset_die":
			reset_request()
		&"toggle_xray":
			toggle_xray()
		&"practice_roll":
			practice_roll()
		&"confirm":
			submit()
		_:
			return false
	return true


func observe() -> BenchObservation:
	var ghost := PackedFloat64Array()
	if not holding and not _practice_active:
		ghost = _ghost_probabilities()
	var obs := BenchObservation.from_session(session, take, ghost)
	obs.xray = xray
	if _practice_active:
		var shown := mini(contract.rolls, int(float(contract.rolls) * _practice_s / _practice_total_s))
		obs.set_tally(Inspection.tally(_practice_rolls.slice(0, shown)), shown, shown >= contract.rolls)
	return obs


# The line under the tool tray: what the pointer is on, or why a hold stopped.
func status_line() -> String:
	if not message.is_empty():
		return message
	if target == &"":
		return Strings.PICK_TIP if tool != &"tool_counterweight" else str(Strings.TOOL_SHORT_HELP[tool])
	return "%s: %s" % [target_name(target), _target_detail(target)]


func target_name(id: StringName) -> String:
	if DieGeometry.is_site(id):
		var text := String(id).split("_")
		return "Face %s, pip %s" % [text[1], text[2]]
	if DieGeometry.is_face_id(id):
		return "Face %d" % DieGeometry.face_from_id(id)
	if DieGeometry.is_edge(id):
		var faces := DieGeometry.edge_faces(id)
		return "Edge %d-%d" % [faces.x, faces.y]
	return String(id)


func tool_unit(id: StringName) -> String:
	return "g" if id == &"tool_counterweight" else "mm"


func _target_detail(id: StringName) -> String:
	if DieGeometry.is_site(id):
		var depth := session.design.depth_of(id)
		if depth <= 0.0:
			return "not drilled"
		return "%.1f mm deep, %s" % [depth, str(Strings.MATERIAL_NAMES[session.design.fill_of(id)]).to_lower()]
	if DieGeometry.is_face_id(id):
		return "shaved %.2f mm" % session.design.shave_of(DieGeometry.face_from_id(id))
	if DieGeometry.is_edge(id):
		return "radius %.2f mm" % session.design.round_of(id)
	return ""


func _target_fits(id: StringName) -> bool:
	if id == &"":
		return false
	match tool:
		&"tool_drill", &"tool_fill":
			return DieGeometry.is_site(id)
		&"tool_shave":
			return DieGeometry.is_face_id(id)
		&"tool_round":
			return DieGeometry.is_edge(id)
	return false


func _current_amount(id: StringName) -> float:
	if DieGeometry.is_site(id):
		return session.design.depth_of(id)
	if DieGeometry.is_face_id(id):
		return session.design.shave_of(DieGeometry.face_from_id(id))
	return session.design.round_of(id)


func _hold_command(amount: float) -> BenchCommand:
	match tool:
		&"tool_drill":
			return BenchCommand.drill(_hold_target, amount)
		&"tool_shave":
			return BenchCommand.shave(_hold_target, amount)
	return BenchCommand.round_edge(_hold_target, amount)


func _hold_rate() -> float:
	match tool:
		&"tool_drill":
			return balance.drill_rate_mm_s
		&"tool_shave":
			return balance.shave_rate_mm_s
	return balance.round_rate_mm_s


func _hold_step(delta: float) -> void:
	if _hold_stalled:
		return
	hold_amount += _hold_rate() * delta
	var outcome := session.apply(_hold_command(hold_amount))
	if outcome.ok:
		_after_change()
	var reason := outcome.reason
	if outcome.ok and reason.is_empty():
		message = ""
		_touch()
		return
	if reason.is_empty():
		return
	if reason.begins_with("collision:"):
		blocked_target = _hold_target
		_say(Strings.MSG_DRILL_BLOCKED)
	elif reason == "limit":
		blocked_target = _hold_target
		_say(_limit_message())
	elif reason == "site_filled":
		blocked_target = _hold_target
		_say(Strings.MSG_SITE_FILLED)
	else:
		return
	_hold_stalled = true
	_touch()


func _limit_message() -> String:
	match tool:
		&"tool_drill":
			return Strings.MSG_DRILL_LIMIT
		&"tool_shave":
			return Strings.MSG_SHAVE_LIMIT
	return Strings.MSG_ROUND_LIMIT


func _apply_fill() -> void:
	var outcome := session.apply(BenchCommand.fill(target, material))
	if outcome.ok:
		_note_use(&"tool_fill")
		_after_change()
		_cue(&"sfx_pour")
		message = ""
	elif outcome.reason == "not_drilled":
		blocked_target = target
		_say(Strings.MSG_NOT_DRILLED)
	_touch()


func _ghost_probabilities() -> PackedFloat64Array:
	var cmd := _preview_command()
	if cmd == null:
		return PackedFloat64Array()
	var current := session.probabilities()
	var trial := session.preview(cmd)
	var changed := false
	for i in 6:
		if absf(trial[i] - current[i]) > FIT_TOLERANCE:
			changed = true
	return trial if changed else PackedFloat64Array()


func _preview_command() -> BenchCommand:
	if tool == &"tool_counterweight":
		if bead_hover > 0:
			return BenchCommand.bead_add()
		return BenchCommand.bead_remove() if bead_hover < 0 else null
	if not _target_fits(target):
		return null
	var step: float = float(balance.preview_step.get(tool, 0.0))
	match tool:
		&"tool_drill":
			return BenchCommand.drill(target, session.design.depth_of(target) + step)
		&"tool_fill":
			return BenchCommand.fill(target, material)
		&"tool_shave":
			return BenchCommand.shave(target, session.design.shave_of(DieGeometry.face_from_id(target)) + step)
		&"tool_round":
			return BenchCommand.round_edge(target, session.design.round_of(target) + step)
	return null


func _note_use(id: StringName) -> void:
	_uses[id] = use_count(id) + 1


func _after_change() -> void:
	design_changes += 1
	pulse.clear()
	end_practice()
	result_line = ""
	_touch()


func end_practice() -> void:
	_practice_active = false


func _cue(id: StringName) -> void:
	if cues.size() < 32:
		cues.append(id)


func _say(text: String) -> void:
	message = text


func _touch() -> void:
	revision += 1
