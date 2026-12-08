class_name SolverPlayer extends RefCounted

# The solver as a step-driven player: finds a design with the model, then clicks through the
# game like an efficient player who already knows the answer, paying `action_s` per click and
# each command's duration. The caller ticks the flow after each step.

var balance: BalanceDef
var done := false

var _wait_s := 0.0
var _commands: Array[BenchCommand] = []
var _planned_for: StringName = &""
var _planned_attempt := -1
var _designs: Dictionary = {}


func _init(balance_in: BalanceDef) -> void:
	balance = balance_in


func step(flow: FlowMachine, delta: float) -> void:
	if done:
		return
	if _wait_s > 0.0:
		_wait_s -= delta
		return
	match flow.state:
		FlowMachine.State.CARD:
			if flow.card_is_locked():
				done = true
				return
			_wait_s = balance.action_s
			flow.confirm()
			_planned_for = &""
		FlowMachine.State.BENCH:
			if flow.in_arrival():
				return
			_bench(flow)
		FlowMachine.State.VERDICT:
			if flow.can_continue():
				_wait_s = balance.action_s if flow.verdict.kind == Verdict.PAID else 0.0
				flow.continue_after_verdict()
		FlowMachine.State.ENDING, FlowMachine.State.TITLE:
			done = true


func _bench(flow: FlowMachine) -> void:
	var id := flow.contract.id
	var attempt := flow.campaign.attempts_for(id)
	if _planned_for != id or _planned_attempt != attempt:
		if _planned_for != id:
			if not _designs.has(id):
				var found := DesignSearch.new(balance).search(DesignSearch.spec_from_contract(flow.contract), 1, balance.solver_time_budget_s)
				_designs[id] = SolverBot.commands_for(found.design)
			_commands = (_designs[id] as Array[BenchCommand]).duplicate()
		else:
			_commands = _commands_from_design(flow)
		_planned_for = id
		_planned_attempt = attempt
	if not _commands.is_empty():
		var outcome := flow.controller.run_command(_commands.pop_front())
		_wait_s = balance.action_s + outcome.duration_s
		return
	_wait_s = balance.action_s
	flow.submit()


# A resubmission after an unpaid or caught attempt keeps the die as it is.
func _commands_from_design(_flow: FlowMachine) -> Array[BenchCommand]:
	return []
