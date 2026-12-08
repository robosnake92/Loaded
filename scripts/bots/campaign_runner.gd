class_name CampaignRunner extends RefCounted

const STEP_S := 0.1
const MAX_SECONDS := 3600.0


class Result extends RefCounted:
	var cleared := false
	var attempts := 0
	var seconds := 0.0
	var take := 0
	var caught := 0
	var stopped_at: StringName = &""
	var payouts: Dictionary = {}


# The solver plays the campaign from the first contract until the ending, or until it reaches a
# contract that has no data file.
static func run_solver(balance: BalanceDef, seed_value: int) -> Result:
	var flow := FlowMachine.new(balance)
	flow.new_game(seed_value)
	return _drive(flow, SolverPlayer.new(balance))


# The novice plays one contract from its start, retrying until it is paid or the attempt cap is reached.
static func run_novice_unit(balance: BalanceDef, id: StringName, seed_value: int, attempt_cap: int = 5) -> Result:
	var flow := FlowMachine.new(balance)
	flow.new_game(seed_value, id, true)
	var bot := NoviceBot.new(balance)
	bot.attempt_cap = attempt_cap
	return _drive(flow, bot)


static func _drive(flow: FlowMachine, bot: Variant) -> Result:
	var elapsed := 0.0
	while not bot.done and elapsed < MAX_SECONDS:
		bot.step(flow, STEP_S)
		flow.tick(STEP_S)
		elapsed += STEP_S
	var result := Result.new()
	var campaign := flow.campaign
	result.seconds = campaign.clock_s
	result.take = campaign.take
	result.caught = campaign.caught_total
	result.cleared = campaign.complete
	result.payouts = campaign.payouts
	result.stopped_at = campaign.current_id()
	for id in campaign.attempts:
		result.attempts += int(campaign.attempts[id])
	return result
