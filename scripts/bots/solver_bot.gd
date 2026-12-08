class_name SolverBot extends RefCounted

const SUBMIT_ACTIONS := 1


# The commands that build `design` from a blank die: drills, fills, shaves, rounds, beads.
static func commands_for(design: DieDesign) -> Array[BenchCommand]:
	var out: Array[BenchCommand] = []
	for site in DieGeometry.site_ids():
		if design.cavities.has(site):
			out.append(BenchCommand.drill(site, design.depth_of(site)))
	for site in DieGeometry.site_ids():
		if design.cavities.has(site) and design.fill_of(site) != &"fill_empty":
			out.append(BenchCommand.fill(site, design.fill_of(site)))
	for face in range(1, 7):
		if design.shave_of(face) > 1e-6:
			out.append(BenchCommand.shave(DieGeometry.face_id(face), design.shave_of(face)))
	for edge in DieGeometry.EDGE_IDS:
		if design.round_of(edge) > 1e-6:
			out.append(BenchCommand.round_edge(edge, design.round_of(edge)))
	for i in design.beads:
		out.append(BenchCommand.bead_add())
	return out
