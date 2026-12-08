class_name ContractDef extends RefCounted

const KNOWN_TOOLS: Array[StringName] = [&"tool_drill", &"tool_fill", &"tool_shave", &"tool_round", &"tool_counterweight"]
const ANCHOR_KINDS: Array[String] = ["pip", "face", "edge", "tool", "gauge", "bar", "paid_line", "hold_floor"]
const ANCHOR_BARE: Array[String] = ["com_dot", "band", "bead_button"]
const TRIGGERS: Array[String] = ["start", "crossed_paid_line", "bead_prompt"]
const DISMISSALS: Array[String] = ["hold_ended", "design_changed", "dot_moved", "timeout", "first_fill"]

var id: StringName = &""
var inspector: StringName = &""
var rolls := 0
var favour: Array[Dictionary] = []
var hold: Array[Dictionary] = []
var tools: Array[StringName] = []
var new_item := ""
var client_key := ""
var bench_start: Dictionary = {}
var hints: Array[Dictionary] = []
var errors: PackedStringArray = PackedStringArray()


static func load_file(path: String, balance: BalanceDef) -> ContractDef:
	var def := ContractDef.new()
	if not FileAccess.file_exists(path):
		def.errors.append("%s: file not found" % path)
		return def
	var json := JSON.new()
	var code := json.parse(FileAccess.get_file_as_string(path))
	if code != OK or typeof(json.data) != TYPE_DICTIONARY:
		def.errors.append("%s: invalid JSON (%s)" % [path, json.get_error_message()])
		return def
	return from_dict(json.data, balance)


static func from_dict(data: Dictionary, balance: BalanceDef) -> ContractDef:
	var def := ContractDef.new()
	def.id = StringName(str(data.get("id", "")))
	if def.id == &"":
		def.errors.append("missing id")
	def.inspector = StringName(str(data.get("inspector", "")))
	if not balance.inspectors.has(def.inspector):
		def.errors.append("%s: unknown inspector '%s'" % [def.id, def.inspector])
	def.rolls = int(data.get("rolls", 0))
	if def.rolls < 1:
		def.errors.append("%s: rolls must be positive" % def.id)

	for entry in data.get("favour", []):
		var face := int(entry.get("face", 0))
		var line := float(entry.get("paid_line", 0.0))
		_check_face_line(def, face, line, "paid line")
		def.favour.append({"face": face, "paid_line": line})
	if def.favour.is_empty() or def.favour.size() > 2:
		def.errors.append("%s: favour needs one or two entries" % def.id)
	for entry in data.get("hold", []):
		var face := int(entry.get("face", 0))
		var floor_value := float(entry.get("floor", 0.0))
		_check_face_line(def, face, floor_value, "floor", 0.0)
		def.hold.append({"face": face, "floor": floor_value})

	for tool in data.get("tools", []):
		if not KNOWN_TOOLS.has(StringName(tool)):
			def.errors.append("%s: unknown tool '%s'" % [def.id, tool])
		def.tools.append(StringName(tool))
	def.new_item = str(data.get("new", ""))
	def.client_key = str(data.get("client_key", ""))
	def.bench_start = data.get("bench_start", {})

	for hint in data.get("hints", []):
		def.hints.append(hint)
		_check_hint(def, hint)
	if def.hints.size() > 3:
		def.errors.append("%s: more than three hints" % def.id)
	return def


static func _check_face_line(def: ContractDef, face: int, line: float, what: String, lowest: float = 100.0 / 6.0) -> void:
	if face < 1 or face > 6:
		def.errors.append("%s: face %d out of range" % [def.id, face])
	if not (line > lowest and line < 40.0):
		def.errors.append("%s: %s %.2f outside (%.2f, 40)" % [def.id, what, line, lowest])


static func _check_hint(def: ContractDef, hint: Dictionary) -> void:
	var key := str(hint.get("key", ""))
	if key.is_empty():
		def.errors.append("%s: hint without key" % def.id)
	if not valid_anchor(str(hint.get("anchor", ""))):
		def.errors.append("%s: hint '%s' has bad anchor '%s'" % [def.id, key, hint.get("anchor", "")])
	var trigger := str(hint.get("trigger", ""))
	if not (TRIGGERS.has(trigger) or (trigger.begins_with("after_first:") and KNOWN_TOOLS.has(StringName(trigger.substr(12))))):
		def.errors.append("%s: hint '%s' has bad trigger '%s'" % [def.id, key, trigger])
	if not DISMISSALS.has(str(hint.get("dismiss", ""))):
		def.errors.append("%s: hint '%s' has bad dismiss '%s'" % [def.id, key, hint.get("dismiss", "")])


static func valid_anchor(anchor: String) -> bool:
	if ANCHOR_BARE.has(anchor):
		return true
	var parts := anchor.split(":")
	if parts.size() != 2 or not ANCHOR_KINDS.has(parts[0]):
		return false
	var value := parts[1]
	match parts[0]:
		"pip":
			return DieGeometry.is_site(StringName(value))
		"edge":
			return DieGeometry.is_edge(StringName(value))
		"tool":
			return KNOWN_TOOLS.has(StringName(value))
		"gauge":
			return ["check_caliper", "check_float", "check_scale"].has(value)
		"face", "bar", "paid_line", "hold_floor":
			return value.is_valid_int() and int(value) >= 1 and int(value) <= 6
	return false


func has_tool(tool: StringName) -> bool:
	return tools.has(tool)


func floor_for(face: int) -> float:
	for entry in hold:
		if int(entry["face"]) == face:
			return float(entry["floor"])
	return 0.0


func line_for(face: int) -> float:
	for entry in favour:
		if int(entry["face"]) == face:
			return float(entry["paid_line"])
	return 0.0
