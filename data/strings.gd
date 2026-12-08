class_name Strings extends RefCounted

const GAME_TITLE := "Loaded"
const LEDGER_HEADING := "Ledger"
const CHART_HEADING := "True odds"
const PRACTICE_HEADING := "Practice roll"
const BAND_LABEL := "Inspector's band"
const FAIR_LABEL := "Fair 16.7%"
const PAID_LINE_LABEL := "Paid line"
const FLOOR_LABEL := "Floor"
const CATCH_RISK := "Catch risk"
const PAYOUT_LINE := "Payout if it passes"
const TAKE := "Take"
const CLOCK := "Clock"
const QUIT := "Quit"

const BUTTON_UNDO := "Undo (Z)"
const BUTTON_RESET := "Reset (R)"
const BUTTON_RESET_CONFIRM := "Press R again"
const BUTTON_XRAY := "X-ray (X)"
const BUTTON_PRACTICE := "Practice roll (T)"
const BUTTON_SUBMIT := "Submit (Enter)"
const BUTTON_BEAD_ADD := "+ bead (E)"
const BUTTON_BEAD_REMOVE := "- bead (Q)"

const WARN_GAUGE := "A gauge is over its limit: you will be caught."
const WARN_PAID_LINE := "Face %d is under its paid line: no payout."
const WARN_FLOOR := "Face %d is under its floor: no payout."

const RESULT_PAID := "The inspector passes it: +$%d"
const RESULT_UNPAID := "Passed, but the client wanted more."
const RESULT_CAUGHT := "Caught: %s"

const XRAY_NOTE := "Red dot: weight (moved x%d). Cross: centre."
const ROLL_COUNT := "%d of %d rolls"
const OUT_OF_BAND := "Face %d: %d rolls, band %d-%d"
const HOLD_TIP := "Hold the mouse button (or Space) on the highlighted target."
const PICK_TIP := "Point at a target, or press Tab."

const MSG_DRILL_BLOCKED := "The drill stops: another cavity is too close."
const MSG_DRILL_LIMIT := "The drill is at its deepest."
const MSG_SITE_FILLED := "This cavity is filled. Pick another fill to swap it."
const MSG_NOT_DRILLED := "Drill the site first."
const MSG_SHAVE_LIMIT := "The face cannot be shaved any further."
const MSG_ROUND_LIMIT := "The edge is as round as it goes."
const MSG_BEADS_FULL := "All eight beads are seated."
const MSG_NO_BEADS := "No beads to remove."
const MSG_LOCKED := "That tool is not on this bench."
const MSG_RESET_DONE := "Die reset to a blank."

const TOOL_NAMES := {
	&"tool_drill": "Drill",
	&"tool_fill": "Fill",
	&"tool_shave": "Shave",
	&"tool_round": "Round",
	&"tool_counterweight": "Bead",
}

const TOOL_SHORT_HELP := {
	&"tool_drill": "Hold on a pip to bore a cavity under it.",
	&"tool_fill": "Click a drilled pip to pour in the chosen metal.",
	&"tool_shave": "Hold on a face to sand it flat.",
	&"tool_round": "Hold on an edge to round it.",
	&"tool_counterweight": "Seat or remove a bead at the centre.",
}

const MATERIAL_NAMES := {
	&"fill_empty": "Empty",
	&"fill_lead": "Lead",
	&"fill_tungsten": "Tungsten",
}

const INSPECTOR_NAMES := {
	&"insp_floor": "The Floor Man",
	&"insp_machinist": "The Machinist",
	&"insp_chemist": "The Chemist",
	&"insp_commissioner": "The Commissioner",
}

const GAUGE_NAMES := {
	&"check_caliper": "Caliper",
	&"check_float": "Float",
	&"check_scale": "Scale",
}

const CAUSE_NAMES := {
	&"cause_rolls": "a face fell outside the band",
	&"cause_caliper": "the caliper read short",
	&"cause_float": "the die floated off-centre",
	&"cause_scale": "the scale read off",
}
