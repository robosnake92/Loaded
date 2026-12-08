class_name CaptureSetup extends RefCounted


# Applies the bench-state flags of a capture run to a controller before the first frame:
# `--design <json>`, `--do "drill:pip_6_1:3,fill:pip_6_1:fill_lead,shave:face_2:0.2,round:edge_2_3:1,bead:2,hold:pip_6_2:2"`,
# `--tool <id>`, `--hover <target>`, `--xray on|off`, `--advance <seconds>`, `--practice [<nth roll>]`.
static func apply(controller: BenchController, args: Dictionary) -> void:
	if args.has("design"):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(str(args["design"]))) == OK and typeof(json.data) == TYPE_DICTIONARY:
			controller.session.load_design(DieDesign.from_dict(json.data))
	if args.has("do"):
		for step in str(args["do"]).split(",", false):
			_run_step(controller, step.split(":"))
	if args.has("tool"):
		controller.select_tool(StringName(str(args["tool"])))
	if args.has("material"):
		controller.select_material(StringName(str(args["material"])))
	if args.has("xray"):
		controller.xray = str(args["xray"]) != "off"
	if args.has("hover"):
		controller.set_target(StringName(str(args["hover"])))
	if args.has("bead-hover"):
		controller.set_bead_hover(int(str(args["bead-hover"])))
	if args.has("hold"):
		controller.set_target(StringName(str(args["hold"])))
		controller.hold_begin()
	if args.has("practice"):
		var runs := maxi(1, int(str(args["practice"])))
		var settled := controller.balance.roll_base_s + controller.balance.roll_per_roll_s * float(controller.contract.rolls) + 0.1
		for i in runs:
			controller.practice_roll()
			if i < runs - 1:
				controller.tick(settled)
	if args.has("advance"):
		var left := float(str(args["advance"]))
		while left > 0.0:
			controller.tick(minf(left, 0.05))
			left -= 0.05


static func _run_step(controller: BenchController, parts: PackedStringArray) -> void:
	var session := controller.session
	match parts[0]:
		"drill":
			session.apply(BenchCommand.drill(StringName(parts[1]), float(parts[2])))
		"fill":
			session.apply(BenchCommand.fill(StringName(parts[1]), StringName(parts[2])))
		"shave":
			session.apply(BenchCommand.shave(StringName(parts[1]), float(parts[2])))
		"round":
			session.apply(BenchCommand.round_edge(StringName(parts[1]), float(parts[2])))
		"bead":
			for i in int(parts[1]):
				session.apply(BenchCommand.bead_add())
		"undo":
			session.apply(BenchCommand.undo())
		"hold":
			controller.select_tool(StringName(parts[3]) if parts.size() > 3 else &"tool_drill")
			controller.set_target(StringName(parts[1]))
			controller.hold_begin()
			var left := float(parts[2])
			while left > 0.0:
				controller.tick(minf(left, 0.05))
				left -= 0.05
			controller.hold_end()
