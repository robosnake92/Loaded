extends TestCase

const STEP := 0.1
const LIMIT_S := 20.0

var balance: BalanceDef = load("res://data/balance.tres")


func _bench_flow(seed_value: int, id: StringName = &"c01_sixes") -> FlowMachine:
	var flow := FlowMachine.new(balance)
	flow.new_game(seed_value, id)
	flow.confirm()
	flow.tick(balance.arrival_s + 0.1)
	return flow


func _design_commands(kind: StringName) -> Array[BenchCommand]:
	var commands: Array[BenchCommand] = []
	match kind:
		Verdict.PAID:
			for site in DieGeometry.sites_of_face(6):
				commands.append(BenchCommand.drill(site, 7.0))
		Verdict.CAUGHT:
			for site in DieGeometry.sites_of_face(1):
				commands.append(BenchCommand.drill(site, 7.0))
				commands.append(BenchCommand.fill(site, &"fill_tungsten"))
	return commands


# A flow sitting on the verdict screen with the wanted kind, found by trying seeds.
func _verdict_flow(kind: StringName) -> FlowMachine:
	for seed_value in range(1, 400):
		var flow := _bench_flow(seed_value)
		for cmd in _design_commands(kind):
			flow.controller.run_command(cmd)
		flow.submit()
		while flow.state == FlowMachine.State.INSPECTION:
			flow.tick(STEP)
		if flow.verdict.kind == kind:
			return flow
	return null


# Presses what a player would to get back to the bench or the title; returns the simulated seconds taken.
func _escape_to_bench_or_title(flow: FlowMachine) -> float:
	var elapsed := 0.0
	while elapsed < LIMIT_S:
		if flow.state == FlowMachine.State.BENCH and not flow.in_arrival() or flow.state == FlowMachine.State.TITLE:
			return elapsed
		match flow.state:
			FlowMachine.State.CARD:
				if flow.card_is_locked():
					flow.handle_action(&"pause", true)
					flow.to_title()
				else:
					flow.handle_action(&"confirm", true)
			FlowMachine.State.VERDICT:
				flow.handle_action(&"confirm", true)
			FlowMachine.State.PAUSE, FlowMachine.State.SETTINGS:
				flow.handle_action(&"pause", true)
			FlowMachine.State.ENDING:
				flow.handle_action(&"confirm", true)
		flow.tick(STEP)
		elapsed += STEP
	return INF


func test_card_reaches_the_bench() -> void:
	var flow := FlowMachine.new(balance)
	flow.new_game(1, &"c01_sixes")
	check_eq(flow.state, FlowMachine.State.CARD, "starts on the card")
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "card -> bench")


func test_locked_card_returns_to_the_title() -> void:
	var flow := FlowMachine.new(balance)
	flow.new_game(1, &"c02_ones")
	check(flow.card_is_locked(), "c02 has no data file yet")
	check(not flow.confirm(), "accept does nothing on a locked card")
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "locked card -> title")
	check_eq(flow.state, FlowMachine.State.TITLE, "title")


func test_every_playing_state_opens_the_pause_menu_and_resumes() -> void:
	var flow := FlowMachine.new(balance)
	flow.new_game(1, &"c01_sixes")
	var seen: Array[int] = []
	for step in 3:
		seen.append(flow.state)
		flow.handle_action(&"pause", true)
		check_eq(flow.state, FlowMachine.State.PAUSE, "Esc pauses from state %d" % seen[-1])
		flow.handle_action(&"pause", true)
		check_eq(flow.state, seen[-1], "Esc resumes state %d" % seen[-1])
		if step == 0:
			flow.confirm()
		elif step == 1:
			flow.tick(balance.arrival_s + 0.1)
			flow.submit()
	check_eq(flow.state, FlowMachine.State.INSPECTION, "inspection reached")
	flow.handle_action(&"pause", true)
	check_eq(flow.state, FlowMachine.State.PAUSE, "Esc pauses the inspection")
	var before := flow.sequence.time_s
	flow.tick(5.0)
	check_eq(flow.sequence.time_s, before, "the inspection does not run while paused")
	flow.handle_action(&"pause", true)
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "inspection -> bench")


