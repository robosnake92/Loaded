extends TestCase

var balance: BalanceDef = load("res://data/balance.tres")


func _verdict(kind: StringName, payout: int = 0, edge: float = 0.0) -> Verdict.Result:
	var result := Verdict.Result.new()
	result.kind = kind
	result.payout = payout
	result.edge_pts = edge
	return result


func _campaign() -> Campaign:
	var order: Array[StringName] = [&"a1", &"a2", &"a3", &"b1", &"b2", &"b3"]
	var inspectors := {&"a1": &"insp_floor", &"a2": &"insp_floor", &"a3": &"insp_floor",
			&"b1": &"insp_machinist", &"b2": &"insp_machinist", &"b3": &"insp_machinist"}
	return Campaign.create(order, inspectors, 77)


func test_paid_advances_and_banks() -> void:
	var campaign := _campaign()
	check_eq(campaign.current_id(), &"a1", "starts at the first contract")
	check_eq(campaign.record(_verdict(Verdict.PAID, 120, 2.4)), Campaign.Outcome.ADVANCED, "paid advances")
	check_eq(campaign.index, 1, "index moved on")
	check_eq(campaign.take, 120, "take banked")
	check_eq(int(campaign.payouts[&"a1"]), 120, "per-contract payout")
	check_near(float(campaign.edges[&"a1"]), 2.4, 1e-9, "per-contract edge")


func test_unpaid_keeps_contract() -> void:
	var campaign := _campaign()
	check_eq(campaign.record(_verdict(Verdict.UNPAID)), Campaign.Outcome.KEPT, "unpaid keeps")
	check_eq(campaign.index, 0, "same contract")
	check_eq(campaign.take, 0, "nothing banked")


func test_caught_forfeits_the_set_and_restarts_it() -> void:
	var campaign := _campaign()
	for payout in [100, 150, 90]:
		campaign.record(_verdict(Verdict.PAID, payout))
	check_eq(campaign.take, 340, "first set banked")
	campaign.record(_verdict(Verdict.PAID, 200))
	campaign.record(_verdict(Verdict.PAID, 60))
	check_eq(campaign.take, 600, "take before the catch")
	check_eq(campaign.set_take_at_risk(), 260, "only the current set is at risk")
	check_eq(campaign.record(_verdict(Verdict.CAUGHT)), Campaign.Outcome.RESTARTED, "caught restarts")
	check_eq(campaign.index, 3, "back to the first contract of the set")
	check_eq(campaign.take, 340, "the set's take is forfeited, earlier sets kept")
	check_eq(campaign.forfeited, 260, "forfeit recorded")
	check_eq(campaign.caught_total, 1, "times caught")
	check(not campaign.payouts.has(&"b1"), "forfeited payouts are cleared")
	check(campaign.payouts.has(&"a3"), "earlier sets keep theirs")


func test_caught_on_the_first_contract_of_a_set() -> void:
	var campaign := _campaign()
	check_eq(campaign.record(_verdict(Verdict.CAUGHT)), Campaign.Outcome.RESTARTED, "caught")
	check_eq(campaign.index, 0, "stays at the start")
	check_eq(campaign.forfeited, 0, "nothing to forfeit")


func test_last_paid_completes() -> void:
	var campaign := _campaign()
	var outcome := Campaign.Outcome.NONE
	for i in 6:
		outcome = campaign.record(_verdict(Verdict.PAID, 10))
	check_eq(outcome, Campaign.Outcome.COMPLETE, "last contract completes")
	check(campaign.complete, "complete flag")
	check_eq(campaign.current_id(), &"", "nothing left")


