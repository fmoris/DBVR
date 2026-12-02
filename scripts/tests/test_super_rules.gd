extends SceneTree

var _ran: bool = false

func _fail(msg: String) -> void:
	printerr("FAIL: %s" % msg)
	quit(1)

func _check(cond: bool, msg: String) -> bool:
	if not cond:
		_fail(msg)
		return false
	return true

func _process(_delta: float) -> bool:
	if _ran:
		quit(1)
		return true
	_ran = true
	var beam: GDScript = load("res://scripts/SuperBeamSequenceController.gd")
	var inst: GDScript = load("res://scripts/character_instance.gd")
	var cfg_s: GDScript = load("res://scripts/resources/ki_economy_config.gd")
	if not _check(beam != null and inst != null and cfg_s != null, "scripts load"):
		return true
	if not _check(beam.classify_power_band(2.0) == beam.BAND_OVERWHELM, "2.0 is overwhelm"):
		return true
	if not _check(beam.classify_power_band(1.2) == beam.BAND_CONTEST, "1.2 is contest"):
		return true
	if not _check(beam.classify_power_band(0.5) == beam.BAND_WEAK, "0.5 is weak"):
		return true
	if not _check(beam.can_physical_deflect(80.0, 100.0, false) == false, "beam deflect needs 85%"):
		return true
	if not _check(beam.can_physical_deflect(86.0, 100.0, false), "86% deflects a beam"):
		return true
	if not _check(beam.can_physical_deflect(66.0, 100.0, true), "66% deflects an orb"):
		return true
	if not _check(beam.is_clash_beam("Kamehameha") and not beam.is_clash_beam("Genkidama") and not beam.is_clash_beam("Big Bang Attack"), "clash only beams"):
		return true
	var win_fast: float = beam.reaction_window_sec(1.0, 46.0, false, false)
	var win_slow: float = beam.reaction_window_sec(1.0, 10.0, false, false)
	if not _check(win_slow > win_fast, "slow projectile keeps a longer window"):
		return true
	if not _check(absf(inst.super_charge_power_mult(0.55) - 0.62) < 0.02, "early charge is 0.62"):
		return true
	if not _check(absf(inst.super_charge_power_mult(1.0) - 1.0) < 0.02, "full charge is 1"):
		return true
	if not _check(absf(inst.super_charge_power_mult(1.35) - 1.25) < 0.02, "overcharge is 1.25"):
		return true
	var cfg: Resource = cfg_s.get_default()
	if not _check(absf(float(cfg.get("super_z_vanish_ki_cost")) - 10.0) < 0.01, "vanish costs 10"):
		return true
	if not _check(absf(float(cfg.get("super_z_vanish_ki_reward")) - 18.0) < 0.01, "vanish returns 18"):
		return true
	print("SUPER RULES OK")
	quit(0)
	return true