func test_pause_menu_paths() -> void:
	var flow := _bench_flow(1)
	flow.pause()
	flow.open_settings()
	check_eq(flow.state, FlowMachine.State.SETTINGS, "settings from the pause menu")
	flow.handle_action(&"pause", true)
	check_eq(flow.state, FlowMachine.State.PAUSE, "Esc leaves settings for the pause menu")
	flow.restart_contract()
	check_eq(flow.state, FlowMachine.State.CARD, "restart contract goes to the card")
	check(flow.controller == null, "the die is discarded")
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "card -> bench again")
	flow.pause()
	flow.to_title()
	check_eq(flow.state, FlowMachine.State.TITLE, "title from the pause menu")


func test_settings_from_the_title() -> void:
	var flow := FlowMachine.new(balance)
	flow.open_settings()
	check_eq(flow.state, FlowMachine.State.SETTINGS, "settings open")
	check(flow.on_title_side(), "settings opened from the title stay on the title side")
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "settings -> title")


func test_practice_does_not_trap() -> void:
	var flow := _bench_flow(1)
	flow.handle_action(&"practice_roll", true)
	check(flow.controller.practice_active(), "practice running")
	flow.handle_action(&"pause", true)
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "practice -> bench")
	check(flow.submit(), "submit still works during a practice roll")


func test_each_inspection_part_finishes() -> void:
	for id in [&"c00_test_rolls", &"c00_test_caliper", &"c00_test_float", &"c00_test_scale"]:
		var flow := _bench_flow(3, id)
		flow.submit()
		var forced := flow.sequence.total_s
		var elapsed := 0.0
		while flow.state == FlowMachine.State.INSPECTION and elapsed < forced + 1.0:
			flow.tick(STEP)
			elapsed += STEP
		check_eq(flow.state, FlowMachine.State.VERDICT, "%s reaches its verdict" % id)
		check(elapsed <= forced + STEP * 2.0, "%s takes only its forced %.1f s" % [id, forced])
		var escape := _bench_flow(3, id)
		escape.submit()
		escape.tick(1.0)
		escape.handle_action(&"pause", true)
		escape.to_title()
		check_eq(escape.state, FlowMachine.State.TITLE, "%s: Esc and Title leave a long inspection at once" % id)
		check(not flow.can_continue(), "%s: continue waits for the stamp" % id)
		flow.tick(balance.verdict_s + 0.1)
		check(flow.can_continue(), "%s: continue enabled" % id)


# A bench on the second contract of a set whose first contract was paid, with the caught design submitted.
func _caught_second_of_set() -> FlowMachine:
	for seed_value in range(1, 400):
		var flow := _bench_flow(seed_value)
		flow.campaign.payouts[&"c01_sixes"] = 100
		flow.campaign.take = 100
		flow.campaign.index = 1
		for cmd in _design_commands(Verdict.CAUGHT):
			flow.controller.run_command(cmd)
		flow.submit()
		if flow.verdict.kind == Verdict.CAUGHT:
			return flow
	return null


func test_leaving_an_inspection_cannot_dodge_the_verdict() -> void:
	for leave in [&"restart", &"title"]:
		var flow := _caught_second_of_set()
		check(flow != null, "%s: caught design found" % leave)
		if flow == null:
			continue
		check_eq(flow.shown_take(), 100, "%s: result hidden while inspecting" % leave)
		flow.tick(1.0)
		flow.handle_action(&"pause", true)
		check_eq(flow.shown_take(), 100, "%s: result hidden while paused" % leave)
		if leave == &"restart":
			flow.restart_contract()
			check_eq(flow.state, FlowMachine.State.RESTART, "restart shows the set-restart notice")
			check_eq(flow.restart_forfeited, 100, "restart reports the forfeited take")
		else:
			flow.to_title()
		check_eq(flow.campaign.take, 0, "%s: take forfeited" % leave)
		check_eq(flow.campaign.index, 0, "%s: back at the set start" % leave)
		check(flow.save_pending, "%s: restart is saved" % leave)
		var config := ConfigFile.new()
		flow.campaign.to_config(config)
		var resumed := FlowMachine.new(balance)
		check(resumed.continue_game(config), "%s: save loads" % leave)
		check_eq(resumed.campaign.take, 0, "%s: still forfeited after Continue" % leave)
		check_eq(resumed.campaign.index, 0, "%s: still at the set start after Continue" % leave)


