extends SceneTree

# Plays the whole game with the solver, then every contract with the novice, and prints one JSON line.
# Usage: godot --headless --audio-driver Dummy -s scripts/tools/playtime.gd [-- --seed <n>]

const ATTEMPT_CAP := 5


func _initialize() -> void:
	var balance := load("res://data/balance.tres") as BalanceDef
	var seed_value := 1
	var user_args := OS.get_cmdline_user_args()
	for i in user_args.size() - 1:
		if user_args[i] == "--seed":
			seed_value = int(user_args[i + 1])

	var solver := CampaignRunner.run_solver(balance, seed_value)
	var order := Campaign.load_order()
	var attempts: Array[int] = []
	var cleared := 0
	for i in order.size():
		var unit := CampaignRunner.run_novice_unit(balance, order[i], seed_value * 100 + i, ATTEMPT_CAP)
		attempts.append(unit.attempts)
		if unit.cleared:
			cleared += 1
		printerr("novice %s: %d attempt(s), %s" % [order[i], unit.attempts, "cleared" if unit.cleared else "not cleared"])
	printerr("solver: %.1f s, %d attempts, caught %d, take $%d" % [solver.seconds, solver.attempts, solver.caught, solver.take])

	print(JSON.stringify({
		"bot_seconds": snappedf(solver.seconds, 0.1),
		"cleared": solver.cleared,
		"novice": {"units": order.size(), "cleared": cleared, "attempts": attempts},
	}))
	quit(0)
