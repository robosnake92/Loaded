class_name HintTracker extends RefCounted

const TIMEOUT_S := 8.0
const DOT_MOVE_MM := 0.1

var hints: Array[Dictionary] = []
var active := -1
var _shown: Dictionary = {}
var _dismissed: Dictionary = {}
var _snapshot: Dictionary = {}
var _age := 0.0


func _init(contract: ContractDef) -> void:
	hints = contract.hints


func active_hint() -> Dictionary:
	return hints[active] if active >= 0 else {}


# Shows at most one hint at a time. A later hint whose trigger fires replaces an earlier active one.
func update(controller: BenchController, delta: float) -> void:
	if controller == null:
		return
	if active >= 0:
		_age += delta
		if _dismiss_met(hints[active], controller):
			_dismissed[active] = true
			active = -1
	var next := -1
	for i in hints.size():
		if _shown.has(i) or _dismissed.has(i):
			continue
		if _trigger_met(str(hints[i].get("trigger", "")), controller):
			next = i
	if next > active:
		if active >= 0:
			_dismissed[active] = true
		active = next
		_shown[next] = true
		_age = 0.0
		_snapshot = {
			"holds": controller.hold_count,
			"changes": controller.design_changes,
			"com": controller.session.mass().com,
		}


func _trigger_met(trigger: String, controller: BenchController) -> bool:
	if trigger == "start":
		return true
	if trigger == "crossed_paid_line":
		return controller.design_changes > 0 and controller.observe().lines_met
	if trigger == "bead_prompt":
		return controller.bead_prompt()
	if trigger.begins_with("after_first:"):
		return controller.use_count(StringName(trigger.substr(12))) > 0
	return false


func _dismiss_met(hint: Dictionary, controller: BenchController) -> bool:
	match str(hint.get("dismiss", "")):
		"hold_ended":
			return controller.hold_count > int(_snapshot["holds"])
		"design_changed":
			return controller.design_changes > int(_snapshot["changes"])
		"dot_moved":
			var moved: float = (controller.session.mass().com - (_snapshot["com"] as Vector3)).length()
			return moved >= DOT_MOVE_MM
		"first_fill":
			return controller.use_count(&"tool_fill") > 0
		"timeout":
			return _age >= TIMEOUT_S
	return false