func test_every_verdict_returns_to_the_bench_or_title() -> void:
	for kind in [Verdict.PAID, Verdict.UNPAID, Verdict.CAUGHT]:
		var flow := _verdict_flow(kind)
		check(flow != null, "%s reproduced" % kind)
		if flow == null:
			continue
		check_eq(flow.state, FlowMachine.State.VERDICT, "%s on the verdict screen" % kind)
		check(not flow.confirm(), "%s: Enter waits for the stamp" % kind)
		var elapsed := _escape_to_bench_or_title(flow)
		check(elapsed < LIMIT_S, "%s -> bench or title in %.1f s" % [kind, elapsed])


func test_caught_goes_through_the_restart_notice() -> void:
	var flow := _verdict_flow(Verdict.CAUGHT)
	flow.tick(balance.verdict_s + 0.1)
	check_eq(flow.outcome, Campaign.Outcome.RESTARTED, "caught restarts the set")
	flow.confirm()
	check_eq(flow.state, FlowMachine.State.RESTART, "restart notice")
	flow.tick(balance.set_restart_s + 0.05)
	check_eq(flow.state, FlowMachine.State.CARD, "back at the set's first card")
	check_eq(flow.campaign.current_id(), &"c01_sixes", "first contract of the set")


func test_unpaid_keeps_the_die() -> void:
	var flow := _verdict_flow(Verdict.UNPAID)
	var design := flow.controller.session.design.duplicate()
	flow.tick(balance.verdict_s + 0.1)
	flow.confirm()
	check_eq(flow.state, FlowMachine.State.BENCH, "back to the bench")
	check(not flow.in_arrival(), "no second arrival")
	check(flow.controller.session.design.is_equal(design), "the design is intact")
	check_eq(flow.campaign.index, 0, "same contract")


func test_paid_reaches_the_next_card_then_the_title() -> void:
	var flow := _verdict_flow(Verdict.PAID)
	flow.tick(balance.verdict_s + 0.1)
	check_eq(flow.campaign.take, flow.verdict.payout, "payout banked")
	flow.confirm()
	check_eq(flow.state, FlowMachine.State.CARD, "next card")
	check(flow.card_is_locked(), "c02 is locked until it is authored")
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "locked card -> title")


func test_ending_returns_to_the_title() -> void:
	var flow := FlowMachine.new(balance)
	flow.new_game(1, &"c01_sixes", true)
	flow.confirm()
	flow.tick(balance.arrival_s + 0.1)
	for site in DieGeometry.sites_of_face(6):
		flow.controller.run_command(BenchCommand.drill(site, 7.0))
	for seed_value in range(1, 200):
		flow.campaign.save_seed = seed_value
		flow.submit()
		while flow.state == FlowMachine.State.INSPECTION:
			flow.tick(STEP)
		if flow.verdict.kind == Verdict.PAID:
			break
		flow.tick(balance.verdict_s + 0.1)
		flow.confirm()
		if flow.state == FlowMachine.State.RESTART:
			flow.tick(balance.set_restart_s + 0.1)
			flow.confirm()
			flow.tick(balance.arrival_s + 0.1)
			for site in DieGeometry.sites_of_face(6):
				flow.controller.run_command(BenchCommand.drill(site, 7.0))
	flow.tick(balance.verdict_s + 0.1)
	flow.confirm()
	check_eq(flow.state, FlowMachine.State.ENDING, "the last contract paid ends the game")
	check(_escape_to_bench_or_title(flow) < LIMIT_S, "ending -> title")
