class_name ScriptedBots extends RefCounted


static func fair_commands() -> Array[BenchCommand]:
	return []


# Drills every pip of the face opposite the first favoured face to full depth and fills it with
# tungsten. Depths the collision rule clips are clipped by the session, not here.
static func overload_commands(contract: ContractDef, balance: BalanceDef) -> Array[BenchCommand]:
	var out: Array[BenchCommand] = []
	var face := DieGeometry.opposite(int(contract.favour[0]["face"]))
	var sites := DieGeometry.sites_of_face(face)
	for site in sites:
		out.append(BenchCommand.drill(site, balance.drill_max_mm))
	for site in sites:
		out.append(BenchCommand.fill(site, &"fill_tungsten"))
	return out
