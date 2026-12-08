extends TestCase

const FUZZ_SEEDS := 3
const FUZZ_COMMANDS := 60

var balance: BalanceDef = load("res://data/balance.tres")


func test_solver_wins_through_the_ending() -> void:
	var result := CampaignRunner.run_solver(balance, 1)
	check(result.cleared, "the solver reaches the ending")
	for id in Campaign.load_order():
		check(result.payouts.has(id), "the solver is paid %s" % id)
	check(result.take > 0, "a real take: $%d" % result.take)
	print("solver playthrough: $%d in %.0f s, %d attempts, caught %d" % [result.take, result.seconds, result.attempts, result.caught])


func test_the_ending_opens_after_the_last_verdict() -> void:
	var flow := FlowMachine.new(balance)
	flow.new_game(1, &"c12_final")
	flow.campaign.index = flow.campaign.order.size() - 1
	var verdict := Verdict.Result.new()
	verdict.kind = Verdict.PAID
	verdict.payout = 10
	verdict.edge_pts = 1.0
	flow.outcome = flow.campaign.record(verdict)
	check_eq(flow.outcome, Campaign.Outcome.COMPLETE, "the last payment completes the campaign")
	flow.show_ending()
	check_eq(flow.state, FlowMachine.State.ENDING, "ending state")
	check(flow.confirm(), "Enter leaves the ending")
	check_eq(flow.state, FlowMachine.State.TITLE, "the ending returns to the title")


func test_caught_on_c04_returns_to_the_set_start() -> void:
	var flow := _flow_at(&"c04_caliper")
	var take_before := flow.campaign.take
	_submit_overload(flow)
	check_eq(flow.verdict.kind, Verdict.CAUGHT, "the overloaded die is caught")
	check_eq(flow.campaign.current_id(), &"c04_caliper", "back at the start of the Machinist's set")
	check_eq(flow.campaign.take, take_before, "the Floor Man's take is kept")
	check_eq(flow.campaign.caught_total, 1, "one catch counted")


func test_caught_later_in_a_set_forfeits_its_take() -> void:
	var flow := _flow_at(&"c05_pair")
	flow.campaign.payouts[&"c04_caliper"] = 400
	flow.campaign.take += 400
	var take_before := flow.campaign.take
	_submit_overload(flow)
	check_eq(flow.verdict.kind, Verdict.CAUGHT, "the overloaded die is caught")
	check_eq(flow.outcome, Campaign.Outcome.RESTARTED, "the set restarts")
	check_eq(flow.campaign.current_id(), &"c04_caliper", "back at the set start")
	check_eq(flow.campaign.take, take_before - 400, "the set's take is forfeited")
	check(not flow.campaign.payouts.has(&"c04_caliper"), "its payout is erased")
	check(flow.continue_after_verdict(), "the verdict can be left")
	check_eq(flow.state, FlowMachine.State.RESTART, "restart notice")
	flow.tick(balance.set_restart_s + 0.1)
	check_eq(flow.state, FlowMachine.State.CARD, "the card of the set start returns")


func test_random_commands_never_error() -> void:
	for id in Campaign.load_order():
		var contract := ContractDef.load_file("res://data/contracts/%s.json" % id, balance)
		for seed_value in FUZZ_SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s%d" % [id, seed_value])
			var session := BenchSession.new(contract, balance)
			for i in FUZZ_COMMANDS:
				session.apply(_random_command(rng))
			var p := session.probabilities()
			var total := 0.0
			for value in p:
				check(is_finite(value) and value >= 0.0, "%s seed %d: probability %f is valid" % [id, seed_value, value])
				total += value
			check(absf(total - 1.0) < 1e-6, "%s seed %d: probabilities sum to %f" % [id, seed_value, total])
			var risk := session.catch_risk()
			check(risk >= 0.0 and risk <= 1.0, "%s seed %d: risk %f in range" % [id, seed_value, risk])
			var rolls := Inspection.roll(p, contract.rolls, seed_value)
			var verdict := Verdict.result_for(p, session.mass(), contract, rolls, balance)
			check(verdict.kind != &"", "%s seed %d: a verdict is reached" % [id, seed_value])


func _flow_at(id: StringName) -> FlowMachine:
	var flow := FlowMachine.new(balance)
	flow.new_game(1, id)
	flow.confirm()
	flow.tick(balance.arrival_s + 0.1)
	return flow


func _submit_overload(flow: FlowMachine) -> void:
	for cmd in ScriptedBots.overload_commands(flow.contract, balance):
		flow.controller.run_command(cmd)
	check(flow.submit(), "the overloaded die is submitted")
	var elapsed := 0.0
	while flow.state == FlowMachine.State.INSPECTION and elapsed < 120.0:
		flow.tick(0.1)
		elapsed += 0.1
	flow.tick(balance.verdict_s + 0.1)


func _random_command(rng: RandomNumberGenerator) -> BenchCommand:
	var sites := DieGeometry.site_ids()
	var materials: Array[StringName] = [&"fill_empty", &"fill_lead", &"fill_tungsten"]
	match rng.randi_range(0, 7):
		0:
			return BenchCommand.drill(sites[rng.randi_range(0, sites.size() - 1)], rng.randf_range(0.0, 8.0))
		1:
			return BenchCommand.fill(sites[rng.randi_range(0, sites.size() - 1)], materials[rng.randi_range(0, 2)])
		2:
			return BenchCommand.shave(DieGeometry.face_id(rng.randi_range(1, 6)), rng.randf_range(0.0, 0.5))
		3:
			return BenchCommand.round_edge(DieGeometry.EDGE_IDS[rng.randi_range(0, DieGeometry.EDGE_IDS.size() - 1)], rng.randf_range(0.0, 1.2))
		4:
			return BenchCommand.bead_add()
		5:
			return BenchCommand.bead_remove()
		6:
			return BenchCommand.undo()
	return BenchCommand.reset() if rng.randi_range(0, 9) == 0 else BenchCommand.undo()
