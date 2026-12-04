extends SceneTree

var _ran: bool = false

func _process(_delta: float) -> bool:
	if _ran:
		quit(1)
		return true
	_ran = true

	var dome_s: GDScript = load("res://scripts/MeleeTargetDome.gd") as GDScript
	var char_s: GDScript = load("res://scripts/character_instance.gd") as GDScript
	var fu_s: GDScript = load("res://scripts/FollowUpSequenceController.gd") as GDScript
	var proj_s: GDScript = load("res://scripts/ProceduralKiProjectile.gd") as GDScript
	if dome_s == null or char_s == null or fu_s == null or proj_s == null:
		printerr("FAIL: scripts did not compile")
		quit(1)
		return true

	var illegal_hammer: bool = false
	var illegal_quick: bool = false
	var parry_outside: bool = false
	var roll_i: float = 0.0
	while roll_i < 1.0:
		var ham: String = dome_s.choose_ai_melee_defense("hammer", 0.05, 40.0, 10.0, 6.0, roll_i, 1, true, 1.0)
		if ham != "VANISH" and ham != "WHIFF":
			illegal_hammer = true
		var quick: String = dome_s.choose_ai_melee_defense("quick", 0.05, 40.0, 10.0, 6.0, roll_i, 1, false, 1.0)
		if quick != "HAND_BLOCK" and quick != "GUARD_X" and quick != "WHIFF":
			illegal_quick = true
		var late_parry: String = dome_s.choose_ai_melee_defense("charged", 0.20, 80.0, 10.0, 6.0, roll_i, 2, true, 1.2)
		if late_parry == "PARRY":
			parry_outside = true
		roll_i += 0.05
	assert(not illegal_hammer, "AI hammer defense must be Vanish or a clean hit")
	assert(not illegal_quick, "AI quick defense must be 1-hand, Guard X, or a clean hit")
	assert(not parry_outside, "AI parry must stay inside the ±0.12 window")
	var v3_break: String = dome_s.choose_ai_melee_defense("v3", 0.05, 80.0, 10.0, 6.0, 0.0, 1, false, 1.0)
	assert(v3_break == "HAND_BLOCK", "V3 roll 0 must attempt the 1-hand break, not a free parry")
	var v3_illegal_guard: bool = false
	var r_v3: float = 0.0
	while r_v3 < 1.0:
		if dome_s.choose_ai_melee_defense("v3", 0.05, 80.0, 10.0, 6.0, r_v3, 1, false, 1.0) == "GUARD_X":
			v3_illegal_guard = true
		r_v3 += 0.02
	assert(not v3_illegal_guard, "AI must not contain V3 with Guard X without BP advantage")

	var hm_ground_imp: Vector3 = char_s.build_hammer_launch_impulse(Vector3(0.0, 0.0, -1.0), 30.0, 0.5)
	assert(hm_ground_imp.length() >= 24.0 and hm_ground_imp.y > 4.0, "Ground hammer must rebound diagonally upward to keep flight visible")
	var hm_air_imp: Vector3 = char_s.build_hammer_launch_impulse(Vector3(0.0, 0.0, -1.0), 30.0, 8.0)
	assert(hm_air_imp.length() >= 24.0 and hm_air_imp.y < -4.0, "Aerial hammer must smash diagonally downward")

	var blast_imp: Vector3 = char_s.build_ki_blast_launch_impulse(Vector3(1.0, 0.0, 0.0), 1.9)
	assert(blast_imp.length() > 8.0 and blast_imp.y > 1.0, "Dominant charged Ki Blast must build a real launch impulse")

	var goku_res: Resource = load("res://resources/goku.tres") as Resource
	var player_mock: Node3D = char_s.new() as Node3D
	player_mock.name = "PlayerCharacterInstance"
	player_mock.set("is_player", true)
	player_mock.set("character_data", goku_res)
	root.add_child(player_mock)
	player_mock.set_physics_process(false)
	player_mock.global_position = Vector3(0.0, 0.0, 0.0)
	player_mock.set("current_np", 50000.0)
	player_mock.set("current_ki", 80.0)
	player_mock.set("is_in_zenkai_state", false)

	var vegeta_res: Resource = load("res://resources/vegeta.tres") as Resource
	var ai_mock: Node3D = char_s.new() as Node3D
	ai_mock.name = "EnemyCharacterInstance"
	ai_mock.set("is_player", false)
	ai_mock.set("character_data", vegeta_res)
	root.add_child(ai_mock)
	ai_mock.set_physics_process(false)

	ai_mock.set("secured_np_threshold_ratio", 0.0)
	ai_mock.set("is_blocking", true)
	ai_mock.set("is_guard_broken", false)
	ai_mock.set("current_ki", 80.0)
	ai_mock.set("current_np", 50000.0)
	ai_mock.call("take_hit", 800.0, Vector3.ZERO, true, false)
	var blocked_spd: float = (ai_mock.get("velocity") as Vector3).length()
	ai_mock.set("is_blocking", true)
	ai_mock.set("is_guard_broken", false)
	ai_mock.set("current_ki", 80.0)
	ai_mock.call("take_hit", 800.0, Vector3.ZERO, true, true)
	var open_spd: float = (ai_mock.get("velocity") as Vector3).length()
	assert(open_spd > blocked_spd + 4.0 and bool(ai_mock.get("is_blocking")) == false, "Unblockable hit must ignore AI cross-guard mitigation")

	ai_mock.global_position = Vector3(0.0, 8.0, 0.0)
	ai_mock.set("velocity", Vector3(22.0, 7.0, 0.0))
	ai_mock.set("is_knocked_back", true)
	ai_mock.set("is_ballistic_launch", true)
	ai_mock.set("is_in_bullet_time", true)
	ai_mock.call("_physics_process", 0.016)
	assert(bool(ai_mock.get("is_ballistic_launch")) and bool(ai_mock.get("is_knocked_back")), "Bullet-time must keep a launch that already connected")
	var frozen_x: float = ai_mock.global_position.x
	ai_mock.set("is_in_bullet_time", false)
	Engine.time_scale = 0.005
	ai_mock.call("_physics_process", 0.000055)
	Engine.time_scale = 1.0
	assert(ai_mock.global_position.x > frozen_x + 0.10, "Ballistic launch must move in real time while Follow-Up slows the clock")

	var fu_ai: Node3D = fu_s.new() as Node3D
	root.add_child(fu_ai)
	fu_ai.set("defender", ai_mock)
	ai_mock.set("vulnerability_state", 1)
	ai_mock.set("ballistic_elapsed", 0.10)
	ai_mock.set("air_brake_required_effort", 4.0)
	ai_mock.set("velocity", Vector3(18.0, 6.0, 0.0))
	ai_mock.set("is_knocked_back", true)
	ai_mock.set("is_ballistic_launch", true)
	fu_ai.call("_tick_ai_stabilization", 1.0)
	assert((ai_mock.get("velocity") as Vector3).length() > 8.0, "AI must not air-brake away a launch before it has flown")
	fu_ai.queue_free()

	# End-to-end: Ground Hammer launches AI visibly under Follow-Up time_scale and spawns FollowUpSequenceController
	player_mock.set("current_np", 12000.0)
	player_mock.set("current_ki", 80.0)
	player_mock.set("is_in_zenkai_state", false)
	player_mock.set("is_match_over", false)
	ai_mock.set("current_np", 12000.0)
	ai_mock.set("current_ki", 80.0)
	ai_mock.set("is_in_zenkai_state", false)
	ai_mock.set("is_match_over", false)
	ai_mock.global_position = Vector3(0.0, 0.0, -1.0)
	ai_mock.set("velocity", Vector3.ZERO)
	ai_mock.set("is_knocked_back", false)
	ai_mock.set("is_ballistic_launch", false)
	ai_mock.set("is_defenseless_crash", false)
	ai_mock.set("vulnerability_state", 0)
	ai_mock.set("is_in_bullet_time", false)
	player_mock.call("_execute_hammer_strike_finisher", ai_mock, 3.6, [], Vector3(0.0, -1.0, -2.0), true)
	var fu_hm: Variant = player_mock.get("active_followup_controller")
	assert(fu_hm != null and is_instance_valid(fu_hm), "Ground hammer must start FollowUpSequenceController")
	assert(bool(ai_mock.get("is_ballistic_launch")), "Ground hammer must set ballistic launch")
	var hm_start_pos: Vector3 = ai_mock.global_position
	Engine.time_scale = 0.005
	for _i in range(4):
		ai_mock.call("_physics_process", 0.0001)
	Engine.time_scale = 1.0
	assert(bool(ai_mock.get("is_ballistic_launch")), "Ground hammer must stay airborne across initial Follow-Up ticks")
	assert(ai_mock.global_position.distance_to(hm_start_pos) > 1.5, "Ground hammer must move AI visibly (>1.5m)")
	if fu_hm != null and is_instance_valid(fu_hm):
		fu_hm.queue_free()
	player_mock.set("active_followup_controller", null)

	# End-to-end: Charged V3 Back launches AI visibly and spawns FollowUpSequenceController
	ai_mock.global_position = Vector3(0.0, 0.0, -1.0)
	ai_mock.set("velocity", Vector3.ZERO)
	ai_mock.set("is_knocked_back", false)
	ai_mock.set("is_ballistic_launch", false)
	ai_mock.set("is_defenseless_crash", false)
	ai_mock.set("vulnerability_state", 0)
	ai_mock.set("is_in_bullet_time", false)
	player_mock.call("_execute_charged_v3_or_ki_break_finisher", ai_mock, "charged_v3_back", 3.5, Vector3(0.0, 0.2, -1.0))
	var fu_v3: Variant = player_mock.get("active_followup_controller")
	assert(fu_v3 != null and is_instance_valid(fu_v3), "Charged V3 must start FollowUpSequenceController")
	assert(bool(ai_mock.get("is_ballistic_launch")), "Charged V3 must set ballistic launch")
	var v3_start_pos: Vector3 = ai_mock.global_position
	Engine.time_scale = 0.005
	for _j in range(4):
		ai_mock.call("_physics_process", 0.0001)
	Engine.time_scale = 1.0
	assert(ai_mock.global_position.distance_to(v3_start_pos) > 1.5, "Charged V3 must move AI visibly (>1.5m)")
	if fu_v3 != null and is_instance_valid(fu_v3):
		fu_v3.queue_free()
	player_mock.set("active_followup_controller", null)

	print("AI_DEFENSE_LAUNCH_OK")
	quit(0)
	return true