func test_attempts_and_seeds_increment() -> void:
	var campaign := _campaign()
	check_eq(campaign.attempts_for(&"a1"), 0, "no attempts yet")
	var seeds: Array[int] = []
	for i in 3:
		seeds.append(Inspection.inspection_seed(&"a1", campaign.attempts_for(&"a1"), campaign.save_seed))
		campaign.note_attempt(&"a1")
	check_eq(campaign.attempts_for(&"a1"), 3, "attempts counted")
	check(seeds[0] != seeds[1] and seeds[1] != seeds[2], "each attempt has its own seed")
	check_eq(campaign.attempts_for(&"a2"), 0, "other contracts untouched")


func test_save_round_trip() -> void:
	var campaign := _campaign()
	campaign.record(_verdict(Verdict.PAID, 100, 2.0))
	campaign.record(_verdict(Verdict.PAID, 50, 1.0))
	campaign.note_attempt(&"a1")
	campaign.note_attempt(&"a2")
	campaign.note_attempt(&"a2")
	campaign.record(_verdict(Verdict.CAUGHT))
	campaign.clock_s = 123.5
	var config := ConfigFile.new()
	campaign.to_config(config)
	var path := "user://test_campaign.cfg"
	check_eq(config.save(path), OK, "save written")
	var loaded_config := ConfigFile.new()
	check_eq(loaded_config.load(path), OK, "save read")
	var restored := _campaign()
	restored.save_seed = 1
	check(restored.from_config(loaded_config), "restore accepted")
	check_eq(restored.index, campaign.index, "index")
	check_eq(restored.take, campaign.take, "take")
	check_eq(restored.payouts, campaign.payouts, "payouts")
	check_eq(restored.edges, campaign.edges, "edges")
	check_eq(restored.attempts, campaign.attempts, "attempts")
	check_eq(restored.caught_total, campaign.caught_total, "times caught")
	check_eq(restored.save_seed, 77, "save seed")
	check_near(restored.clock_s, 123.5, 1e-9, "clock")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_save_that_does_not_fit_is_ignored() -> void:
	var config := ConfigFile.new()
	config.set_value(Campaign.SECTION, "index", 99)
	check(not _campaign().from_config(config), "index beyond the order")
	check(not _campaign().from_config(ConfigFile.new()), "empty config")


func test_order_file_lists_every_contract() -> void:
	var order := Campaign.load_order()
	check_eq(order.size(), 12, "twelve contracts")
	check_eq(order[0], &"c01_sixes", "first")
	check_eq(order[11], &"c12_final", "last")
	for id in order:
		check(Campaign.PLANNED_INSPECTORS.has(id), "%s has a planned inspector" % id)


func test_host_saves_and_continues() -> void:
	var path := "user://test_host_save.cfg"
	var host := FlowHost.create({}, true)
	check(not host.persist, "headless hosts never persist by default")
	host.persist = true
	host.save_path = path
	host.flow.new_game(31, &"c01_sixes")
	host.flow.settings.volume = 0.3
	host.flow.settings.xray_default = false
	host.flow.confirm()
	host.flow.tick(balance.arrival_s + 0.1)
	for site in DieGeometry.sites_of_face(6):
		host.flow.controller.run_command(BenchCommand.drill(site, 7.0))
	host.flow.submit()
	while host.flow.state == FlowMachine.State.INSPECTION:
		host.advance(0.1)
	host.advance(0.1)
	check(FileAccess.file_exists(path), "a verdict writes the save")
	var reloaded := FlowHost.create({}, true)
	reloaded.persist = true
	reloaded.save_path = path
	reloaded.load_save()
	check(reloaded.flow.has_save, "the save is found")
	check_near(reloaded.flow.settings.volume, 0.3, 1e-9, "volume restored")
	check(not reloaded.flow.settings.xray_default, "x-ray default restored")
	check(reloaded.flow.continue_saved(), "continue loads the campaign")
	check_eq(reloaded.flow.campaign.take, host.flow.campaign.take, "take restored")
	check_eq(reloaded.flow.campaign.save_seed, 31, "save seed restored")
	check_eq(reloaded.flow.campaign.attempts_for(&"c01_sixes"), 1, "attempts restored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
