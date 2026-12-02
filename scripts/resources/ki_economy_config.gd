extends Resource
class_name KiEconomyConfig
## Economía centralizada de Ki y BP (data-driven). Punto 8 y 9 del playtest.
## Objetivo: barra llena ≈ 3 Supers o ~15 Ki blasts; recarga 1 vez cada 40-60 s.

const DEFAULT_PATH: String = "res://resources/ki_economy.tres"
static var _cached: KiEconomyConfig = null

@export_group("Recarga activa")
@export var charge_ki_per_sec_heavy: float = 24.0
@export var charge_ki_per_sec_light: float = 10.0
@export var charge_bp_per_sec_heavy: float = 250.0
@export var charge_bp_per_sec_light: float = 80.0
## La carga de Ki solo puede subir el BP hasta este % del máximo activo. El resto se gana peleando.
@export_range(0.1, 1.0) var charge_bp_ceiling_ratio: float = 0.60

@export_group("Regeneración pasiva")
@export var passive_ki_regen_per_sec: float = 3.2
@export var passive_regen_delay_sec: float = 1.2
@export var ki_regen_per_bp_lost: float = 0.0085

@export_group("Costos")
@export var super_charge_drain_per_sec: float = 5.0
@export var ki_blast_charge_drain_per_sec: float = 1.6
@export var ki_blast_cost: float = 2.5
@export var ki_blast_charged_cost: float = 7.0
@export var ki_blast_rapid_vegeta_cost: float = 2.0
@export var melee_dash_cost: float = 6.0
@export var melee_quick_cost: float = 3.0
@export var melee_charged_cost: float = 7.0
@export var melee_v3_cost: float = 11.0
@export var melee_hammer_guard_cost: float = 14.0
@export var melee_guard_escalation: float = 1.5
@export var ai_dodge_cost: float = 4.0

@export_group("Melee Overhaul - Administrador de Ki")
@export var melee_hammer_cost: float = 15.0
@export var melee_guard_quick_cost: float = 5.0
@export var melee_guard_charged_cost: float = 8.0
@export var melee_guard_v3_cost: float = 10.0
@export var melee_vanish_cost: float = 10.0
@export var melee_explosive_wave_cost: float = 16.0
@export var melee_meteor_chase_cost: float = 8.0
@export var melee_clean_hit_ki_refund: float = 8.0
@export var melee_sonic_ki_refund: float = 10.0
@export var melee_charged_clean_ki_refund: float = 2.0
@export var melee_guard_turtle_quick_ki_gain: float = 6.0
@export var melee_guard_turtle_charged_ki_gain: float = 10.0
@export var melee_dome_complete_ki_bonus: float = 12.0
@export var melee_flurry_min_ki: float = 16.0
@export var melee_sonic_burst_entry_ki: float = 18.0
@export var melee_parry_ki_reward: float = 20.0
@export var melee_deflect_ki_reward: float = 16.0
@export var melee_clash_cost: float = 3.0
@export var melee_clash_even_ki_reward: float = 6.0
@export var melee_clash_win_reward: float = 14.0
@export var melee_crater_super_charge_mult: float = 1.35
@export var melee_cancel_cost: float = 6.0
@export var melee_parry_attacker_ki_drain: float = 10.0
@export var melee_deflect_attacker_ki_drain: float = 4.0
@export var melee_yellow_block_ki_cost: float = 4.0
@export var melee_broken_1hand_ki_cost: float = 10.0
@export var melee_hit_taken_quick_ki_drain: float = 6.0
@export var melee_hit_taken_charged_ki_drain: float = 12.0
@export var melee_hit_taken_heavy_ki_drain: float = 16.0
@export var melee_flurry_clash_drain_per_sec: float = 5.0
@export var melee_flurry_clash_win_ki_reward: float = 18.0
@export var melee_sonic_burst_hop_cost: float = 6.0
@export var melee_sim_clash_ki_reward: float = 8.0
@export var melee_sim_clashes_to_flurry: int = 3
@export_range(0.0, 1.0) var melee_sim_clash_flurry_chance: float = 0.45
@export_range(0.0, 1.0) var melee_flurry_clash_trigger_chance: float = 0.45
@export var melee_sim_guard_x_cost: float = 6.0
@export_range(0.0, 1.0) var melee_meteor_smash_chance: float = 0.55
@export_range(0.0, 1.0) var melee_meteor_smash_v3_chance: float = 0.75
@export_range(0.0, 1.0) var melee_z_vanish_war_chance: float = 0.50
@export_range(0.0, 1.0) var melee_guard_break_chance: float = 0.55
@export var melee_lore_event_cooldown_melees: int = 2

@export_group("Ki Blast Tactical Overhaul")
@export var ki_blast_deflect_ki_reward: float = 16.0
@export var ki_blast_deflect_bp_reward: float = 150.0
@export var ki_blast_pressure_decay_sec: float = 3.0
@export var ki_blast_rapid_ki_drain: float = 3.0
@export var ki_blast_charged_ki_drain: float = 9.0
@export var ki_blast_charged_guard_ki_drain: float = 14.0
@export var ki_blast_smoke_super_charge_mult: float = 1.25
@export var super_z_vanish_ki_cost: float = 10.0
@export var super_z_vanish_ki_reward: float = 18.0
@export var super_deflect_ki_cost: float = 8.0
@export var super_deflect_ki_reward: float = 24.0
@export var super_deflect_bp_reward: float = 300.0
@export var super_hold_drain_per_sec: float = 9.0
@export var super_hold_success_ki: float = 12.0
@export var super_direct_hit_ki_cost: float = 12.0
@export var super_clash_win_ki: float = 22.0
@export var super_meter_per_hit_landed: float = 10.0
@export var super_meter_per_hit_taken: float = 5.0
@export var super_meter_base_open: float = 40.0
@export var super_meter_heavy_open: float = 75.0
@export var super_meter_base_spend: float = 40.0
@export var super_meter_heavy_spend: float = 70.0
@export var super_meter_potency_floor: float = 0.72

@export_group("Umbrales irreversibles de BP")
## Al alcanzar el 100% el piso asegurado queda en este ratio (no 1.0) para que el BP siga oscilando.
@export_range(0.5, 1.0) var secured_floor_at_full: float = 0.90

@export_group("Secuencias Encadenadas (Manga Chain Loop)")
@export var chain_ki_cost_step: float = 0.18
@export var post_super_followup_min_ki: float = 12.0
@export var post_super_followup_duration: float = 3.2
@export var followup_launch_ki_bonus: float = 14.0
@export var followup_crash_ki_bonus: float = 18.0
@export var followup_melee_cost: float = 12.0
@export var followup_vanish_hammer_cost: float = 18.0
@export var followup_barrage_entry_cost: float = 10.0
@export var followup_barrage_shot_cost: float = 1.5
@export var followup_decision_duration: float = 3.2
@export var followup_hitstop_sec: float = 0.18
@export var followup_intro_pause_sec: float = 1.0
@export var followup_ramp_sec: float = 0.38
@export var followup_super_charge_mult: float = 2.4
@export var followup_crashed_super_dmg_mult: float = 1.15
@export var followup_barrage_max_shots: int = 12
@export var followup_barrage_duration: float = 2.2
@export var followup_hammer_window_sec: float = 1.1


static func get_default() -> KiEconomyConfig:
	if _cached == null:
		if ResourceLoader.exists(DEFAULT_PATH):
			_cached = load(DEFAULT_PATH) as KiEconomyConfig
		if _cached == null:
			_cached = KiEconomyConfig.new()
	return _cached
