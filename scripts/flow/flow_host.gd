class_name FlowHost extends RefCounted

const SAVE_PATH := "user://save.cfg"
const BALANCE_PATH := "res://data/balance.tres"
const DEFAULT_CONTRACT := "c00_test_scale"

var balance: BalanceDef
var flow: FlowMachine
var args: Dictionary = {}
var persist := true
var fast := 1.0
var bot: Variant = null
var screen := "title"
var save_path := SAVE_PATH

var _config := ConfigFile.new()


# `args` are the user arguments after `--`. Headless, capture and bot runs never touch the save.
static func create(args_in: Dictionary, headless: bool) -> FlowHost:
	var host := FlowHost.new()
	host._setup(args_in, headless)
	return host


func _setup(args_in: Dictionary, headless: bool) -> void:
	args = args_in
	balance = load(BALANCE_PATH) as BalanceDef
	flow = FlowMachine.new(balance)
	persist = not (headless or args.has("capture") or args.has("bot") or args.has("progress"))
	fast = maxf(1.0, float(str(args.get("fast", "1"))))
	if persist:
		load_save()
	var seed_value := int(str(args.get("seed", "1"))) if args.has("seed") or args.has("capture") or args.has("bot") else randi()
	var sandbox := args.has("contract") or args.has("bot") or args.has("screen") and str(args["screen"]) != "title"
	if not sandbox:
		return
	var id := StringName(str(args.get("contract", DEFAULT_CONTRACT)))
	flow.new_game(seed_value, id)
	screen = str(args.get("screen", "card" if args.has("bot") else "bench"))
	_enter_screen()
	if args.has("bot"):
		bot = SolverPlayer.new(balance) if str(args["bot"]) == "solver" else NoviceBot.new(balance)


func advance(delta: float) -> void:
	var dt := delta * fast
	if bot != null:
		bot.step(flow, dt)
	flow.tick(dt)
	if flow.save_pending:
		flow.save_pending = false
		save()


func wants_title() -> bool:
	return flow.on_title_side()


func load_save() -> void:
	if _config.load(save_path) == OK:
		flow.settings.from_config(_config)
		if Campaign.has_save(_config):
			flow.has_save = true
			flow.saved_config = _config


func save() -> void:
	if not persist:
		return
	flow.settings.to_config(_config)
	if flow.campaign != null:
		flow.campaign.to_config(_config)
		flow.has_save = true
		flow.saved_config = _config
	_config.save(save_path)


func apply_display_settings(window: Window) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(flow.settings.volume, 0.0001)))
	if not OS.has_feature("web") and not OS.has_feature("headless") and DisplayServer.get_name() != "headless":
		window.mode = Window.MODE_FULLSCREEN if flow.settings.fullscreen else Window.MODE_WINDOWED


func saved_line() -> String:
	if not flow.has_save or flow.saved_config == null:
		return ""
	var index := int(flow.saved_config.get_value(Campaign.SECTION, "index", 0))
	var take := int(flow.saved_config.get_value(Campaign.SECTION, "take", 0))
	return Strings.TITLE_SAVED % [mini(index + 1, Campaign.load_order().size()), Campaign.load_order().size(), take]


# Moves the flow to the screen a capture or autoplay run asked for, with the bench-state flags applied.
func _enter_screen() -> void:
	if args.has("attempt"):
		flow.campaign.attempts[flow.campaign.current_id()] = int(str(args["attempt"]))
	match screen:
		"title":
			flow.to_title()
			return
		"ending":
			_fill_ledger()
			flow.show_ending()
			return
		"card":
			return
		"pause":
			flow.pause()
			return
	flow.confirm()
	flow.arrival_left = 0.0
	if flow.state != FlowMachine.State.BENCH:
		return
	CaptureSetup.apply(flow.controller, args)
	match screen:
		"inspection", "verdict", "restart":
			flow.submit()
			var limit := float(str(args.get("at", "0")))
			if screen == "inspection":
				_run_flow(limit)
			else:
				_run_until(FlowMachine.State.VERDICT)
				_run_flow(flow.balance.verdict_s + 0.05)
				if screen == "restart" and flow.outcome == Campaign.Outcome.RESTARTED:
					flow.continue_after_verdict()


# Capture only: a finished campaign with plausible figures for every contract.
func _fill_ledger() -> void:
	var campaign := flow.campaign
	for i in campaign.order.size():
		var edge := 2.5 + float(i % 4) * 1.1
		var payout := int(round(edge * 12.0))
		var verdict := Verdict.Result.new()
		verdict.kind = Verdict.PAID
		verdict.edge_pts = edge
		verdict.payout = payout
		campaign.record(verdict)
	campaign.caught_total = 2
	campaign.clock_s = 1203.0


func _run_flow(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var step := minf(left, 0.05)
		flow.tick(step)
		left -= step


func _run_until(target: FlowMachine.State) -> void:
	var guard := 0
	while flow.state != target and guard < 20000:
		flow.tick(0.05)
		guard += 1
