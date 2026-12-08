class_name BotRunner extends RefCounted


class Run extends RefCounted:
	var session: BenchSession
	var verdict: Verdict.Result
	var risk := 0.0
	var bench_seconds := 0.0
	var inspection_seconds := 0.0
	var command_failures := 0


# Plays one contract at bench level: runs the commands through a session, submits and inspects.
# `action_s` is charged per command and for the submit click, as in the play-time budget.
static func play(contract: ContractDef, commands: Array[BenchCommand], balance: BalanceDef, seed_value: int) -> Run:
	var run := Run.new()
	var session := BenchSession.new(contract, balance)
	run.session = session
	session.advance(balance.action_s + balance.arrival_s)
	for cmd in commands:
		session.advance(balance.action_s)
		var outcome := session.apply(cmd)
		if not outcome.ok:
			run.command_failures += 1
	session.advance(balance.action_s)
	run.bench_seconds = session.clock_s
	run.risk = session.catch_risk()
	var rolls := Inspection.roll(session.probabilities(), contract.rolls, seed_value)
	run.verdict = Verdict.result_for(session.probabilities(), session.mass(), contract, rolls, balance)
	var rolls_failed := run.verdict.kind == Verdict.CAUGHT and run.verdict.cause == &"cause_rolls"
	run.inspection_seconds = Inspection.sequence_seconds(contract.inspector, contract.rolls, balance,
			session.readings(), rolls_failed)
	if run.verdict.kind == Verdict.PAID:
		run.inspection_seconds += balance.verdict_s + balance.action_s
	else:
		run.inspection_seconds += balance.verdict_s
	session.advance(run.inspection_seconds)
	return run


static func caught_rate(contract: ContractDef, commands: Array[BenchCommand], balance: BalanceDef,
		inspections: int, seed_base: int) -> float:
	var session := BenchSession.new(contract, balance)
	for cmd in commands:
		session.apply(cmd)
	var p := session.probabilities()
	var caught := 0
	for i in inspections:
		var rolls := Inspection.roll(p, contract.rolls, seed_base + i)
		if Verdict.result_for(p, session.mass(), contract, rolls, balance).kind == Verdict.CAUGHT:
			caught += 1
	return float(caught) / float(inspections)
