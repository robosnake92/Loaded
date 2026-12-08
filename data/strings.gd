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
const MISSED := "MISSED"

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

const CLIENT_LINES := {
	"c01_client": "The house wants more sixes.",
	"c02_client": "Now the house wants ones.",
	"c03_client": "Fives. The Floor Man is counting closer now.",
	"c04_client": "Fours. The Machinist measures every side.",
	"c05_client": "Ones and sixes, both at once.",
	"c06_client": "Sixes, but the ones must look honest.",
	"c07_client": "Threes. The Chemist floats every die in salt water.",
	"c08_client": "Twos. The Chemist misses nothing heavy.",
	"c09_client": "Ones and sixes for the Chemist.",
	"c10_client": "Fours. The Commissioner weighs every die.",
	"c11_client": "Fives, and the weight must match to the hundredth.",
	"c12_client": "The big table. Sixes, honest ones, every check.",
}

const HINTS := {
	"c01_hint_1": "Hold on a pip to drill under it.",
	"c01_hint_2": "The red dot is the weight. Push it away from the six.",
	"c01_hint_3": "Past the line. Check the risk, then Submit.",
	"c02_hint_1": "Drill the six side, then weigh it with metal.",
	"c02_hint_2": "Pick Fill, then press the cavity.",
	"c02_hint_3": "Heavy side lands face-down.",
	"c03_hint_1": "50 rolls now: stay inside the grey band.",
	"c04_hint_1": "He measures sizes, not weight.",
	"c05_hint_1": "Hold to shave a face flat.",
	"c05_hint_2": "Shaving shows on the caliper. Stay inside.",
	"c06_hint_1": "Ones must stay above this line.",
	"c07_hint_1": "An off-centre weight tips it. Keep the dot on the cross.",
	"c08_hint_1": "Hold to round an edge.",
	"c08_hint_2": "No gauge can see a rounded edge.",
	"c10_hint_1": "Metal adds weight. Hollows and shaving take it away.",
	"c11_hint_1": "A bead at the centre adds weight but doesn't move the dot.",
}

const NEW_ITEM_NAMES := {
	"tool_drill": "New: the drill",
	"tool_fill": "New: filling cavities",
	"tool_shave": "New: shaving a face",
	"tool_round": "New: rounding an edge",
	"tool_counterweight": "New: the counterweight bead",
	"check_caliper": "New: the caliper check",
	"check_float": "New: the float check",
	"check_scale": "New: the scale check",
	"hold": "New: a hold floor",
}

const CARD_HEADING := "Contract"
const CARD_FAVOUR := "Face %d must come up at least %.1f%% of the time."
const CARD_HOLD := "Face %d must stay at or above %.1f%%."
const CARD_INSPECTOR := "Inspector: %s, %d rolls"
const CARD_RATE := "Pays $%d per point of edge."
const CARD_CHECKS := "Checks: %s"
const CARD_CHECK_NAMES := {
	&"check_rolls": "rolls",
	&"check_caliper": "caliper (every width at least %.2f mm)",
	&"check_float": "float (off-centre at most %.2f mm)",
	&"check_scale": "scale (%.3f to %.3f g)",
}
const CARD_TOOLS := "Tools: %s"
const CARD_LOCKED := "This contract has not been written yet."
const CARD_LOCKED_NOTE := "The ledger ends here for now."
const CARD_SET := "Contract %d of %d"

const BUTTON_ACCEPT := "Accept (Enter)"
const BUTTON_NEXT := "Next contract (Enter)"
const BUTTON_BACK_TO_BENCH := "Back to the bench (Enter)"
const BUTTON_RESTART_SET := "Start the set again (Enter)"
const BUTTON_RESUME := "Resume (Esc)"
const BUTTON_MENU := "Menu (Esc)"
const BUTTON_RESTART_CONTRACT := "Restart contract"
const BUTTON_SETTINGS := "Settings"
const BUTTON_TITLE := "Title"
const BUTTON_CONTINUE := "Continue"
const BUTTON_NEW_GAME := "New game"
const BUTTON_BACK := "Back (Esc)"
const BUTTON_CONFIRM_NEW := "Erase the save? Press again"

const STAMP_PAID := "PAID"
const STAMP_UNPAID := "UNPAID"
const STAMP_CAUGHT := "CAUGHT"
const VERDICT_PAID_LINE := "Paid $%d for +%.1f pts."
const VERDICT_UNPAID := "Passed the inspector, but the client wanted more."
const VERDICT_UNPAID_LINE := "Face %d is %.1f%%: the paid line is %.1f%%."
const VERDICT_UNPAID_FLOOR := "Face %d is %.1f%%: the floor is %.1f%%."
const VERDICT_CAUGHT_ROLLS := "Face %d rolled %d times. The band is %d to %d."
const VERDICT_CAUGHT_CALIPER := "The %s side measured %.2f mm. The minimum is %.2f mm."
const VERDICT_CAUGHT_FLOAT := "The die floated %.2f mm off-centre. The limit is %.2f mm."
const VERDICT_CAUGHT_SCALE := "The scale read %.3f g, %s."
const SCALE_OVER := "over its range"
const SCALE_UNDER := "under its range"
const AXIS_NAMES := ["X", "Y", "Z"]
const FORFEIT_LINE := "The set's take of $%d is forfeited."
const FORFEIT_NONE := "Nothing was banked in this set yet."
const RESTART_HEADING := "Back to the start of the set"
const RESTART_BODY := "The inspector starts again with his first contract."
const INSPECTING := "Inspecting"
const INSPECT_PART_NAMES := {
	&"rolls": "Rolling the die",
	&"check_caliper": "Measuring with the caliper",
	&"check_float": "Floating in salt water",
	&"check_scale": "Weighing on the scale",
}

const PAUSE_HEADING := "Paused"
const SETTINGS_HEADING := "Settings"
const SETTINGS_VOLUME := "Volume"
const SETTINGS_FULLSCREEN := "Fullscreen"
const SETTINGS_XRAY := "X-ray view at the start of a contract"
const ON_OFF := ["Off", "On"]
const TITLE_TAGLINE := "Crooked dice, made to pass."
const TITLE_SAVED := "Saved: contract %d of %d, take $%d"
const ENDING_HEADING := "The ledger is closed"
const ENDING_COLUMN_CONTRACT := "Contract"
const ENDING_COLUMN_EDGE := "Edge"
const ENDING_COLUMN_PAID := "Paid"
const ENDING_TOTAL := "Total take"
const ENDING_CAUGHT := "Times caught: %d. Time on the bench: %s."
const CONTRACT_TITLES := {
	"c01_sixes": "Sixes",
	"c02_ones": "Ones",
	"c03_fives": "Fives",
	"c04_caliper": "Fours, measured",
	"c05_pair": "Ones and sixes",
	"c06_hold": "Sixes, honest ones",
	"c07_float": "Threes, floated",
	"c08_corners": "Twos, rounded",
	"c09_doubles": "Ones and sixes again",
	"c10_scale": "Fours, weighed",
	"c11_bead": "Fives, to the hundredth",
	"c12_final": "The big table",
}
