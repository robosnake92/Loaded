class_name FlowMachine extends RefCounted

enum State { TITLE, SETTINGS, CARD, BENCH, INSPECTION, VERDICT, RESTART, PAUSE, ENDING }

const CONTRACT_DIR := "res://data/contracts/"
const PLAYING: Array[State] = [State.CARD, State.BENCH, State.INSPECTION, State.VERDICT, State.RESTART]

var balance: BalanceDef
var settings := GameSettings.new()
var state := State.TITLE
var campaign: Campaign
var contract: ContractDef
var locked_id: StringName = &""
var controller: BenchController
var hints: HintTracker
var sequence: InspectionSequence
var verdict: Verdict.Result
var outcome := Campaign.Outcome.NONE
var arrival_left := 0.0
var state_time := 0.0
var restart_forfeited := 0
var take_before_verdict := 0
var save_pending := false
var has_save := false
var saved_config: ConfigFile = null
var quit_requested := false

var _return_state := State.TITLE
var _sandbox_ids: Array[StringName] = []


func _init(balance_in: BalanceDef) -> void:
	balance = balance_in


# Starts a campaign over the contract order; `only` restricts it to one contract (captures, bots).
func new_game(seed_value: int, only: StringName = &"", isolate := false) -> void:
	campaign = _make_campaign(seed_value, only, isolate)
	_enter_card()


func continue_game(config: ConfigFile) -> bool:
	var fresh := _make_campaign(0, &"")
	if not fresh.from_config(config):
		return false
	campaign = fresh
	_enter_card()
	return true


func load_contract(id: StringName) -> ContractDef:
	var def := ContractDef.load_file("%s%s.json" % [CONTRACT_DIR, id], balance)
	return def if def.errors.is_empty() else null


func tick(delta: float) -> void:
	if not PLAYING.has(state):
		return
	campaign.clock_s += delta
	state_time += delta
	match state:
		State.BENCH:
			arrival_left = maxf(0.0, arrival_left - delta)
			controller.take = campaign.take
			controller.tick(delta)
			hints.update(controller, delta)
		State.INSPECTION:
			sequence.advance(delta)
			if sequence.finished():
				_enter_verdict()
		State.RESTART:
			if state_time >= balance.set_restart_s:
				_enter_card()


# True while the title screen (or settings opened from it) is what the player sees.
func on_title_side() -> bool:
	return state == State.TITLE or (state == State.SETTINGS and _return_state == State.TITLE)


func in_arrival() -> bool:
	return state == State.BENCH and arrival_left > 0.0


func can_continue() -> bool:
	return state == State.VERDICT and state_time >= balance.verdict_s


func card_is_locked() -> bool:
	return state == State.CARD and contract == null


func submit() -> bool:
	if state != State.BENCH or in_arrival():
		return false
	controller.hold_end()
	controller.end_practice()
	var id := contract.id
	var seed_value := Inspection.inspection_seed(id, campaign.attempts_for(id), campaign.save_seed)
	var rolls := Inspection.roll(controller.session.probabilities(), contract.rolls, seed_value)
	verdict = Verdict.result_for(controller.session.probabilities(), controller.session.mass(), contract, rolls, balance)
	sequence = InspectionSequence.build(contract, rolls, controller.session.readings(), balance)
	campaign.note_attempt(id)
	controller.attempt = campaign.attempts_for(id)
	take_before_verdict = campaign.take
	outcome = campaign.record(verdict)
	save_pending = true
	_set_state(State.INSPECTION)
	return true


# The primary button of the current screen (Enter).
func confirm() -> bool:
	match state:
		State.TITLE:
			if has_save:
				return continue_saved()
			start_new()
		State.CARD:
			if contract == null:
				return false
			_enter_bench(true)
		State.BENCH:
			return submit()
		State.VERDICT:
			return continue_after_verdict()
		State.PAUSE:
			resume()
		State.SETTINGS:
			close_settings()
		State.ENDING:
			to_title()
		_:
			return false
	return true


