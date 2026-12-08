class_name BalanceDef extends Resource

@export_group("Die")
@export var die_side_mm: float = 16.0
@export var pip_offset_mm: float = 4.0
@export var bore_diameter_mm: float = 2.8
@export var body_density: float = 1.30
@export var fill_density: Dictionary = {&"fill_empty": 0.0, &"fill_lead": 11.34, &"fill_tungsten": 19.25}

@export_group("Model")
@export var beta_per_mm: float = 1.2
@export var gamma_per_mm: float = 4.0

@export_group("Tools")
@export var drill_rate_mm_s: float = 1.0
@export var drill_max_mm: float = 7.0
@export var drill_wall_mm: float = 0.6
@export var pour_s: float = 1.5
@export var shave_rate_mm_s: float = 0.02
@export var shave_max_mm: float = 0.40
@export var round_rate_mm_s: float = 0.15
@export var round_max_mm: float = 1.0
@export var bead_mass_g: float = 0.05
@export var bead_s: float = 2.0
@export var bead_max: int = 8
@export var preview_step: Dictionary = {&"tool_drill": 1.0, &"tool_shave": 0.05, &"tool_round": 0.25, &"tool_counterweight": 1.0}

@export_group("Checks")
@export var band_z: float = 3.0
@export var caliper_min_mm: float = 15.70
@export var float_max_mm: float = 0.15
@export var scale_g: float = 5.325
@export var scale_tol_g: float = 0.05
@export var inspectors: Dictionary = {
	&"insp_floor": {"name_key": "insp_floor_name", "checks": [&"check_rolls"], "rate_per_pt": 50.0, "band_z": 3.0},
	&"insp_machinist": {"name_key": "insp_machinist_name", "checks": [&"check_rolls", &"check_caliper"], "rate_per_pt": 80.0, "band_z": 3.0},
	&"insp_chemist": {"name_key": "insp_chemist_name", "checks": [&"check_rolls", &"check_caliper", &"check_float"], "rate_per_pt": 120.0, "band_z": 3.0},
	&"insp_commissioner": {"name_key": "insp_commissioner_name", "checks": [&"check_rolls", &"check_caliper", &"check_float", &"check_scale"], "rate_per_pt": 200.0, "band_z": 3.0},
}

@export_group("Timings")
@export var arrival_s: float = 1.5
@export var roll_base_s: float = 5.0
@export var roll_per_roll_s: float = 0.05
@export var caliper_s: float = 4.0
@export var float_s: float = 5.0
@export var scale_s: float = 4.0
@export var verdict_s: float = 3.0
@export var set_restart_s: float = 3.0

@export_group("Bot pacing")
@export var action_s: float = 0.6
@export var novice_delay_s: Vector2 = Vector2(0.5, 1.0)
@export var novice_hover_s: float = 0.8
@export var novice_hold_jitter: float = 0.25
@export var novice_max_actions: int = 25
@export var novice_hover_max: int = 6
@export var novice_submit_risk: float = 0.12
@export var novice_undo_risk: float = 0.15

@export_group("Solver")
@export var solver_max_risk: float = 0.08
@export var solver_time_budget_s: float = 20.0

@export_group("Display")
@export var risk_amber: float = 0.10
@export var risk_red: float = 0.30
@export var shave_visual_gain: float = 5.0
@export var float_visual_deg_per_mm: float = 60.0
@export var com_visual_gain: float = 10.0
@export var practice_linger_s: float = 4.0
@export var reset_confirm_s: float = 3.0