func start_new() -> void:
	campaign = _make_campaign(randi(), &"")
	save_pending = true
	_enter_card()


func continue_saved() -> bool:
	return saved_config != null and continue_game(saved_config)


func continue_after_verdict() -> bool:
	if not can_continue():
		return false
	match outcome:
		Campaign.Outcome.ADVANCED:
			_enter_card()
		Campaign.Outcome.COMPLETE:
			_set_state(State.ENDING)
		Campaign.Outcome.KEPT:
			_enter_bench(false)
		Campaign.Outcome.RESTARTED:
			restart_forfeited = campaign.forfeited
			_set_state(State.RESTART)
		_:
			return false
	return true


func pause() -> void:
	if PLAYING.has(state):
		if state == State.BENCH and controller != null:
			controller.hold_end()
		_return_state = state
		_set_state(State.PAUSE)
	elif state == State.PAUSE:
		resume()
	elif state == State.SETTINGS:
		close_settings()


func resume() -> void:
	if state == State.PAUSE:
		var back := _return_state
		var kept := state_time
		_set_state(back)
		state_time = kept


func restart_contract() -> void:
	if state != State.PAUSE:
		return
	if _return_state == State.INSPECTION or _return_state == State.VERDICT:
		match outcome:
			Campaign.Outcome.RESTARTED:
				restart_forfeited = campaign.forfeited
				_set_state(State.RESTART)
				return
			Campaign.Outcome.COMPLETE:
				_set_state(State.ENDING)
				return
	_enter_card()


# The take the screens show: the inspection's result stays hidden until its verdict.
func shown_take() -> int:
	var hidden := state == State.INSPECTION or (state == State.PAUSE and _return_state == State.INSPECTION)
	return take_before_verdict if hidden else campaign.take


func open_settings() -> void:
	if state == State.TITLE or state == State.PAUSE:
		_return_state = state
		_set_state(State.SETTINGS)


func close_settings() -> void:
	if state == State.SETTINGS:
		var back := _return_state
		_set_state(back)


func show_ending() -> void:
	_set_state(State.ENDING)


func to_title() -> void:
	save_pending = true
	_set_state(State.TITLE)


func request_quit() -> void:
	quit_requested = true


# Routes an input action to the current screen. Returns true when it was used.
func handle_action(action: StringName, pressed: bool) -> bool:
	if action == &"pause":
		if pressed:
			pause()
		return pressed
	if action == &"confirm":
		return pressed and confirm()
	if state == State.BENCH and not in_arrival():
		return controller.handle_action(action, pressed)
	return false


func _make_campaign(seed_value: int, only: StringName, isolate := false) -> Campaign:
	var order := Campaign.load_order()
	var inspectors: Dictionary = Campaign.PLANNED_INSPECTORS.duplicate()
	if only != &"" and (isolate or not order.has(only)):
		order = [only]
	for id in order:
		var def := load_contract(id)
		if def != null:
			inspectors[id] = def.inspector
	var campaign_out := Campaign.create(order, inspectors, seed_value)
	if only != &"":
		campaign_out.index = order.find(only)
	return campaign_out


func _enter_card() -> void:
	var id := campaign.current_id()
	if id == &"":
		_set_state(State.ENDING)
		return
	contract = load_contract(id)
	locked_id = id if contract == null else &""
	controller = null
	_set_state(State.CARD)


func _enter_bench(fresh: bool) -> void:
	if fresh:
		controller = BenchController.new(contract, balance)
		controller.xray = settings.xray_default
		controller.save_seed = campaign.save_seed
		hints = HintTracker.new(contract)
		arrival_left = balance.arrival_s
	else:
		arrival_left = 0.0
	controller.attempt = campaign.attempts_for(contract.id)
	controller.take = campaign.take
	controller.result_line = ""
	_set_state(State.BENCH)


func _enter_verdict() -> void:
	controller.take = campaign.take
	_set_state(State.VERDICT)


func _set_state(next: State) -> void:
	state = next
	state_time = 0.0
