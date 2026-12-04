class_name CharacterInstance
extends Node3D

signal stats_changed(ki: float, np: float, is_zenkai: bool)
signal transformed(transformation: Resource)
signal transformation_unlocked(form_name: String)
signal power_unlocked(power_name: String)
signal game_finished(winner_name: String)
signal match_finished(winner: Node3D, loser: Node3D, tech_name: String)
signal zenkai_activated(source: String) # "brecha", "comeback"
signal furia_changed(active: bool)
signal dramatic_buffs_changed()
signal combat_hit_received(damage_np: float, was_blocked: bool, apply_kb: bool, hit_direction: Vector3)
signal wall_stick_triggered(duration_sec: float, impact_speed: float)

@export var character_data: Resource

# Estadísticas activas en runtime
var current_ki: float = 50.0
var current_np: float = 9000.0

var current_transformation: Resource = null
var current_transformation_index: int = -1
var _active_np_multiplier: float = 1.0
var _bp_popup_cooldown: float = 0.0
var _pending_bp_popup_accum: float = 0.0
var _bp_delta_popup_label: Label3D = null
var _bp_delta_popup_tween: Tween = null
var _passive_regen_cooldown: float = 0.0
var _passive_notify_accum: float = 0.0
var unlocked_powers: Array[String] = []
var unlocked_transformations: Array[String] = []

# Estado de Zenkai, Furia y Comebacks
var is_in_zenkai_state: bool = false
var is_comeback_zenkai: bool = false # Si es true, el Zenkai se activó por remontada y dura solo un ataque
var zenkai_source: String = "" # "dominance", "comeback" o ""
var is_in_furia: bool = false # Comeback: se activa si >30% atrás en BP (+100% Ki recarga, x2 BP)
var is_match_over: bool = false
var has_used_determination: bool = false
var active_dramatic_buffs: Dictionary = {}
var permanent_dramatic_bonuses: Dictionary = {}
var permanent_dramatic_entries: Array[Dictionary] = []
var _expired_buff_keys: Array[String] = []
var is_penalized: bool = false
var penalty_timer: float = 0.0
# Umbrales irreversibles de NP (Canon GDD: 25%, 50%, 75%, 100%)
var secured_np_threshold_ratio: float = 0.25

# --- Físicas 3D, Colisiones y Knockback ---
var velocity: Vector3 = Vector3.ZERO
var knockback_drag: float = 24.0 # Fricción alta para frenado realista de cuerpos (cero rebote excesivo)
var gravity: float = 9.8
var is_knocked_back: bool = false
var is_ballistic_launch: bool = false
var ballistic_air_damping: float = 1.18
var ballistic_gravity: float = 10.5
var ballistic_elapsed: float = 0.0
var air_juggle_suspend_timer: float = 0.0
var is_air_brake_active: bool = false
var air_brake_progress: float = 0.0
var air_brake_required_effort: float = 10.0
var air_brake_difficulty_label: String = "NORMAL"
var _last_hit_damage_np: float = 0.0
var _last_hit_attacker_bp: float = 10000.0
var _proximity_repulsion_cooldown: float = 0.0
var _tactical_separation_timer: float = 0.0
var arena_half_limit: float = 92.0 # Límite en las faldas del cañón de Akira Toriyama
const RING_HALF_SIZE: float = 16.0 # Límite del cuadrilátero de piedra de Cell (32x32m)
var wall_stick_timer: float = 0.0 # Efecto de quedar incrustado en la roca de la montaña (Toriyama canon)
var _wall_crash_immunity_timer: float = 0.0
var last_wall_crash_normal: Vector3 = Vector3.FORWARD

# --- Estado de Guardia y Bloqueo Defensivo ---
var is_blocking: bool = false
var is_guard_broken: bool = false
var guard_break_timer: float = 0.0

# --- Estado de Resistencia de Carga (Super Armor / Poise Canónico) ---
var is_charging_super: bool = false
var is_firing_beam: bool = false
var beam_tech_name: String = ""
var current_charge_poise: float = 500.0
var max_charge_poise: float = 500.0
var is_staggered: bool = false
var stagger_timer: float = 0.0

# --- Sistema Táctico Híbrido de Ki Blasts + Escalado BP ---
var blast_pressure_stacks: float = 0.0
var blast_pressure_required: float = 3.0
var blast_pressure_decay_timer: float = 0.0
var blast_opened_timer: float = 0.0
var blast_opened_bonus_hits: int = 0
var blast_opened_dash_speed_mult: float = 1.35
var smoke_obscured_timer: float = 0.0
var smoke_obscures_active: bool = false
var pending_ambush_bonus_hits: int = 0
var is_ambush_dash: bool = false
var last_blast_ratio: float = 1.0
var ground_crater_stun_timer: float = 0.0
var _pressure_ring_mesh: MeshInstance3D = null
var _pressure_ring_mat: StandardMaterial3D = null

# --- Estado de Resistencia de Carga (Super Armor / Poise Canónico) ---

# --- Sistema Táctico Híbrido de Ki Blasts + Escalado BP ---

# Referencias visuales internas
var body_mesh_instance: Node3D = null
var aura_particles: Node3D = null
var aura_mesh_ref: MeshInstance3D = null
var aura_outer_mesh_ref: MeshInstance3D = null
var aura_ground_ring_ref: MeshInstance3D = null
var aura_sparks_ref: CPUParticles3D = null
var aura_charge_spikes_ref: CPUParticles3D = null
var aura_lightning_ref: CPUParticles3D = null
var aura_light_ref: OmniLight3D = null
var _aura_active_flame_tex_key: String = ""
var _aura_active_bolt_tex_key: String = ""
const DEFAULT_AURA_OPACITY_MULT: float = 0.24
const DEFAULT_AURA_FLAME_ALPHA_MULT: float = 0.11
const DEFAULT_AURA_LIGHTNING_ALPHA_MULT: float = 0.43
const PLAYER_AURA_FP_CENTER_CLEAR: float = 1.00

var aura_opacity_mult: float = DEFAULT_AURA_OPACITY_MULT
var aura_flame_alpha_mult: float = DEFAULT_AURA_FLAME_ALPHA_MULT
var aura_lightning_alpha_mult: float = DEFAULT_AURA_LIGHTNING_ALPHA_MULT
var aura_fp_center_clear: float = 0.0

# Variables para seguimiento de jugador y prevención de clipping
var is_player: bool = false
var skeleton: Skeleton3D = null
const ProceduralCombatAnimatorClass = preload("res://scripts/ProceduralCombatAnimator.gd")
var procedural_animator: RefCounted = null
var char_voice_player: AudioStreamPlayer3D = null
var char_sfx_player: AudioStreamPlayer3D = null
var _hurt_voice_cooldown: float = 0.0
var head_bone_idx: int = -1
var hidden_head_bone_indices: Array[int] = []
var neck_bone_idx: int = -1
var torso_yaw: float = 0.0
const FP_TORSO_BACK_OFFSET: float = 0.20
const FP_LOOK_DOWN_EXTRA_BACK: float = 0.06
const FP_NECK_CLEARANCE_BELOW_EYE: float = 0.14
var _fp_neck_rest_height: float = 1.48

## Retorna el nodo espacial raíz responsable del posicionamiento en el mundo (XROrigin3D para el jugador, o self para la IA)
func get_spatial_root() -> Node3D:
	if is_player:
		var p = get_parent()
		if p is Node3D and p is XROrigin3D:
			return p
	return self

# Índices óseos para Cinemática Inversa (IK) de brazos en 1ra persona y NPCs
var left_arm_idx: int = -1
var left_forearm_idx: int = -1
var left_hand_idx: int = -1
var right_arm_idx: int = -1
var right_forearm_idx: int = -1
var right_hand_idx: int = -1

# Calibración automática de rig agnóstica de personaje (Goku/Vegeta) y cachés O(1)
var _rig_calibrated: bool = false
var _current_body_model_path: String = ""
var _mouth_pose_meshes: Array[Array] = [[], [], []]
var _active_mouth_level: int = -1
var _mouth_voice_timer: float = 0.0
var _skel_char_basis: Basis = Basis.IDENTITY
var _left_hand_align_basis: Basis = Basis.IDENTITY
var _right_hand_align_basis: Basis = Basis.IDENTITY
var _arm_reach_left_skel: float = 0.56
var _arm_reach_right_skel: float = 0.56
var _finger_curl_cache: Dictionary = {}
var cached_exclude_rids: Array[RID] = []
var cached_ai_controller: Node = null
var _cached_opponent: Node3D = null
var _cached_hybrid_ctrl: Node = null
var _cached_gesture_tree: Node = null

const ZenkaiAuraShader = preload("res://shaders/zenkai_aura.gdshader")
const ZenkaiAuraParticleShader = preload("res://shaders/zenkai_aura_particle.gdshader")
const MeleeTargetDomeClass = preload("res://scripts/MeleeTargetDome.gd")
const SuperBeamSequenceClass = preload("res://scripts/SuperBeamSequenceController.gd")
const FollowUpSequenceControllerClass = preload("res://scripts/FollowUpSequenceController.gd")

enum VulnerabilityState { NONE = 0, AIRBORNE_LAUNCHED = 1, STABILIZED = 2, CRASHED_STAMPED = 3 }

var is_charging_ki: bool = false
var aura_node: Node3D = null

# Estado y control de Bullet-Time (Dilatación temporal en combate cuerpo a cuerpo)
var is_in_bullet_time: bool = false
var active_target_dome: Node3D = null
var is_target_locked: bool = false # Requisito canónico de fijación visual para Melee Dash
var is_in_followup_bullet_time: bool = false
var followup_bullet_time_timer: float = 0.0
var active_followup_controller: Node3D = null
var opponent_airborne_target: Node3D = null
var combat_chain_depth: int = 0
var vulnerability_state: int = VulnerabilityState.NONE
var airborne_recovery_state: String = "NONE" # "NONE" | "UNRECOVERED" | "RECOVERED" | "DEFENSELESS_CRASH"
var is_defenseless_crash: bool = false
var defenseless_crash_timer: float = 0.0
var crashed_stamped_timer: float = 0.0
var crashed_stamped_duration: float = 0.0
var _last_launch_strike_factor: float = 1.0
var _crash_bonus_awarded_this_launch: bool = false
var pending_followup_bonus_hits: int = 0
var pending_followup_damage_mult: float = 1.0
var _followup_banner_node: Node3D = null

# Estado y control de Secuencia de Super Haz (Bullet-Time para técnicas supremas)
var is_in_beam_sequence: bool = false
var active_beam_sequence: Node3D = null
var is_in_beam_clash: bool = false
var melee_approach_progress: float = 0.0
var _power_cooldowns: Dictionary = {}
var global_super_recovery_timer: float = 0.0
const GLOBAL_SUPER_RECOVERY_SEC: float = 3.0
var super_meter: float = 0.0
var super_meter_waived: bool = false
var super_launch_ki_prepaid: bool = false
var comeback_zenkai_timer: float = 0.0
const COMEBACK_ZENKAI_DURATION_SEC: float = 15.0
var _limit_break_tiers_used: Array[int] = []
var _is_limit_break_running: bool = false
var _pending_limit_break_leader: Node3D = null
var _pending_zenkai_dramatic_source: String = ""
var _free_phase_settle_timer: float = 0.0

# Variables de vuelo hacia el contrincante
var is_flying_to_opponent: bool = false
var flight_speed: float = 34.0
var _dash_speed_mult: float = 1.0
var _dash_initial_dist: float = 1.0
var _flight_elapsed: float = 0.0
var _flight_best_dist: float = 9999.0
var _flight_stall_timer: float = 0.0
var _dash_vfx_ring: MeshInstance3D = null
var _skip_next_rock_clamp: bool = false
var _rock_hit_this_step: bool = false

# Instancias de manos para el jugador
var hand_left_instance: Node3D = null
var hand_right_instance: Node3D = null

# Sistema de Ragdoll físico autónomo (Godot PhysicalBoneSimulator3D)
var ragdoll_simulator: PhysicalBoneSimulator3D = null
var is_ragdoll_active: bool = false
var ragdoll_recovery_timer: float = 0.0
var _ko_fall_velocity: Vector3 = Vector3.ZERO
var _ko_fall_landed: bool = false
var _ko_fall_tween: Tween = null
var _revert_zenkai_grace_timer: float = 0.0

# Sistema de Ragdoll físico autónomo (Godot PhysicalBoneSimulator3D)


func _ready() -> void:
	if character_data:
		setup_character()

func setup_character() -> void:
	current_ki = character_data.base_ki / 2.0
	current_np = character_data.base_np
	current_transformation = null
	current_transformation_index = -1
	_active_np_multiplier = 1.0
	_bp_popup_cooldown = 0.0
	_pending_bp_popup_accum = 0.0
	is_in_zenkai_state = false
	is_comeback_zenkai = false
	zenkai_source = ""
	is_in_furia = false
	is_match_over = false
	is_penalized = false
	penalty_timer = 0.0
	is_charging_ki = false
	is_charging_super = false
	is_firing_beam = false
	is_blocking = false
	is_guard_broken = false
	guard_break_timer = 0.0
	is_staggered = false
	stagger_timer = 0.0
	velocity = Vector3.ZERO
	has_used_determination = false
	active_dramatic_buffs.clear()
	permanent_dramatic_bonuses.clear()
	permanent_dramatic_entries.clear()
	is_air_brake_active = false
	air_brake_progress = 0.0
	air_juggle_suspend_timer = 0.0
	knockback_drag = 24.0
	is_knocked_back = false
	is_ballistic_launch = false
	ballistic_air_damping = 1.18
	ballistic_gravity = 10.5
	ballistic_elapsed = 0.0
	air_juggle_suspend_timer = 0.0
	_limit_break_tiers_used.clear()
	_is_limit_break_running = false
	_revert_zenkai_grace_timer = 0.0
	_ko_fall_velocity = Vector3.ZERO
	_ko_fall_landed = false
	if _ko_fall_tween and is_instance_valid(_ko_fall_tween):
		_ko_fall_tween.kill()
	_ko_fall_tween = null
	_pending_limit_break_leader = null
	_pending_zenkai_dramatic_source = ""
	_free_phase_settle_timer = 0.0
	wall_stick_timer = 0.0
	_wall_crash_immunity_timer = 0.0
	is_flying_to_opponent = false
	_flight_elapsed = 0.0
	_flight_best_dist = 9999.0
	_flight_stall_timer = 0.0
	_last_hit_damage_np = 0.0
	_last_hit_attacker_bp = 10000.0
	secured_np_threshold_ratio = 0.25
	blast_pressure_stacks = 0.0
	blast_pressure_required = 3.0
	blast_pressure_decay_timer = 0.0
	blast_opened_timer = 0.0
	blast_opened_bonus_hits = 0
	blast_opened_dash_speed_mult = 1.35
	smoke_obscured_timer = 0.0
	smoke_obscures_active = false
	pending_ambush_bonus_hits = 0
	is_ambush_dash = false
	last_blast_ratio = 1.0
	ground_crater_stun_timer = 0.0
	vulnerability_state = VulnerabilityState.NONE
	airborne_recovery_state = "NONE"
	is_defenseless_crash = false
	defenseless_crash_timer = 0.0
	crashed_stamped_timer = 0.0
	crashed_stamped_duration = 0.0
	_last_launch_strike_factor = 1.0
	_crash_bonus_awarded_this_launch = false
	combat_chain_depth = 0
	is_in_followup_bullet_time = false
	followup_bullet_time_timer = 0.0
	opponent_airborne_target = null
	if active_followup_controller and is_instance_valid(active_followup_controller):
		active_followup_controller.queue_free()
	active_followup_controller = null
	if _pressure_ring_mesh and is_instance_valid(_pressure_ring_mesh):
		_pressure_ring_mesh.visible = false
	emit_signal("dramatic_buffs_changed")
	
	is_player = get_parent() is XROrigin3D
	
	aura_opacity_mult = DEFAULT_AURA_OPACITY_MULT
	aura_flame_alpha_mult = DEFAULT_AURA_FLAME_ALPHA_MULT
	aura_lightning_alpha_mult = DEFAULT_AURA_LIGHTNING_ALPHA_MULT

	if is_player:
		# Escalar el XROrigin3D (espacio de seguimiento) para alinear la altura física y el alcance de brazos
		var origin = get_parent()
		var s_factor = character_data.scale_factor if character_data.scale_factor > 0.01 else 1.0
		origin.scale = Vector3.ONE * s_factor
		scale = Vector3.ONE # La escala de la instancia del jugador debe ser 1.0 para evitar doble escalado
		aura_fp_center_clear = PLAYER_AURA_FP_CENTER_CLEAR
		print("[CharacterInstance] Jugador: Origen XR escalado a %.2f (Estatura canon: %.2fm)" % [s_factor, 1.75 * s_factor])
	else:
		scale = Vector3.ONE * character_data.scale_factor
		aura_fp_center_clear = 0.0
	
	# Desbloquear técnicas base
	is_match_over = false
	_hurt_voice_cooldown = 0.0
	_ensure_character_audio_players()
	if not is_player:
		play_character_action_audio("intro_taunt", true)
	unlocked_powers.clear()
	unlocked_transformations.clear()
	for power in character_data.powers:
		if power.unlock_requirement_transformation == "":
			unlocked_powers.append(power.power_name)
			
	# Instanciar el modelo del cuerpo en runtime (tanto para el rival como para el jugador en 1ra persona)
	if character_data.body_model_path != "":
		var scene = load(character_data.body_model_path)
		if scene:
			body_mesh_instance = scene.instantiate()
			body_mesh_instance.scale = Vector3.ONE * character_data.model_asset_scale
			add_child(body_mesh_instance)
			
			# Obtener esqueleto tanto para el jugador como para el oponente
			skeleton = _find_skeleton(body_mesh_instance)
			if skeleton:
				skeleton.name = "Skeleton3D" # Asegura resolución exacta de tracks para AnimationPlayer y Ragdoll
				neck_bone_idx = _find_bone_any(["Neck", "neck", "NECK"])
				left_arm_idx = _find_bone_any(["LeftArm", "SHOULDER_R"])
				left_forearm_idx = _find_bone_any(["LeftForeArm", "ELBOW_R"])
				left_hand_idx = _find_bone_any(["LeftHand", "WRIST_R"])
				right_arm_idx = _find_bone_any(["RightArm", "SHOULDER_L"])
				right_forearm_idx = _find_bone_any(["RightForeArm", "ELBOW_L"])
				right_hand_idx = _find_bone_any(["RightHand", "WRIST_L"])

				_calibrate_skeleton_rig()

				if is_player:
					_configure_first_person_head_hiding()

					var cam = get_parent().get_node_or_null("XRCamera3D") if get_parent() else null
					if cam:
						var cam_fwd_local: Vector3 = -cam.transform.basis.z
						var cam_fwd_xz: Vector3 = Vector3(cam_fwd_local.x, 0.0, cam_fwd_local.z)
						torso_yaw = atan2(-cam_fwd_xz.x, -cam_fwd_xz.z) if cam_fwd_xz.length_squared() > 0.0001 else cam.rotation.y
					else:
						torso_yaw = 0.0
							
					print("[CharacterInstance] Cuerpo 1ra persona configurado. Head: %d, Neck: %d, ArmIK: [L:%d, R:%d]" % [head_bone_idx, neck_bone_idx, left_arm_idx, right_arm_idx])
				else:
					# 1. Configurar animador procedural para dar vida orgánica al oponente en VR
					procedural_animator = ProceduralCombatAnimatorClass.new()
					procedural_animator.setup(skeleton, self)

					# 2. Generar PhysicalBoneSimulator3D para la simulación física de impactos (Ragdoll)
					ragdoll_simulator = RuntimeRagdollGenerator.generate_ragdoll(skeleton, {"total_mass": 75.0})
					if ragdoll_simulator:
						ragdoll_simulator.physical_bones_stop_simulation()

					# 3. Inicializar Inteligencia Artificial de Combate (CombatAIController)
					var ai_ctrl = get_node_or_null("CombatAIController")
					if not ai_ctrl:
						var ai_script = load("res://scripts/CombatAIController.gd")
						if ai_script:
							ai_ctrl = Node.new()
							ai_ctrl.name = "CombatAIController"
							ai_ctrl.set_script(ai_script)
							add_child(ai_ctrl)
					cached_ai_controller = ai_ctrl
					if cached_ai_controller and is_instance_valid(cached_ai_controller):
						cached_ai_controller.set("enabled", true)
			_disable_frustum_culling_in_children(body_mesh_instance)
			_current_body_model_path = character_data.body_model_path
			_apply_model_variant_visibility(_current_body_model_path)
			
	# Instanciar el modelo de las manos en runtime (solo si ES el jugador, para ver nuestras manos en primera persona)
	if is_player and character_data.hands_model_path != "":
		_setup_player_hands.call_deferred()

	# Configurar colisiones físicas y hitbox para ambos personajes
	_setup_character_physics()

	_notify_stats()


func _swap_body_mesh_for_path(model_path: String) -> void:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return
	if model_path == _current_body_model_path and body_mesh_instance and is_instance_valid(body_mesh_instance):
		_apply_model_variant_visibility(model_path)
		return
	var scene: PackedScene = load(model_path) as PackedScene
	if not scene:
		return

	if body_mesh_instance and is_instance_valid(body_mesh_instance):
		remove_child(body_mesh_instance)
		body_mesh_instance.queue_free()
		body_mesh_instance = null

	skeleton = null
	procedural_animator = null
	ragdoll_simulator = null
	_rig_calibrated = false

	body_mesh_instance = scene.instantiate()
	var asset_scale: float = character_data.model_asset_scale if character_data else 1.0
	body_mesh_instance.scale = Vector3.ONE * asset_scale
	add_child(body_mesh_instance)

	skeleton = _find_skeleton(body_mesh_instance)
	if skeleton:
		skeleton.name = "Skeleton3D"
		neck_bone_idx = _find_bone_any(["Neck", "neck", "NECK"])
		left_arm_idx = _find_bone_any(["LeftArm", "SHOULDER_R"])
		left_forearm_idx = _find_bone_any(["LeftForeArm", "ELBOW_R"])
		left_hand_idx = _find_bone_any(["LeftHand", "WRIST_R"])
		right_arm_idx = _find_bone_any(["RightArm", "SHOULDER_L"])
		right_forearm_idx = _find_bone_any(["RightForeArm", "ELBOW_L"])
		right_hand_idx = _find_bone_any(["RightHand", "WRIST_L"])

		_calibrate_skeleton_rig()

		if is_player:
			_configure_first_person_head_hiding()
		else:
			procedural_animator = ProceduralCombatAnimatorClass.new()
			procedural_animator.setup(skeleton, self)
			ragdoll_simulator = RuntimeRagdollGenerator.generate_ragdoll(skeleton, {"total_mass": 75.0})
			if ragdoll_simulator:
				ragdoll_simulator.physical_bones_stop_simulation()

	_disable_frustum_culling_in_children(body_mesh_instance)
	_current_body_model_path = model_path
	_apply_model_variant_visibility(model_path)


func _configure_first_person_head_hiding() -> void:
	head_bone_idx = -1
	hidden_head_bone_indices.clear()
	_fp_neck_rest_height = 1.48
	if not skeleton:
		return

	head_bone_idx = _find_bone_any(["Head", "head", "HEAD"])
	if head_bone_idx == -1:
		for i: int in range(skeleton.get_bone_count()):
			if "head" in skeleton.get_bone_name(i).to_lower():
				head_bone_idx = i
				break

	for i: int in range(skeleton.get_bone_count()):
		var b_name: String = skeleton.get_bone_name(i).to_lower()
		var is_head_descendant: bool = false
		var p_idx: int = skeleton.get_bone_parent(i)
		while p_idx != -1:
			if p_idx == head_bone_idx:
				is_head_descendant = true
				break
			p_idx = skeleton.get_bone_parent(p_idx)
		if i == head_bone_idx or is_head_descendant or "hair" in b_name or "eye" in b_name or "face" in b_name or "jaw" in b_name or "brow" in b_name or "mouth" in b_name:
			hidden_head_bone_indices.append(i)
			skeleton.set_bone_pose_scale(i, Vector3.ZERO)

	# Altura real del cuello en espacio del modelo para anclar bajo los ojos aunque el jugador se agache
	var ref_idx: int = neck_bone_idx if neck_bone_idx != -1 else head_bone_idx
	if ref_idx != -1 and body_mesh_instance and is_instance_valid(body_mesh_instance):
		var rel_xf := Transform3D.IDENTITY
		var cur: Node = skeleton
		while cur and cur != body_mesh_instance:
			if cur is Node3D:
				rel_xf = (cur as Node3D).transform * rel_xf
			cur = cur.get_parent()
		var rest_pos: Vector3 = rel_xf * skeleton.get_bone_global_rest(ref_idx).origin
		var neck_h: float = rest_pos.y * body_mesh_instance.scale.y
		if neck_bone_idx == -1:
			neck_h -= 0.08
		if neck_h > 0.5:
			_fp_neck_rest_height = clampf(neck_h, 1.15, 1.75)

	if body_mesh_instance and is_instance_valid(body_mesh_instance):
		_hide_first_person_head_meshes(body_mesh_instance)


func _hide_first_person_head_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nl: String = mi.name.to_lower()
		if ("face" in nl) or ("hair" in nl) or ("eye" in nl) or ("eyebrow" in nl) or ("eyeline" in nl) or ("mouth" in nl) or ("tooth" in nl) or ("ear" in nl):
			mi.visible = false
	for child: Node in node.get_children():
		_hide_first_person_head_meshes(child)


func _apply_model_variant_visibility(model_path: String) -> void:
	_mouth_pose_meshes[0].clear()
	_mouth_pose_meshes[1].clear()
	_mouth_pose_meshes[2].clear()
	_active_mouth_level = -1
	if not body_mesh_instance or not is_instance_valid(body_mesh_instance):
		return
	var model_file: String = model_path.get_file().to_lower()
	if "goku" in model_file or "vegeta" in model_file:
		var is_transformed: bool = current_transformation != null
		_apply_zenkai_visibility_recursive(body_mesh_instance, model_file, is_transformed)
		set_mouth_expression(0)
	if is_player:
		_hide_first_person_head_meshes(body_mesh_instance)


func _apply_zenkai_visibility_recursive(node: Node, model_file: String, is_transformed: bool) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var n_lower: String = mi.name.to_lower()
		var should_hide: bool = (
			("glasses" in n_lower)
			or ("potara" in n_lower)
			or ("senz" in n_lower)
			or ("nyoibo" in n_lower)
			or ("scouter" in n_lower)
			or ("ginyu_panel" in n_lower)
			or n_lower.begins_with("sc_0")
			or ("acs_item_" in n_lower)
			or ("item_nm_" in n_lower)
			or ("item_ss_" in n_lower)
			or n_lower.begins_with("db:")
			or n_lower.begins_with("necklace:")
		)
		var form_hidden: bool = false
		if not should_hide:
			if model_file == "21_goku1_body.glb":
				var is_base_part: bool = ("nm_" in n_lower)
				var is_ssj_part: bool = ("ss_" in n_lower) or (("ct2_goku" in n_lower) and not is_base_part)
				if is_transformed and is_base_part:
					form_hidden = true
				elif (not is_transformed) and is_ssj_part:
					form_hidden = true
			elif model_file == "42_goku_3_body.glb":
				if n_lower.begins_with("b_"):
					form_hidden = true
			elif model_file == "23_vegeta2_body.glb":
				var is_base_part_v2: bool = ("nm_" in n_lower)
				var is_ssj_part_v2: bool = ("ss_" in n_lower)
				if is_transformed and is_base_part_v2:
					form_hidden = true
				elif (not is_transformed) and is_ssj_part_v2:
					form_hidden = true
			elif model_file == "46_vegeta_6_body.glb":
				var is_shared_mouth: bool = ("g_mouth" in n_lower)
				var is_base_part_v6: bool = ("nm_" in n_lower) and not is_shared_mouth
				var is_ssj_part_v6: bool = ("ss_" in n_lower)
				if is_transformed and is_base_part_v6:
					form_hidden = true
				elif (not is_transformed) and is_ssj_part_v6:
					form_hidden = true

		if not should_hide and not form_hidden:
			if "g_mouth" in n_lower:
				_mouth_pose_meshes[0].append(mi)
			elif ("h_mouth" in n_lower) or ("h_tooth" in n_lower) or n_lower.begins_with("tooth1"):
				_mouth_pose_meshes[1].append(mi)
				should_hide = true
			elif ("i_mouth" in n_lower) or ("i_tooth" in n_lower) or n_lower.begins_with("tooth2"):
				_mouth_pose_meshes[2].append(mi)
				should_hide = true

		mi.visible = not (should_hide or form_hidden)

	for child: Node in node.get_children():
		_apply_zenkai_visibility_recursive(child, model_file, is_transformed)


func set_mouth_expression(level: int) -> void:
	var clamped: int = clampi(level, 0, 2)
	if clamped == _active_mouth_level:
		return
	# Si el nivel pedido no tiene mallas en este modelo, caer a nivel 0
	if _mouth_pose_meshes[clamped].is_empty():
		clamped = 0
		if clamped == _active_mouth_level:
			return
	_active_mouth_level = clamped
	for lvl: int in range(3):
		var show_lvl: bool = (lvl == clamped)
		var arr: Array = _mouth_pose_meshes[lvl]
		for mi_v: Variant in arr:
			var mi: MeshInstance3D = mi_v as MeshInstance3D
			if mi and is_instance_valid(mi):
				mi.visible = show_lvl


func _update_mouth_expression(delta: float) -> void:
	if _mouth_voice_timer > 0.0:
		_mouth_voice_timer = maxf(0.0, _mouth_voice_timer - delta)
	if _mouth_pose_meshes[0].is_empty() and _mouth_pose_meshes[1].is_empty() and _mouth_pose_meshes[2].is_empty():
		return
	var target_level: int = 0
	if procedural_animator and (procedural_animator.transform_roar_timer > 0.0 or procedural_animator.super_fire_hold_timer > 0.0 or procedural_animator.hit_flinch_timer > 0.1):
		target_level = 2
	elif _mouth_voice_timer > 0.0 or is_charging_ki or is_charging_super:
		target_level = 1
	set_mouth_expression(target_level)


func _find_bone_any(candidates: Array) -> int:
	if not skeleton:
		return -1
	for cand in candidates:
		var cand_str: String = String(cand)
		var idx: int = skeleton.find_bone(cand_str)
		if idx != -1:
			return idx
		idx = skeleton.find_bone(cand_str.to_lower())
		if idx != -1:
			return idx
	return -1


func swap_character_data(new_data: CharacterData) -> void:
	if not new_data:
		return
	current_transformation = null
	current_transformation_index = -1
	_active_np_multiplier = 1.0
	_bp_popup_cooldown = 0.0
	_pending_bp_popup_accum = 0.0
	secured_np_threshold_ratio = 0.25
	is_in_zenkai_state = false
	is_comeback_zenkai = false
	zenkai_source = ""
	is_in_furia = false
	is_match_over = false
	has_used_determination = false
	active_dramatic_buffs.clear()
	permanent_dramatic_bonuses.clear()
	permanent_dramatic_entries.clear()
	is_air_brake_active = false
	air_brake_progress = 0.0
	air_juggle_suspend_timer = 0.0
	knockback_drag = 24.0
	wall_stick_timer = 0.0
	_wall_crash_immunity_timer = 0.0
	is_flying_to_opponent = false
	_flight_elapsed = 0.0
	_flight_best_dist = 9999.0
	_flight_stall_timer = 0.0
	_last_hit_damage_np = 0.0
	_last_hit_attacker_bp = 10000.0
	blast_pressure_stacks = 0.0
	blast_pressure_required = 3.0
	blast_pressure_decay_timer = 0.0
	blast_opened_timer = 0.0
	blast_opened_bonus_hits = 0
	blast_opened_dash_speed_mult = 1.35
	smoke_obscured_timer = 0.0
	smoke_obscures_active = false
	pending_ambush_bonus_hits = 0
	is_ambush_dash = false
	last_blast_ratio = 1.0
	ground_crater_stun_timer = 0.0
	vulnerability_state = VulnerabilityState.NONE
	airborne_recovery_state = "NONE"
	is_defenseless_crash = false
	defenseless_crash_timer = 0.0
	crashed_stamped_timer = 0.0
	crashed_stamped_duration = 0.0
	_last_launch_strike_factor = 1.0
	_crash_bonus_awarded_this_launch = false
	combat_chain_depth = 0
	is_in_followup_bullet_time = false
	followup_bullet_time_timer = 0.0
	opponent_airborne_target = null
	if active_followup_controller and is_instance_valid(active_followup_controller):
		active_followup_controller.queue_free()
	active_followup_controller = null
	if _pressure_ring_mesh and is_instance_valid(_pressure_ring_mesh):
		_pressure_ring_mesh.visible = false
	emit_signal("dramatic_buffs_changed")
	if is_player:
		MeleeTargetDomeClass.reset_match_static_state()
		var dd_swap: DramaticDirector = DramaticDirector.get_active(get_tree())
		if dd_swap:
			dd_swap.reset_for_new_match()
	if _dash_vfx_ring and is_instance_valid(_dash_vfx_ring):
		_dash_vfx_ring.queue_free()
		_dash_vfx_ring = null
	if _followup_banner_node and is_instance_valid(_followup_banner_node):
		_followup_banner_node.queue_free()
		_followup_banner_node = null
	is_charging_ki = false
	is_charging_super = false
	is_firing_beam = false
	is_blocking = false
	is_guard_broken = false
	is_staggered = false
	is_ragdoll_active = false
	ragdoll_recovery_timer = 0.0
	_revert_zenkai_grace_timer = 0.0
	_ko_fall_velocity = Vector3.ZERO
	_ko_fall_landed = false
	if _ko_fall_tween and is_instance_valid(_ko_fall_tween):
		_ko_fall_tween.kill()
	_ko_fall_tween = null
	velocity = Vector3.ZERO

	if aura_node and is_instance_valid(aura_node):
		aura_node.visible = false
	if aura_particles and is_instance_valid(aura_particles):
		aura_particles.queue_free()
		aura_particles = null
	if body_mesh_instance and is_instance_valid(body_mesh_instance):
		remove_child(body_mesh_instance)
		body_mesh_instance.queue_free()
		body_mesh_instance = null

	skeleton = null
	procedural_animator = null
	ragdoll_simulator = null
	_rig_calibrated = false
	_finger_curl_cache.clear()
	cached_exclude_rids.clear()

	character_data = new_data
	setup_character()
	if not is_player and cached_ai_controller and is_instance_valid(cached_ai_controller):
		cached_ai_controller.set("enabled", true)
		if cached_ai_controller.has_method("reset_ai_for_character"):
			cached_ai_controller.reset_ai_for_character()


func _exit_tree() -> void:
	if _bp_delta_popup_tween and is_instance_valid(_bp_delta_popup_tween):
		_bp_delta_popup_tween.kill()
		_bp_delta_popup_tween = null
	if _bp_delta_popup_label and is_instance_valid(_bp_delta_popup_label):
		_bp_delta_popup_label.queue_free()
		_bp_delta_popup_label = null
	if _ko_fall_tween and is_instance_valid(_ko_fall_tween):
		_ko_fall_tween.kill()
		_ko_fall_tween = null
	if _dash_vfx_ring and is_instance_valid(_dash_vfx_ring):
		_dash_vfx_ring.queue_free()
		_dash_vfx_ring = null
	if _followup_banner_node and is_instance_valid(_followup_banner_node):
		_followup_banner_node.queue_free()
		_followup_banner_node = null
	if _pressure_ring_mesh and is_instance_valid(_pressure_ring_mesh):
		_pressure_ring_mesh.queue_free()
		_pressure_ring_mesh = null


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	# Asegurar bloqueo rígido permanente del Transform del jugador al XROrigin3D (Cero desfase 1ra persona)
	if is_player:
		transform = Transform3D.IDENTITY

	# Control de simulación, caída procedural al suelo y recuperación Ragdoll
	if is_ragdoll_active:
		if not is_player and (not ragdoll_simulator or not is_instance_valid(ragdoll_simulator)) and not _ko_fall_landed:
			_ko_fall_velocity.y -= 18.0 * delta
			_ko_fall_velocity.x = move_toward(_ko_fall_velocity.x, 0.0, 5.5 * delta)
			_ko_fall_velocity.z = move_toward(_ko_fall_velocity.z, 0.0, 5.5 * delta)
			var next_pos: Vector3 = global_position + _ko_fall_velocity * delta
			next_pos.x = clampf(next_pos.x, -76.0, 76.0)
			next_pos.z = clampf(next_pos.z, -76.0, 76.0)
			var ground_h: float = get_ground_elevation(next_pos)
			if next_pos.y <= ground_h:
				next_pos.y = ground_h
				global_position = next_pos
				_ko_fall_velocity = Vector3.ZERO
				_ko_fall_landed = true
				_spawn_ground_crash_vfx(Vector3(next_pos.x, ground_h + 0.05, next_pos.z), ground_h > 0.2)
				if _ko_fall_tween and is_instance_valid(_ko_fall_tween):
					_ko_fall_tween.kill()
				if body_mesh_instance and is_instance_valid(body_mesh_instance):
					_ko_fall_tween = create_tween().set_parallel(true)
					_ko_fall_tween.set_ignore_time_scale(true)
					_ko_fall_tween.tween_property(body_mesh_instance, "rotation:x", deg_to_rad(-86.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					_ko_fall_tween.tween_property(body_mesh_instance, "position:y", 0.14, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				global_position = next_pos
		if not is_match_over and ragdoll_recovery_timer > 0.0:
			ragdoll_recovery_timer -= delta
			if ragdoll_recovery_timer <= 0.0:
				stop_ragdoll()
		return

	if is_match_over:
		velocity = velocity.lerp(Vector3.ZERO, clampf(delta * 4.0, 0.0, 1.0))
		return

	if DramaticDirector.is_dramatic_pause_active:
		return

	_tick_dramatic_buffs(delta)
	_tick_deferred_sequence_events(delta)

	# 0. Temporizador de Follow-Up Bullet-Time en el aire (gestionado por FollowUpSequenceController si está activo)
	if is_in_followup_bullet_time:
		if active_followup_controller == null or not is_instance_valid(active_followup_controller):
			var real_dt_fu: float = delta / maxf(Engine.time_scale, 0.01)
			followup_bullet_time_timer -= real_dt_fu
			if followup_bullet_time_timer <= 0.0:
				_end_followup_bullet_time(true)

	# 0b. Temporizador de estado indefenso tras choque físico (roca, cañón, muralla o suelo)
	var pause_crash_decay: bool = false
	var opp_crash_chk: Node3D = _get_opponent()
	if opp_crash_chk and is_instance_valid(opp_crash_chk):
		var opp_fu: Variant = opp_crash_chk.get("active_followup_controller")
		if opp_fu != null and is_instance_valid(opp_fu):
			var fu_s: int = int(opp_fu.get("state"))
			if fu_s == 1 or fu_s == 2 or fu_s == 3 or fu_s == 6:
				pause_crash_decay = true
	if not pause_crash_decay and (crashed_stamped_timer > 0.0 or defenseless_crash_timer > 0.0):
		crashed_stamped_timer = maxf(crashed_stamped_timer - delta, 0.0)
		defenseless_crash_timer = maxf(defenseless_crash_timer - delta, 0.0)
		if crashed_stamped_timer <= 0.0 and defenseless_crash_timer <= 0.0:
			is_defenseless_crash = false
			if vulnerability_state == VulnerabilityState.CRASHED_STAMPED:
				vulnerability_state = VulnerabilityState.NONE
			if airborne_recovery_state == "DEFENSELESS_CRASH":
				airborne_recovery_state = "RECOVERED"

	# 1. Movimiento de vuelo rápido hacia el oponente (Melee Dash con seguimiento 3D completo)
	if is_flying_to_opponent:
		var opponent = _get_opponent()
		if opponent and is_instance_valid(opponent):
			var cam = get_parent().get_node_or_null("XRCamera3D") if (is_player and get_parent()) else null
			var my_pos = cam.global_position if cam else (get_parent().global_position if is_player else global_position)
			var opponent_pos = opponent.global_position + Vector3(0.0, 0.9, 0.0) # Apuntar al torso del rival
			var diff = opponent_pos - my_pos
			var dist = diff.length()
			var target_dist = 0.65 # Distancia canónica exacta para golpear en VR

			if dist > target_dist:
				# Punto 5: Choque Dash vs Dash en pleno vuelo (gana ofensiva el de mayor BP)
				if bool(opponent.get("is_flying_to_opponent")) and dist <= target_dist + 0.45:
					_stop_flight()
					if opponent.has_method("_stop_flight"):
						opponent._stop_flight()
					var mid_clash: Vector3 = (my_pos + opponent_pos) * 0.5
					_spawn_melee_shockwave(mid_clash)
					KiSmokeFX.spawn_smoke(get_tree(), mid_clash, 1.1)
					var opp_np: float = float(opponent.get("current_np")) if opponent.get("current_np") != null else 10000.0
					if current_np >= opp_np:
						_start_melee_bullet_time(opponent)
					elif opponent.has_method("_start_melee_bullet_time"):
						opponent._start_melee_bullet_time(self)
					return

				var dir = diff.normalized() if dist > 0.01 else Vector3.FORWARD
				var dash_t: float = clampf(dist / maxf(_dash_initial_dist, 1.0), 0.0, 1.0)
				var ease_mult: float = lerpf(0.90, 1.38, dash_t)
				var move_amount = min(flight_speed * _dash_speed_mult * ease_mult * delta, dist - target_dist)
				var mover_node: Node3D = (get_parent() as Node3D) if (is_player and get_parent() is Node3D) else self
				var step_vec: Vector3 = _resolve_solid_arena_step(mover_node, dir * move_amount, true)
				mover_node.global_position += step_vec
				_clamp_to_arena(mover_node, true)

				_flight_elapsed += delta
				if dist < _flight_best_dist - 0.15:
					_flight_best_dist = dist
					_flight_stall_timer = 0.0
				else:
					_flight_stall_timer += delta

				if dist - move_amount <= target_dist + 0.05:
					_stop_flight()
					_start_melee_bullet_time(opponent)
				elif _flight_elapsed >= 3.2 or _flight_stall_timer >= 0.85:
					_stop_flight()
					if dist <= 4.5:
						_start_melee_bullet_time(opponent)
			else:
				_stop_flight()
				_start_melee_bullet_time(opponent)
		else:
			_stop_flight()

	# 2. Físicas de Velocidad y Knockback
	if air_juggle_suspend_timer > 0.0:
		air_juggle_suspend_timer = maxf(air_juggle_suspend_timer - delta, 0.0)
	if wall_stick_timer > 0.0:
		wall_stick_timer -= delta
		velocity = Vector3.ZERO
		if wall_stick_timer <= 0.35 and not is_player and not is_ragdoll_active and ragdoll_simulator != null:
			wall_stick_timer = 0.0
			start_ragdoll(last_wall_crash_normal * 2.5 + Vector3.DOWN * 4.5)
			ragdoll_recovery_timer = 1.65
	elif velocity.length_squared() > 0.001 and not is_in_bullet_time:
		var pre_clamp_vy: float = velocity.y
		# Follow-Up baja Engine.time_scale a 0.005–0.12. Lanzamiento y empuje fuerte integran en tiempo real.
		var hard_launch: bool = is_ballistic_launch or (is_knocked_back and velocity.length_squared() > 64.0)
		var motion_dt: float = delta
		if hard_launch and Engine.time_scale < 0.85:
			motion_dt = clampf(delta / maxf(Engine.time_scale, 0.005), 0.001, 0.08)
		var move_step: Vector3 = velocity * (motion_dt if hard_launch else delta)
		var kb_mover: Node3D = (get_parent() as Node3D) if (is_player and get_parent() is Node3D) else self
		var safe_step: Vector3 = _resolve_solid_arena_step(kb_mover, move_step, false)
		kb_mover.global_position += safe_step
		_clamp_to_arena(kb_mover)

		var current_pos = (get_parent().global_position if is_player else global_position)
		var ground_h = get_ground_elevation(current_pos)

		if air_juggle_suspend_timer > 0.0 and not is_ragdoll_active:
			is_ballistic_launch = false
			ballistic_elapsed = 0.0
			velocity.x = move_toward(velocity.x, 0.0, knockback_drag * delta)
			velocity.z = move_toward(velocity.z, 0.0, knockback_drag * delta)
			velocity.y = move_toward(maxf(velocity.y, 0.0), 0.0, 4.5 * delta)
		elif is_ballistic_launch and not is_ragdoll_active:
			ballistic_elapsed += motion_dt
			if current_pos.y <= ground_h + 0.005 and ballistic_elapsed >= 0.24 and pre_clamp_vy <= 0.0:
				is_ballistic_launch = false
				ballistic_elapsed = 0.0
				if pre_clamp_vy <= -13.5 and is_knocked_back:
					_on_ground_crash_impact(absf(pre_clamp_vy), current_pos, ground_h)
					velocity = Vector3.ZERO
					is_knocked_back = false
				else:
					if pre_clamp_vy <= -2.5:
						_spawn_ground_crash_vfx(Vector3(current_pos.x, ground_h + 0.05, current_pos.z), false)
					velocity.x *= 0.65
					velocity.z *= 0.65
					velocity.y = 0.0
					knockback_drag = 9.0
			else:
				velocity = step_ballistic_launch_velocity(velocity, motion_dt, ballistic_air_damping, ballistic_gravity)
		else:
			# Resistencia aerodinámica / fricción estándar
			velocity.x = move_toward(velocity.x, 0.0, knockback_drag * delta)
			velocity.z = move_toward(velocity.z, 0.0, knockback_drag * delta)

			# En Dragon Ball los peleadores levitan en el aire (Bukujutsu).
			# La gravedad SOLO se aplica si el personaje fue arrojado expresamente hacia el suelo (Remate/Martillazo, velocity.y < -4.0)
			# o si se encuentra en ragdoll / inconsciente. Un Ki blast o golpe normal NUNCA hace caer al suelo.
			if pre_clamp_vy < -4.0 or is_ragdoll_active:
				if current_pos.y > ground_h + 0.005:
					velocity.y -= gravity * delta
				else:
					# Si caía a gran velocidad hacia el suelo (impacto sísmico / crash damage)
					if pre_clamp_vy < -7.0 and is_knocked_back:
						_on_ground_crash_impact(absf(pre_clamp_vy), current_pos, ground_h)
					velocity.y = 0.0
					is_knocked_back = false
			else:
				# Si el golpe no era un remate hacia abajo, disipamos la velocidad vertical suavemente sin caer al suelo
				velocity.y = move_toward(velocity.y, 0.0, knockback_drag * delta)
				if current_pos.y <= ground_h + 0.005:
					velocity.y = 0.0
					is_knocked_back = false
		if is_knocked_back and not is_ballistic_launch and velocity.length_squared() < 1.2:
			is_knocked_back = false
	elif is_in_bullet_time and (is_knocked_back or is_ballistic_launch):
		# La cúpula pausa el desplazamiento, pero no borra un lanzamiento ya aplicado.
		pass
	elif is_knocked_back:
		is_knocked_back = false
		is_ballistic_launch = false
		ballistic_elapsed = 0.0

	if not is_knocked_back:
		knockback_drag = 24.0
		is_ballistic_launch = false
		ballistic_elapsed = 0.0
	if is_air_brake_active and (not is_knocked_back or is_ragdoll_active or wall_stick_timer > 0.0 or velocity.length_squared() < 9.0):
		is_air_brake_active = false
		air_brake_progress = 0.0
		knockback_drag = 24.0
		is_ballistic_launch = false
		ballistic_elapsed = 0.0

	# 3. Colisión mutua de cuerpos anti-clipping (No atravesar al rival) y rebote de Ki por cercanía
	if _proximity_repulsion_cooldown > 0.0:
		_proximity_repulsion_cooldown -= delta
	if _tactical_separation_timer > 0.0:
		_tactical_separation_timer = maxf(_tactical_separation_timer - delta, 0.0)
	_process_mutual_body_collision()

	# 4. Temporizador de rotura de guardia
	if is_guard_broken:
		guard_break_timer -= delta
		if guard_break_timer <= 0.0:
			is_guard_broken = false
			print("[Combat] %s recuperó la estabilidad de guardia." % (character_data.character_name if character_data else name))

	# 5. Temporizador de aturdimiento (Stagger por concentración rota)
	if is_staggered:
		stagger_timer -= delta
		if stagger_timer <= 0.0:
			is_staggered = false

	# 6. Decaimiento de Saturación de Ki Blasts, Ventana de Apertura y Cortina de Humo
	if blast_pressure_stacks > 0.0 and blast_pressure_decay_timer > 0.0:
		blast_pressure_decay_timer -= delta
		if blast_pressure_decay_timer <= 0.0:
			blast_pressure_decay_timer = 0.0
			blast_pressure_stacks = 0.0
			_update_pressure_ring_visual()
	if blast_opened_timer > 0.0:
		blast_opened_timer = maxf(blast_opened_timer - delta, 0.0)
		if blast_opened_timer <= 0.0:
			blast_opened_bonus_hits = 0
			_update_pressure_ring_visual()
	if smoke_obscured_timer > 0.0:
		smoke_obscured_timer = maxf(smoke_obscured_timer - delta, 0.0)
		if smoke_obscured_timer <= 0.0:
			smoke_obscures_active = false
	if ground_crater_stun_timer > 0.0:
		ground_crater_stun_timer = maxf(ground_crater_stun_timer - delta, 0.0)
	if _pressure_ring_mesh and is_instance_valid(_pressure_ring_mesh) and _pressure_ring_mesh.visible:
		_pressure_ring_mesh.rotate_z(delta * 2.8)


func _process(delta: float) -> void:
	# Asegurar bloqueo rígido permanente del Transform del jugador al XROrigin3D
	if is_player:
		transform = Transform3D.IDENTITY

	if _bp_popup_cooldown > 0.0:
		_bp_popup_cooldown -= delta
	if _hurt_voice_cooldown > 0.0:
		_hurt_voice_cooldown -= delta

	if _bp_popup_cooldown > 0.0:
		_bp_popup_cooldown -= delta
	if _hurt_voice_cooldown > 0.0:
		_hurt_voice_cooldown -= delta
	if _hurt_voice_cooldown > 0.0:
		_hurt_voice_cooldown -= delta

	# Manejar temporizador de penalización por fallo de remate
	if is_penalized:
		penalty_timer -= delta
		if penalty_timer <= 0.0:
			is_penalized = false
			print("[CharacterInstance] %s: Penalización finalizada." % character_data.character_name)

	# Consumo de Ki por segundo si está transformado (no revertir a mitad de un Super / Beam / estado Zenkai)
	var busy_with_super_or_zenkai: bool = is_charging_super or is_firing_beam or is_in_beam_sequence or is_in_zenkai_state
	if current_transformation:
		var drain = current_transformation.ki_drain_per_sec * get_dramatic_modifier("transform_drain_mult", 1.0) * delta
		if current_ki > drain:
			current_ki -= drain
			_notify_stats()
		else:
			current_ki = 0.0
			if not busy_with_super_or_zenkai:
				revert_to_base()
				is_staggered = true
				stagger_timer = maxf(stagger_timer, 1.2)
				_log_combat_event("💨 ¡Sin Ki! Destransformación por agotamiento (1.2s fatiga)", "warning")

	# Reversión canónica a estado base si el Ki se agota por cualquier causa (Punto 13)
	if current_transformation and current_ki <= 0.0 and not busy_with_super_or_zenkai:
		revert_to_base()
		is_staggered = true
		stagger_timer = maxf(stagger_timer, 1.2)
		_log_combat_event("💨 ¡Sin Ki! Destransformación por agotamiento (1.2s fatiga)", "warning")

	# Alinear el aura con la cámara para el jugador en primera persona
	if is_player and aura_node and is_instance_valid(aura_node):
		var camera = get_parent().get_node_or_null("XRCamera3D")
		if camera:
			var cam_w = camera.global_position
			var p_orig: Node3D = get_parent() as Node3D
			var floor_y = p_orig.global_position.y if p_orig else global_position.y
			aura_node.global_position = Vector3(cam_w.x, floor_y, cam_w.z)

	# Alinear el cuerpo con la cámara y mover cuello según la dirección de mirada con deadzone
	if is_player and is_instance_valid(body_mesh_instance):
		var camera = get_parent().get_node_or_null("XRCamera3D")
		if camera:
			# 1. Torso Deadzone: El torso no gira bruscamente; solo cuando la cabeza gira más de 35 grados (proyección XZ sin gimbal lock)
			var cam_fwd_local: Vector3 = -camera.transform.basis.z
			var cam_fwd_xz: Vector3 = Vector3(cam_fwd_local.x, 0.0, cam_fwd_local.z)
			var cam_yaw: float = torso_yaw
			if cam_fwd_xz.length_squared() > 0.0001:
				cam_yaw = atan2(-cam_fwd_xz.x, -cam_fwd_xz.z)
			var yaw_diff: float = wrapf(cam_yaw - torso_yaw, -PI, PI)
			var max_neck_angle: float = deg_to_rad(35.0)
			if abs(yaw_diff) > max_neck_angle:
				var target_yaw: float = cam_yaw - sign(yaw_diff) * max_neck_angle
				torso_yaw = lerp_angle(torso_yaw, target_yaw, 8.0 * delta)
			else:
				torso_yaw = lerp_angle(torso_yaw, cam_yaw, 3.5 * delta)
				
			# Retroceso horizontal y tope vertical bajo los ojos para que pecho/cuello de Goku no tapen la vista al mirar abajo
			var origin_node: Node3D = get_parent() as Node3D
			var origin_rot_y: float = origin_node.global_rotation.y if origin_node else 0.0
			var world_torso_yaw: float = origin_rot_y + torso_yaw
			var look_down_t: float = clampf((-camera.rotation.x - 0.30) / 0.75, 0.0, 1.0)
			var back_dist: float = FP_TORSO_BACK_OFFSET + FP_LOOK_DOWN_EXTRA_BACK * look_down_t
			var torso_back: Vector3 = Vector3(sin(world_torso_yaw), 0.0, cos(world_torso_yaw)) * back_dist
			var cam_world: Vector3 = camera.global_position
			var floor_y: float = origin_node.global_position.y if origin_node else global_position.y
			var max_body_y: float = cam_world.y - (_fp_neck_rest_height + FP_NECK_CLEARANCE_BELOW_EYE)
			var body_y: float = minf(floor_y, max_body_y)

			# Anclaje mundial absoluto: El cuerpo siempre está exactamente debajo y detrás de la cámara
			body_mesh_instance.global_position = Vector3(cam_world.x + torso_back.x, body_y, cam_world.z + torso_back.z)
			body_mesh_instance.global_rotation = Vector3(0.0, world_torso_yaw + PI, 0.0)
			
			if skeleton:
				# Ocultar todos los huesos de cabeza, cabello y rostro a escala cero para evitar cualquier visión en 3ra persona
				for b_idx in hidden_head_bone_indices:
					if skeleton.get_bone_pose_scale(b_idx) != Vector3.ZERO:
						skeleton.set_bone_pose_scale(b_idx, Vector3.ZERO)
				
				# Mover el cuello en espacio de personaje (compatible con Goku y Vegeta)
				if neck_bone_idx != -1:
					var neck_yaw: float = wrapf(cam_yaw - torso_yaw, -PI, PI)
					var neck_pitch: float = camera.rotation.x
					var neck_rot: Quaternion = get_bone_rotation_char_space(neck_bone_idx, Vector3(neck_pitch * 0.65, neck_yaw * 0.65, 0.0))
					skeleton.set_bone_pose_rotation(neck_bone_idx, neck_rot)

	# Cinemática Inversa (IK) de brazos y animación de dedos en primera persona
	if is_player:
		_process_player_arms_ik()

	# Rotar al oponente para mirar directamente al jugador cara a cara y actualizar animación procedural
	if not is_player:
		var opp = _get_opponent()
		if opp and is_instance_valid(opp):
			var opp_pos: Vector3 = opp.global_position
			var has_cam_eye_pos: bool = false
			if bool(opp.get("is_player")):
				var o_orig: Node = opp.get_parent()
				var o_cam: Camera3D = o_orig.get_node_or_null("XRCamera3D") as Camera3D if o_orig else null
				if o_cam and is_instance_valid(o_cam):
					opp_pos = o_cam.global_position
					has_cam_eye_pos = true
			var diff = opp_pos - global_position
			diff.y = 0.0
			if diff.length_squared() > 0.01:
				# Alinear frontalmente al oponente cara a cara hacia el jugador (el modelo tiene su frente canónico en +Z)
				rotation.y = atan2(diff.x, diff.z)

			if procedural_animator:
				# Altura real de los ojos desde XRCamera3D o estimada a +1.45m si no hay cámara
				var eye_target: Vector3 = opp_pos if has_cam_eye_pos else (opp_pos + Vector3(0.0, 1.45, 0.0))
				procedural_animator.update(delta, eye_target, is_charging_ki, is_blocking, is_flying_to_opponent)
			_update_mouth_expression(delta)


	# Regeneración pasiva de Ki en Fase Libre, cooldowns de Súper Poderes y aura
	_process_power_cooldowns(delta)
	_process_passive_ki_regen(delta)
	_update_aura_visuals(delta)

func start_charging_super() -> void:
	is_charging_super = true
	var opp = _get_opponent()
	var opp_np = opp.current_np if opp and is_instance_valid(opp) else 10000.0
	var bp_ratio = clampf(current_np / maxf(opp_np, 100.0), 0.35, 3.5)
	max_charge_poise = 260.0 * bp_ratio
	current_charge_poise = max_charge_poise


func stop_charging_super() -> void:
	is_charging_super = false


func interrupt_charging_super() -> void:
	is_charging_super = false
	is_staggered = true
	stagger_timer = 0.4
	
	_spawn_fizzle_vfx()
	
	if is_player:
		var ctrl = _get_hybrid_controller()
		if ctrl and ctrl.has_method("cancel_super_from_poise_break"):
			ctrl.cancel_super_from_poise_break()
		_log_combat_event("[CONCENTRACIÓN ROTA] ¡La lluvia de ataques interrumpió tu técnica!", "warning")
	else:
		var ai_ctrl = get_node_or_null("CombatAIController")
		if ai_ctrl and ai_ctrl.has_method("interrupt_kamehameha"):
			ai_ctrl.interrupt_kamehameha()
		_log_combat_event("[CONCENTRACIÓN ROTA] ¡Concentración rota! Técnica interrumpida.", "warning")


func _spawn_fizzle_vfx() -> void:
	var fizzle = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.50
	fizzle.mesh = sphere

	var mat = StandardMaterial3D.new()
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.4, 0.1, 0.85)
	fizzle.material_override = mat

	add_child(fizzle)
	fizzle.position = Vector3(0.0, 1.15, -0.32)

	var tween = get_tree().create_tween().set_parallel(true)
	tween.tween_property(fizzle, "scale", Vector3.ONE * 2.2, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color", Color(1.0, 0.1, 0.0, 0.0), 0.25)
	tween.chain().tween_callback(fizzle.queue_free)


func _trigger_poise_resisted_feedback(hit_direction: Vector3) -> void:
	var dir = hit_direction
	if dir.length_squared() < 0.01:
		dir = -global_transform.basis.z

	# Pequeño retroceso firme de aguante
	apply_knockback(dir, 1.8)

	if procedural_animator:
		procedural_animator.trigger_hit_flinch(0.35, dir)

	if is_player:
		var origin = get_parent()
		if origin:
			for hand in ["LeftHand", "RightHand"]:
				var ctrl = origin.get_node_or_null(hand)
				if ctrl and ctrl.has_method("trigger_haptic_pulse"):
					ctrl.trigger_haptic_pulse("haptic", 110.0, 0.45, 0.09, 0.0)
		_log_combat_event("[SUPER ARMOR] ¡Aguantando la lluvia de ataques! Poise: %.0f/%.0f" % [current_charge_poise, max_charge_poise], "info")
	else:
		var c_poise_name: String = character_data.character_name if character_data else name
		_log_combat_event("[SUPER ARMOR] ¡%s aguanta los ataques mientras carga energía!" % c_poise_name, "info")


func take_hit(amount_np: float, hit_direction: Vector3 = Vector3.ZERO, apply_kb: bool = true, unblockable: bool = false) -> void:
	# Punto 5: Si el luchador va volando en Melee Dash y recibe un ataque, evaluar interrupción por tipo y BP
	if is_flying_to_opponent and amount_np >= 10.0:
		var opp_d: Node3D = _get_opponent()
		var bp_shooter: float = maxf(float(opp_d.get("current_np")) if (opp_d and is_instance_valid(opp_d) and opp_d.get("current_np") != null) else 10000.0, 100.0)
		var bp_dasher: float = maxf(current_np, 100.0)
		var r_shoot_vs_dash: float = bp_shooter / bp_dasher
		if is_in_beam_sequence:
			_stop_flight()
			pending_ambush_bonus_hits = 0
			is_ambush_dash = false
		elif amount_np >= 350.0:
			# Ki Blast Cargado
			if bp_dasher >= bp_shooter * 1.5:
				amount_np *= 0.40 # Super Armor: sigue el dash
			else:
				_stop_flight()
				pending_ambush_bonus_hits = 0
				is_ambush_dash = false
				is_staggered = true
				stagger_timer = 0.35
		else:
			# Ki Blast Rápido
			if r_shoot_vs_dash >= 1.5:
				_stop_flight() # Corta el dash
				pending_ambush_bonus_hits = 0
				is_ambush_dash = false
			elif bp_dasher < bp_shooter * 1.5:
				_dash_speed_mult = 0.75
				amount_np *= 0.50
			else:
				amount_np *= 0.25

	# Martillo, V3 y Ki Blast lanzador atraviesan la Guardia Cruzada de la IA.
	if unblockable and is_blocking:
		is_blocking = false
	# 1. Si está en postura de Guardia y no tiene la guardia rota, absorber con Bloqueo
	if not unblockable and is_blocking and not is_guard_broken and amount_np >= 10.0:
		combat_hit_received.emit(amount_np, true, apply_kb, hit_direction)
		block_hit(amount_np, hit_direction)
		return

	_last_hit_damage_np = amount_np
	var opp_for_hit: Node3D = _get_opponent()
	_last_hit_attacker_bp = maxf(float(opp_for_hit.get("current_np")), 1000.0) if (opp_for_hit and is_instance_valid(opp_for_hit) and opp_for_hit.get("current_np") != null) else 10000.0

	var old_np: float = current_np
	var active_max: float = get_active_max_np()

	# 2. Si está cargando un Super Poder, aplicar sistema canónico de Poise / Super Armor
	if is_charging_super and not is_staggered and amount_np >= 10.0:
		var poise_damage: float = amount_np * 0.75
		current_charge_poise -= poise_damage

		# Daño al BP mitigado al 50% mientras resiste la concentración
		var mitigated_damage: float = amount_np * 0.50
		var floor_limit_poise: float = maxf(active_max * secured_np_threshold_ratio, 100.0)
		current_np = maxf(current_np - mitigated_damage, floor_limit_poise)
		_regen_ki_from_damage(old_np - current_np)
		_notify_stats()
		_check_transformation_unlocks()
		if old_np - current_np >= 80.0:
			_spawn_bp_delta_popup(-(old_np - current_np), "")
		var opp_p: Node3D = _get_opponent()
		if opp_p and is_instance_valid(opp_p):
			check_zenkai_conditions(opp_p.current_np)
			if opp_p.has_method("check_zenkai_conditions"):
				opp_p.check_zenkai_conditions(current_np)

		if current_charge_poise <= 0.0:
			interrupt_charging_super()
			return
		else:
			_trigger_poise_resisted_feedback(hit_direction)
			return

	# 3. Recibir golpes disminuye nuestro BP/NP, pero nunca por debajo de los umbrales irreversibles asegurados (25%, 50%, 75%, 100%)
	if is_player and amount_np >= 250.0:
		var h_ctrl: Node = _get_hybrid_controller()
		if h_ctrl and h_ctrl.has_method("cancel_determination_from_hit"):
			h_ctrl.cancel_determination_from_hit()

	var floor_limit: float = maxf(active_max * secured_np_threshold_ratio, 100.0)
	current_np = maxf(current_np - amount_np, floor_limit)
	combat_hit_received.emit(amount_np, false, apply_kb, hit_direction)
	_regen_ki_from_damage(old_np - current_np)
	_notify_stats()
	_check_transformation_unlocks()
	if old_np - current_np >= 80.0:
		_spawn_bp_delta_popup(-(old_np - current_np), "")
		if _hurt_voice_cooldown <= 0.0:
			_hurt_voice_cooldown = 0.60
			var hurt_suffix: String = "hurt_heavy" if amount_np >= 600.0 else "hurt_light"
			play_character_action_audio(hurt_suffix, true)
	var opp_hit: Node3D = _get_opponent()
	if opp_hit and is_instance_valid(opp_hit):
		check_zenkai_conditions(opp_hit.current_np)
		if opp_hit.has_method("check_zenkai_conditions"):
			opp_hit.check_zenkai_conditions(current_np)

	# Solo aplicar retroceso físico a impactos reales (no en choques ambientales ni si sigue en dash por Super Armor)
	if apply_kb and amount_np >= 10.0 and not is_flying_to_opponent:
		var dir = hit_direction
		if dir.length_squared() < 0.01:
			var opp = _get_opponent()
			if opp and is_instance_valid(opp):
				var my_pos = get_parent().global_position if is_player else global_position
				dir = (my_pos - opp.global_position).normalized()
			else:
				dir = -global_transform.basis.z

		# Escala dinámica de retroceso según la potencia del impacto
		var force = clamp(amount_np * 0.015 + 3.0, 3.5, 22.0)
		apply_knockback(dir, force)

		# Flinch visual reactivo en animación procedural
		if procedural_animator:
			procedural_animator.trigger_hit_flinch(clampf(amount_np * 0.005, 0.2, 1.2), dir)
	elif amount_np >= 10.0 and procedural_animator:
		var flinch_dir: Vector3 = hit_direction if hit_direction.length_squared() > 0.01 else -global_transform.basis.z
		procedural_animator.trigger_hit_flinch(0.28, flinch_dir)


## Absorbe el impacto reduciendo 85% del daño a cambio de Ki (Mecánica de Bloqueo / Guardia Cruzada)
func block_hit(amount_np: float, hit_direction: Vector3 = Vector3.ZERO) -> void:
	var ki_cost = clamp(amount_np * 0.03, 3.5, 18.0)
	var dir = hit_direction
	if dir.length_squared() < 0.01:
		dir = -global_transform.basis.z

	if current_ki >= ki_cost:
		current_ki -= ki_cost
		_mark_ki_spent()

		# Daño al BP fuertemente mitigado (-85%)
		var old_np: float = current_np
		var mitigated_damage: float = amount_np * 0.15
		var active_max: float = get_active_max_np()
		var floor_limit: float = maxf(active_max * secured_np_threshold_ratio, 100.0)
		current_np = maxf(current_np - mitigated_damage, floor_limit)
		if old_np - current_np >= 80.0:
			_spawn_bp_delta_popup(-(old_np - current_np), "BLOQUEADO")
		
		# Recompensa mínima de BP (+20 BP), CERO Ki de ganancia (postura de contención pura)
		increase_np(20.0)
		_notify_stats()

		# Retroceso firme amortiguado
		apply_knockback(dir, 3.2)

		# Destello de escudo de choque de Ki
		_spawn_block_shield_vfx()

		if is_player:
			var origin = get_parent()
			if origin:
				for hand in ["LeftHand", "RightHand"]:
					var ctrl = origin.get_node_or_null(hand)
					if ctrl and ctrl.has_method("trigger_haptic_pulse"):
						ctrl.trigger_haptic_pulse("haptic", 140.0, 0.55, 0.12, 0.0)
			_log_combat_event("[GUARDIA] ¡Ataque bloqueado! Daño mitigado al BP (-85%%)", "info")
	else:
		# ¡GUARD BREAK! El Ki se agotó bloqueando
		current_ki = 0.0
		_notify_stats()
		is_blocking = false
		is_guard_broken = true
		guard_break_timer = 1.2

		# Daño parcial penetra la guardia (55% de daño al BP) respetando el piso irreversible asegurado
		var old_np_gb: float = current_np
		var break_damage: float = amount_np * 0.55
		var floor_limit_gb: float = maxf(get_active_max_np() * secured_np_threshold_ratio, 100.0)
		current_np = maxf(current_np - break_damage, floor_limit_gb)
		_notify_stats()
		if old_np_gb - current_np >= 80.0:
			_spawn_bp_delta_popup(-(old_np_gb - current_np), "GUARDIA ROTA")

		apply_knockback(dir, 10.0)

		if is_player:
			var origin = get_parent()
			if origin:
				for hand in ["LeftHand", "RightHand"]:
					var ctrl = origin.get_node_or_null(hand)
					if ctrl and ctrl.has_method("trigger_haptic_pulse"):
						ctrl.trigger_haptic_pulse("haptic", 200.0, 1.0, 0.40, 0.0)
			_log_combat_event("[GUARD BREAK] ¡Guardia rota por agotamiento de Ki!", "error")


## Instancia un escudo visual de chispas y energía frente al pecho al bloquear
func _spawn_block_shield_vfx() -> void:
	var shield = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.90
	shield.mesh = sphere

	var mat = StandardMaterial3D.new()
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 0.85, 1.0, 0.75)
	shield.material_override = mat

	add_child(shield)
	shield.position = Vector3(0.0, 1.1, -0.28)

	var tween = get_tree().create_tween().set_parallel(true)
	tween.tween_property(shield, "scale", Vector3.ONE * 1.6, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.2)
	tween.chain().tween_callback(shield.queue_free)

func get_max_ki() -> float:
	var base_k: float = float(character_data.base_ki) if character_data else 100.0
	if current_transformation != null and current_transformation.get("ki_max_bonus") != null:
		base_k += float(current_transformation.ki_max_bonus)
	return maxf(base_k, 1.0)


func recharge_ki(amount: float) -> void:
	if is_penalized:
		# Penalización reduce a la mitad la velocidad de recarga
		amount *= 0.5
	if is_in_furia:
		# GDD Canon: Furia duplica la recarga activa de Ki (+100%)
		amount *= 2.0
	if is_player and VoiceCombatManager.is_shouting():
		amount *= (1.0 + 0.35 * VoiceCombatManager.get_shout_intensity())
	amount *= get_dramatic_modifier("ki_recharge_mult", 1.0)
	current_ki = min(current_ki + amount, get_max_ki())
	_notify_stats()

func consume_ki(amount: float) -> bool:
	if current_ki >= amount:
		current_ki -= amount
		_mark_ki_spent()
		_notify_stats()
		return true
	return false


func drain_ki(amount: float) -> float:
	if amount <= 0.0 or current_ki <= 0.0:
		return 0.0
	var drained: float = minf(current_ki, amount)
	current_ki = maxf(current_ki - drained, 0.0)
	_mark_ki_spent()
	_notify_stats()
	return drained


static func compute_ki_blast_bp_profile(atk_bp: float, def_bp: float, is_charged: bool, atk_in_furia: bool = false) -> Dictionary:
	var raw_r: float = maxf(atk_bp, 100.0) / maxf(def_bp, 100.0)
	var effective_r: float = raw_r + (0.35 if (atk_in_furia and is_charged) else 0.0)
	var no_sell_rapid: bool = (not is_charged) and (raw_r <= 0.55)

	var dmg_mult: float = 1.0
	var ki_drain: float = 3.0 if not is_charged else 9.0
	var stacks_added: float = 1.0 if not is_charged else 3.0
	var stacks_required: float = 3.0
	var smoke_duration: float = 3.5
	var smoke_obscures: bool = true
	var opening_duration: float = 1.6
	var ambush_bonus_hits: int = 1
	var dash_speed_mult: float = 1.35
	var can_interrupt_ki_recharge: bool = true
	var can_interrupt_super_direct: bool = is_charged
	var counter_dmg_mult: float = 2.0

	if effective_r <= 0.55:
		if not is_charged:
			dmg_mult = 0.0
			ki_drain = 0.0
			stacks_added = 0.0
		else:
			dmg_mult = 0.25
			ki_drain = 2.0
			stacks_added = 1.0
		stacks_required = 7.0
		smoke_duration = 1.5
		smoke_obscures = false
		opening_duration = 0.8
		ambush_bonus_hits = 0
		dash_speed_mult = 1.15
		can_interrupt_ki_recharge = false
		can_interrupt_super_direct = false
		counter_dmg_mult = 1.4
	elif effective_r < 0.75:
		var t: float = clampf((effective_r - 0.55) / 0.20, 0.0, 1.0)
		dmg_mult = lerpf(0.35, 0.95, t) if is_charged else lerpf(0.30, 0.90, t)
		ki_drain = lerpf(3.0, 9.0, t) if is_charged else lerpf(1.0, 3.0, t)
		stacks_added = lerpf(1.4, 2.2, t) if is_charged else lerpf(0.6, 1.0, t)
		stacks_required = 6.0
		smoke_duration = lerpf(1.8, 3.2, t)
		smoke_obscures = (t >= 0.5)
		opening_duration = lerpf(1.0, 1.5, t)
		ambush_bonus_hits = 1 if t >= 0.5 else 0
		dash_speed_mult = lerpf(1.15, 1.35, t)
		can_interrupt_ki_recharge = is_charged or (t >= 0.5)
		can_interrupt_super_direct = is_charged and (t >= 0.5)
		counter_dmg_mult = lerpf(1.5, 2.0, t)
	elif effective_r < 1.35:
		var t_even: float = clampf((effective_r - 0.75) / 0.60, 0.0, 1.0)
		dmg_mult = lerpf(0.95, 1.15, t_even)
		ki_drain = 9.0 if is_charged else 3.0
		stacks_added = 2.2 if is_charged else 1.0
		stacks_required = 6.0
		smoke_duration = 3.5
		smoke_obscures = true
		opening_duration = 1.6
		ambush_bonus_hits = 1
		dash_speed_mult = 1.35
		can_interrupt_ki_recharge = true
		can_interrupt_super_direct = is_charged
		counter_dmg_mult = 2.0
	elif effective_r < 1.80:
		var t_sup: float = clampf((effective_r - 1.35) / 0.45, 0.0, 1.0)
		dmg_mult = lerpf(1.20, 1.45, t_sup)
		ki_drain = 13.0 if is_charged else 4.5
		stacks_added = 2.2 if is_charged else 1.0
		stacks_required = 6.0
		smoke_duration = 4.2
		smoke_obscures = true
		opening_duration = 2.0
		ambush_bonus_hits = 1
		dash_speed_mult = 1.40
		can_interrupt_ki_recharge = true
		can_interrupt_super_direct = true
		counter_dmg_mult = 2.2
	else:
		dmg_mult = clampf(1.50 + (effective_r - 1.80) * 0.25, 1.50, 2.0)
		ki_drain = 16.0 if is_charged else 6.0
		stacks_added = 2.5 if is_charged else 1.15
		stacks_required = 5.0
		smoke_duration = 4.8
		smoke_obscures = true
		opening_duration = 2.2
		ambush_bonus_hits = 2
		dash_speed_mult = 1.45
		can_interrupt_ki_recharge = true
		can_interrupt_super_direct = true
		counter_dmg_mult = 2.4

	var projectile_speed: float = 28.0
	if is_charged:
		projectile_speed = lerpf(19.0, 22.0, clampf((raw_r - 0.55) / 0.45, 0.0, 1.0)) if raw_r < 1.0 else lerpf(22.0, 27.0, clampf((raw_r - 1.0) / 0.80, 0.0, 1.0))
	else:
		projectile_speed = lerpf(21.0, 28.0, clampf((raw_r - 0.55) / 0.45, 0.0, 1.0)) if raw_r < 1.0 else lerpf(28.0, 37.0, clampf((raw_r - 1.0) / 0.80, 0.0, 1.0))

	var deflect_radius: float = lerpf(0.36, 0.30, clampf((raw_r - 0.55) / 0.45, 0.0, 1.0)) if raw_r < 1.0 else lerpf(0.30, 0.26, clampf((raw_r - 1.0) / 0.35, 0.0, 1.0))
	var deflect_min_vel: float = lerpf(0.75, 1.00, clampf((raw_r - 0.55) / 0.45, 0.0, 1.0)) if raw_r < 1.0 else lerpf(1.00, 1.75, clampf((raw_r - 1.0) / 0.80, 0.0, 1.0))

	return {
		"raw_ratio": raw_r,
		"effective_ratio": effective_r,
		"no_sell_rapid": no_sell_rapid,
		"dmg_mult": dmg_mult,
		"ki_drain": ki_drain,
		"stacks_added": stacks_added,
		"stacks_required": stacks_required,
		"smoke_duration": smoke_duration,
		"smoke_obscures": smoke_obscures,
		"opening_duration": opening_duration,
		"ambush_bonus_hits": ambush_bonus_hits,
		"dash_speed_mult": dash_speed_mult,
		"can_interrupt_ki_recharge": can_interrupt_ki_recharge,
		"can_interrupt_super_direct": can_interrupt_super_direct,
		"counter_dmg_mult": counter_dmg_mult,
		"projectile_speed": projectile_speed,
		"deflect_radius": deflect_radius,
		"deflect_min_vel": deflect_min_vel,
		"can_1hand_deflect_charged": raw_r <= 0.65,
		"triggers_guard_break": is_charged and effective_r >= 1.80,
		"launches_air_brake": is_charged and effective_r >= 1.80
	}


static func compute_melee_bp_profile(
	atk_bp: float,
	def_bp: float,
	atk_in_furia: bool = false,
	is_heavy: bool = false,
	atk_trans_mult: float = 1.0,
	def_trans_mult: float = 1.0,
	comeback_momentum: bool = false
) -> Dictionary:
	var raw_r: float = maxf(atk_bp, 100.0) / maxf(def_bp, 100.0)
	var eff_r: float = raw_r + (0.30 if (atk_in_furia and is_heavy) else 0.0)
	if comeback_momentum:
		eff_r = maxf(eff_r, 0.95)

	var gm_trans: float = sqrt(maxf(atk_trans_mult, 1.0) * maxf(def_trans_mult, 1.0))
	var match_trans_scale: float = 1.0 + (gm_trans - 1.0) * 0.45

	var dmg_mult: float = 1.0
	var def_time_mult: float = 1.0
	var ki_mult: float = 1.0
	var bp_gain_mult: float = 1.0

	if eff_r <= 0.55:
		dmg_mult = 0.70 if is_heavy else 0.40
		def_time_mult = 1.35
		ki_mult = 0.85
		bp_gain_mult = 1.55
	elif eff_r < 0.75:
		var t_dis: float = clampf((eff_r - 0.55) / 0.20, 0.0, 1.0)
		dmg_mult = lerpf(0.75, 0.92, t_dis)
		def_time_mult = lerpf(1.30, 1.12, t_dis)
		ki_mult = 0.90
		bp_gain_mult = lerpf(1.45, 1.25, t_dis)
	elif eff_r <= 1.35:
		var t_eq: float = clampf((eff_r - 0.75) / 0.60, 0.0, 1.0)
		dmg_mult = lerpf(0.92, 1.08, t_eq)
		def_time_mult = lerpf(1.12, 0.92, t_eq)
		ki_mult = 1.00
		bp_gain_mult = 1.00
	elif eff_r < 1.80:
		var t_sup: float = clampf((eff_r - 1.35) / 0.45, 0.0, 1.0)
		dmg_mult = lerpf(1.12, 1.30, t_sup)
		def_time_mult = lerpf(0.92, 0.84, t_sup)
		ki_mult = 1.10
		bp_gain_mult = 0.85
	else:
		var t_dom: float = clampf((eff_r - 1.80) / 1.20, 0.0, 1.0)
		dmg_mult = lerpf(1.30, 1.45, t_dom)
		def_time_mult = 0.78
		ki_mult = 1.15
		bp_gain_mult = 0.60

	var defender_underdog_bp_mult: float = clampf(pow(raw_r, 0.35), 1.00, 1.35) if raw_r > 1.15 else 1.00
	var attacker_underdog_bp_mult: float = clampf(pow(1.0 / maxf(raw_r, 0.1), 0.35), 1.00, 1.35) if raw_r < 0.85 else 1.00

	return {
		"raw_ratio": raw_r,
		"effective_ratio": eff_r,
		"match_trans_scale": match_trans_scale,
		"dmg_mult": dmg_mult,
		"damage_scale": dmg_mult * match_trans_scale,
		"def_time_mult": def_time_mult,
		"ki_mult": ki_mult,
		"bp_gain_mult": bp_gain_mult,
		"defender_underdog_bp_mult": defender_underdog_bp_mult,
		"attacker_underdog_bp_mult": attacker_underdog_bp_mult,
		"is_dominance": raw_r >= 1.80
	}


func apply_ki_blast_pressure(attacker: Node, is_charged: bool, was_blocked: bool, profile: Dictionary, impact_pos: Vector3, extra_stacks: float = 0.0) -> bool:
	last_blast_ratio = float(profile.get("effective_ratio", 1.0))
	blast_pressure_required = maxf(float(profile.get("stacks_required", 3.0)), 1.0)
	var base_add: float = float(profile.get("stacks_added", 3.0 if is_charged else 1.0))
	var add_val: float = base_add
	if was_blocked:
		add_val = base_add * (0.65 if is_charged else 0.50)
	add_val += extra_stacks
	if add_val <= 0.0:
		return false

	blast_pressure_stacks += add_val
	blast_pressure_decay_timer = KiEconomyConfig.get_default().ki_blast_pressure_decay_sec

	if blast_pressure_stacks >= blast_pressure_required:
		blast_pressure_stacks = 0.0
		blast_pressure_decay_timer = 0.0
		smoke_obscured_timer = float(profile.get("smoke_duration", 3.5))
		smoke_obscures_active = bool(profile.get("smoke_obscures", true))
		blast_opened_timer = float(profile.get("opening_duration", 1.6)) if smoke_obscures_active else 0.0
		blast_opened_bonus_hits = int(profile.get("ambush_bonus_hits", 1)) if smoke_obscures_active else 0
		blast_opened_dash_speed_mult = float(profile.get("dash_speed_mult", 1.35))
		if is_inside_tree() and get_tree():
			KiSmokeFX.spawn_smoke_screen(get_tree(), impact_pos, smoke_obscured_timer, 1.65 if smoke_obscures_active else 1.05)
		if smoke_obscures_active:
			is_staggered = true
			stagger_timer = maxf(stagger_timer, 0.45)
			_spawn_bp_delta_popup(0.0, "💥 ¡GUARDIA ABIERTA! MELEE 0 KI")
			if attacker and is_instance_valid(attacker) and attacker.has_method("_log_combat_event"):
				attacker._log_combat_event("💥 ¡SATURACIÓN DE KI! Guardia abierta + Cortina de Humo (%.1fs) ➔ Melee 0 Ki" % smoke_obscured_timer, "success")
			else:
				_log_combat_event("🌫️ ¡CORTINA DE HUMO! Tu guardia quedó expuesta por saturación de Ki.", "warning")
		else:
			_spawn_bp_delta_popup(0.0, "🌫️ HUMO DISPERSADO")
		_update_pressure_ring_visual()
		return true

	_spawn_bp_delta_popup(0.0, "⚡ SATURACIÓN %.1f/%.0f" % [blast_pressure_stacks, blast_pressure_required])
	_update_pressure_ring_visual()
	return false


func interrupt_ki_recharge_from_blast() -> void:
	is_charging_ki = false
	is_staggered = true
	stagger_timer = maxf(stagger_timer, 0.55)
	if is_player:
		var ctrl: Node = _get_hybrid_controller()
		if ctrl and ctrl.has_method("cancel_ki_recharge_from_hit"):
			ctrl.cancel_ki_recharge_from_hit()
	else:
		var ai_ctrl: Node = get_node_or_null("CombatAIController")
		if ai_ctrl and ai_ctrl.has_method("interrupt_ki_recharge"):
			ai_ctrl.interrupt_ki_recharge()
	_log_combat_event("⚡ ¡INTERCEPCIÓN! Recarga de Ki interrumpida por impacto.", "warning")


func has_free_melee_opening_against(opp: Node) -> bool:
	if opp == null or not is_instance_valid(opp):
		return false
	var opened_left: float = float(opp.get("blast_opened_timer")) if opp.get("blast_opened_timer") != null else 0.0
	var obs_active: bool = bool(opp.get("smoke_obscures_active"))
	var obs_left: float = float(opp.get("smoke_obscured_timer")) if opp.get("smoke_obscured_timer") != null else 0.0
	return opened_left > 0.0 or (obs_active and obs_left > 0.0)


func consume_blast_opening_bonus() -> Dictionary:
	var hits_bonus: int = maxi(1, blast_opened_bonus_hits) if (blast_opened_timer > 0.0 or smoke_obscures_active) else 0
	var spd_mult: float = maxf(blast_opened_dash_speed_mult, 1.35)
	blast_opened_timer = 0.0
	blast_opened_bonus_hits = 0
	smoke_obscures_active = false
	_update_pressure_ring_visual()
	return { "bonus_hits": hits_bonus, "speed_mult": spd_mult }


func _update_pressure_ring_visual() -> void:
	if is_player or not is_inside_tree():
		return
	var show_ring: bool = (blast_pressure_stacks > 0.01) or (blast_opened_timer > 0.01)
	if not show_ring:
		if _pressure_ring_mesh and is_instance_valid(_pressure_ring_mesh):
			_pressure_ring_mesh.visible = false
		return
	if _pressure_ring_mesh == null or not is_instance_valid(_pressure_ring_mesh):
		_pressure_ring_mesh = MeshInstance3D.new()
		_pressure_ring_mesh.name = "BlastPressureRing"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.56
		torus.outer_radius = 0.63
		torus.rings = 18
		torus.ring_segments = 8
		_pressure_ring_mesh.mesh = torus
		_pressure_ring_mesh.rotation_degrees.x = 90.0
		_pressure_ring_mesh.position = Vector3(0.0, 1.05, 0.0)
		_pressure_ring_mat = StandardMaterial3D.new()
		_pressure_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pressure_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_pressure_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pressure_ring_mat.no_depth_test = true
		_pressure_ring_mesh.material_override = _pressure_ring_mat
		add_child(_pressure_ring_mesh)
	var ratio: float = clampf(blast_pressure_stacks / maxf(blast_pressure_required, 1.0), 0.0, 1.0)
	var is_open: bool = blast_opened_timer > 0.01
	var col: Color
	if is_open or ratio >= 0.85:
		col = Color(1.0, 0.14, 0.08, 0.95)
	elif ratio >= 0.50:
		col = Color(1.0, 0.52, 0.08, 0.85)
	else:
		col = Color(1.0, 0.92, 0.20, 0.65)
	if _pressure_ring_mat:
		_pressure_ring_mat.albedo_color = col
	_pressure_ring_mesh.scale = Vector3.ONE * (1.28 if is_open else lerpf(0.75, 1.15, ratio))
	_pressure_ring_mesh.visible = true

## Consume Ki para técnicas especiales; si el Ki es insuficiente (último aliento),
## permite ejecutar la técnica sacrificando Fuerza Vital / Battle Power (NP) directamente.
func consume_ki_or_life_force(ki_amount: float) -> Dictionary:
	# Caso 1: Ki ordinario suficiente
	if current_ki >= ki_amount:
		current_ki -= ki_amount
		_mark_ki_spent()
		_notify_stats()
		return { "success": true, "sacrificed_np": 0.0, "is_life_sacrifice": false }
		
	# Caso 2: SOBRE-ESFUERZO DE ÚLTIMO ALIENTO (Quema de Fuerza Vital / NP)
	var deficit = ki_amount - current_ki
	current_ki = 0.0
	
	# El costo en NP es proporcional al déficit de Ki respecto al nivel de poder actual
	# Por ejemplo: un déficit de 40 Ki quema ~25% del Battle Power actual del guerrero
	var deficit_factor = clamp(deficit / 100.0, 0.10, 1.0)
	var np_cost = current_np * (deficit_factor * 0.55)
	
	# Mínimo de quema para que siempre tenga peso dramático
	var min_cost = 500.0 if not current_transformation else (500.0 * current_transformation.np_multiplier)
	np_cost = max(np_cost, min_cost)
	
	# Reducir NP voluntariamente (sacrificio vital de último aliento) respetando el piso irreversible de BP;
	# llegar a 0 Ki nunca termina el combate por agotamiento.
	var floor_limit: float = maxf(get_active_max_np() * secured_np_threshold_ratio, 1000.0)
	current_np = maxf(floor_limit, current_np - np_cost)
	_notify_stats()

	return { "success": true, "sacrificed_np": np_cost, "is_life_sacrifice": true }

func get_transformation_multiplier() -> float:
	if current_transformation and current_transformation.get("np_multiplier") != null:
		var m: float = float(current_transformation.np_multiplier)
		if m > 0.0:
			return m
	if current_transformation_index >= 0 and character_data and current_transformation_index < character_data.transformations.size():
		var trans: TransformationData = character_data.transformations[current_transformation_index]
		if trans and trans.np_multiplier > 0.0:
			return trans.np_multiplier
	return 1.0


func get_active_max_np() -> float:
	var base_max: float = character_data.max_np if character_data else 20000.0
	return base_max * get_transformation_multiplier()


func _format_bp_number(n: int) -> String:
	var neg: bool = n < 0
	var s: String = str(abs(n))
	var res: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		res = s[i] + res
		count += 1
		if count == 3 and i > 0:
			res = "," + res
			count = 0
	return ("-" + res) if neg else res


func _get_player_xr_camera() -> Camera3D:
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	if vp:
		var c: Camera3D = vp.get_camera_3d()
		if c and is_instance_valid(c):
			return c
	if is_player and get_parent():
		var xr_cam: Camera3D = get_parent().get_node_or_null("XRCamera3D") as Camera3D
		if xr_cam and is_instance_valid(xr_cam):
			return xr_cam
	return null


func _hide_bp_delta_popup() -> void:
	if _bp_delta_popup_label and is_instance_valid(_bp_delta_popup_label):
		_bp_delta_popup_label.visible = false


func _spawn_bp_delta_popup(delta_bp: float, custom_tag: String = "") -> void:
	if absf(delta_bp) < 80.0 and custom_tag == "":
		return
	if not is_inside_tree() or not get_tree():
		return
	var cam: Camera3D = _get_player_xr_camera()
	if not cam or not is_instance_valid(cam):
		return

	if _bp_delta_popup_tween and is_instance_valid(_bp_delta_popup_tween):
		_bp_delta_popup_tween.kill()
		_bp_delta_popup_tween = null

	var lbl: Label3D = _bp_delta_popup_label
	if lbl == null or not is_instance_valid(lbl):
		lbl = Label3D.new()
		lbl.name = "BPDeltaPopup"
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lbl.no_depth_test = true
		lbl.pixel_size = 0.0014
		lbl.font_size = 24
		lbl.outline_size = 10
		lbl.render_priority = 115
		_bp_delta_popup_label = lbl
	if lbl.get_parent() != cam:
		if lbl.get_parent():
			lbl.reparent(cam)
		else:
			cam.add_child(lbl)

	var int_delta: int = int(roundf(delta_bp))
	var sign_str: String = "+" if int_delta >= 0 else "-"
	var abs_str: String = _format_bp_number(abs(int_delta))
	var prefix_who: String = "TU BP" if is_player else "RIVAL BP"
	var tag_suffix: String = ("  %s" % custom_tag) if custom_tag != "" else ""
	if int_delta == 0 and custom_tag != "":
		lbl.text = "%s: %s" % [prefix_who, custom_tag]
	else:
		lbl.text = "%s: %s%s BP%s" % [prefix_who, sign_str, abs_str, tag_suffix]

	var col: Color = Color(0.25, 1.0, 0.45) if int_delta >= 0 else Color(1.0, 0.30, 0.28)
	if "TRANSFORMACI" in custom_tag:
		col = Color(1.0, 0.88, 0.18)
	lbl.modulate = col
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
	lbl.visible = true

	var side_off: float = -0.24 if is_player else 0.24
	var jitter_y: float = randf_range(-0.03, 0.04)
	var start_local := Vector3(side_off, 0.16 + jitter_y, -1.20)
	lbl.position = start_local

	var tw: Tween = lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", start_local.y + 0.16, 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.15).set_delay(0.30)
	tw.tween_property(lbl, "outline_modulate:a", 0.0, 1.15).set_delay(0.30)
	tw.chain().tween_callback(_hide_bp_delta_popup)
	_bp_delta_popup_tween = tw


func _get_furia_bp_multiplier() -> float:
	if not is_in_furia:
		return 1.0
	# Asimetría Lore: Vegeta obtiene +15% extra de orgullo en Furia (x2.15 frente a x2.0 estándar)
	if character_data and "vegeta" in character_data.character_name.to_lower():
		return 2.15
	return 2.0


func increase_np(amount: float) -> void:
	var scaled_amount: float = amount * get_transformation_multiplier() * _get_furia_bp_multiplier() * get_dramatic_modifier("bp_gain_mult", 1.0)
	if is_penalized:
		scaled_amount *= 0.25 # Penalización reduce drásticamente la ganancia de NP
	var active_max: float = get_active_max_np()
	var old_np: float = current_np
	current_np = minf(current_np + scaled_amount, active_max)
	_update_secured_threshold(active_max)
	_check_transformation_unlocks()
	_notify_stats()

	var delta_gained: float = current_np - old_np
	if delta_gained >= 80.0:
		_spawn_bp_delta_popup(delta_gained, "")
	elif delta_gained > 0.0:
		_pending_bp_popup_accum += delta_gained
		if _pending_bp_popup_accum >= 250.0 and _bp_popup_cooldown <= 0.0:
			_spawn_bp_delta_popup(_pending_bp_popup_accum, "")
			_pending_bp_popup_accum = 0.0
			_bp_popup_cooldown = 0.45

	var opp: Node3D = _get_opponent()
	if opp and is_instance_valid(opp):
		check_zenkai_conditions(opp.current_np)
		if opp.has_method("check_zenkai_conditions"):
			opp.check_zenkai_conditions(current_np)

## Ganancia de BP por recarga de Ki: solo sube hasta el techo de carga (60% del máximo activo).
## El resto del BP se gana peleando (golpes, desvíos, choques). Punto 8 del playtest.
func increase_np_from_charge(amount: float) -> void:
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	var ceiling: float = get_active_max_np() * cfg.charge_bp_ceiling_ratio
	if current_np >= ceiling:
		return
	var effective_mult: float = maxf(get_transformation_multiplier() * _get_furia_bp_multiplier() * get_dramatic_modifier("bp_gain_mult", 1.0) * (0.25 if is_penalized else 1.0), 0.001)
	var raw_allowed: float = minf(amount, (ceiling - current_np) / effective_mult)
	if raw_allowed <= 0.0:
		return
	increase_np(raw_allowed)


func _mark_ki_spent() -> void:
	_passive_regen_cooldown = KiEconomyConfig.get_default().passive_regen_delay_sec


func get_combat_act() -> int:
	if current_transformation != null:
		return 3 if current_transformation.tier_level >= 2 else 2
	var ratio: float = current_np / maxf(get_active_max_np(), 1.0)
	if ratio >= 0.85:
		return 3
	if ratio >= 0.65:
		return 2
	return 1


func is_defenseless_for_ko() -> bool:
	return is_guard_broken or current_ki <= 1.0 or ground_crater_stun_timer > 0.0 or is_defenseless_crash


func _process_passive_ki_regen(delta: float) -> void:
	if is_match_over or not character_data:
		return
	if _passive_regen_cooldown > 0.0:
		_passive_regen_cooldown -= delta
		return
	# Solo en Fase Libre: no cargando Super, no en melee/bullet-time, no recargando (esa ya tiene su tasa)
	if is_charging_super or is_firing_beam or is_in_beam_sequence or is_in_bullet_time or is_charging_ki:
		return
	var max_ki_cap: float = get_max_ki()
	if current_ki >= max_ki_cap:
		return
	var act: int = get_combat_act()
	var act_ki_mult: float = 1.40 if act >= 3 else (1.25 if act == 2 else 1.0)
	var regen: float = KiEconomyConfig.get_default().passive_ki_regen_per_sec * act_ki_mult * get_dramatic_modifier("passive_ki_mult", 1.0) * delta
	if is_penalized:
		regen *= 0.5
	current_ki = minf(current_ki + regen, max_ki_cap)
	_passive_notify_accum += regen
	if _passive_notify_accum >= 1.0:
		_passive_notify_accum = 0.0
		_notify_stats()


func _regen_ki_from_damage(bp_lost: float) -> void:
	if bp_lost <= 0.0 or not character_data:
		return
	var res_mult: float = 1.0
	var opp_rk: Node3D = _get_opponent()
	if opp_rk != null and is_instance_valid(opp_rk) and opp_rk.get("current_np") != null:
		var opp_bp_rk: float = maxf(float(opp_rk.get("current_np")), 100.0)
		if current_np < opp_bp_rk * 0.85:
			res_mult = 1.35
	current_ki = minf(current_ki + bp_lost * KiEconomyConfig.get_default().ki_regen_per_bp_lost * res_mult, get_max_ki())


## Ganancia de BP por recarga de Ki: solo sube hasta el techo de carga (60% del máximo activo).
## El resto del BP se gana peleando (golpes, desvíos, choques). Punto 8 del playtest.
func _update_secured_threshold(active_max: float) -> void:
	if active_max <= 0.0:
		return
	var ratio: float = current_np / active_max
	if ratio >= 0.98:
		# Piso máximo configurable en KiEconomyConfig para que el BP siempre pueda oscilar en combate
		var full_floor: float = clampf(KiEconomyConfig.get_default().secured_floor_at_full, 0.50, 0.95)
		secured_np_threshold_ratio = maxf(secured_np_threshold_ratio, full_floor)
	elif ratio >= 0.80:
		secured_np_threshold_ratio = maxf(secured_np_threshold_ratio, 0.75)
	elif ratio >= 0.60:
		secured_np_threshold_ratio = maxf(secured_np_threshold_ratio, 0.50)
	elif ratio >= 0.25:
		secured_np_threshold_ratio = maxf(secured_np_threshold_ratio, 0.25)

static func _is_node_in_sequence(f: Node3D) -> bool:
	if f == null or not is_instance_valid(f):
		return false
	var dome_v: Variant = f.get("active_target_dome")
	var dome_active: bool = dome_v != null and is_instance_valid(dome_v)
	var fu_v: Variant = f.get("active_followup_controller")
	var fu_ctrl_active: bool = fu_v != null and is_instance_valid(fu_v)
	var ws_v: Variant = f.get("wall_stick_timer")
	var ws_active: bool = (float(ws_v) > 0.0) if ws_v != null else false
	return (
		bool(f.get("is_in_bullet_time"))
		or dome_active
		or fu_ctrl_active
		or bool(f.get("is_in_followup_bullet_time"))
		or bool(f.get("is_flying_to_opponent"))
		or bool(f.get("is_in_beam_sequence"))
		or bool(f.get("is_in_beam_clash"))
		or bool(f.get("is_firing_beam"))
		or bool(f.get("is_ragdoll_active"))
		or ws_active
	)


func is_in_active_combat_sequence() -> bool:
	if _is_node_in_sequence(self):
		return true
	var opp_s: Node3D = _get_opponent()
	return _is_node_in_sequence(opp_s)


func check_zenkai_conditions(opponent_np: float) -> void:
	if is_match_over:
		return

	var in_seq: bool = is_in_active_combat_sequence()

	# Cálculo simétrico para ambos luchadores usando max(current_np, opponent_np) como denominador común
	var max_pair_bp: float = maxf(maxf(current_np, opponent_np), 1000.0)
	var behind_ratio: float = (opponent_np - current_np) / max_pair_bp
	var lead_ratio: float = (current_np - opponent_np) / max_pair_bp
	var furia_threshold: float = get_dramatic_modifier("furia_threshold", 0.30)

	# Furia (Comeback): se activa al estar >= 30% atrás (o umbral dramático menor), histéresis al recuperar ventaja
	var should_furia: bool = is_in_furia
	if behind_ratio >= furia_threshold:
		should_furia = true
	elif behind_ratio < furia_threshold * 0.75:
		should_furia = false

	if should_furia != is_in_furia:
		is_in_furia = should_furia
		emit_signal("furia_changed", is_in_furia)
		if is_in_furia and not in_seq:
			play_character_action_audio("common.furia_activate", false)
			ZenkaiVFXManager.spawn_zenkai_explosion(get_tree(), global_position + Vector3(0.0, 0.9, 0.0), 3, Color(1.0, 0.25, 0.1, 0.95), true)
			var c_name: String = character_data.character_name if character_data else name
			_log_combat_event("🔥 ¡%s desata su FURIA! (+100%% Ki recarga, x2 BP)" % c_name, "warning")
		_notify_stats()

	# Si el Zenkai se activó por Comeback, dura 1 intento heroico hasta acertar o fallar el Super Poder
	if is_comeback_zenkai:
		_check_transformation_unlocks()
		return
	# No revocar Zenkai en medio de la carga o disparo de un Super Poder (ej: sacrificio de NP)
	if is_charging_super or is_firing_beam or is_in_beam_sequence:
		_check_transformation_unlocks()
		return

	var active_max: float = get_active_max_np()

	# Zenkai por Dominio Absoluto (GDD Canon): requiere brecha >= 40% BP + Acto II (>= 70% NP en Base o transformado)
	var act_ii_reached: bool = (current_transformation != null) or (current_np >= active_max * 0.70)
	var opp_z_chk: Node3D = _get_opponent()
	var opp_in_revert_grace: bool = opp_z_chk != null and is_instance_valid(opp_z_chk) and float(opp_z_chk.get("_revert_zenkai_grace_timer") if opp_z_chk.get("_revert_zenkai_grace_timer") != null else 0.0) > 0.0
	if lead_ratio >= 0.40 and act_ii_reached and not opp_in_revert_grace:
		if not is_in_zenkai_state:
			is_in_zenkai_state = true
			zenkai_source = "dominance"
			emit_signal("zenkai_activated", "dominance")
			if in_seq:
				if character_data:
					current_ki = minf(current_ki + 35.0, get_max_ki())
				_update_aura_visuals()
				_pending_zenkai_dramatic_source = "dominance"
			else:
				_on_zenkai_dramatic_trigger("dominance")
			var c_name_z: String = character_data.character_name if character_data else name
			_log_combat_event("⚡ ¡DOMINIO ZENKAI ACTIVADO (%s)! Brecha ≥40%% BP — FINISHER LISTO" % c_name_z, "success")
			_notify_stats()
	elif is_in_zenkai_state and (lead_ratio < 0.28 or (current_transformation == null and current_np < active_max * 0.58)):
		is_in_zenkai_state = false
		zenkai_source = ""
		if _pending_zenkai_dramatic_source == "dominance":
			_pending_zenkai_dramatic_source = ""
		_notify_stats()

	_check_transformation_unlocks()

	# Evento Dramático Despertar Límite por desventaja marcada (>= 40% atrás): diferido a Fase Libre si hay secuencia activa
	if not _is_limit_break_running and not is_match_over and behind_ratio >= 0.40:
		var opp_ref: Node3D = _get_opponent()
		if opp_ref and is_instance_valid(opp_ref):
			trigger_limit_break_transformation(opp_ref)


func trigger_limit_break_transformation(leader: Node3D, allow_during_sequence: bool = false) -> bool:
	if _is_limit_break_running or is_match_over or not character_data or character_data.transformations.is_empty():
		return false
	var next_idx: int = current_transformation_index + 1
	if next_idx < 0 or next_idx >= character_data.transformations.size():
		return false
	# Candado de tier: quien va perdiendo nunca despierta gratis una transformación superior a la del líder
	var leader_t_idx: int = -1
	if leader and is_instance_valid(leader) and leader.get("current_transformation_index") != null:
		leader_t_idx = int(leader.get("current_transformation_index"))
	if next_idx > leader_t_idx:
		return false
	var trans: TransformationData = character_data.transformations[next_idx]
	if trans == null or trans.tier_level > 2:
		return false
	if _limit_break_tiers_used.has(next_idx):
		return false
	if not allow_during_sequence and is_in_active_combat_sequence():
		_pending_limit_break_leader = leader
		return false

	_is_limit_break_running = true
	_limit_break_tiers_used.append(next_idx)
	if not is_transformation_unlocked(trans.form_name):
		unlock_transformation(trans.form_name)
	transform_to(next_idx, allow_during_sequence)

	# Regla anti-injusticia: el desfavorecido despierta su forma pero NUNCA alcanza ni sobrepasa al líder (tope 78%)
	if leader and is_instance_valid(leader) and leader.get("current_np") != null:
		var leader_np: float = float(leader.get("current_np"))
		if leader_np > 0.0:
			var max_catchup_np: float = maxf(leader_np * 0.78, 1000.0)
			if current_np > max_catchup_np:
				current_np = max_catchup_np
				secured_np_threshold_ratio = minf(secured_np_threshold_ratio, clampf((current_np * 0.70) / maxf(get_active_max_np(), 1.0), 0.10, 0.50))

	current_ki = minf(current_ki + 10.0, get_max_ki())
	_notify_stats()
	var dd_lb: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_lb and dd_lb.has_method("play_dramatic_limit_break_transformation"):
		dd_lb.play_dramatic_limit_break_transformation(self, trans)
	var c_lbl: String = character_data.character_name if character_data else name
	_log_combat_event("🔥 ¡DESPERTAR LÍMITE! %s activa %s por brecha de poder (+10 Ki)" % [c_lbl, trans.form_name], "warning")
	_is_limit_break_running = false
	return true

func trigger_comeback_zenkai() -> void:
	if is_match_over:
		return
	if not is_in_zenkai_state:
		is_in_zenkai_state = true
		is_comeback_zenkai = true
		comeback_zenkai_timer = COMEBACK_ZENKAI_DURATION_SEC
		zenkai_source = "comeback"
		emit_signal("zenkai_activated", "comeback")
		if is_in_active_combat_sequence():
			if character_data:
				current_ki = minf(current_ki + 35.0, get_max_ki())
			_update_aura_visuals()
			_pending_zenkai_dramatic_source = "comeback"
		else:
			_on_zenkai_dramatic_trigger("comeback")
		_notify_stats()
		_check_transformation_unlocks()
		var c_name: String = character_data.character_name if character_data else name
		_log_combat_event("🔥 ¡FURIA ZENKAI COMEBACK (%s)! Ventana épica de %.0fs — REMONTADA LISTA" % [c_name, COMEBACK_ZENKAI_DURATION_SEC], "warning")
		print("[CharacterInstance] %s: ¡ZENKAI COMEBACK ACTIVADO! Ventana de %.0fs para liquidar." % [c_name, COMEBACK_ZENKAI_DURATION_SEC])


func _on_zenkai_dramatic_trigger(source: String) -> void:
	if character_data:
		current_ki = minf(current_ki + 35.0, get_max_ki())
	_update_aura_visuals()
	var dd_z: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_z and is_player and dd_z.has_method("show_center_prompt"):
		dd_z.show_center_prompt("¡HAZ EL REMATE ZENKAI!", "LANZA UN SUPER PARA K.O.", Color(1.0, 0.88, 0.18), 1.20, 3)
	if dd_z and dd_z.has_method("play_dramatic_zenkai_event"):
		dd_z.play_dramatic_zenkai_event(self, source)
	else:
		var z_col: Color = Color(1.0, 0.24, 0.12, 0.95) if source == "comeback" else Color(1.0, 0.86, 0.16, 0.95)
		play_character_action_audio("common.furia_activate" if source == "comeback" else "common.zenkai_activate", false)
		ZenkaiVFXManager.spawn_zenkai_explosion(get_tree(), global_position + Vector3(0.0, 0.9, 0.0), 4, z_col, true)


func _tick_deferred_sequence_events(delta: float) -> void:
	if is_match_over or is_in_active_combat_sequence() or is_knocked_back or is_ballistic_launch or Engine.time_scale < 0.85:
		_free_phase_settle_timer = 0.0
		return
	if _pending_limit_break_leader == null and _pending_zenkai_dramatic_source == "":
		_free_phase_settle_timer = 0.0
		return
	_free_phase_settle_timer += delta
	if _free_phase_settle_timer < 0.45:
		return
	_free_phase_settle_timer = 0.0

	if _pending_limit_break_leader != null:
		var leader_ref: Node3D = _pending_limit_break_leader
		_pending_limit_break_leader = null
		if is_instance_valid(leader_ref):
			var leader_np: float = float(leader_ref.get("current_np")) if leader_ref.get("current_np") != null else current_np
			var max_pair: float = maxf(maxf(current_np, leader_np), 1000.0)
			var behind_ratio: float = (leader_np - current_np) / max_pair
			if behind_ratio >= 0.35:
				trigger_limit_break_transformation(leader_ref)
	elif _pending_zenkai_dramatic_source != "":
		var z_src: String = _pending_zenkai_dramatic_source
		_pending_zenkai_dramatic_source = ""
		if is_in_zenkai_state:
			var dd_z: DramaticDirector = DramaticDirector.get_active(get_tree())
			if dd_z and dd_z.has_method("play_dramatic_zenkai_event"):
				dd_z.play_dramatic_zenkai_event(self, z_src)


func _tick_dramatic_buffs(delta: float) -> void:
	if active_dramatic_buffs.is_empty():
		return
	if active_dramatic_buffs.has("ki_drain_per_sec"):
		var k_drain: float = float(active_dramatic_buffs["ki_drain_per_sec"].get("value", 0.0)) * delta
		if k_drain > 0.0:
			if current_ki > k_drain:
				current_ki -= k_drain
				_notify_stats()
			else:
				current_ki = 0.0
				current_np = maxf(100.0, current_np - 120.0 * delta)
				_notify_stats()
	_expired_buff_keys.clear()
	for k in active_dramatic_buffs.keys():
		var entry: Dictionary = active_dramatic_buffs[k]
		var rem: float = float(entry.get("remaining", 0.0)) - delta
		if rem <= 0.0:
			_expired_buff_keys.append(String(k))
		else:
			entry["remaining"] = rem
	if not _expired_buff_keys.is_empty():
		for k_exp in _expired_buff_keys:
			active_dramatic_buffs.erase(k_exp)
		emit_signal("dramatic_buffs_changed")


func apply_dramatic_event_bonus(event: Resource) -> void:
	if not event or not ("bonus_mods" in event):
		return
	var mods: Dictionary = event.bonus_mods
	var is_perm: bool = bool(event.is_permanent_bonus) if ("is_permanent_bonus" in event) else false
	var dur: float = float(event.bonus_duration_sec) if ("bonus_duration_sec" in event) else 15.0
	var lbl: String = String(event.bonus_label) if ("bonus_label" in event) else ""
	var eff_text: String = String(event.bonus_effect_text) if ("bonus_effect_text" in event) else ""
	var col: Color = event.bonus_color if ("bonus_color" in event) else Color(0.2, 0.9, 1.0)

	for mod_key in mods.keys():
		var k: String = String(mod_key)
		var v: float = float(mods[mod_key])
		if k == "instant_ki":
			if character_data:
				current_ki = minf(current_ki + v, get_max_ki())
				_notify_stats()
		elif k == "instant_bp":
			increase_np(v)
		elif is_perm:
			if k == "furia_threshold":
				if permanent_dramatic_bonuses.has(k):
					permanent_dramatic_bonuses[k] = minf(float(permanent_dramatic_bonuses[k]), v)
				else:
					permanent_dramatic_bonuses[k] = v
			else:
				permanent_dramatic_bonuses[k] = float(permanent_dramatic_bonuses.get(k, 1.0)) * v
		else:
			active_dramatic_buffs[k] = {
				"value": v,
				"remaining": maxf(dur, 1.0),
				"label": lbl,
				"effect": eff_text,
				"color": col
			}
	if is_perm and lbl != "":
		var already_logged: bool = false
		for p_e in permanent_dramatic_entries:
			if String(p_e.get("label", "")) == lbl:
				already_logged = true
				break
		if not already_logged:
			permanent_dramatic_entries.append({
				"label": lbl,
				"effect": eff_text,
				"color": col
			})
	emit_signal("dramatic_buffs_changed")
	_notify_stats()


func get_dramatic_modifier(key: String, default_val: float = 1.0) -> float:
	var res: float = default_val
	if key == "furia_threshold":
		if permanent_dramatic_bonuses.has(key):
			res = minf(res, float(permanent_dramatic_bonuses[key]))
		if active_dramatic_buffs.has(key):
			var b_entry: Dictionary = active_dramatic_buffs[key]
			res = minf(res, float(b_entry.get("value", default_val)))
		return res
	if permanent_dramatic_bonuses.has(key):
		res *= float(permanent_dramatic_bonuses[key])
	if active_dramatic_buffs.has(key):
		var a_entry: Dictionary = active_dramatic_buffs[key]
		res *= float(a_entry.get("value", 1.0))
	return res


func get_active_buff_summary() -> String:
	if active_dramatic_buffs.is_empty():
		return ""
	var best_lbl: String = ""
	var best_rem: float = 0.0
	for entry_v in active_dramatic_buffs.values():
		if entry_v is Dictionary:
			var d: Dictionary = entry_v
			var l: String = String(d.get("label", ""))
			var r: float = float(d.get("remaining", 0.0))
			if l != "" and r > best_rem:
				best_lbl = l
				best_rem = r
	if best_lbl == "":
		return ""
	return "%s (%ds)" % [best_lbl, int(ceilf(best_rem))]


func get_active_buff_color() -> Color:
	if active_dramatic_buffs.is_empty():
		return Color(0.2, 0.9, 1.0)
	for entry_v in active_dramatic_buffs.values():
		if entry_v is Dictionary:
			var d: Dictionary = entry_v
			if d.has("color"):
				return d["color"] as Color
	return Color(0.2, 0.9, 1.0)


func get_dramatic_hud_text() -> String:
	var temp_line: String = ""
	if not active_dramatic_buffs.is_empty():
		var best_lbl: String = ""
		var best_eff: String = ""
		var best_rem: float = 0.0
		for entry_v in active_dramatic_buffs.values():
			if entry_v is Dictionary:
				var d: Dictionary = entry_v
				var l: String = String(d.get("label", ""))
				var r: float = float(d.get("remaining", 0.0))
				if l != "" and r > best_rem:
					best_lbl = l
					best_eff = String(d.get("effect", ""))
					best_rem = r
		if best_lbl != "":
			if best_eff != "":
				temp_line = "★ %s (%ds): %s" % [best_lbl, int(ceilf(best_rem)), best_eff]
			else:
				temp_line = "★ %s (%ds)" % [best_lbl, int(ceilf(best_rem))]

	var perm_line: String = ""
	if not permanent_dramatic_entries.is_empty():
		var parts: Array[String] = []
		for p_entry in permanent_dramatic_entries:
			var p_lbl: String = String(p_entry.get("label", ""))
			var p_eff: String = String(p_entry.get("effect", ""))
			if p_lbl != "":
				parts.append(("∞ %s: %s" % [p_lbl, p_eff]) if p_eff != "" else ("∞ %s" % p_lbl))
		if not parts.is_empty():
			perm_line = " | ".join(parts)

	if temp_line != "" and perm_line != "":
		return "%s\n%s" % [temp_line, perm_line]
	if temp_line != "":
		return temp_line
	return perm_line


func complete_moment_of_determination() -> void:
	if has_used_determination or is_match_over:
		return
	has_used_determination = true
	if character_data:
		current_ki = minf(current_ki + 45.0, get_max_ki())

	var opp: Node3D = _get_opponent()
	if opp and is_instance_valid(opp):
		var opp_np_v: Variant = opp.get("current_np")
		var opp_np: float = float(opp_np_v) if opp_np_v != null else current_np
		if opp_np > current_np:
			var deficit_bonus: float = (opp_np - current_np) * 0.25
			increase_np(deficit_bonus)

		var my_origin: Node3D = get_parent() as Node3D if is_player else self
		var my_pos: Vector3 = my_origin.global_position if my_origin else global_position
		var opp_pos: Vector3 = opp.global_position
		if my_pos.distance_to(opp_pos) <= 10.0 and opp.has_method("apply_knockback"):
			var push_dir: Vector3 = Vector3(opp_pos.x - my_pos.x, 0.0, opp_pos.z - my_pos.z).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = -global_transform.basis.z
			opp.apply_knockback(push_dir, 22.0)

	trigger_comeback_zenkai()
	var dd: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd:
		dd.play_determination_burst(self)
	_notify_stats()
	_log_combat_event("🔥 ¡MOMENTO DE DETERMINACIÓN! (+45 Ki, +25%% déficit BP, Zenkai Comeback)", "success")

func notify_attack_launched(p_power: Resource) -> void:
	# REQUISITO CANÓNICO: Si se lanza un Super Ataque de Ki durante el Follow-Up Bullet-Time, corta el tiempo
	if is_in_followup_bullet_time:
		var p_name = p_power.power_name.to_lower() if (p_power and "power_name" in p_power) else ""
		if not ("ki blast" in p_name):
			_end_followup_bullet_time(false)

	# Conservar is_in_zenkai_state activo mientras el Super Poder viaja para que el impacto ejecute el K.O. Zenkai.
	# Si era Comeback Zenkai y falla/es bloqueado o esquivado, notify_attack_failed() limpiará el estado.

func notify_attack_failed() -> void:
	is_in_zenkai_state = false
	is_comeback_zenkai = false
	zenkai_source = ""
	_pending_zenkai_dramatic_source = ""
	# Penalización severa por fallar el remate en Comeback:
	# 1. NP cae a la mitad (o un valor mínimo).
	# 2. Ki cae a 0.
	# 3. Estado de penalización por 8 segundos.
	current_np = max(current_np * 0.65, 100.0)
	current_ki = maxf(current_ki, 15.0)
	is_penalized = true
	penalty_timer = 4.5
	_notify_stats()
	print("[CharacterInstance] %s: ¡FALLO DE REMATE! Penalizado (4.5s): BP al 65%% y Ki mínimo 15." % character_data.character_name)

func unlock_transformation(form_name: String) -> void:
	if not unlocked_transformations.has(form_name):
		unlocked_transformations.append(form_name)
		emit_signal("transformation_unlocked", form_name)
		var char_name = character_data.character_name if character_data else name
		_log_combat_event("[TRANSFORMACIÓN] ¡%s ha despertado la transformación %s!" % [char_name, form_name], "success")
		print("[Transformation] %s desbloqueó: %s" % [char_name, form_name])

func is_transformation_unlocked(form_name: String) -> bool:
	return unlocked_transformations.has(form_name)

func get_next_transformation_status() -> Dictionary:
	if not character_data or character_data.transformations.is_empty():
		return {
			"has_next": false,
			"form_name": "",
			"is_unlocked": false,
			"requirement_text": "SIN TRANSFORMACIONES",
			"multiplier": get_transformation_multiplier()
		}
	var current_idx: int = -1
	if current_transformation != null:
		current_idx = character_data.transformations.find(current_transformation)
	var next_idx: int = current_idx + 1
	if next_idx >= character_data.transformations.size():
		return {
			"has_next": false,
			"form_name": "",
			"is_unlocked": false,
			"requirement_text": "FORMA MÁXIMA ALCANZADA",
			"multiplier": get_transformation_multiplier()
		}
	var next_t: TransformationData = character_data.transformations[next_idx]
	var unlocked: bool = is_transformation_unlocked(next_t.form_name)
	var req_text: String = "LISTO: Pulsa [A / X] o Puños a la Cintura (1.2s)"
	if not unlocked:
		if next_idx == 0:
			req_text = "Alcanza 68% BP en combate o iguala transformación rival en Furia"
		elif next_idx == 1:
			req_text = "En Fase 1: alcanza 78% BP o iguala Fase 2 rival en Furia"
		elif next_idx == 2:
			req_text = "Alcanza Estado Zenkai (Dominio o Comeback)"
		else:
			req_text = "En Fase 3+: alcanza Estado Zenkai o 75% Umbral BP"
	return {
		"has_next": true,
		"form_name": next_t.form_name,
		"is_unlocked": unlocked,
		"requirement_text": req_text,
		"multiplier": next_t.np_multiplier
	}


func _check_transformation_unlocks() -> void:
	if not character_data or character_data.transformations.is_empty():
		return
	
	var mult: float = get_transformation_multiplier()
	var active_max: float = character_data.max_np * mult
	var climb_ratio: float = current_np / maxf(1.0, active_max)
	
	var opp = _get_opponent()
	var opp_np: float = opp.get("current_np") if (opp and is_instance_valid(opp) and opp.get("current_np") != null) else current_np
	var opp_t_idx: int = int(opp.get("current_transformation_index")) if (opp and is_instance_valid(opp) and opp.get("current_transformation_index") != null) else -1
	var behind_ratio: float = (opp_np - current_np) / maxf(maxf(opp_np, current_np), 1.0)
	var is_lagging_behind: bool = is_in_furia or (behind_ratio >= 0.40)
	
	# Desbloqueo Fase 1 (SSJ): por escalar NP combatiente (>= 68% máx) o Despertar Límite si el rival ya transformó
	var form_1: String = character_data.transformations[0].form_name
	if not is_transformation_unlocked(form_1):
		if climb_ratio >= 0.68 or (is_lagging_behind and opp_t_idx >= 0):
			unlock_transformation(form_1)
	
	# Desbloqueo Fase 2 (Super Vegeta / SSJ2): escalando en Fase 1+ (>= 78%) o Despertar Límite si el rival ya alcanzó Fase 2
	if character_data.transformations.size() > 1:
		var form_2: String = character_data.transformations[1].form_name
		if not is_transformation_unlocked(form_2):
			if current_transformation != null and (climb_ratio >= 0.78 or (is_lagging_behind and opp_t_idx >= 1)):
				unlock_transformation(form_2)
				
	# Desbloqueo Fase 3 (SSB / Forma Divina):
	# Se activa exclusivamente al alcanzar el Estado Zenkai
	if character_data.transformations.size() > 2:
		var form_3: String = character_data.transformations[2].form_name
		if not is_transformation_unlocked(form_3):
			if is_in_zenkai_state:
				unlock_transformation(form_3)

	# Desbloqueo Fase 4 (Cúspide x8.0: Ultra Instinto / Ultra Ego):
	# Se activa tras transformar en Fase 3+ con Estado Zenkai o umbral irreversible >= 75%
	if character_data.transformations.size() > 3:
		var form_4: String = character_data.transformations[3].form_name
		if not is_transformation_unlocked(form_4):
			if current_transformation_index >= 2 and (is_in_zenkai_state or secured_np_threshold_ratio >= 0.75):
				unlock_transformation(form_4)

func transform_to(index: int, allow_during_sequence: bool = false) -> void:
	if not allow_during_sequence and is_in_active_combat_sequence():
		return
	if index >= 0 and index < character_data.transformations.size():
		var trans = character_data.transformations[index]
		if not is_transformation_unlocked(trans.form_name):
			var char_name = character_data.character_name if character_data else name
			print("[Transformation] %s intentó transformarse en %s pero AÚN NO ESTÁ DESBLOQUEADA." % [char_name, trans.form_name])
			_log_combat_event("[TRANSFORMACIÓN] %s bloqueada. ¡Aumenta tu furia en combate para despertarla!" % trans.form_name, "warning")
			return

		var prev_mult: float = _active_np_multiplier if _active_np_multiplier > 0.0 else 1.0
		current_transformation = trans
		current_transformation_index = index
		var new_mult: float = trans.np_multiplier if trans.np_multiplier > 0.0 else 1.0
		_active_np_multiplier = new_mult
		var old_np: float = current_np
		var ratio_mult: float = new_mult / prev_mult
		current_np = clampf(current_np * ratio_mult, 1000.0, get_active_max_np())
		# Mantener piso flexible al transformar para que el BP siga bajando al recibir golpes
		secured_np_threshold_ratio = minf(secured_np_threshold_ratio, 0.25)
		var ki_restore: float = float(trans.ki_transform_restore) if trans.get("ki_transform_restore") != null else 25.0
		if not _is_limit_break_running and ki_restore > 0.0:
			current_ki = minf(current_ki + ki_restore, get_max_ki())

		# Desbloquear técnicas de esta fase
		for power in character_data.powers:
			if power.unlock_requirement_transformation == trans.form_name:
				if not unlocked_powers.has(power.power_name):
					unlocked_powers.append(power.power_name)
					emit_signal("power_unlocked", power.power_name)

		emit_signal("transformed", trans)
		if trans.get("body_model_path") != null and trans.body_model_path != "":
			_swap_body_mesh_for_path(trans.body_model_path)
		_notify_stats()
		_update_aura_visuals()
		_spawn_bp_delta_popup(current_np - old_np, "¡%s x%.1f!" % [trans.form_name.to_upper(), new_mult])

		var opp: Node3D = _get_opponent()
		if opp and is_instance_valid(opp):
			check_zenkai_conditions(opp.current_np)
			if opp.has_method("check_zenkai_conditions"):
				opp.check_zenkai_conditions(current_np)

		# Feedback cinemático y onda expansiva de transformación
		if procedural_animator and procedural_animator.has_method("trigger_transformation_roar"):
			procedural_animator.trigger_transformation_roar()
		if procedural_animator and procedural_animator.has_method("set_transformation_form"):
			var anim_lib: String = String(trans.get("anim_library_path")) if (trans and trans.get("anim_library_path") != null) else ""
			procedural_animator.set_transformation_form(trans.form_name, anim_lib)
		var has_bio: bool = bool(trans.get("has_bio_lightning")) if (trans and trans.get("has_bio_lightning") != null) else false
		ZenkaiVFXManager.spawn_zenkai_explosion(get_tree(), global_position + Vector3(0.0, 0.9, 0.0), 3, trans.aura_color, has_bio)
		_spawn_melee_shockwave(global_position + Vector3(0, 1.0, 0))
		var dd_trans: DramaticDirector = DramaticDirector.get_active(get_tree())
		if dd_trans:
			dd_trans.play_dramatic_transformation(self, trans)
		var trans_suffix: String = "kaioken" if "kaioken" in trans.form_name.to_lower() else "transform_ssj"
		play_character_action_audio(trans_suffix, true)
		play_character_action_audio("common.aura_burst", false)
		var char_name = character_data.character_name if character_data else name
		_log_combat_event("[TRANSFORMACIÓN] ¡%s se ha transformado en %s! (NP x%.1f -> BP %s)" % [char_name, trans.form_name, new_mult, _format_bp_number(int(current_np))], "success")

func revert_to_base() -> void:
	if current_transformation == null:
		return
	var char_name = character_data.character_name if character_data else ""
	# Excepción canónica: personajes como Freezer no se destransforman por agotamiento de Ki
	if char_name == "Freezer" or char_name == "Frieza":
		return
	print("[CharacterInstance] %s: ¡Ki agotado! Destransformación forzada al estado base." % char_name)
	var prev_mult: float = _active_np_multiplier if _active_np_multiplier > 0.0 else 1.0
	current_transformation = null
	current_transformation_index = -1
	_active_np_multiplier = 1.0
	var old_np: float = current_np
	if prev_mult > 1.0:
		current_np = clampf(current_np / prev_mult, 1000.0, get_active_max_np())
	current_ki = minf(current_ki, get_max_ki())
	secured_np_threshold_ratio = minf(secured_np_threshold_ratio, 0.25)
	emit_signal("transformed", null)
	if character_data and character_data.body_model_path != "":
		_swap_body_mesh_for_path(character_data.body_model_path)
	var dd_rev: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_rev:
		dd_rev.restore_npc_hair_tint(self)
	_notify_stats()
	_update_aura_visuals()
	_revert_zenkai_grace_timer = 6.0
	if absf(current_np - old_np) >= 50.0:
		_spawn_bp_delta_popup(current_np - old_np, "FORMA BASE")
	var opp: Node3D = _get_opponent()
	if opp and is_instance_valid(opp):
		check_zenkai_conditions(opp.current_np)
		if opp.has_method("check_zenkai_conditions"):
			opp.check_zenkai_conditions(current_np)

func _process_power_cooldowns(delta: float) -> void:
	if _revert_zenkai_grace_timer > 0.0:
		_revert_zenkai_grace_timer = maxf(0.0, _revert_zenkai_grace_timer - delta)
	if global_super_recovery_timer > 0.0:
		global_super_recovery_timer = maxf(0.0, global_super_recovery_timer - delta)
	if is_comeback_zenkai and comeback_zenkai_timer > 0.0:
		if not is_charging_super and not is_firing_beam and not is_in_beam_sequence and not is_in_bullet_time:
			comeback_zenkai_timer -= delta
			if comeback_zenkai_timer <= 0.0:
				is_comeback_zenkai = false
				is_in_zenkai_state = false
				zenkai_source = ""
				_notify_stats()
				_log_combat_event("⏳ Ventana de Zenkai Comeback expirada.", "info")
	if _power_cooldowns.is_empty():
		return
	var expired: Array[String] = []
	for k in _power_cooldowns.keys():
		var rem: float = float(_power_cooldowns[k]) - delta
		if rem <= 0.0:
			expired.append(String(k))
		else:
			_power_cooldowns[k] = rem
	for ek in expired:
		_power_cooldowns.erase(ek)


func get_power_by_name(tech_name: String) -> PowerData:
	if not character_data or character_data.powers.is_empty():
		return null
	var low: String = tech_name.to_lower()
	for p in character_data.powers:
		if p and p.power_name.to_lower() == low:
			return p
	return null


func get_power_cooldown_remaining(power_name: String) -> float:
	return float(_power_cooldowns.get(power_name.to_lower(), 0.0))


func start_power_cooldown(tech_name: String) -> void:
	var p: PowerData = get_power_by_name(tech_name)
	var cd: float = float(p.cooldown_sec) if (p and p.get("cooldown_sec") != null) else 7.0
	if cd > 0.0:
		if is_in_zenkai_state:
			cd *= 0.55
		_power_cooldowns[tech_name.to_lower()] = cd
	global_super_recovery_timer = GLOBAL_SUPER_RECOVERY_SEC


static func super_charge_power_mult(charge_ratio: float) -> float:
	var t: float = clampf(charge_ratio, 0.55, 1.35)
	if t <= 1.0:
		return lerpf(0.62, 1.0, (t - 0.55) / 0.45)
	return lerpf(1.0, 1.25, (t - 1.0) / 0.35)


static func is_heavy_super_name(tech_name: String) -> bool:
	var low: String = tech_name.to_lower()
	return ("final flash" in low) or ("final explosion" in low) or ("gamma" in low) or ("genkidama" in low) or ("big bang" in low) or ("super kamehameha" in low)


func note_melee_super_meter(landed_hit: bool) -> void:
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	var gain: float = float(cfg.super_meter_per_hit_landed) if landed_hit else float(cfg.super_meter_per_hit_taken)
	super_meter = clampf(super_meter + gain, 0.0, 100.0)


func super_meter_threshold(power: Resource) -> float:
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	if power == null:
		return float(cfg.super_meter_base_open)
	var tech: String = String(power.power_name)
	return float(cfg.super_meter_heavy_open) if is_heavy_super_name(tech) else float(cfg.super_meter_base_open)


func super_meter_spend(power: Resource) -> float:
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	if power == null:
		return float(cfg.super_meter_base_spend)
	return float(cfg.super_meter_heavy_spend) if is_heavy_super_name(String(power.power_name)) else float(cfg.super_meter_base_spend)


func super_meter_factor(power: Resource, allow_below: bool) -> float:
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	var floor_v: float = float(cfg.super_meter_potency_floor)
	if is_in_zenkai_state and power != null and bool(power.get("is_finisher")):
		return 1.0
	var threshold: float = super_meter_threshold(power)
	var meter_now: float = 100.0 if (is_in_zenkai_state and power != null and bool(power.get("is_finisher"))) else super_meter
	if meter_now + 0.01 < threshold:
		return floor_v if allow_below else 0.0
	var span: float = maxf(100.0 - threshold, 1.0)
	var u: float = clampf((meter_now - threshold) / span, 0.0, 1.0)
	return lerpf(floor_v, 1.0, u)


func consume_super_meter(power: Resource, allow_below: bool) -> float:
	var factor: float = super_meter_factor(power, allow_below)
	if factor <= 0.0 and not allow_below:
		return 0.0
	var spend: float = super_meter_spend(power)
	super_meter = clampf(super_meter - spend, 0.0, 100.0)
	super_meter_waived = false
	return factor if factor > 0.0 else float(KiEconomyConfig.get_default().super_meter_potency_floor)


func get_super_charge_full_sec(tech_name: String) -> float:
	var lookup: String = tech_name
	match tech_name:
		"galick_ho":
			lookup = "Galick Ho"
		"big_bang":
			lookup = "Big Bang Attack"
		"final_flash":
			lookup = "Final Flash"
		"kamehameha":
			lookup = "Super Kamehameha" if is_in_zenkai_state else "Kamehameha"
		"genkidama":
			lookup = "Genkidama"
	var power: PowerData = get_power_by_name(lookup)
	if power == null and character_data and character_data.powers:
		for p in character_data.powers:
			if p and String(p.gesture_trigger) == tech_name:
				power = p
				break
	if power and power.get("charge_duration_sec") != null:
		return maxf(float(power.charge_duration_sec), 0.6)
	return 1.8


func is_power_usable(power: Resource) -> bool:
	if power == null:
		return false
	var is_ki_blast: bool = String(power.gesture_trigger).to_lower() == "ki_blast"
	var opp: Node3D = _get_opponent()
	var is_counter_clash: bool = opp != null and is_instance_valid(opp) and bool(opp.get("is_in_beam_sequence"))
	var meter_open: bool = is_ki_blast or is_counter_clash or super_meter_waived or bool(get("is_in_followup_bullet_time")) or (is_in_zenkai_state and bool(power.get("is_finisher"))) or super_meter + 0.01 >= super_meter_threshold(power)
	if not is_ki_blast and not meter_open:
		return false

	# Anti-spam: cooldown individual + ventana global post-Súper (3.0s), exento para Ki Blast o contraataque en Beam Clash
	if not is_ki_blast and not is_counter_clash:
		if global_super_recovery_timer > 0.0:
			return false
		if get_power_cooldown_remaining(power.power_name) > 0.0:
			return false

	# En Estado Zenkai se exime bloqueo de transformación / acto mínimo para permitir Finisher
	if is_in_zenkai_state:
		return true

	# 1. ¿Está desbloqueado o es técnica base?
	var is_unlocked = unlocked_powers.has(power.power_name) or power.unlock_requirement_transformation == ""
	if not is_unlocked:
		return false
	# 2. ¿Prohibido en esta forma?
	if current_transformation and power.forbidden_transformations.has(current_transformation.form_name):
		return false
	# 3. Umbral mínimo de Acto (min_np_ratio) en Forma Base para progresión In Crescendo
	var min_ratio: float = float(power.min_np_ratio) if power.get("min_np_ratio") != null else 0.0
	if min_ratio > 0.0 and not is_ki_blast and not is_counter_clash and current_transformation == null:
		var np_ratio: float = current_np / maxf(get_active_max_np(), 1.0)
		if np_ratio < min_ratio:
			return false
	return true


func get_power_block_reason(power: Resource) -> String:
	if power == null:
		return "Técnica no disponible"
	var is_ki_blast: bool = String(power.gesture_trigger).to_lower() == "ki_blast"
	var opp: Node3D = _get_opponent()
	var is_counter_clash: bool = opp != null and is_instance_valid(opp) and bool(opp.get("is_in_beam_sequence"))
	if not is_ki_blast and not is_counter_clash and not super_meter_waived and not bool(get("is_in_followup_bullet_time")):
		if not (is_in_zenkai_state and bool(power.get("is_finisher"))) and super_meter + 0.01 < super_meter_threshold(power):
			return "⚡ %s se gana peleando (%d/%d)" % [power.power_name, int(super_meter), int(super_meter_threshold(power))]
	if not is_ki_blast and not is_counter_clash:
		if global_super_recovery_timer > 0.0:
			return "⏳ Recuperación post-Super: %.1fs" % global_super_recovery_timer
		var rem_cd: float = get_power_cooldown_remaining(power.power_name)
		if rem_cd > 0.0:
			return "⏳ %s en enfriamiento: %.1fs" % [power.power_name, rem_cd]
	if is_in_zenkai_state:
		return ""
	var is_unlocked: bool = unlocked_powers.has(power.power_name) or power.unlock_requirement_transformation == ""
	if not is_unlocked:
		return "🔒 %s requiere %s" % [power.power_name, power.unlock_requirement_transformation]
	if current_transformation and power.forbidden_transformations.has(current_transformation.form_name):
		return "🚫 %s prohibido en %s" % [power.power_name, current_transformation.form_name]
	var min_ratio: float = float(power.min_np_ratio) if power.get("min_np_ratio") != null else 0.0
	if min_ratio > 0.0 and not is_ki_blast and not is_counter_clash and current_transformation == null:
		var np_ratio: float = current_np / maxf(get_active_max_np(), 1.0)
		if np_ratio < min_ratio:
			return "⚡ %s requiere %.0f%% BP (Acto II+)" % [power.power_name, min_ratio * 100.0]
	return ""


func _shorten_power_hud_name(p_name: String) -> String:
	var low: String = p_name.to_lower()
	if "super kamehameha" in low:
		return "S.Kame"
	if "instant" in low:
		return "I.Kame"
	if "kamehameha" in low:
		return "Kame"
	if "genkidama" in low:
		return "Genki"
	if "galick" in low:
		return "Galick"
	if "big bang" in low:
		return "BigBang"
	if "final flash" in low:
		return "F.Flash"
	if "final explosion" in low:
		return "F.Exp"
	if "gamma" in low:
		return "Gamma"
	return p_name.substr(0, 7)


func get_super_cooldown_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if not character_data or character_data.powers.is_empty():
		return slots
	var np_ratio: float = current_np / maxf(get_active_max_np(), 1.0)
	for p in character_data.powers:
		if p == null or String(p.gesture_trigger).to_lower() == "ki_blast":
			continue
		var unlocked: bool = is_in_zenkai_state or unlocked_powers.has(p.power_name) or p.unlock_requirement_transformation == ""
		if not unlocked:
			continue
		if current_transformation and p.forbidden_transformations.has(current_transformation.form_name) and not is_in_zenkai_state:
			continue
		var rem_cd: float = get_power_cooldown_remaining(p.power_name)
		var min_ratio: float = float(p.min_np_ratio) if p.get("min_np_ratio") != null else 0.0
		var need_meter: float = super_meter_threshold(p)
		var meter_locked: bool = super_meter + 0.01 < need_meter and not (is_in_zenkai_state and bool(p.get("is_finisher")))
		var locked: bool = meter_locked or (not is_in_zenkai_state and current_transformation == null and min_ratio > 0.0 and np_ratio < min_ratio)
		var icon_fn: String = "finisher_lv2.png" if bool(p.get("is_finisher")) else "icon_burst.png"
		if "kamehameha" in String(p.power_name).to_lower() or "galick" in String(p.power_name).to_lower():
			icon_fn = "icon_ki_blast.png"
		slots.append({
			"name": String(p.power_name),
			"short": _shorten_power_hud_name(p.power_name),
			"cd": rem_cd,
			"ready": rem_cd <= 0.05 and not locked,
			"locked": locked,
			"meter": super_meter,
			"meter_need": need_meter,
			"icon": icon_fn
		})
		if slots.size() >= 4:
			break
	return slots


func get_super_cooldowns_hud_text() -> String:
	var slots: Array[Dictionary] = get_super_cooldown_slots()
	if slots.is_empty():
		return ""
	var parts: Array[String] = []
	for s in slots:
		var short_n: String = String(s.get("short", ""))
		var rem_cd: float = float(s.get("cd", 0.0))
		if rem_cd > 0.05:
			parts.append("%s:⌛%.0fs" % [short_n, ceilf(rem_cd)])
		elif bool(s.get("locked", false)):
			parts.append("%s:🔒" % short_n)
		else:
			parts.append("%s:✓" % short_n)
	var joined: String = " ".join(parts)
	if global_super_recovery_timer > 0.05:
		return "⏳%.1fs | %s" % [global_super_recovery_timer, joined]
	return joined

func execute_finisher_hit(power: Resource) -> void:
	if power and power.is_finisher:
		var opp: Node3D = _get_opponent()
		var p_name: String = power.power_name if "power_name" in power else "Finisher"
		trigger_zenkai_match_finish(self, opp, p_name)


func trigger_zenkai_match_finish(winner: Node3D, loser: Node3D, tech_name: String) -> void:
	if is_match_over:
		return
	Engine.time_scale = 1.0
	is_match_over = true
	is_charging_super = false
	is_firing_beam = false
	if cached_ai_controller and is_instance_valid(cached_ai_controller):
		cached_ai_controller.set("enabled", false)

	if loser and is_instance_valid(loser):
		loser.set("is_match_over", true)
		loser.set("is_charging_super", false)
		loser.set("is_firing_beam", false)
		loser.set("current_ki", 0.0)
		if loser.has_method("stop_charging_super"):
			loser.stop_charging_super()
		var loser_ai: Node = loser.get("cached_ai_controller")
		if loser_ai and is_instance_valid(loser_ai):
			loser_ai.set("enabled", false)
		var knock_dir: Vector3 = (loser.global_position - global_position).normalized()
		if knock_dir.length_squared() < 0.01:
			knock_dir = Vector3.BACK
		if loser.has_method("start_ragdoll"):
			loser.start_ragdoll(knock_dir * 16.0)
		loser.set("ragdoll_recovery_timer", -1.0)
		if loser.has_method("_notify_stats"):
			loser._notify_stats()

	var w_name: String = character_data.character_name if character_data else name
	if winner and is_instance_valid(winner) and winner.get("character_data"):
		var w_data: Resource = winner.get("character_data")
		if w_data and "character_name" in w_data:
			w_name = w_data.character_name
	if loser and is_instance_valid(loser):
		ZenkaiVFXManager.spawn_zenkai_explosion(get_tree(), loser.global_position + Vector3(0.0, 0.9, 0.0), 5, Color(1.0, 0.85, 0.25, 1.0), true)
	emit_signal("game_finished", w_name)
	emit_signal("match_finished", winner, loser, tech_name)
	play_character_action_audio("common.ko_finisher", false)
	if winner and is_instance_valid(winner) and winner.has_method("play_character_action_audio"):
		winner.play_character_action_audio("victory", true)

	# Limpiar domos melee activos y proyectiles en vuelo al concluir el combate
	is_in_bullet_time = false
	is_in_followup_bullet_time = false
	if active_target_dome and is_instance_valid(active_target_dome):
		active_target_dome.queue_free()
		active_target_dome = null
	var tree_fin: SceneTree = get_tree()
	var dd_fin: DramaticDirector = DramaticDirector.get_active(tree_fin)
	var finish_delay: float = 2.4
	if dd_fin:
		finish_delay = dd_fin.play_dramatic_finish(winner, loser, tech_name)
	else:
		_spawn_zenkai_finish_banner(winner, loser, tech_name)

	if tree_fin:
		for proj in tree_fin.get_nodes_in_group("ki_projectiles"):
			if is_instance_valid(proj):
				proj.queue_free()
		var player_node: Node3D = self if is_player else (loser if (loser and bool(loser.get("is_player"))) else winner)
		var res_timer: SceneTreeTimer = tree_fin.create_timer(finish_delay, true, false, true)
		res_timer.timeout.connect(func() -> void:
			if is_instance_valid(self) and get_tree():
				MatchResultScreen.spawn_result_screen(get_tree(), winner, loser, tech_name, player_node)
		)


func _spawn_zenkai_finish_banner(winner: Node3D, _loser: Node3D, tech_name: String) -> void:
	var tree: SceneTree = get_tree()
	if not tree:
		return
	var cam: Camera3D = _get_player_xr_camera()
	if not cam or not is_instance_valid(cam):
		return

	var w_name: String = character_data.character_name if character_data else name
	if winner and is_instance_valid(winner) and winner.get("character_data"):
		var w_data: Resource = winner.get("character_data")
		if w_data and "character_name" in w_data:
			w_name = w_data.character_name

	var banner := Label3D.new()
	banner.name = "ZenkaiMatchFinishBanner"
	banner.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	banner.no_depth_test = true
	banner.render_priority = 120
	banner.pixel_size = 0.0015
	banner.font_size = 28
	banner.outline_size = 10
	banner.outline_modulate = Color(0.0, 0.0, 0.0, 0.96)
	var winner_is_player: bool = (winner == self and is_player) or (winner != null and is_instance_valid(winner) and bool(winner.get("is_player")))
	banner.modulate = Color(1.0, 0.88, 0.15) if winner_is_player else Color(1.0, 0.22, 0.25)
	banner.text = "🏆 ¡K.O. ZENKAI DEFINITIVO! 🏆\nGANADOR: %s\nTécnica Final: %s\n[Usa el Menú (☰) para Reiniciar Combate]" % [w_name.to_upper(), tech_name.to_upper()]

	cam.add_child(banner)
	banner.position = Vector3(0.0, 0.08, -1.25)

	var finish_timer: SceneTreeTimer = tree.create_timer(8.0)
	finish_timer.timeout.connect(func() -> void:
		if is_instance_valid(banner):
			banner.queue_free()
	)

func _update_aura_visuals(delta: float = 0.0) -> void:
	if aura_node == null or not is_instance_valid(aura_node):
		aura_node = Node3D.new()
		aura_node.name = "CharacterKiAura"
		add_child(aura_node)
		aura_node.position = Vector3.ZERO

		var flame_tex: Texture2D = ZenkaiVFXManager.get_tex("aura_streaks")
		var band_tex: Texture2D = ZenkaiVFXManager.get_tex("aura_band")
		var v_flame_tex: Texture2D = ZenkaiVFXManager.get_tex("aura_v_white")
		var spikes_tex: Texture2D = ZenkaiVFXManager.get_tex("aura_spikes")
		var bolt_4x4_tex: Texture2D = ZenkaiVFXManager.get_tex("lightning_4x4_blue")

		var inner_mi := MeshInstance3D.new()
		inner_mi.name = "AuraInnerMesh"
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var inner_cyl := CylinderMesh.new()
		inner_cyl.top_radius = 0.34
		inner_cyl.bottom_radius = 0.64
		inner_cyl.height = 2.25
		inner_cyl.radial_segments = 24
		inner_cyl.rings = 10
		inner_cyl.cap_top = false
		inner_cyl.cap_bottom = false
		inner_mi.mesh = inner_cyl
		var inner_mat := ShaderMaterial.new()
		inner_mat.shader = ZenkaiAuraShader
		if flame_tex:
			inner_mat.set_shader_parameter("flame_tex", flame_tex)
		if band_tex:
			inner_mat.set_shader_parameter("band_tex", band_tex)
		inner_mat.set_shader_parameter("base_color", Color(0.85, 0.95, 1.0, 0.55))
		inner_mat.set_shader_parameter("core_color", Color(1.0, 0.98, 0.92, 1.0))
		inner_mat.set_shader_parameter("scale", 3.5)
		inner_mi.material_override = inner_mat
		aura_node.add_child(inner_mi)
		inner_mi.position = Vector3(0.0, 1.12, 0.0)
		aura_mesh_ref = inner_mi

		var outer_mi := MeshInstance3D.new()
		outer_mi.name = "AuraOuterMesh"
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var outer_cyl := CylinderMesh.new()
		outer_cyl.top_radius = 0.48
		outer_cyl.bottom_radius = 0.88
		outer_cyl.height = 2.50
		outer_cyl.radial_segments = 24
		outer_cyl.rings = 10
		outer_cyl.cap_top = false
		outer_cyl.cap_bottom = false
		outer_mi.mesh = outer_cyl
		var outer_mat := ShaderMaterial.new()
		outer_mat.shader = ZenkaiAuraShader
		if flame_tex:
			outer_mat.set_shader_parameter("flame_tex", flame_tex)
		if band_tex:
			outer_mat.set_shader_parameter("band_tex", band_tex)
		outer_mat.set_shader_parameter("base_color", Color(0.85, 0.95, 1.0, 0.35))
		outer_mat.set_shader_parameter("core_color", Color(1.0, 0.98, 0.92, 1.0))
		outer_mat.set_shader_parameter("scale", 2.6)
		outer_mi.material_override = outer_mat
		aura_node.add_child(outer_mi)
		outer_mi.position = Vector3(0.0, 1.25, 0.0)
		aura_outer_mesh_ref = outer_mi

		var flame_curve := Curve.new()
		flame_curve.add_point(Vector2(0.0, 0.55))
		flame_curve.add_point(Vector2(0.25, 1.05))
		flame_curve.add_point(Vector2(1.0, 0.75))

		var flame_grad := Gradient.new()
		flame_grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 0.0),
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 1.0, 1.0, 0.85),
			Color(1.0, 1.0, 1.0, 0.0)
		])
		flame_grad.offsets = PackedFloat32Array([0.0, 0.18, 0.72, 1.0])

		var flame_sprites := CPUParticles3D.new()
		flame_sprites.name = "AuraZenkaiFlames"
		var flame_quad := QuadMesh.new()
		flame_quad.size = Vector2(0.90, 1.50)
		var flame_smat := ShaderMaterial.new()
		flame_smat.shader = ZenkaiAuraParticleShader
		if v_flame_tex:
			flame_smat.set_shader_parameter("particle_tex", v_flame_tex)
		flame_smat.set_shader_parameter("opacity_mult", DEFAULT_AURA_FLAME_ALPHA_MULT)
		flame_smat.set_shader_parameter("fp_center_clear", 0.0)
		flame_quad.material = flame_smat
		flame_sprites.mesh = flame_quad
		flame_sprites.amount = 10
		flame_sprites.lifetime = 0.46
		flame_sprites.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		flame_sprites.emission_ring_radius = 0.62
		flame_sprites.emission_ring_inner_radius = 0.22
		flame_sprites.emission_ring_height = 0.45
		flame_sprites.direction = Vector3.UP
		flame_sprites.spread = 8.0
		flame_sprites.gravity = Vector3(0.0, 2.2, 0.0)
		flame_sprites.initial_velocity_min = 1.6
		flame_sprites.initial_velocity_max = 3.2
		flame_sprites.scale_amount_min = 0.75
		flame_sprites.scale_amount_max = 1.25
		flame_sprites.scale_amount_curve = flame_curve
		flame_sprites.color_ramp = flame_grad
		flame_sprites.position = Vector3(0.0, 0.55, 0.0)
		flame_sprites.emitting = true
		aura_node.add_child(flame_sprites)
		aura_sparks_ref = flame_sprites
		_aura_active_flame_tex_key = "aura_v_white"

		var spikes_grad := Gradient.new()
		spikes_grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 0.0),
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 1.0, 1.0, 0.0)
		])
		spikes_grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])

		var spike_sprites := CPUParticles3D.new()
		spike_sprites.name = "AuraZenkaiChargeSpikes"
		var spike_quad := QuadMesh.new()
		spike_quad.size = Vector2(1.15, 1.25)
		var spike_mat := ShaderMaterial.new()
		spike_mat.shader = ZenkaiAuraParticleShader
		if spikes_tex:
			spike_mat.set_shader_parameter("particle_tex", spikes_tex)
		spike_mat.set_shader_parameter("opacity_mult", DEFAULT_AURA_FLAME_ALPHA_MULT)
		spike_mat.set_shader_parameter("fp_center_clear", 0.0)
		spike_quad.material = spike_mat
		spike_sprites.mesh = spike_quad
		spike_sprites.amount = 6
		spike_sprites.lifetime = 0.38
		spike_sprites.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		spike_sprites.emission_ring_radius = 0.52
		spike_sprites.emission_ring_inner_radius = 0.18
		spike_sprites.emission_ring_height = 0.25
		spike_sprites.direction = Vector3.UP
		spike_sprites.spread = 12.0
		spike_sprites.gravity = Vector3(0.0, 1.4, 0.0)
		spike_sprites.initial_velocity_min = 0.8
		spike_sprites.initial_velocity_max = 1.9
		spike_sprites.scale_amount_min = 0.85
		spike_sprites.scale_amount_max = 1.25
		spike_sprites.color_ramp = spikes_grad
		spike_sprites.position = Vector3(0.0, 0.35, 0.0)
		spike_sprites.emitting = false
		aura_node.add_child(spike_sprites)
		aura_charge_spikes_ref = spike_sprites

		var lightning_sprites := CPUParticles3D.new()
		lightning_sprites.name = "AuraZenkaiLightning"
		var bolt_quad := QuadMesh.new()
		bolt_quad.size = Vector2(0.85, 0.85)
		var bolt_mat := StandardMaterial3D.new()
		bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bolt_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		bolt_mat.billboard_keep_scale = true
		bolt_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bolt_mat.particles_anim_h_frames = 4
		bolt_mat.particles_anim_v_frames = 4
		bolt_mat.particles_anim_loop = true
		bolt_mat.vertex_color_use_as_albedo = true
		if bolt_4x4_tex:
			bolt_mat.albedo_texture = bolt_4x4_tex
		bolt_quad.material = bolt_mat
		lightning_sprites.mesh = bolt_quad
		lightning_sprites.amount = 6
		lightning_sprites.lifetime = 0.28
		lightning_sprites.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		lightning_sprites.emission_sphere_radius = 0.78
		lightning_sprites.gravity = Vector3.ZERO
		lightning_sprites.initial_velocity_min = 0.1
		lightning_sprites.initial_velocity_max = 0.4
		lightning_sprites.anim_speed_min = 2.0
		lightning_sprites.anim_speed_max = 3.5
		lightning_sprites.anim_offset_min = 0.0
		lightning_sprites.anim_offset_max = 1.0
		lightning_sprites.position = Vector3(0.0, 1.05, 0.0)
		lightning_sprites.emitting = false
		aura_node.add_child(lightning_sprites)
		aura_lightning_ref = lightning_sprites
		_aura_active_bolt_tex_key = "lightning_4x4_blue"

		var light := OmniLight3D.new()
		light.name = "AuraLight"
		light.shadow_enabled = false
		light.light_color = Color(0.8, 0.9, 1.0)
		light.light_energy = 2.5
		light.omni_range = 3.5
		light.position = Vector3(0.0, 1.2, 0.0)
		aura_node.add_child(light)
		aura_light_ref = light

	aura_node.rotate_y(delta * 0.65)
	if is_instance_valid(aura_outer_mesh_ref):
		aura_outer_mesh_ref.rotate_y(-delta * 1.45)

	var active_max: float = character_data.max_np if character_data else 20000.0
	if current_transformation:
		active_max *= current_transformation.np_multiplier
	var base_np: float = character_data.base_np if character_data else 9000.0
	var base_ki: float = get_max_ki()

	var bp_ratio: float = clampf((current_np - base_np) / maxf(1.0, (active_max - base_np)), 0.0, 1.0)
	var ki_ratio: float = clampf(current_ki / maxf(1.0, base_ki), 0.0, 1.0)

	var power_factor: float = bp_ratio * 0.55 + ki_ratio * 0.45
	if current_transformation:
		power_factor = maxf(power_factor, 0.65)

	var target_scale: float = lerpf(0.75, 1.75, bp_ratio)
	if is_charging_ki:
		target_scale *= 1.38
	elif is_flying_to_opponent:
		target_scale *= 1.22

	if ki_ratio >= 0.88:
		target_scale *= 1.20
	elif ki_ratio <= 0.20:
		var low_factor: float = clampf(ki_ratio / 0.20, 0.0, 1.0)
		target_scale *= lerpf(0.55, 0.85, low_factor)

	aura_node.scale = Vector3.ONE * target_scale

	var target_color: Color = Color(0.75, 0.92, 1.0, 0.45)
	var has_lightning: bool = is_in_furia or is_in_zenkai_state
	var is_divine_form: bool = false
	if current_transformation:
		target_color = current_transformation.aura_color
		if current_transformation.get("has_bio_lightning") != null and bool(current_transformation.get("has_bio_lightning")):
			has_lightning = true
		var fname_up: String = String(current_transformation.form_name).to_upper()
		if "SSB" in fname_up or "BLUE" in fname_up or "INSTINTO" in fname_up or "EGO" in fname_up:
			is_divine_form = true
		if is_in_furia:
			target_color = target_color.lerp(Color(1.0, 0.28, 0.08, target_color.a), 0.35)
	elif is_in_zenkai_state or is_in_furia:
		target_color = Color(1.0, 0.25, 0.1, 0.75)
	elif character_data and "VEGETA" in String(character_data.character_name).to_upper():
		target_color = Color(0.85, 0.35, 1.0, 0.50)

	var active_alpha: float = lerpf(0.14, 0.92, ki_ratio)
	if ki_ratio >= 0.88:
		active_alpha = maxf(active_alpha, 0.85)
		target_color = target_color.lightened(0.18)
	elif ki_ratio <= 0.20:
		var low_t: float = clampf(ki_ratio / 0.20, 0.0, 1.0)
		active_alpha = lerpf(0.06, 0.22, low_t)
		target_color = target_color.lerp(Color(0.45, 0.45, 0.50, 0.18), 0.55)

	if is_charging_ki:
		active_alpha = 1.0
	elif is_player and not is_charging_ki:
		active_alpha = minf(active_alpha, 0.48)
	target_color.a = active_alpha

	var aura_speed: float = lerpf(2.2, 6.8, ki_ratio)
	if ki_ratio >= 0.88:
		aura_speed = 8.0
	elif ki_ratio <= 0.20:
		aura_speed = 1.6
	if is_charging_ki:
		aura_speed = 9.5

	var displacement: float = lerpf(0.04, 0.12, bp_ratio)
	if is_charging_ki:
		displacement = 0.16

	var bio_f: float = 1.0 if has_lightning else 0.0
	var div_f: float = 1.0 if is_divine_form else 0.0

	var op_mult: float = clampf(aura_opacity_mult, 0.0, 1.0)
	var fp_clear: float = clampf(aura_fp_center_clear, 0.0, 1.0)
	var flame_mult: float = clampf(aura_flame_alpha_mult, 0.0, 1.0)
	var bolt_mult: float = clampf(aura_lightning_alpha_mult, 0.0, 1.0)

	if is_instance_valid(aura_mesh_ref) and aura_mesh_ref.material_override is ShaderMaterial:
		var smat := aura_mesh_ref.material_override as ShaderMaterial
		smat.set_shader_parameter("base_color", target_color)
		smat.set_shader_parameter("speed", aura_speed)
		smat.set_shader_parameter("vertex_displacement", displacement)
		smat.set_shader_parameter("has_bio_lightning", bio_f)
		smat.set_shader_parameter("is_divine", div_f)
		smat.set_shader_parameter("opacity_mult", op_mult)
		smat.set_shader_parameter("fp_center_clear", fp_clear)

	if is_instance_valid(aura_outer_mesh_ref) and aura_outer_mesh_ref.material_override is ShaderMaterial:
		var omat := aura_outer_mesh_ref.material_override as ShaderMaterial
		omat.set_shader_parameter("base_color", Color(target_color.r, target_color.g, target_color.b, target_color.a * 0.72))
		omat.set_shader_parameter("speed", aura_speed * 1.25)
		omat.set_shader_parameter("vertex_displacement", displacement * 1.35)
		omat.set_shader_parameter("has_bio_lightning", bio_f)
		omat.set_shader_parameter("is_divine", div_f)
		omat.set_shader_parameter("opacity_mult", op_mult)
		omat.set_shader_parameter("fp_center_clear", fp_clear)

	var desired_flame_key: String = "aura_v_white"
	if is_divine_form:
		desired_flame_key = "aura_v_ssb"
	elif current_transformation != null:
		desired_flame_key = "aura_v_ssj"

	if is_instance_valid(aura_sparks_ref):
		aura_sparks_ref.emitting = flame_mult > 0.005 and (is_charging_ki or current_transformation != null or is_in_furia or is_in_zenkai_state or is_flying_to_opponent)
		var flame_base_a: float = clampf(active_alpha * 0.92, 0.18, 0.95)
		if desired_flame_key == "aura_v_white":
			aura_sparks_ref.color = Color(target_color.r, target_color.g, target_color.b, flame_base_a)
		else:
			var baked_col: Color = Color(1.0, 1.0, 1.0, flame_base_a)
			if is_in_furia:
				baked_col = baked_col.lerp(Color(target_color.r, target_color.g, target_color.b, flame_base_a), 0.25)
			aura_sparks_ref.color = baked_col
		if aura_sparks_ref.mesh and aura_sparks_ref.mesh.material is ShaderMaterial:
			var fmat := aura_sparks_ref.mesh.material as ShaderMaterial
			if desired_flame_key != _aura_active_flame_tex_key:
				var next_flame_tex: Texture2D = ZenkaiVFXManager.get_tex(desired_flame_key)
				if next_flame_tex != null:
					fmat.set_shader_parameter("particle_tex", next_flame_tex)
				_aura_active_flame_tex_key = desired_flame_key
			fmat.set_shader_parameter("opacity_mult", flame_mult)
			fmat.set_shader_parameter("fp_center_clear", fp_clear)

	if is_instance_valid(aura_charge_spikes_ref):
		aura_charge_spikes_ref.emitting = flame_mult > 0.005 and (is_charging_ki or is_flying_to_opponent or is_in_furia or is_in_zenkai_state or current_transformation != null)
		aura_charge_spikes_ref.color = Color(target_color.r, target_color.g, target_color.b, clampf(active_alpha * 0.85, 0.20, 0.95))
		if aura_charge_spikes_ref.mesh and aura_charge_spikes_ref.mesh.material is ShaderMaterial:
			var spmat := aura_charge_spikes_ref.mesh.material as ShaderMaterial
			var spike_a: float = clampf(flame_mult * (0.85 if is_charging_ki else 0.50), 0.0, 1.0)
			spmat.set_shader_parameter("opacity_mult", spike_a)
			spmat.set_shader_parameter("fp_center_clear", fp_clear)

	var desired_bolt_key: String = "lightning_4x4_blue"
	var bolt_tint: Color = Color(0.65, 0.92, 1.0, 0.95)
	if is_in_furia:
		bolt_tint = Color(1.0, 0.78, 0.45, 0.95)
	elif current_transformation != null and not is_divine_form:
		desired_bolt_key = "lightning_4x4_white"
		bolt_tint = Color(1.0, 0.90, 0.42, 0.95)

	if is_instance_valid(aura_lightning_ref):
		aura_lightning_ref.emitting = bolt_mult > 0.005 and has_lightning and (is_charging_ki or current_transformation != null or is_in_furia or is_in_zenkai_state)
		aura_lightning_ref.color = bolt_tint
		if aura_lightning_ref.mesh and aura_lightning_ref.mesh.material is StandardMaterial3D:
			var bmat := aura_lightning_ref.mesh.material as StandardMaterial3D
			if desired_bolt_key != _aura_active_bolt_tex_key:
				var next_bolt_tex: Texture2D = ZenkaiVFXManager.get_tex(desired_bolt_key)
				if next_bolt_tex != null:
					bmat.albedo_texture = next_bolt_tex
				_aura_active_bolt_tex_key = desired_bolt_key
			bmat.albedo_color = Color(1.0, 1.0, 1.0, bolt_mult)

	if is_instance_valid(aura_light_ref):
		aura_light_ref.shadow_enabled = false
		aura_light_ref.light_color = target_color
		var max_form_energy: float = 4.2
		var max_form_range: float = 6.5
		if current_transformation:
			if current_transformation.get("light_energy") != null:
				max_form_energy = float(current_transformation.get("light_energy"))
			if current_transformation.get("light_range") != null:
				max_form_range = float(current_transformation.get("light_range"))
		var light_energy: float = lerpf(0.8, max_form_energy, power_factor)
		if ki_ratio >= 0.88:
			light_energy += 0.8
		elif ki_ratio <= 0.20:
			light_energy = lerpf(0.3, 1.0, ki_ratio / 0.20)
		if is_charging_ki:
			light_energy += 1.2
		aura_light_ref.light_energy = clampf(light_energy, 0.3, 4.5)
		aura_light_ref.omni_range = lerpf(2.2, max_form_range, bp_ratio)

func _notify_stats() -> void:
	emit_signal("stats_changed", current_ki, current_np, is_in_zenkai_state)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var skel = _find_skeleton(child)
		if skel:
			return skel
	return null

func start_flight_to_opponent() -> void:
	var was_followup_chase: bool = is_in_followup_bullet_time
	if is_in_followup_bullet_time:
		var has_fu_ctrl: bool = active_followup_controller != null and is_instance_valid(active_followup_controller)
		is_in_followup_bullet_time = false
		Engine.time_scale = 1.0
		_hide_followup_decision_banner()
		if not has_fu_ctrl:
			combat_chain_depth += 1

	if is_player and not is_target_locked:
		var opp = _get_opponent()
		if opp:
			is_target_locked = true
		else:
			_log_combat_event("⚠️ ¡Debes fijar al rival con la mirada antes de embestir!", "warning")
			var my_origin = get_parent()
			if my_origin:
				for hand in ["LeftHand", "RightHand"]:
					var ctrl = my_origin.get_node_or_null(hand)
					if ctrl and ctrl.has_method("trigger_haptic_pulse"):
						ctrl.trigger_haptic_pulse("haptic", 120.0, 0.65, 0.22, 0.0)
			return
	var opp_f: Node3D = _get_opponent()
	var bp_atk_f: float = maxf(current_np, 100.0)
	var bp_def_f: float = maxf(float(opp_f.get("current_np")) if (opp_f and is_instance_valid(opp_f) and opp_f.get("current_np") != null) else 10000.0, 100.0)
	if opp_f and is_instance_valid(opp_f):
		var my_dpos: Vector3 = get_parent().global_position if (is_player and get_parent()) else global_position
		_dash_initial_dist = maxf(my_dpos.distance_to(opp_f.global_position), 1.0)
	else:
		_dash_initial_dist = 1.0
	velocity = Vector3.ZERO
	is_knocked_back = false
	is_air_brake_active = false
	air_brake_progress = 0.0
	wall_stick_timer = 0.0
	pending_ambush_bonus_hits = 0
	pending_followup_bonus_hits = 0
	pending_followup_damage_mult = 1.0
	is_ambush_dash = false
	var ambush_speed_mult: float = 1.0
	if was_followup_chase and opp_f and is_instance_valid(opp_f):
		var rec_state: String = String(opp_f.get("airborne_recovery_state")) if opp_f.get("airborne_recovery_state") != null else "UNRECOVERED"
		if rec_state == "UNRECOVERED" or rec_state == "DEFENSELESS_CRASH" or bool(opp_f.get("is_defenseless_crash")):
			pending_followup_bonus_hits = 2
			pending_followup_damage_mult = 1.25
			_log_combat_event("⚡ ¡PERSECUCIÓN CON BONUS! Rival sin recuperar (+2 golpes, +25%% daño)", "success")
		else:
			_log_combat_event("⚔️ Rival recuperado a tiempo: Melee normal.", "info")
	if opp_f and is_instance_valid(opp_f) and has_free_melee_opening_against(opp_f):
		var opening_bonus: Dictionary = opp_f.consume_blast_opening_bonus() if opp_f.has_method("consume_blast_opening_bonus") else { "bonus_hits": 1, "speed_mult": 1.35 }
		is_ambush_dash = true
		pending_ambush_bonus_hits = int(opening_bonus.get("bonus_hits", 1))
		ambush_speed_mult = maxf(float(opening_bonus.get("speed_mult", 1.35)), 1.0)
		_log_combat_event("💨 ¡EMBOSCADA DESDE EL HUMO! Melee Dash 0 Ki (+%d golpe)" % pending_ambush_bonus_hits, "success")
	var base_dash_spd: float = clampf(34.0 + maxf(_dash_initial_dist - 15.0, 0.0) * 0.65, 34.0, 68.0)
	flight_speed = clampf(base_dash_spd * sqrt(bp_atk_f / bp_def_f) * ambush_speed_mult, 26.0, 82.0) * get_dramatic_modifier("flight_speed_mult", 1.0)
	_dash_speed_mult = 1.0
	if was_followup_chase and opp_f and is_instance_valid(opp_f):
		var takeoff_pos: Vector3 = get_parent().global_position if (is_player and get_parent()) else global_position
		_spawn_melee_shockwave(takeoff_pos + Vector3.UP * 1.0)
		var opp_pos_fu: Vector3 = opp_f.global_position
		var to_opp_dir: Vector3 = (opp_pos_fu - takeoff_pos)
		to_opp_dir.y = 0.0
		to_opp_dir = to_opp_dir.normalized() if to_opp_dir.length_squared() > 0.01 else -global_transform.basis.z
		# Z-Blink anime a 6.5m del rival en el aire para que el dash final (2.2x) sea claramente visible
		var wait_pos: Vector3 = opp_pos_fu - to_opp_dir * 6.5
		wait_pos.y = maxf(wait_pos.y, get_ground_elevation(wait_pos))
		if is_player and get_parent() is Node3D:
			var orig_fu: Node3D = get_parent() as Node3D
			orig_fu.global_position = wait_pos
			_clamp_to_arena(orig_fu)
		else:
			global_position = wait_pos
			_clamp_to_arena(self)
		_spawn_melee_shockwave(wait_pos + Vector3.UP * 1.0)
		_dash_speed_mult = 2.2
	_flight_elapsed = 0.0
	_flight_best_dist = _dash_initial_dist
	_flight_stall_timer = 0.0
	is_flying_to_opponent = true
	_set_dash_vfx_visible(true)
	_update_aura_visuals()
	play_character_action_audio("common.dash_fly", false, "common.dodge_vanish")
	print("[CharacterInstance] %s: Iniciando vuelo rápido (%.1f m/s)." % [character_data.character_name, flight_speed])

func _stop_flight() -> void:
	is_flying_to_opponent = false
	_dash_speed_mult = 1.0
	_flight_elapsed = 0.0
	_flight_stall_timer = 0.0
	_flight_best_dist = 9999.0
	_set_dash_vfx_visible(false)
	_update_aura_visuals()
	print("[CharacterInstance] %s: Vuelo finalizado a distancia de melee." % character_data.character_name)
	
	# Si somos el jugador, loguear la llegada en el GSS
	if is_player:
		var gss = _get_gesture_tree()
		if gss:
			gss.emit_signal("gesture_logged", "[Melee] ¡Llegada al oponente a distancia de Melee!", "success")
			gss.emit_signal("phase_changed", "DISTANCIA DE MELEE")


func _set_dash_vfx_visible(show_vfx: bool) -> void:
	if not is_player:
		return
	if show_vfx:
		if _dash_vfx_ring == null or not is_instance_valid(_dash_vfx_ring):
			var orig: Node = get_parent()
			var cam: Camera3D = orig.get_node_or_null("XRCamera3D") as Camera3D if orig else null
			if cam:
				_dash_vfx_ring = MeshInstance3D.new()
				_dash_vfx_ring.name = "MeleeDashSpeedLines"
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.65
				cyl.bottom_radius = 1.15
				cyl.height = 1.8
				cyl.radial_segments = 24
				cyl.cap_top = false
				cyl.cap_bottom = false
				_dash_vfx_ring.mesh = cyl
				var mat := StandardMaterial3D.new()
				mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
				mat.blend_mode = StandardMaterial3D.BLEND_MODE_ADD
				mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.albedo_color = Color(0.75, 0.92, 1.0, 0.16)
				_dash_vfx_ring.material_override = mat
				_dash_vfx_ring.rotation.x = PI * 0.5
				_dash_vfx_ring.position = Vector3(0.0, 0.0, -0.95)
				cam.add_child(_dash_vfx_ring)
		if _dash_vfx_ring and is_instance_valid(_dash_vfx_ring):
			_dash_vfx_ring.visible = true
	else:
		if _dash_vfx_ring and is_instance_valid(_dash_vfx_ring):
			_dash_vfx_ring.visible = false

func _get_opponent() -> Node3D:
	if _cached_opponent and is_instance_valid(_cached_opponent) and _cached_opponent != self:
		return _cached_opponent
	var found: Node3D = null
	if is_player:
		found = get_node_or_null("/root/cell_games_arena/EnemyCharacterInstance") as Node3D
	else:
		found = get_node_or_null("/root/cell_games_arena/Player_XROrigin3D/PlayerCharacterInstance") as Node3D
	if found == null and is_inside_tree() and get_tree():
		var target_name: String = "EnemyCharacterInstance" if is_player else "PlayerCharacterInstance"
		var sc: Node = get_tree().current_scene
		if sc:
			found = sc.find_child(target_name, true, false) as Node3D
		if found == null and get_tree().root:
			found = get_tree().root.find_child(target_name, true, false) as Node3D
	if found != null and is_instance_valid(found) and found != self:
		_cached_opponent = found
		return _cached_opponent
	return null

func _setup_player_hands() -> void:
	var origin = get_parent()
	var left_controller = origin.get_node_or_null("LeftHand")
	var right_controller = origin.get_node_or_null("RightHand")
	
	if not left_controller or not right_controller:
		print("[CharacterInstance] Error: No se encontraron los controladores LeftHand o RightHand para instanciar las manos.")
		return
		
	# Limpiar cualquier visualizador de manos previo si existe en los controladores
	for child in left_controller.get_children():
		if child.name == "PlayerVisualHandLeft":
			child.queue_free()
	for child in right_controller.get_children():
		if child.name == "PlayerVisualHandRight":
			child.queue_free()
			
	var hands_scene = load(character_data.hands_model_path)
	if not hands_scene:
		print("[CharacterInstance] Error: No se pudo cargar el modelo de manos desde: ", character_data.hands_model_path)
		return
		
	var _is_goku_model = character_data.hands_model_path.contains("goku")
	var base_scale = 0.01
	
	# --- 1. CONFIGURAR MANO IZQUIERDA ---
	hand_left_instance = hands_scene.instantiate()
	hand_left_instance.name = "PlayerVisualHandLeft"
	left_controller.add_child(hand_left_instance)
	
	var skel_left = _find_skeleton(hand_left_instance)
	if skel_left:
		# Escalar huesos del esqueleto a metros (factor 0.01 de centímetro a metro canónico OpenXR)
		for i in range(skel_left.get_bone_count()):
			var rest = skel_left.get_bone_rest(i)
			rest.origin *= base_scale
			skel_left.set_bone_rest(i, rest)
		_scale_skins_in_children(hand_left_instance, base_scale)
			
		# 2. Obtener la transformación acumulada original del hueso LeftWrist en el GLB (con huesos ya a escala de metros)
		var wrist_transform = _get_wrist_transform_in_glb(skel_left, "LeftWrist", hand_left_instance)
		
		# Cancela la escala de importación del GLB aplicando la inversa de la muñeca escalada.
		# Esto aplica un factor de escala 100.0 al root (cancelando el 0.01 de Vegeta_DBFZ),
		# y traslada el root por -wrist_rest_escalada, alineando la muñeca virtual exactamente en (0,0,0) sobre el controlador.
		var wrist_inverse = wrist_transform.inverse()
		hand_left_instance.transform = wrist_inverse
		
		# Ocultar la mano derecha colapsando su hueso raíz (RightWrist)
		var right_wrist_idx = skel_left.find_bone("RightWrist")
		if right_wrist_idx != -1:
			skel_left.set_bone_pose_scale(right_wrist_idx, Vector3.ZERO)
			
	_disable_frustum_culling_in_children(hand_left_instance)
	hand_left_instance.visible = false # Ocultar manos flotantes duplicadas: el cuerpo renderiza brazos completos
	left_controller.visible = true

	# Solo instanciar XRHandModifier3D si las manos estuvieran visibles (evita 50+ advertencias de huesos faltantes en C++)
	if hand_left_instance.visible:
		var modifier = XRHandModifier3D.new()
		modifier.name = "XRHandModifierLeft"
		modifier.hand_tracker = "/user/hand_tracker/left"
		modifier.bone_update = XRHandModifier3D.BONE_UPDATE_ROTATION_ONLY
		skel_left.add_child(modifier)
		
	# --- 2. CONFIGURAR MANO DERECHA ---
	hand_right_instance = hands_scene.instantiate()
	hand_right_instance.name = "PlayerVisualHandRight"
	right_controller.add_child(hand_right_instance)
	
	var skel_right = _find_skeleton(hand_right_instance)
	if skel_right:
		for i in range(skel_right.get_bone_count()):
			var rest = skel_right.get_bone_rest(i)
			rest.origin *= base_scale
			skel_right.set_bone_rest(i, rest)
		_scale_skins_in_children(hand_right_instance, base_scale)
			
		# 2. Obtener la transformación acumulada original del hueso RightWrist en el GLB (con huesos ya a escala de metros)
		var wrist_transform = _get_wrist_transform_in_glb(skel_right, "RightWrist", hand_right_instance)
		
		# Cancela la escala de importación aplicando la inversa.
		var wrist_inverse = wrist_transform.inverse()
		hand_right_instance.transform = wrist_inverse
		
		# Ocultar la mano izquierda colapsando su hueso raíz (LeftWrist)
		var left_wrist_idx = skel_right.find_bone("LeftWrist")
		if left_wrist_idx != -1:
			skel_right.set_bone_pose_scale(left_wrist_idx, Vector3.ZERO)
			
	_disable_frustum_culling_in_children(hand_right_instance)
	hand_right_instance.visible = false # Ocultar manos flotantes duplicadas: el cuerpo renderiza brazos completos
	right_controller.visible = true

	# Solo instanciar XRHandModifier3D si las manos estuvieran visibles (evita 50+ advertencias de huesos faltantes en C++)
	if hand_right_instance.visible:
		var modifier = XRHandModifier3D.new()
		modifier.name = "XRHandModifierRight"
		modifier.hand_tracker = "/user/hand_tracker/right"
		modifier.bone_update = XRHandModifier3D.BONE_UPDATE_ROTATION_ONLY
		skel_right.add_child(modifier)
		
	print("[CharacterInstance] ¡Manos VR configuradas y compensadas con éxito para el jugador (%s) bajo controladores!" % character_data.character_name)

## Desactiva el frustum culling estricto para evitar que las manos desaparezcan en la vista VR
func _disable_frustum_culling_in_children(node: Node) -> void:
	if not node:
		return
	if node is GeometryInstance3D:
		node.extra_cull_margin = 250.0
		node.ignore_occlusion_culling = true
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if node is MeshInstance3D:
		node.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
	for child in node.get_children():
		_disable_frustum_culling_in_children(child)

## Resuelve la cinemática inversa (IK) de 2 huesos para que los brazos y manos del cuerpo sigan los mandos VR
func _process_player_arms_ik() -> void:
	if not skeleton:
		return
	var origin = get_parent()
	if not origin:
		return

	var left_ctrl: XRController3D = origin.get_node_or_null("LeftHand")
	var right_ctrl: XRController3D = origin.get_node_or_null("RightHand")
	var desktop_sim: Node = origin.get_node_or_null("DesktopXRSimulator")
	var sim_active: bool = desktop_sim != null and is_instance_valid(desktop_sim) and bool(desktop_sim.get("sim_active"))

	if left_ctrl and (sim_active or left_ctrl.get_is_active()):
		var l_basis = left_ctrl.global_transform.basis
		var l_wrist_pos = left_ctrl.global_position + l_basis * Vector3(0.0, -0.015, 0.065)
		_solve_arm_ik(
			left_arm_idx,
			left_forearm_idx,
			left_hand_idx,
			l_wrist_pos,
			l_basis,
			true
		)
		var l_trig = XRInputUtil.axis_float(left_ctrl, &"trigger", desktop_sim, left_ctrl)
		var l_grip = XRInputUtil.axis_float(left_ctrl, &"grip", desktop_sim, left_ctrl)
		_apply_finger_curls_to_skeleton(skeleton, "Left", l_trig, l_grip)

	if right_ctrl and (sim_active or right_ctrl.get_is_active()):
		var r_basis = right_ctrl.global_transform.basis
		var r_wrist_pos = right_ctrl.global_position + r_basis * Vector3(0.0, -0.015, 0.065)
		_solve_arm_ik(
			right_arm_idx,
			right_forearm_idx,
			right_hand_idx,
			r_wrist_pos,
			r_basis,
			false
		)
		var r_trig = XRInputUtil.axis_float(right_ctrl, &"trigger", desktop_sim, left_ctrl)
		var r_grip = XRInputUtil.axis_float(right_ctrl, &"grip", desktop_sim, left_ctrl)
		_apply_finger_curls_to_skeleton(skeleton, "Right", r_trig, r_grip)


## Auto-calibración universal del rig en reposo (agnóstico a Goku -90° X y Vegeta +Y up)
func _calibrate_skeleton_rig() -> void:
	_rig_calibrated = false
	_finger_curl_cache.clear()
	if not skeleton:
		return

	var spine_idx: int = _find_bone_any(["Spine", "SPINE1", "Hips", "WAIST"])
	var neck_idx: int = neck_bone_idx if neck_bone_idx != -1 else _find_bone_any(["Head", "HEAD"])

	if spine_idx != -1 and neck_idx != -1 and left_arm_idx != -1 and right_arm_idx != -1:
		var spine_p: Vector3 = skeleton.get_bone_global_rest(spine_idx).origin
		var neck_p: Vector3 = skeleton.get_bone_global_rest(neck_idx).origin
		var skel_up: Vector3 = (neck_p - spine_p).normalized()
		if skel_up.length_squared() < 0.001:
			skel_up = Vector3.UP

		var l_arm_p: Vector3 = skeleton.get_bone_global_rest(left_arm_idx).origin
		var r_arm_p: Vector3 = skeleton.get_bone_global_rest(right_arm_idx).origin
		var span: Vector3 = l_arm_p - r_arm_p
		var skel_left: Vector3 = (span - skel_up * span.dot(skel_up)).normalized()
		if skel_left.length_squared() < 0.001:
			skel_left = Vector3.RIGHT
		var skel_fwd: Vector3 = skel_left.cross(skel_up).normalized()
		var rel_basis: Basis = Basis.IDENTITY
		var cur_n: Node = skeleton
		while cur_n and cur_n != self:
			if cur_n is Node3D:
				rel_basis = (cur_n as Node3D).transform.basis * rel_basis
			cur_n = cur_n.get_parent()
		var expected_fwd_skel: Vector3 = (rel_basis.inverse() * Vector3.BACK).normalized()
		if expected_fwd_skel.length_squared() > 0.5 and skel_fwd.dot(expected_fwd_skel) < 0.0:
			skel_fwd = -skel_fwd
			skel_left = skel_up.cross(skel_fwd).normalized()
		_skel_char_basis = Basis(skel_left, skel_up, skel_fwd).orthonormalized()
	else:
		_skel_char_basis = Basis.IDENTITY

	if left_arm_idx != -1 and left_forearm_idx != -1 and left_hand_idx != -1:
		var l1: float = (skeleton.get_bone_global_rest(left_forearm_idx).origin - skeleton.get_bone_global_rest(left_arm_idx).origin).length()
		var l2: float = (skeleton.get_bone_global_rest(left_hand_idx).origin - skeleton.get_bone_global_rest(left_forearm_idx).origin).length()
		_arm_reach_left_skel = maxf(l1 + l2, 0.05)

	if right_arm_idx != -1 and right_forearm_idx != -1 and right_hand_idx != -1:
		var r1: float = (skeleton.get_bone_global_rest(right_forearm_idx).origin - skeleton.get_bone_global_rest(right_arm_idx).origin).length()
		var r2: float = (skeleton.get_bone_global_rest(right_hand_idx).origin - skeleton.get_bone_global_rest(right_forearm_idx).origin).length()
		_arm_reach_right_skel = maxf(r1 + r2, 0.05)

	_left_hand_align_basis = _compute_hand_align_basis("Left", left_hand_idx)
	_right_hand_align_basis = _compute_hand_align_basis("Right", right_hand_idx)
	_build_finger_curl_cache("Left")
	_build_finger_curl_cache("Right")
	_rig_calibrated = true


func _compute_hand_align_basis(prefix: String, hand_idx: int) -> Basis:
	if not skeleton or hand_idx == -1:
		return Basis.IDENTITY
	var is_left: bool = (prefix == "Left")
	var hand_grest: Transform3D = skeleton.get_bone_global_rest(hand_idx)
	var hand_pos: Vector3 = hand_grest.origin
	var hand_rot_inv: Basis = hand_grest.basis.orthonormalized().inverse()
	var skel_up: Vector3 = _skel_char_basis.y

	var side_suffix: String = "_R" if is_left else "_L"
	var idx1: int = _find_bone_any([prefix + "Index1", prefix + "IndexProximal", "F_FORE1" + side_suffix])
	var mid1: int = _find_bone_any([prefix + "Middle1", prefix + "MiddleProximal", "F_MIDDLE1" + side_suffix])
	var pnk1: int = _find_bone_any([prefix + "Pinky1", prefix + "PinkyProximal", "F_LITTLE1" + side_suffix])

	if idx1 == -1 or mid1 == -1 or pnk1 == -1:
		if is_left:
			return Basis(Vector3(-0.605083, 0.0, -0.796162), Vector3(-0.796162, 0.0, 0.605083), Vector3(0.0, 1.0, 0.0))
		return Basis(Vector3(-0.605083, 0.0, 0.796162), Vector3(0.796162, 0.0, 0.605083), Vector3(0.0, 1.0, 0.0))

	var finger_dir_skel: Vector3 = (skeleton.get_bone_global_rest(mid1).origin - hand_pos).normalized()
	var raw_thumb_skel: Vector3 = skeleton.get_bone_global_rest(idx1).origin - skeleton.get_bone_global_rest(pnk1).origin
	var thumb_skel: Vector3 = (raw_thumb_skel - finger_dir_skel * raw_thumb_skel.dot(finger_dir_skel)).normalized()
	var palm_in_skel: Vector3 = finger_dir_skel.cross(thumb_skel).normalized()
	if palm_in_skel.dot(-skel_up) < 0.0:
		palm_in_skel = -palm_in_skel

	var f_loc: Vector3 = (hand_rot_inv * finger_dir_skel).normalized()
	var y_loc: Vector3 = (hand_rot_inv * thumb_skel).normalized()
	var z_loc: Vector3 = -f_loc
	var x_loc: Vector3 = y_loc.cross(z_loc).normalized()
	y_loc = z_loc.cross(x_loc).normalized()
	return Basis(x_loc, y_loc, z_loc).orthonormalized().inverse()


func _build_finger_curl_cache(prefix: String) -> void:
	if not skeleton:
		return
	var side_suffix: String = "_R" if prefix == "Left" else "_L"
	var hand_idx: int = _find_bone_any([prefix + "Hand", "WRIST" + side_suffix])
	var idx1: int = _find_bone_any([prefix + "Index1", prefix + "IndexProximal", "F_FORE1" + side_suffix])
	var pnk1: int = _find_bone_any([prefix + "Pinky1", prefix + "PinkyProximal", "F_LITTLE1" + side_suffix])
	var skel_up: Vector3 = _skel_char_basis.y
	var n_palm_skel: Vector3 = -skel_up
	if hand_idx != -1 and idx1 != -1 and pnk1 != -1:
		var v_idx: Vector3 = skeleton.get_bone_global_rest(idx1).origin - skeleton.get_bone_global_rest(hand_idx).origin
		var v_pnk: Vector3 = skeleton.get_bone_global_rest(pnk1).origin - skeleton.get_bone_global_rest(hand_idx).origin
		var cross_p: Vector3 = v_idx.cross(v_pnk)
		if cross_p.length_squared() > 0.000001:
			n_palm_skel = cross_p.normalized()
			if n_palm_skel.dot(-skel_up) < 0.0:
				n_palm_skel = -n_palm_skel

	var finger_data: Dictionary = {}
	var finger_names: Array[String] = ["Index", "Middle", "Ring", "Pinky", "Thumb"]
	var zenkai_finger_map: Dictionary = {
		"Index": "F_FORE",
		"Middle": "F_MIDDLE",
		"Ring": "F_MEDICINAL",
		"Pinky": "F_LITTLE",
		"Thumb": "F_THUMB",
	}
	for fname in finger_names:
		var z_prefix: String = zenkai_finger_map[fname]
		var b1: int = _find_bone_any([prefix + fname + "1", prefix + fname + "Proximal", z_prefix + "1" + side_suffix])
		var b2: int = _find_bone_any([prefix + fname + "2", prefix + fname + "Intermediate", z_prefix + "2" + side_suffix])
		var b3: int = _find_bone_any([prefix + fname + "3", prefix + fname + "Distal", z_prefix + "3" + side_suffix])

		var curl_local: Vector3 = Vector3(0.0, 0.0, -1.0 if prefix == "Left" else 1.0)
		var opp_local: Vector3 = Vector3(0.0, 1.0 if prefix == "Left" else -1.0, 0.0)
		var rest_1: Quaternion = Quaternion.IDENTITY
		var rest_2: Quaternion = Quaternion.IDENTITY
		var rest_3: Quaternion = Quaternion.IDENTITY

		if b1 != -1:
			rest_1 = skeleton.get_bone_rest(b1).basis.orthonormalized().get_rotation_quaternion()
		if b2 != -1:
			rest_2 = skeleton.get_bone_rest(b2).basis.orthonormalized().get_rotation_quaternion()
		if b3 != -1:
			rest_3 = skeleton.get_bone_rest(b3).basis.orthonormalized().get_rotation_quaternion()

		if b1 != -1 and b2 != -1:
			var f_dir_skel: Vector3 = (skeleton.get_bone_global_rest(b2).origin - skeleton.get_bone_global_rest(b1).origin).normalized()
			var r_b1_inv: Basis = skeleton.get_bone_global_rest(b1).basis.orthonormalized().inverse()
			if fname == "Thumb" and idx1 != -1 and pnk1 != -1:
				var across: Vector3 = (skeleton.get_bone_global_rest(pnk1).origin - skeleton.get_bone_global_rest(idx1).origin).normalized()
				var thumb_target: Vector3 = (across * 0.7 + n_palm_skel * 0.7).normalized()
				var c_skel: Vector3 = f_dir_skel.cross(thumb_target)
				if c_skel.length_squared() > 0.0001:
					curl_local = (r_b1_inv * c_skel.normalized()).normalized()
				var opp_skel: Vector3 = f_dir_skel.cross(across)
				if opp_skel.length_squared() > 0.0001:
					opp_local = (r_b1_inv * opp_skel.normalized()).normalized()
			else:
				var c_skel: Vector3 = f_dir_skel.cross(n_palm_skel)
				if c_skel.length_squared() > 0.0001:
					curl_local = (r_b1_inv * c_skel.normalized()).normalized()

		finger_data[fname] = {
			"b1": b1, "b2": b2, "b3": b3,
			"rest_1": rest_1, "rest_2": rest_2, "rest_3": rest_3,
			"curl_axis": curl_local,
			"opp_axis": opp_local
		}
	_finger_curl_cache[prefix] = finger_data


func get_skel_char_basis() -> Basis:
	return _skel_char_basis


## Convierte una rotación de Euler en espacio canónico de personaje (+X=Izq, +Y=Arriba, +Z=Frente) al espacio local del hueso
func get_bone_rotation_char_space(bone_idx: int, euler_char: Vector3) -> Quaternion:
	if not skeleton or bone_idx == -1:
		return Quaternion.IDENTITY
	var bone_grest_basis: Basis = skeleton.get_bone_global_rest(bone_idx).basis.orthonormalized()
	var bone_rest_quat: Quaternion = skeleton.get_bone_rest(bone_idx).basis.orthonormalized().get_rotation_quaternion()
	var offset_char_basis: Basis = Basis.from_euler(euler_char)
	var skel_delta: Basis = _skel_char_basis * offset_char_basis * _skel_char_basis.inverse()
	var local_delta: Quaternion = (bone_grest_basis.inverse() * skel_delta * bone_grest_basis).get_rotation_quaternion()
	return (bone_rest_quat * local_delta).normalized()


## Resuelve IK del brazo desde posiciones y rotaciones expresadas en espacio canónico de personaje (en metros respecto al hombro)
func solve_character_arm_ik_local(is_left: bool, hand_offset_from_shoulder_m: Vector3, hand_euler_char: Vector3) -> void:
	solve_character_arm_ik_basis(is_left, hand_offset_from_shoulder_m, Basis.from_euler(hand_euler_char))


## Sobrecarga directa con Basis en espacio canónico de personaje (+X=Izq, +Y=Arriba, +Z=Frente)
func solve_character_arm_ik_basis(is_left: bool, hand_offset_from_shoulder_m: Vector3, hand_basis_char: Basis) -> void:
	if not skeleton or not _rig_calibrated:
		return
	var s_idx: int = left_arm_idx if is_left else right_arm_idx
	var f_idx: int = left_forearm_idx if is_left else right_forearm_idx
	var h_idx: int = left_hand_idx if is_left else right_hand_idx
	if s_idx == -1 or f_idx == -1 or h_idx == -1:
		return
	var reach_skel: float = _arm_reach_left_skel if is_left else _arm_reach_right_skel
	var scale_to_skel: float = reach_skel / 0.56
	var s_origin_skel: Vector3 = skeleton.get_bone_global_rest(s_idx).origin
	var target_skel_pos: Vector3 = s_origin_skel + (_skel_char_basis * hand_offset_from_shoulder_m) * scale_to_skel
	var target_basis_skel: Basis = (_skel_char_basis * hand_basis_char).orthonormalized()
	_solve_arm_ik_skel(s_idx, f_idx, h_idx, target_skel_pos, target_basis_skel, is_left)


func _safe_from_to_quat(from_dir: Vector3, to_dir: Vector3, fallback_axis: Vector3) -> Quaternion:
	var a: Vector3 = from_dir.normalized()
	var b: Vector3 = to_dir.normalized()
	var d: float = a.dot(b)
	if d > 0.99999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		var ax: Vector3 = fallback_axis
		if ax.length_squared() < 0.0001 or absf(ax.normalized().dot(a)) > 0.98:
			ax = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT)
		return Quaternion(ax.normalized(), PI)
	return Quaternion(a, b)


## Algoritmo analítico de 2 huesos (Hombro -> Codo -> Mano) en coordenadas globales para VR
func _solve_arm_ik(
	shoulder_idx: int,
	forearm_idx: int,
	hand_idx: int,
	target_global_pos: Vector3,
	target_global_basis: Basis,
	is_left: bool
) -> void:
	if shoulder_idx == -1 or forearm_idx == -1 or hand_idx == -1 or not skeleton:
		return
	var skel_inv: Transform3D = skeleton.global_transform.affine_inverse()
	var target_skel: Vector3 = skel_inv * target_global_pos
	var target_basis_skel: Basis = (skel_inv.basis * target_global_basis).orthonormalized()
	_solve_arm_ik_skel(shoulder_idx, forearm_idx, hand_idx, target_skel, target_basis_skel, is_left)


## Núcleo IK jerárquico de 2 pasos: sin flips antipodales + pole vector continuo + reparto de pronación 50/50
func _solve_arm_ik_skel(
	shoulder_idx: int,
	forearm_idx: int,
	hand_idx: int,
	target_skel: Vector3,
	target_basis_skel: Basis,
	is_left: bool
) -> void:
	var arm_parent: int = skeleton.get_bone_parent(shoulder_idx)
	var v_char_raw: Vector3 = _skel_char_basis.inverse() * (target_skel - skeleton.get_bone_global_rest(shoulder_idx).origin).normalized()
	if arm_parent != -1:
		var p_name_low: String = skeleton.get_bone_name(arm_parent).to_lower()
		if ("clavicle" in p_name_low) or ("shoulder" in p_name_low):
			var clav_yaw: float = clampf(v_char_raw.z, 0.0, 1.0) * 0.28
			var clav_pitch: float = clampf(v_char_raw.y, -0.3, 1.0) * 0.28
			var other_s: int = right_arm_idx if is_left else left_arm_idx
			var s_sign: float = 1.0 if is_left else -1.0
			if other_s != -1:
				var span_x: float = (_skel_char_basis.inverse() * (skeleton.get_bone_global_rest(shoulder_idx).origin - skeleton.get_bone_global_rest(other_s).origin)).x
				if absf(span_x) > 0.01:
					s_sign = 1.0 if span_x > 0.0 else -1.0
			var clav_rot_char: Quaternion = Quaternion(_skel_char_basis.y, -s_sign * clav_yaw) * Quaternion(_skel_char_basis.z, s_sign * clav_pitch)
			var clav_grest: Basis = skeleton.get_bone_global_rest(arm_parent).basis.orthonormalized()
			var clav_gp: int = skeleton.get_bone_parent(arm_parent)
			var clav_gp_cur: Basis = skeleton.get_bone_global_pose(clav_gp).basis.orthonormalized() if clav_gp != -1 else Basis.IDENTITY
			var clav_desired: Basis = (Basis(clav_rot_char) * clav_grest).orthonormalized()
			skeleton.set_bone_pose_rotation(arm_parent, (clav_gp_cur.inverse() * clav_desired).get_rotation_quaternion())

	var s_rest: Vector3 = skeleton.get_bone_global_rest(shoulder_idx).origin
	var e_rest: Vector3 = skeleton.get_bone_global_rest(forearm_idx).origin
	var w_rest: Vector3 = skeleton.get_bone_global_rest(hand_idx).origin

	var upper_rest_vec: Vector3 = e_rest - s_rest
	var lower_rest_vec: Vector3 = w_rest - e_rest
	var L1: float = upper_rest_vec.length()
	var L2: float = lower_rest_vec.length()
	if L1 < 0.0001 or L2 < 0.0001:
		return

	var v: Vector3 = target_skel - s_rest
	var v_len: float = maxf(v.length(), (target_skel - skeleton.get_bone_global_rest(shoulder_idx).origin).length())
	var min_d: float = maxf(0.10 * (L1 + L2), absf(L1 - L2) + 0.005 * (L1 + L2))
	var d: float = clampf(v_len, min_d, (L1 + L2) * 0.998)
	var v_dir: Vector3 = v.normalized() if v.length_squared() > 0.000001 else _skel_char_basis.z

	# Ley de cosenos para ángulo de apertura del triángulo Hombro-Codo-Muñeca
	var cos_alpha: float = clampf((L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d), -1.0, 1.0)
	var alpha: float = acos(cos_alpha)

	# Pole vector continuo en espacio de personaje -> Skeleton3D (codos afuera/abajo/atrás, sin saltos)
	var v_char: Vector3 = _skel_char_basis.inverse() * v_dir
	var other_s_idx: int = right_arm_idx if is_left else left_arm_idx
	var side_sign: float = 1.0 if is_left else -1.0
	if other_s_idx != -1:
		var arm_span_char_x: float = (_skel_char_basis.inverse() * (s_rest - skeleton.get_bone_global_rest(other_s_idx).origin)).x
		if absf(arm_span_char_x) > 0.01:
			side_sign = 1.0 if arm_span_char_x > 0.0 else -1.0
	var pole_char: Vector3 = Vector3(
		side_sign * 0.65,
		-0.60 - clampf(v_char.y, -0.4, 0.6) * 0.15,
		-0.45 - clampf(v_char.z, -0.3, 0.5) * 0.20
	).normalized()
	var pole_skel: Vector3 = (_skel_char_basis * pole_char).normalized()

	var bend_proj: Vector3 = pole_skel - v_dir * pole_skel.dot(v_dir)
	if bend_proj.length_squared() < 0.0001:
		bend_proj = v_dir.cross(_skel_char_basis.x)
		if bend_proj.length_squared() < 0.0001:
			bend_proj = v_dir.cross(_skel_char_basis.y)
	var bend_dir: Vector3 = bend_proj.normalized()
	var elbow_target: Vector3 = s_rest + v_dir * (L1 * cos_alpha) + bend_dir * (L1 * sin(alpha))

	# Paso 1: Rotación jerárquica del hombro (soporta huesos rest no-identidad como Goku)
	var rest_upper_dir: Vector3 = upper_rest_vec.normalized()
	var des_upper_dir: Vector3 = (elbow_target - s_rest).normalized()
	var hinge_fallback: Vector3 = _skel_char_basis.z
	var q_shoulder_delta: Quaternion = _safe_from_to_quat(rest_upper_dir, des_upper_dir, hinge_fallback)

	var R_arm_grest: Basis = skeleton.get_bone_global_rest(shoulder_idx).basis.orthonormalized()
	var R_arm_desired: Basis = (Basis(q_shoulder_delta) * R_arm_grest).orthonormalized()
	var R_arm_parent_cur: Basis = skeleton.get_bone_global_pose(arm_parent).basis.orthonormalized() if arm_parent != -1 else Basis.IDENTITY
	var q_shoulder_local: Quaternion = (R_arm_parent_cur.inverse() * R_arm_desired).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(shoulder_idx, q_shoulder_local)

	# Paso 2: Flexión jerárquica de bisagra en el codo (desde el antebrazo ya rotado por el hombro -> cero flip 180°)
	var rest_lower_dir: Vector3 = lower_rest_vec.normalized()
	var current_lower_dir: Vector3 = (q_shoulder_delta * rest_lower_dir).normalized()
	var des_lower_dir: Vector3 = (target_skel - elbow_target).normalized()
	var elbow_axis_hint: Vector3 = des_upper_dir.cross(bend_dir).normalized()
	var q_elbow_hinge: Quaternion = _safe_from_to_quat(current_lower_dir, des_lower_dir, elbow_axis_hint)
	var q_forearm_delta_base: Quaternion = (q_elbow_hinge * q_shoulder_delta).normalized()

	var R_forearm_grest: Basis = skeleton.get_bone_global_rest(forearm_idx).basis.orthonormalized()
	var R_forearm_base: Basis = (Basis(q_forearm_delta_base) * R_forearm_grest).orthonormalized()

	# Paso 3: Descomposición Swing-Twist de la muñeca y reparto anatómico 50% ForeArm / 50% Hand
	var align_basis: Basis = _left_hand_align_basis if is_left else _right_hand_align_basis
	var R_hand_desired: Basis = (target_basis_skel * align_basis).orthonormalized()
	var R_hand_grest: Basis = skeleton.get_bone_global_rest(hand_idx).basis.orthonormalized()
	var R_hand_rel_rest: Basis = R_forearm_grest.inverse() * R_hand_grest
	var R_hand_base: Basis = R_forearm_base * R_hand_rel_rest

	var q_wrist_total: Quaternion = (R_hand_desired * R_hand_base.inverse()).get_rotation_quaternion()
	var q_vec: Vector3 = Vector3(q_wrist_total.x, q_wrist_total.y, q_wrist_total.z)
	var proj_twist: Vector3 = des_lower_dir * q_vec.dot(des_lower_dir)
	var q_twist: Quaternion = Quaternion(proj_twist.x, proj_twist.y, proj_twist.z, q_wrist_total.w)
	var twist_angle: float = 0.0
	if q_twist.length_squared() > 0.00001:
		q_twist = q_twist.normalized()
		if q_twist.w < 0.0:
			q_twist = -q_twist
		var sin_half: float = Vector3(q_twist.x, q_twist.y, q_twist.z).dot(des_lower_dir)
		twist_angle = clampf(2.0 * atan2(sin_half, q_twist.w), -deg_to_rad(135.0), deg_to_rad(135.0))

	var q_forearm_twist: Quaternion = Quaternion(des_lower_dir, twist_angle * 0.5)
	var R_forearm_final: Basis = (Basis(q_forearm_twist) * R_forearm_base).orthonormalized()
	var q_forearm_local: Quaternion = (R_arm_desired.inverse() * R_forearm_final).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(forearm_idx, q_forearm_local)

	var q_hand_local: Quaternion = (R_forearm_final.inverse() * R_hand_desired).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(hand_idx, q_hand_local)


## Aplica flexión reactiva de dedos con ejes calibrados y caché sin allocs por frame
func _apply_finger_curls_to_skeleton(skel: Skeleton3D, prefix: String, trigger: float, grip: float) -> void:
	if not skel:
		return

	var eff_grip: float = clampf(grip, 0.0, 1.0)
	var eff_trig: float = clampf(trigger, 0.0, 1.0)

	var bend_mid_j1: float = 0.28 + eff_grip * 0.45
	var bend_mid_j2: float = 0.32 + eff_grip * 0.55
	var bend_mid_j3: float = 0.22 + eff_grip * 0.40
	var bend_idx_j1: float = 0.16 + eff_trig * 0.52
	var bend_idx_j2: float = 0.20 + eff_trig * 0.62
	var bend_idx_j3: float = 0.14 + eff_trig * 0.48
	var thumb_val: float = clampf(eff_trig * 0.45 + eff_grip * 0.55, 0.0, 1.0)
	var th_bend_1: float = 0.12 + thumb_val * 0.35
	var th_bend_2: float = 0.16 + thumb_val * 0.42
	var th_bend_3: float = 0.14 + thumb_val * 0.38

	if skel == skeleton and _finger_curl_cache.has(prefix):
		var side_cache: Dictionary = _finger_curl_cache[prefix]
		for fname in ["Middle", "Ring", "Pinky"]:
			var d_f: Dictionary = side_cache[fname]
			var ax: Vector3 = d_f["curl_axis"]
			if d_f["b1"] != -1: skel.set_bone_pose_rotation(d_f["b1"], d_f["rest_1"] * Quaternion(ax, bend_mid_j1))
			if d_f["b2"] != -1: skel.set_bone_pose_rotation(d_f["b2"], d_f["rest_2"] * Quaternion(ax, bend_mid_j2))
			if d_f["b3"] != -1: skel.set_bone_pose_rotation(d_f["b3"], d_f["rest_3"] * Quaternion(ax, bend_mid_j3))

		var d_i: Dictionary = side_cache["Index"]
		var ax_i: Vector3 = d_i["curl_axis"]
		if d_i["b1"] != -1: skel.set_bone_pose_rotation(d_i["b1"], d_i["rest_1"] * Quaternion(ax_i, bend_idx_j1))
		if d_i["b2"] != -1: skel.set_bone_pose_rotation(d_i["b2"], d_i["rest_2"] * Quaternion(ax_i, bend_idx_j2))
		if d_i["b3"] != -1: skel.set_bone_pose_rotation(d_i["b3"], d_i["rest_3"] * Quaternion(ax_i, bend_idx_j3))

		var d_t: Dictionary = side_cache["Thumb"]
		var ax_tc: Vector3 = d_t["curl_axis"]
		var ax_to: Vector3 = d_t["opp_axis"]
		if d_t["b1"] != -1: skel.set_bone_pose_rotation(d_t["b1"], d_t["rest_1"] * Quaternion(ax_tc, th_bend_1) * Quaternion(ax_to, 0.20 + thumb_val * 0.30))
		if d_t["b2"] != -1: skel.set_bone_pose_rotation(d_t["b2"], d_t["rest_2"] * Quaternion(ax_tc, th_bend_2))
		if d_t["b3"] != -1: skel.set_bone_pose_rotation(d_t["b3"], d_t["rest_3"] * Quaternion(ax_tc, th_bend_3))
		return

	# Fallback por si se llama en esqueleto de mano independiente
	var is_left: bool = (prefix == "Left")
	var curl_axis: Vector3 = Vector3(0.0, 0.0, -1.0 if is_left else 1.0)
	var thumb_opp_axis: Vector3 = Vector3(0.0, 1.0 if is_left else -1.0, 0.0)
	var rot_j1: Quaternion = Quaternion(curl_axis, bend_mid_j1)
	var rot_j2: Quaternion = Quaternion(curl_axis, bend_mid_j2)
	var rot_j3: Quaternion = Quaternion(curl_axis, bend_mid_j3)
	for b_name in [prefix + "Middle1", prefix + "Ring1", prefix + "Pinky1", prefix + "MiddleProximal", prefix + "RingProximal", prefix + "PinkyProximal"]:
		var idx: int = skel.find_bone(b_name)
		if idx != -1: skel.set_bone_pose_rotation(idx, rot_j1)
	for b_name in [prefix + "Middle2", prefix + "Ring2", prefix + "Pinky2", prefix + "MiddleIntermediate", prefix + "RingIntermediate", prefix + "PinkyIntermediate"]:
		var idx: int = skel.find_bone(b_name)
		if idx != -1: skel.set_bone_pose_rotation(idx, rot_j2)
	for b_name in [prefix + "Middle3", prefix + "Ring3", prefix + "Pinky3", prefix + "MiddleDistal", prefix + "RingDistal", prefix + "PinkyDistal"]:
		var idx: int = skel.find_bone(b_name)
		if idx != -1: skel.set_bone_pose_rotation(idx, rot_j3)
	var idx_b1: int = skel.find_bone(prefix + "Index1")
	if idx_b1 == -1: idx_b1 = skel.find_bone(prefix + "IndexProximal")
	if idx_b1 != -1: skel.set_bone_pose_rotation(idx_b1, Quaternion(curl_axis, bend_idx_j1))
	var idx_b2: int = skel.find_bone(prefix + "Index2")
	if idx_b2 == -1: idx_b2 = skel.find_bone(prefix + "IndexIntermediate")
	if idx_b2 != -1: skel.set_bone_pose_rotation(idx_b2, Quaternion(curl_axis, bend_idx_j2))
	var idx_b3: int = skel.find_bone(prefix + "Index3")
	if idx_b3 == -1: idx_b3 = skel.find_bone(prefix + "IndexDistal")
	if idx_b3 != -1: skel.set_bone_pose_rotation(idx_b3, Quaternion(curl_axis, bend_idx_j3))
	var th_b1: int = skel.find_bone(prefix + "Thumb1")
	if th_b1 == -1: th_b1 = skel.find_bone(prefix + "ThumbProximal")
	if th_b1 != -1: skel.set_bone_pose_rotation(th_b1, Quaternion(curl_axis, th_bend_1) * Quaternion(thumb_opp_axis, 0.20 + thumb_val * 0.30))
	var th_b2: int = skel.find_bone(prefix + "Thumb2")
	if th_b2 == -1: th_b2 = skel.find_bone(prefix + "ThumbIntermediate")
	if th_b2 != -1: skel.set_bone_pose_rotation(th_b2, Quaternion(curl_axis, th_bend_2))
	var th_b3: int = skel.find_bone(prefix + "Thumb3")
	if th_b3 == -1: th_b3 = skel.find_bone(prefix + "ThumbDistal")
	if th_b3 != -1: skel.set_bone_pose_rotation(th_b3, Quaternion(curl_axis, th_bend_3))

func _get_wrist_transform_in_glb(skel: Skeleton3D, wrist_bone_name: String, hand_instance: Node3D) -> Transform3D:
	var bone_idx = skel.find_bone(wrist_bone_name)
	if bone_idx == -1:
		return Transform3D.IDENTITY
		
	# 1. Acumular transformaciones locales de los huesos en el esqueleto
	var t = Transform3D.IDENTITY
	var curr_bone = bone_idx
	while curr_bone != -1:
		t = skel.get_bone_rest(curr_bone) * t
		curr_bone = skel.get_bone_parent(curr_bone)
		
	# 2. Acumular transformaciones locales de los nodos de la escena desde el Skeleton3D hasta el root de la mano (hand_instance)
	var node = skel
	var path_nodes = []
	while node != null and node != hand_instance:
		path_nodes.append(node)
		node = node.get_parent()
	if node == hand_instance:
		path_nodes.append(hand_instance)
		
	path_nodes.reverse() # De padres a hijos
	
	var node_transform = Transform3D.IDENTITY
	for p_node in path_nodes:
		node_transform = node_transform * p_node.transform
		
	return node_transform * t


func _reset_node_scales(node: Node) -> void:
	if node is Node3D:
		node.scale = Vector3.ONE
	for child in node.get_children():
		_reset_node_scales(child)

func _scale_skins_in_children(node: Node, scale_factor: float, bone_filter: Array = []) -> void:
	if node is MeshInstance3D and node.skin:
		node.skin = node.skin.duplicate()
		for i in range(node.skin.get_bind_count()):
			var bind_name = node.skin.get_bind_name(i)
			if bone_filter.is_empty() or bone_filter.has(bind_name):
				var pose = node.skin.get_bind_pose(i)
				pose.basis = pose.basis.scaled(Vector3.ONE * scale_factor)
				pose.origin *= scale_factor
				node.skin.set_bind_pose(i, pose)
	for child in node.get_children():
		_scale_skins_in_children(child, scale_factor, bone_filter)


# --- Físicas 3D de Personajes Z (Colisiones, Knockback y Melee) ---

func _setup_character_physics() -> void:
	for child_name in ["CharacterHitbox", "CharacterPhysicalBody", "EnemyFistCollider"]:
		var old = get_node_or_null(child_name)
		if old:
			old.queue_free()

	var char_height: float = 1.75 if (character_data and character_data.character_name == "Goku") else 1.64
	var char_radius: float = 0.38

	# 1. Cuerpo Físico para colisiones directas y raycasts de proyectiles
	var physical_body = StaticBody3D.new()
	physical_body.name = "CharacterPhysicalBody"
	physical_body.collision_layer = 2 # Capa 2: Personajes Z
	physical_body.collision_mask = 1 | 2 | 4 # Capa 1: Escenario, 2: Personajes, 4: Proyectiles

	var body_col = CollisionShape3D.new()
	body_col.name = "PhysicalCapsule"
	var body_capsule = CapsuleShape3D.new()
	body_capsule.radius = char_radius
	body_capsule.height = char_height
	body_col.shape = body_capsule
	body_col.position = Vector3(0.0, char_height / 2.0, 0.0)
	physical_body.add_child(body_col)
	add_child(physical_body)

	# 2. Area3D para detección de proximidad y golpes Melee
	var hitbox = Area3D.new()
	hitbox.name = "CharacterHitbox"
	hitbox.collision_layer = 2
	hitbox.collision_mask = 1 | 2 | 4

	var hit_col = CollisionShape3D.new()
	hit_col.name = "HitboxCapsule"
	var hit_capsule = CapsuleShape3D.new()
	hit_capsule.radius = char_radius + 0.05
	hit_capsule.height = char_height
	hit_col.shape = hit_capsule
	hit_col.position = Vector3(0.0, char_height / 2.0, 0.0)
	hitbox.add_child(hit_col)
	add_child(hitbox)

	cached_exclude_rids.clear()
	cached_exclude_rids.append(physical_body.get_rid())
	cached_exclude_rids.append(hitbox.get_rid())

	print("[Physics] Cuerpo físico y Hitbox de cápsula (%.2fm alt, %.2fm rad) configurados para %s." % [char_height, char_radius, character_data.character_name if character_data else name])


## Retorna RIDs cacheados en O(1) para excluir del raycast/colisión de proyectiles propios
func get_projectile_exclude_rids() -> Array[RID]:
	return cached_exclude_rids


static func build_ki_blast_launch_impulse(hit_dir: Vector3, effective_ratio: float) -> Vector3:
	var h_dir := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if h_dir.length_squared() < 0.0001:
		h_dir = Vector3.FORWARD
	else:
		h_dir = h_dir.normalized()
	var ratio_l: float = clampf(effective_ratio, 1.50, 2.40)
	var horiz: float = clampf(14.0 * ratio_l, 22.0, 32.0)
	var vert: float = clampf(5.2 * ratio_l, 8.0, 12.0)
	return clamp_launch_angle_diagonal(h_dir * horiz + Vector3.UP * vert, 28.0, h_dir)


static func build_hammer_launch_impulse(fwd_dir: Vector3, final_speed: float, height_above_ground: float) -> Vector3:
	var h_fwd := Vector3(fwd_dir.x, 0.0, fwd_dir.z)
	h_fwd = h_fwd.normalized() if h_fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var spd: float = clampf(final_speed, 24.0, 40.0)
	if height_above_ground <= 2.5:
		var rebound_dir: Vector3 = (h_fwd * 3.1 + Vector3.UP * 1.15).normalized()
		return clamp_launch_angle_diagonal(rebound_dir * spd, 28.0, h_fwd)
	var smash_dir: Vector3 = (h_fwd * 2.9 + Vector3.DOWN * 1.8).normalized()
	return clamp_launch_angle_diagonal(smash_dir * spd, 28.0, h_fwd)


static func clamp_launch_angle_diagonal(impulse: Vector3, max_pitch_deg: float = 32.0, fallback_fwd: Vector3 = Vector3.FORWARD) -> Vector3:
	var speed: float = impulse.length()
	if speed < 0.001:
		return impulse
	var horiz := Vector3(impulse.x, 0.0, impulse.z)
	var h_len: float = horiz.length()
	var h_dir: Vector3
	if h_len > 0.001:
		h_dir = horiz / h_len
	else:
		var fb := Vector3(fallback_fwd.x, 0.0, fallback_fwd.z)
		h_dir = fb.normalized() if fb.length_squared() > 0.001 else Vector3.FORWARD
	var max_tan: float = tan(deg_to_rad(clampf(max_pitch_deg, 5.0, 60.0)))
	var vy: float = impulse.y
	var max_abs_vy: float = maxf(h_len, 0.001) * max_tan
	if absf(vy) > max_abs_vy or h_len < 0.001:
		var sign_y: float = 1.0 if vy >= 0.0 else -1.0
		var clamped_dir: Vector3 = (h_dir + Vector3.UP * (sign_y * max_tan)).normalized()
		return clamped_dir * speed
	return impulse


static func step_ballistic_launch_velocity(vel: Vector3, delta: float, air_damping: float = 1.18, grav: float = 10.5) -> Vector3:
	var h_decay: float = exp(-maxf(air_damping, 0.1) * delta)
	var vx: float = vel.x * h_decay
	var vz: float = vel.z * h_decay
	var h_spd: float = Vector2(vx, vz).length()
	var grav_mult: float = lerpf(1.30, 0.90, clampf(h_spd / 18.0, 0.0, 1.0))
	var vy: float = vel.y - grav * grav_mult * delta
	return Vector3(vx, vy, vz)


func launch_ballistic(impulse: Vector3, air_damping: float = 1.18, grav: float = 10.5) -> void:
	air_juggle_suspend_timer = 0.0
	velocity = impulse
	is_knocked_back = true
	is_ballistic_launch = true
	ballistic_air_damping = air_damping
	ballistic_gravity = grav
	ballistic_elapsed = 0.0
	knockback_drag = 12.0


## Mantiene al combatiente suspendido en el aire al recibir proyectiles de Renzoku Ki Barrage.
func apply_air_juggle_suspend(duration: float = 0.55) -> void:
	if is_match_over or is_ragdoll_active or vulnerability_state == VulnerabilityState.CRASHED_STAMPED:
		return
	air_juggle_suspend_timer = maxf(air_juggle_suspend_timer, duration)
	is_ballistic_launch = false
	ballistic_elapsed = 0.0
	is_knocked_back = true
	knockback_drag = 8.0
	velocity.x *= 0.35
	velocity.z *= 0.35
	var cur_p: Vector3 = get_spatial_root().global_position if has_method("get_spatial_root") else global_position
	var g_h: float = get_ground_elevation(cur_p)
	if cur_p.y < g_h + 1.45:
		velocity.y = clampf(maxf(velocity.y, 2.2), 1.6, 3.2)
	else:
		velocity.y = clampf(maxf(velocity.y, 0.45), 0.35, 1.8)


## Rompe la suspensión aérea y vuelve a lanzar al rival por los aires encadenando la siguiente secuencia.
func apply_renzoku_relaunch(attacker_node: Node3D, impact_dir: Vector3) -> void:
	if is_match_over:
		return
	air_juggle_suspend_timer = 0.0
	var my_root: Node3D = get_spatial_root() if has_method("get_spatial_root") else self
	var my_p: Vector3 = my_root.global_position
	var g_h: float = get_ground_elevation(my_p)
	if not is_player:
		my_root.global_position.y = maxf(my_p.y, g_h + 0.85)
	else:
		my_root.global_position.y = maxf(my_p.y, g_h)

	var h_d: Vector3 = Vector3(impact_dir.x, 0.0, impact_dir.z)
	if h_d.length_squared() < 0.01 and attacker_node and is_instance_valid(attacker_node):
		var atk_p: Vector3 = attacker_node.get_spatial_root().global_position if attacker_node.has_method("get_spatial_root") else attacker_node.global_position
		h_d = Vector3(my_p.x - atk_p.x, 0.0, my_p.z - atk_p.z)
	h_d = h_d.normalized() if h_d.length_squared() >= 0.01 else -global_transform.basis.z

	var impulse: Vector3 = clamp_launch_angle_diagonal(h_d * 27.0 + Vector3.UP * 9.0, 28.0, h_d)
	launch_ballistic(impulse, 1.18, 10.5)
	if vulnerability_state == VulnerabilityState.NONE and has_method("enter_airborne_launched"):
		var atk_bp_r: float = float(attacker_node.get("current_np")) if (attacker_node and is_instance_valid(attacker_node) and attacker_node.get("current_np") != null) else 10000.0
		enter_airborne_launched(atk_bp_r, 1.25, impulse.length())
	if is_player and has_method("begin_air_brake"):
		var atk_bp: float = float(attacker_node.get("current_np")) if (attacker_node and is_instance_valid(attacker_node) and attacker_node.get("current_np") != null) else 10000.0
		begin_air_brake(impulse.length(), 460.0, atk_bp, 10.5)

	if attacker_node and is_instance_valid(attacker_node) and not bool(attacker_node.get("is_match_over")):
		var existing_fu: Variant = attacker_node.get("active_followup_controller")
		var cur_depth: int = int(attacker_node.get("combat_chain_depth")) if attacker_node.get("combat_chain_depth") != null else 0
		var atk_ki: float = float(attacker_node.get("current_ki")) if attacker_node.get("current_ki") != null else 0.0
		if (existing_fu == null or not is_instance_valid(existing_fu)) and cur_depth < 6 and atk_ki >= 10.0 and attacker_node.has_method("_start_followup_controller"):
			attacker_node._start_followup_controller(self, 1.25, "renzoku_relaunch", true)


## Alias heredado; redirige al relanzamiento aéreo Renzoku.
func apply_renzoku_knockdown(attacker_node: Node3D, impact_dir: Vector3) -> void:
	apply_renzoku_relaunch(attacker_node, impact_dir)


func apply_knockback(dir: Vector3, force: float, air_drag_override: float = 2.6) -> void:
	var horiz_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if horiz_dir.length_squared() < 0.01:
		horiz_dir = -global_transform.basis.z
	var controlled_force = clampf(force, 1.5, 42.0)
	# Ligera sustentación en impactos fuertes (>= 9 m/s) para deslizarse por el aire y activar Air Brake
	var vert_comp = clampf(dir.y, -1.0, 1.0) if abs(dir.y) > 0.35 else (0.14 if controlled_force >= 9.0 else 0.0)
	var impulse = (horiz_dir + Vector3.UP * vert_comp).normalized() * controlled_force
	is_ballistic_launch = false
	ballistic_elapsed = 0.0
	velocity = impulse
	is_knocked_back = true
	if controlled_force >= 8.5:
		knockback_drag = minf(knockback_drag, air_drag_override)
	if is_player and controlled_force >= 8.5 and not is_in_bullet_time:
		begin_air_brake(controlled_force, _last_hit_damage_np, _last_hit_attacker_bp, air_drag_override)
	print("[Physics] %s empujado con fuerza controlada %.1f m/s en dirección %s." % [character_data.character_name if character_data else name, controlled_force, horiz_dir])


func compute_air_stabilize_effort(atk_bp: float, def_bp: float, strike_factor: float = 1.0) -> float:
	var bp_atk: float = maxf(atk_bp, 1000.0)
	var bp_def: float = maxf(def_bp, 1000.0)
	var bp_factor: float = clampf(pow(bp_atk / bp_def, 0.70), 0.65, 2.25)
	var s_factor: float = clampf(strike_factor, 0.75, 2.0)
	return clampf(3.0 * bp_factor * s_factor, 2.4, 11.5)


func compute_crash_stamped_duration(atk_bp: float, def_bp: float, strike_factor: float = 1.0) -> float:
	var bp_atk: float = maxf(atk_bp, 1000.0)
	var bp_def: float = maxf(def_bp, 1000.0)
	var bp_ratio: float = clampf(bp_atk / bp_def, 0.60, 1.85)
	var s_factor: float = clampf(strike_factor, 0.75, 1.85)
	return clampf(1.35 * bp_ratio * s_factor, 1.05, 3.40)


func is_vulnerable_defenseless() -> bool:
	return (
		vulnerability_state == VulnerabilityState.AIRBORNE_LAUNCHED
		or vulnerability_state == VulnerabilityState.CRASHED_STAMPED
		or is_defenseless_crash
	)


## Pure: aplica Air Brake / meta stale al abrir la cúpula tras melee chase.
static func resolve_chase_dome_bonuses(
	recovered: bool,
	live_vuln: bool,
	has_stale_meta: bool,
	stale_meta_value: bool,
	bonus_hits: int,
	dmg_mult: float
) -> Dictionary:
	var out_hits: int = bonus_hits
	var out_dmg: float = dmg_mult
	var out_vuln: bool = live_vuln
	var clear_meta: bool = false
	if recovered:
		out_hits = 0
		out_dmg = 1.0
		clear_meta = has_stale_meta
	elif has_stale_meta:
		out_vuln = out_vuln or stale_meta_value
		clear_meta = true
	return {
		"bonus_hits": out_hits,
		"dmg_mult": out_dmg,
		"defenseless": out_vuln,
		"clear_meta": clear_meta
	}


func enter_airborne_launched(atk_bp: float, strike_factor: float = 1.0, air_drag: float = 24.0) -> void:
	if is_match_over:
		return
	if vulnerability_state == VulnerabilityState.CRASHED_STAMPED:
		return
	knockback_drag = minf(knockback_drag, air_drag)
	vulnerability_state = VulnerabilityState.AIRBORNE_LAUNCHED
	airborne_recovery_state = "UNRECOVERED"
	is_defenseless_crash = false
	defenseless_crash_timer = 0.0
	crashed_stamped_timer = 0.0
	_last_launch_strike_factor = clampf(strike_factor, 0.75, 2.0)
	_crash_bonus_awarded_this_launch = false
	air_brake_required_effort = compute_air_stabilize_effort(atk_bp, current_np, _last_launch_strike_factor)
	air_brake_difficulty_label = "EXTREMA" if air_brake_required_effort >= 8.2 else ("ALTA" if air_brake_required_effort >= 5.2 else "NORMAL")
	is_air_brake_active = is_player
	air_brake_progress = 0.0


func enter_crashed_stamped(atk: Node3D, strike_factor: float = 1.0) -> void:
	if is_match_over:
		return
	vulnerability_state = VulnerabilityState.CRASHED_STAMPED
	airborne_recovery_state = "DEFENSELESS_CRASH"
	is_defenseless_crash = true
	is_air_brake_active = false
	air_brake_progress = 0.0
	var atk_bp: float = float(atk.get("current_np")) if (atk and is_instance_valid(atk) and atk.get("current_np") != null) else _last_hit_attacker_bp
	var eff_strike: float = maxf(strike_factor, _last_launch_strike_factor)
	crashed_stamped_duration = compute_crash_stamped_duration(atk_bp, current_np, eff_strike)
	crashed_stamped_timer = crashed_stamped_duration
	defenseless_crash_timer = crashed_stamped_duration
	if not _crash_bonus_awarded_this_launch and atk and is_instance_valid(atk):
		_crash_bonus_awarded_this_launch = true
		var crash_bonus: float = float(KiEconomyConfig.get_default().followup_crash_ki_bonus)
		if atk.has_method("recharge_ki"):
			atk.recharge_ki(crash_bonus)
		if atk.has_method("_log_combat_event"):
			atk._log_combat_event("💥 ¡RIVAL ESTAMPADO! (+%d Ki | Indefenso %.1fs)" % [int(crash_bonus), crashed_stamped_duration], "success")
	if is_player:
		_log_combat_event("💥 ¡ESTAMPADO! Sin defensa durante %.1fs." % crashed_stamped_duration, "warning")


## Activa ventana de Frenado Aéreo (Air Brake) proporcional al golpe y BP del atacante
func begin_air_brake(launch_speed: float, hit_dmg: float, attacker_bp: float, air_drag: float = 2.6) -> void:
	if not is_player or is_match_over or is_ragdoll_active or is_in_bullet_time or wall_stick_timer > 0.0 or launch_speed < 8.5:
		return
	if vulnerability_state == VulnerabilityState.CRASHED_STAMPED:
		return
	var s_factor: float = clampf((0.75 + (maxf(hit_dmg, 0.0) / 1400.0)) * clampf(launch_speed / 15.0, 0.80, 1.65), 0.75, 2.0)
	enter_airborne_launched(attacker_bp, s_factor, air_drag)


func add_air_brake_effort(effort_delta: float, delta: float) -> bool:
	if not is_air_brake_active:
		return false
	if effort_delta > 0.0:
		air_brake_progress = clampf(air_brake_progress + (effort_delta / maxf(air_brake_required_effort, 1.0)), 0.0, 1.0)
	else:
		air_brake_progress = maxf(air_brake_progress - 0.08 * delta, 0.0)
	velocity *= clampf(1.0 - air_brake_progress * 0.9 * delta, 0.78, 1.0)
	if air_brake_progress >= 1.0:
		complete_air_brake()
		return true
	return false


func complete_air_brake() -> void:
	is_air_brake_active = false
	air_brake_progress = 0.0
	velocity = Vector3.ZERO
	is_knocked_back = false
	is_ballistic_launch = false
	ballistic_elapsed = 0.0
	is_staggered = false
	stagger_timer = 0.0
	knockback_drag = 24.0
	_proximity_repulsion_cooldown = 0.45

	# La estabilización habilita la defensa del jugador, pero NO cancela la ventana de seguimiento del atacante
	vulnerability_state = VulnerabilityState.STABILIZED
	airborne_recovery_state = "RECOVERED"
	is_defenseless_crash = false
	defenseless_crash_timer = 0.0
	crashed_stamped_timer = 0.0

	var origin: Node = get_parent()
	var fx_pos: Vector3 = (origin.global_position if (is_player and origin is Node3D) else global_position) + Vector3(0.0, 1.0, 0.0)
	_spawn_melee_shockwave(fx_pos)
	play_character_action_audio("common.dodge_vanish", false, "common.aura_burst")
	if is_player and origin:
		for hand in ["LeftHand", "RightHand"]:
			var ctrl = origin.get_node_or_null(hand)
			if ctrl and ctrl.has_method("trigger_haptic_pulse"):
				ctrl.trigger_haptic_pulse("haptic", 190.0, 0.95, 0.22, 0.0)
	_log_combat_event("⚡ ¡FRENADO AÉREO! Recuperaste el control en el aire.", "success")


## Determina la cota del suelo según si el personaje está sobre el ring de piedra o en la llanura exterior
func get_ground_elevation(world_pos: Vector3) -> float:
	var on_stone_ring = abs(world_pos.x) <= RING_HALF_SIZE and abs(world_pos.z) <= RING_HALF_SIZE
	return 0.5 if on_stone_ring else 0.0


## Resuelve un paso de movimiento contra obstáculos sólidos de la arena (pilares, rocas, cañón)
## evitando atravesarlos por tunneling durante Melee Dash o knockback de alta velocidad.
func _resolve_solid_arena_step(mover: Node3D, step: Vector3, slide_around: bool) -> Vector3:
	if mover == null or not is_instance_valid(mover) or step.length_squared() < 0.00001:
		return step
	if not is_inside_tree() or not get_world_3d():
		return step
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space:
		return step
	var start_c: Vector3 = mover.global_position + Vector3(0.0, 0.95, 0.0)
	var step_len: float = step.length()
	var step_dir: Vector3 = step / step_len
	var probe_dist: float = step_len + 0.55
	var rq := PhysicsRayQueryParameters3D.create(start_c, start_c + step_dir * probe_dist)
	rq.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(rq)
	if hit.is_empty():
		return step
	var col_node: Node = hit.get("collider") as Node
	if not col_node:
		return step
	var is_solid_obstacle: bool = (
		"Spire" in col_node.name or "Pillar" in col_node.name
		or "TacticalRock" in col_node.name
		or "Boulder" in col_node.name or "Canyon" in col_node.name
		or "Mountain" in col_node.name or col_node.is_in_group("mountains")
	)
	if not is_solid_obstacle:
		return step
	var n: Vector3 = hit.get("normal", -step_dir) as Vector3
	var n_xz: Vector3 = Vector3(n.x, 0.0, n.z)
	if n_xz.length_squared() < 0.01:
		return step
	n_xz = n_xz.normalized()
	if slide_around:
		var tangent: Vector3 = step - n_xz * step.dot(n_xz)
		if tangent.length_squared() < 0.0001:
			tangent = n_xz.cross(Vector3.UP).normalized() * step_len
		return tangent + n_xz * 0.12
	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	var adm: ArenaDestructionManager = ArenaDestructionManager.get_active(get_tree())
	if adm and horiz_spd >= 5.5:
		var d_res: Dictionary = adm.apply_body_collision_impact(col_node, hit["position"], self, _get_opponent(), horiz_spd)
		if bool(d_res.get("destroyed", false)):
			var d_kind: String = String(d_res.get("kind", "boulder"))
			var d_bp: int = int(d_res.get("bonus_bp", 0.0))
			var kind_lbl: String = "PILAR" if d_kind == "pillar" else ("MONTAÑA" if d_kind == "mountain" else "ROCA")
			_log_combat_event("💥 ¡%s DESTRUIDO AL IMPACTO! (-%d BP)" % [kind_lbl, d_bp], "warning")
			_skip_next_rock_clamp = true
			_rock_hit_this_step = false
			_wall_crash_immunity_timer = maxf(_wall_crash_immunity_timer, 0.25)
			velocity *= 0.60
			return step * 0.60
		_rock_hit_this_step = true
	if horiz_spd <= 3.2:
		velocity = Vector3.ZERO
		is_knocked_back = false
	var safe_dist: float = maxf(0.0, start_c.distance_to(hit["position"]) - 0.65)
	return step_dir * minf(step_len, safe_dist)


func _clamp_to_arena(node: Node3D, is_melee_dash: bool = false) -> void:
	if not node or not is_instance_valid(node):
		_skip_next_rock_clamp = false
		_rock_hit_this_step = false
		return
	# Si el nodo es el avatar del jugador, clamplear el XROrigin3D y asegurar transform local cero
	if node.get("is_player") and node.get_parent() is XROrigin3D:
		var origin: XROrigin3D = node.get_parent()
		node.transform = Transform3D.IDENTITY
		node = origin

	var pos: Vector3 = node.global_position
	var orig_y: float = pos.y
	var limit: float = arena_half_limit
	var hit_rock: bool = false
	var hit_perimeter: bool = false
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()

	# 1. Colisión física continua contra mesetas, riscos y cañones interiores (no bloquear Melee Dash)
	if not _skip_next_rock_clamp and not is_melee_dash and is_inside_tree() and get_world_3d() and velocity.length_squared() > 0.01:
		var space = get_world_3d().direct_space_state
		if space:
			var char_center = pos + Vector3(0.0, 0.9, 0.0)
			var query_dir = velocity.normalized()
			var query_dist = maxf(horiz_speed * 0.05, 0.85)
			var ray_params = PhysicsRayQueryParameters3D.create(char_center, char_center + query_dir * query_dist)
			ray_params.collision_mask = 1 # Capa 1: Terreno, montañas y mesetas
			var col = space.intersect_ray(ray_params)
			if col and col.collider:
				var collider = col.collider
				if collider.is_in_group("mountains") or collider.has_meta("is_mountain") or "Mountain" in collider.name or "Canyon" in collider.name or "Boulder" in collider.name or "Spire" in collider.name or "Pillar" in collider.name or "TacticalRock" in collider.name:
					var d_res: Dictionary = {"destroyed": false}
					if not _rock_hit_this_step:
						var adm: ArenaDestructionManager = ArenaDestructionManager.get_active(get_tree())
						if adm:
							d_res = adm.apply_body_collision_impact(collider, col.position, self, _get_opponent(), horiz_speed)
					if bool(d_res.get("destroyed", false)):
						var d_kind: String = String(d_res.get("kind", "boulder"))
						var d_bp: int = int(d_res.get("bonus_bp", 0.0))
						var kind_lbl: String = "PILAR" if d_kind == "pillar" else ("MONTAÑA" if d_kind == "mountain" else "ROCA")
						_log_combat_event("💥 ¡%s DESTRUIDO CON TU CUERPO! (-%d BP extra)" % [kind_lbl, d_bp], "warning")
						velocity *= 0.60
						_wall_crash_immunity_timer = 0.25
					else:
						hit_rock = true
						var n_xz: Vector3 = Vector3(col.normal.x, 0.0, col.normal.z)
						if n_xz.length_squared() < 0.01:
							n_xz = Vector3(-pos.x, 0.0, -pos.z)
						n_xz = n_xz.normalized() if n_xz.length_squared() > 0.001 else Vector3.FORWARD
						last_wall_crash_normal = n_xz
						# Separación segura de 1.80m en XZ conservando altura orig_y (cero teletransporte vertical)
						pos.x = col.position.x + n_xz.x * 1.80
						pos.z = col.position.z + n_xz.z * 1.80
						pos.y = orig_y
						if _wall_crash_immunity_timer <= 0.0:
							_on_boundary_crash_impact(horiz_speed)
							if horiz_speed > 3.2:
								wall_stick_timer = 0.65 if is_player else 1.25
								_wall_crash_immunity_timer = 1.50
								wall_stick_triggered.emit(wall_stick_timer, horiz_speed)
								_spawn_ground_crash_vfx(col.position, false)
								_log_combat_event("💥 ¡Estrellamiento contra el risco! Incrustado en la roca (Wall-Stick).", "warning")
								print("[Physics] %s se incrustó en el risco de la montaña por %.2fs (Wall-Stick anime)." % [character_data.character_name if character_data else name, wall_stick_timer])
						velocity = Vector3.ZERO
						is_knocked_back = false
						is_ballistic_launch = false
						ballistic_elapsed = 0.0
						is_air_brake_active = false
						air_brake_progress = 0.0
						knockback_drag = 24.0
	_skip_next_rock_clamp = false
	_rock_hit_this_step = false

	# 2. Bounding box perimetral exterior
	var peri_normal := Vector3.ZERO
	if pos.x > limit:
		pos.x = limit - (0.5 if is_melee_dash else 1.50)
		peri_normal.x = -1.0
		hit_perimeter = true
	elif pos.x < -limit:
		pos.x = -limit + (0.5 if is_melee_dash else 1.50)
		peri_normal.x = 1.0
		hit_perimeter = true

	if pos.z > limit:
		pos.z = limit - (0.5 if is_melee_dash else 1.50)
		peri_normal.z = -1.0
		hit_perimeter = true
	elif pos.z < -limit:
		pos.z = -limit + (0.5 if is_melee_dash else 1.50)
		peri_normal.z = 1.0
		hit_perimeter = true

	if hit_perimeter and not is_melee_dash and not hit_rock:
		if peri_normal.length_squared() > 0.01:
			last_wall_crash_normal = peri_normal.normalized()
		if _wall_crash_immunity_timer <= 0.0 and wall_stick_timer <= 0.0:
			_on_boundary_crash_impact(horiz_speed)
			if horiz_speed > 3.2:
				wall_stick_timer = 0.65 if is_player else 1.25
				_wall_crash_immunity_timer = 1.50
				wall_stick_triggered.emit(wall_stick_timer, horiz_speed)
				_spawn_ground_crash_vfx(pos + Vector3(0.0, 1.2, 0.0), false)
				print("[Physics] %s se incrustó en el límite exterior por %.2fs (Wall-Stick anime)." % [character_data.character_name if character_data else name, wall_stick_timer])
		velocity = Vector3.ZERO
		is_knocked_back = false
		is_ballistic_launch = false
		ballistic_elapsed = 0.0
		is_air_brake_active = false
		air_brake_progress = 0.0
		knockback_drag = 24.0

	var ground_h = get_ground_elevation(pos)
	if pos.y < ground_h:
		pos.y = ground_h
		velocity.y = 0.0

	# Comprobar colisión contra los 4 pilares angulares del Ring de Cell Games (X, Z = ±16.65)
	if not is_melee_dash:
		_check_pillar_collisions(pos)

	node.global_position = pos


func _get_hybrid_controller() -> Node:
	if _cached_hybrid_ctrl and is_instance_valid(_cached_hybrid_ctrl) and _cached_hybrid_ctrl.is_inside_tree():
		return _cached_hybrid_ctrl
	if not is_inside_tree() or not get_tree() or not get_tree().current_scene:
		return null
	_cached_hybrid_ctrl = get_tree().current_scene.find_child("HybridCombatController", true, false)
	return _cached_hybrid_ctrl


func _get_gesture_tree() -> Node:
	if _cached_gesture_tree and is_instance_valid(_cached_gesture_tree) and _cached_gesture_tree.is_inside_tree():
		return _cached_gesture_tree
	if not is_inside_tree() or not get_tree() or not get_tree().root:
		return null
	_cached_gesture_tree = get_tree().root.find_child("GesturePhaseTree", true, false)
	return _cached_gesture_tree

func _log_combat_event(msg: String, type: String = "info") -> void:
	# Punto 2: Silenciar logs flotantes de texto durante el minijuego melee para no saturar al jugador
	if is_in_bullet_time or (active_target_dome != null and is_instance_valid(active_target_dome)):
		return
	var gss = _get_gesture_tree()
	if gss and gss.has_signal("gesture_logged"):
		gss.emit_signal("gesture_logged", msg, type)


## Daño de impacto secundario por estrellamiento contra el suelo (Ring o Llanura)
func _on_ground_crash_impact(fall_speed: float, crash_pos: Vector3, ground_h: float) -> void:
	var crash_damage = fall_speed * 28.0
	print("[Physics] %s se estrelló contra el suelo a %.1f m/s. Daño de impacto: %.0f NP." % [
		character_data.character_name if character_data else name, fall_speed, crash_damage
	])
	take_hit(crash_damage, Vector3.DOWN, false)

	# VFX de cráter / escombros de choque terrestre
	_spawn_ground_crash_vfx(Vector3(crash_pos.x, ground_h + 0.05, crash_pos.z), ground_h > 0.2)
	var adm_g: ArenaDestructionManager = ArenaDestructionManager.get_active(get_tree())
	if adm_g:
		adm_g.apply_floor_seismic_impact(Vector3(crash_pos.x, ground_h + 0.1, crash_pos.z), self, _get_opponent(), fall_speed)
	var dd_crater: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_crater:
		dd_crater.spawn_persistent_crater(Vector3(crash_pos.x, ground_h + 0.05, crash_pos.z), 1.0, true)

	# Activar simulación Ragdoll si el impacto es contundente (caída violenta por martillazo o retroceso)
	if not is_player and fall_speed > 7.5 and not is_ragdoll_active:
		start_ragdoll(Vector3.DOWN * fall_speed * 12.0)
		ragdoll_recovery_timer = 2.8 # Recuperación tras estrellamiento

	enter_crashed_stamped(_get_opponent(), maxf(_last_launch_strike_factor, clampf(fall_speed / 12.0, 0.9, 1.8)))

	# Notificación al HUD
	var loc = "en las losas del cuadrilátero" if ground_h > 0.2 else "en la llanura exterior"
	_log_combat_event("💥 ¡Estrellamiento %s! Daño de impacto: %.0f NP" % [loc, crash_damage], "warning")


## Daño secundario por choque contra los límites rocosos / montañas de la arena
func _on_boundary_crash_impact(speed: float) -> void:
	enter_crashed_stamped(_get_opponent(), maxf(_last_launch_strike_factor, clampf(speed / 16.0, 0.95, 1.8)))
	if speed > 10.0 and is_knocked_back:
		var wall_damage = speed * 32.0
		take_hit(wall_damage, Vector3.ZERO, false)
		var dd_wall: DramaticDirector = DramaticDirector.get_active(get_tree())
		if dd_wall:
			var w_pos: Vector3 = get_parent().global_position if (is_player and get_parent() is Node3D) else global_position
			dd_wall.play_environment_impact_hitstop(w_pos + Vector3(0.0, 1.0, 0.0))
		_log_combat_event("💥 ¡Impacto contra la cordillera! Daño adicional: %.0f NP" % wall_damage, "warning")


## Comprueba colisión física contra los 4 pilares angulares de mampostería del ring
func _check_pillar_collisions(pos: Vector3) -> void:
	if velocity.length() < 7.5:
		return
	var pillar_coords = [
		Vector3(-16.65, 0.5, -16.65),
		Vector3(16.65, 0.5, -16.65),
		Vector3(-16.65, 0.5, 16.65),
		Vector3(16.65, 0.5, 16.65)
	]
	for p_pos in pillar_coords:
		if Vector2(pos.x - p_pos.x, pos.z - p_pos.z).length() < 1.6 and pos.y < 4.0:
			var pillar_damage = 350.0
			take_hit(pillar_damage, Vector3.ZERO, false)
			var impact_speed: float = velocity.length()
			var rebound_dir: Vector3 = -velocity.normalized() if impact_speed > 0.01 else Vector3.BACK
			velocity *= 0.4
			enter_crashed_stamped(_get_opponent(), maxf(_last_launch_strike_factor, clampf(impact_speed / 12.0, 1.0, 1.7)))
			_spawn_flurry_spark(p_pos + Vector3(0.0, 1.2, 0.0))
			var dd_pil: DramaticDirector = DramaticDirector.get_active(get_tree())
			if dd_pil:
				dd_pil.play_environment_impact_hitstop(p_pos + Vector3(0.0, 1.2, 0.0))
			_log_combat_event("💥 ¡Impacto demoledor contra pilar de Cell Games! Daño: 350 NP", "warning")
			if not is_player and not is_ragdoll_active and ragdoll_simulator != null and impact_speed >= 11.0:
				start_ragdoll(rebound_dir * 6.0 + Vector3.DOWN * 4.0)
				ragdoll_recovery_timer = 1.8
			break


## Inicia la simulación física ragdoll en el esqueleto
func start_ragdoll(impulse: Vector3 = Vector3.ZERO) -> void:
	if is_ragdoll_active:
		return
	# Rigs complejos (>100 huesos jiggle como Goku) o con escala no unitaria (Vegeta) omiten Jolt
	# para evitar estiramiento de malla y caen con trayectoria parabólica procedural limpia al suelo.
	var has_non_unit_scale: bool = skeleton != null and is_instance_valid(skeleton) and (skeleton.global_transform.basis.get_scale() - Vector3.ONE).length() > 0.05
	if not ragdoll_simulator or has_non_unit_scale:
		is_ragdoll_active = true
		_ko_fall_landed = false
		if procedural_animator:
			procedural_animator.enabled = false
		var horiz_imp: Vector3 = Vector3(impulse.x, 0.0, impulse.z)
		if horiz_imp.length() > 14.0:
			horiz_imp = horiz_imp.normalized() * 14.0
		var ground_now: float = get_ground_elevation(global_position)
		var init_vy: float = clampf(impulse.y * 0.35, -14.0, 5.0)
		if global_position.y <= ground_now + 0.15 and init_vy <= 0.5:
			init_vy = 2.8
		_ko_fall_velocity = Vector3(horiz_imp.x, init_vy, horiz_imp.z)
		if _ko_fall_tween and is_instance_valid(_ko_fall_tween):
			_ko_fall_tween.kill()
		if body_mesh_instance and is_instance_valid(body_mesh_instance):
			_ko_fall_tween = create_tween()
			_ko_fall_tween.set_ignore_time_scale(true)
			_ko_fall_tween.tween_property(body_mesh_instance, "rotation:x", deg_to_rad(-55.0), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		return
	is_ragdoll_active = true
	if procedural_animator:
		procedural_animator.enabled = false

	ragdoll_simulator.physical_bones_start_simulation()

	if impulse.length_squared() > 0.01:
		var applied_core: bool = false
		var applied_spin: bool = false
		for child in ragdoll_simulator.get_children():
			if child is PhysicalBone3D:
				var bn: String = child.bone_name.to_lower()
				if not applied_core and ("hip" in bn or "pelvis" in bn or "root" in bn or bn == "spine"):
					child.apply_central_impulse(impulse)
					applied_core = true
				elif not applied_spin and ("spine2" in bn or "chest" in bn or "head" in bn):
					child.apply_central_impulse(impulse * 0.35 + Vector3(0.0, 1.5, 0.0))
					applied_spin = true
				if applied_core and applied_spin:
					break
	print("[Ragdoll] Simulación física activada para %s." % (character_data.character_name if character_data else name))

## Detiene la simulación física ragdoll y restaura la pose de combate
func stop_ragdoll() -> void:
	if not is_ragdoll_active:
		return
	is_ragdoll_active = false
	_ko_fall_velocity = Vector3.ZERO
	_ko_fall_landed = false
	if _ko_fall_tween and is_instance_valid(_ko_fall_tween):
		_ko_fall_tween.kill()
		_ko_fall_tween = null
	if ragdoll_simulator and is_instance_valid(ragdoll_simulator):
		ragdoll_simulator.physical_bones_stop_simulation()
	if skeleton and is_instance_valid(skeleton):
		skeleton.reset_bone_poses()
	if body_mesh_instance and is_instance_valid(body_mesh_instance):
		body_mesh_instance.position = Vector3.ZERO
		body_mesh_instance.rotation = Vector3.ZERO
	if procedural_animator:
		procedural_animator.enabled = true
		if procedural_animator.has_method("trigger_getup_recovery"):
			procedural_animator.trigger_getup_recovery(0.45)
	print("[Ragdoll] Simulación física detenida. Reanudando postura de combate.")


func is_airborne_incapacitated() -> bool:
	return is_ragdoll_active or wall_stick_timer > 0.0 or is_staggered or (is_knocked_back and velocity.length_squared() > 144.0)


## Inicia la simulación física ragdoll en el esqueleto
func _process_mutual_body_collision() -> void:
	if not is_player:
		return
	var opponent = _get_opponent()
	if not opponent or not is_instance_valid(opponent):
		return

	var my_origin = get_parent()
	var player_pos = my_origin.global_position if my_origin else global_position
	var opponent_pos = opponent.global_position

	var diff = player_pos - opponent_pos
	diff.y = 0.0
	var dist = diff.length()

	# Punto 4: Rebote de Ki por cercanía extrema fuera del melee (< 1.8m) y mantenimiento de distancia táctica (>= 5.5m)
	var in_melee_seq: bool = is_in_bullet_time or is_flying_to_opponent or bool(opponent.get("is_in_bullet_time")) or bool(opponent.get("is_flying_to_opponent"))
	var in_knockback_or_beam: bool = is_knocked_back or bool(opponent.get("is_knocked_back")) or is_in_beam_sequence or bool(opponent.get("is_in_beam_sequence"))
	var opp_sep_v: Variant = opponent.get("_tactical_separation_timer")
	var in_tactical_sep: bool = _tactical_separation_timer > 0.0 or (opp_sep_v != null and float(opp_sep_v) > 0.0)
	if not in_melee_seq and not in_knockback_or_beam and not in_tactical_sep and not is_match_over:
		var push_dir: Vector3 = diff.normalized() if dist > 0.001 else Vector3.BACK
		if dist < 1.80:
			if _proximity_repulsion_cooldown <= 0.0:
				_proximity_repulsion_cooldown = 0.60
				var mid_pos: Vector3 = (player_pos + opponent_pos) * 0.5 + Vector3(0.0, 1.0, 0.0)
				_spawn_melee_shockwave(mid_pos)
				_spawn_block_shield_vfx()
				if my_origin:
					for h in ["LeftHand", "RightHand"]:
						var ctrl = my_origin.get_node_or_null(h)
						if ctrl and ctrl.has_method("trigger_haptic_pulse"):
							ctrl.trigger_haptic_pulse("haptic", 175.0, 0.85, 0.14, 0.0)
				velocity = push_dir * 9.0
				knockback_drag = 8.0
				is_knocked_back = true
				opponent.set("velocity", -push_dir * 9.0)
				opponent.set("knockback_drag", 8.0)
				opponent.set("is_knocked_back", true)
		elif dist < 5.5:
			# Retroceso suave SOLO sobre el oponente IA para preservar distancia táctica sin mover el visor del jugador
			var step_back: float = minf(6.2 - dist, 7.5 * get_physics_process_delta_time())
			opponent.global_position -= push_dir * step_back
			_clamp_to_arena(opponent)

	# Prevención de penetración física mutua entre combatientes (distancia mínima dura 0.90m)
	var min_body_dist: float = 0.90
	if dist < min_body_dist and dist > 0.001:
		var push_dir = diff.normalized()
		var overlap = (min_body_dist - dist) * 0.5
		if my_origin:
			my_origin.global_position += push_dir * overlap
			_clamp_to_arena(my_origin)
		opponent.global_position -= push_dir * overlap
		_clamp_to_arena(opponent)


## Calcula la cantidad estratégica de golpes permitidos según Transformación y Ratio de BP (Base 4..7, tope 8 con emboscada)
func calculate_melee_attack_count(p_attacker: Node3D, p_defender: Node3D, ignore_underdog_penalty: bool = false) -> int:
	var count: int = 4
	if p_attacker and is_instance_valid(p_attacker):
		var t_idx_val: Variant = p_attacker.get("current_transformation_index")
		var t_idx: int = int(t_idx_val) if t_idx_val != null else -1
		if t_idx == 0:
			count += 1
		elif t_idx == 1:
			count += 2
		elif t_idx >= 2:
			count += 3
	var atk_bp: float = float(p_attacker.get("current_np")) if (p_attacker and is_instance_valid(p_attacker) and p_attacker.get("current_np") != null) else 9000.0
	var def_bp: float = float(p_defender.get("current_np")) if (p_defender and is_instance_valid(p_defender) and p_defender.get("current_np") != null) else 9000.0
	var ratio: float = atk_bp / maxf(def_bp, 100.0)
	if ratio >= 1.35:
		count += 1
	elif not ignore_underdog_penalty and ratio < 0.75:
		count -= 1
	var ambush_bonus: int = int(p_attacker.get("pending_ambush_bonus_hits")) if (p_attacker and is_instance_valid(p_attacker) and p_attacker.get("pending_ambush_bonus_hits") != null) else 0
	if ambush_bonus > 0:
		count += ambush_bonus
		return clampi(count, 3, 8)
	return clampi(count, 3, 7)


## Activa la secuencia cinemática y Bullet-Time de Super Ataque de Ki
func start_super_beam_sequence(tech_name: String, col: Color, dmg: float, tier_level: int = 3, aim_dir: Vector3 = Vector3.ZERO) -> void:
	var opp = _get_opponent()
	if not opp or not is_instance_valid(opp):
		return
	var raw_opp_seq: Variant = opp.get("active_beam_sequence")
	var opp_seq: Node = (raw_opp_seq as Node) if (raw_opp_seq != null and is_instance_valid(raw_opp_seq)) else null
	if raw_opp_seq != null and opp_seq == null and opp.has_method("set"):
		opp.set("active_beam_sequence", null)
	if active_beam_sequence != null and not is_instance_valid(active_beam_sequence):
		active_beam_sequence = null
	if is_in_beam_sequence and opp_seq != null and is_instance_valid(opp_seq):
		if int(opp_seq.get("state")) == 0: # SuperBeamSequenceController.BeamState.ADVANCING_BULLET_TIME
			opp_seq._trigger_beam_clash(self, tech_name, col, dmg)
			return
		elif int(opp_seq.get("state")) >= 2:
			is_in_beam_sequence = false
	if is_in_beam_sequence and active_beam_sequence != null and is_instance_valid(active_beam_sequence):
		if int(active_beam_sequence.get("state")) >= 2:
			active_beam_sequence.queue_free()
			active_beam_sequence = null
			is_in_beam_sequence = false
			is_firing_beam = false
	if is_in_beam_sequence and not is_instance_valid(active_beam_sequence):
		is_in_beam_sequence = false
	if is_in_bullet_time and not is_instance_valid(active_target_dome):
		is_in_bullet_time = false
	if is_in_beam_sequence or is_in_bullet_time:
		return

	is_in_beam_sequence = true
	is_firing_beam = true
	beam_tech_name = tech_name
	start_power_cooldown(tech_name)
	var fired_power: PowerData = get_power_by_name(tech_name)
	if fired_power and bool(fired_power.drains_user_ki_on_fire):
		current_ki = minf(current_ki, 10.0)
		_mark_ki_spent()
		_notify_stats()
		_log_combat_event("💥 ¡%s! Descarga total de energía (Ki drenado)." % tech_name.to_upper(), "warning")
	if procedural_animator and procedural_animator.has_method("set_super_pose"):
		procedural_animator.set_super_pose(tech_name, 2)
	if opp.has_method("set"):
		opp.set("is_in_beam_sequence", true)

	var seq = SuperBeamSequenceClass.new()
	seq.name = "SuperBeamSequenceController"
	active_beam_sequence = seq
	var target_scene_beam: Node = get_tree().current_scene if (is_inside_tree() and get_tree()) else null
	if target_scene_beam == null:
		target_scene_beam = get_parent().get_parent() if (is_player and get_parent() and get_parent().get_parent()) else get_parent()
	if target_scene_beam:
		target_scene_beam.add_child(seq)
	seq.setup(self, opp, tech_name, col, dmg, tier_level, aim_dir)
	seq.sequence_completed.connect(func(res: String, final_dmg: float):
		is_in_beam_sequence = false
		is_firing_beam = false
		beam_tech_name = ""
		active_beam_sequence = null
		if procedural_animator and procedural_animator.has_method("set_super_pose"):
			procedural_animator.set_super_pose("", 0)
		if is_instance_valid(opp) and opp.has_method("set"):
			opp.set("is_in_beam_sequence", false)
			opp.set("is_firing_beam", false)
	)


## Activa el modo Bullet-Time táctico al conectar el Melee Dash con el oponente
func _start_melee_bullet_time(opponent: Node3D) -> void:
	if not opponent or not is_instance_valid(opponent):
		return
	if is_in_bullet_time:
		return

	is_in_bullet_time = true
	if opponent.has_method("set"):
		opponent.set("is_in_bullet_time", true)
	var bonus_hits: int = pending_followup_bonus_hits
	var fu_dmg_mult: float = pending_followup_damage_mult
	pending_ambush_bonus_hits = 0
	pending_followup_bonus_hits = 0
	pending_followup_damage_mult = 1.0
	is_ambush_dash = false

	# Live recovery wins over stale Follow-Up snapshot (Air Brake mid-chase).
	var live_vuln: bool = bool(opponent.get("is_defenseless_crash"))
	if opponent.has_method("is_vulnerable_defenseless"):
		live_vuln = live_vuln or bool(opponent.is_vulnerable_defenseless())
	var recovered: bool = String(opponent.get("airborne_recovery_state")) == "RECOVERED"
	var has_meta_fd: bool = opponent.has_meta("followup_melee_defenseless")
	var meta_fd: bool = bool(opponent.get_meta("followup_melee_defenseless")) if has_meta_fd else false
	var chase_res: Dictionary = resolve_chase_dome_bonuses(recovered, live_vuln, has_meta_fd, meta_fd, bonus_hits, fu_dmg_mult)
	bonus_hits = int(chase_res.get("bonus_hits", 0))
	fu_dmg_mult = float(chase_res.get("dmg_mult", 1.0))
	live_vuln = bool(chase_res.get("defenseless", false))
	if bool(chase_res.get("clear_meta", false)) and has_meta_fd:
		opponent.remove_meta("followup_melee_defenseless")

	var allowed_hits: int = calculate_melee_attack_count(self, opponent) + bonus_hits
	var duration: float = float(allowed_hits) * 1.35 + 0.80

	# 0. Alinear milimétricamente a distancia cuerpo a cuerpo y frenar inercia
	velocity = Vector3.ZERO
	is_knocked_back = false
	if is_ragdoll_active:
		stop_ragdoll()
	is_ragdoll_active = false
	ragdoll_recovery_timer = 0.0
	if opponent.has_method("set"):
		opponent.set("velocity", Vector3.ZERO)
		opponent.set("is_knocked_back", false)
		if bool(opponent.get("is_ragdoll_active")) and opponent.has_method("stop_ragdoll"):
			opponent.stop_ragdoll()
		opponent.set("is_ragdoll_active", false)
		opponent.set("ragdoll_recovery_timer", 0.0)

	# Alinear frente a frente: colocar siempre a la IA directamente delante de la mirada del jugador (0.85m) y misma altura Y
	var p_node: Node3D = self if is_player else opponent
	var ai_node: Node3D = opponent if is_player else self
	var p_origin: Node3D = p_node.get_parent() as Node3D if (p_node and p_node.get_parent() is Node3D) else null
	var p_cam: Camera3D = p_origin.get_node_or_null("XRCamera3D") as Camera3D if p_origin else null
	if p_cam and is_instance_valid(p_cam) and ai_node and is_instance_valid(ai_node):
		var cam_fwd_xz: Vector3 = -p_cam.global_transform.basis.z
		cam_fwd_xz.y = 0.0
		cam_fwd_xz = cam_fwd_xz.normalized() if cam_fwd_xz.length_squared() > 0.001 else Vector3.FORWARD
		var p_floor_y: float = p_origin.global_position.y if p_origin else p_node.global_position.y
		ai_node.global_position = Vector3(p_cam.global_position.x, p_floor_y, p_cam.global_position.z) + cam_fwd_xz * 0.85
		_clamp_to_arena(ai_node)
		# Punto 7: Girar instantáneamente a la IA para mirar cara a cara al jugador desde el frame 0
		var face_dx: float = p_cam.global_position.x - ai_node.global_position.x
		var face_dz: float = p_cam.global_position.z - ai_node.global_position.z
		if face_dx * face_dx + face_dz * face_dz > 0.0001:
			ai_node.rotation.y = atan2(face_dx, face_dz)
		# Punto 8: Onda expansiva de choque al iniciar el melee (+ humo si está cerca del suelo)
		var clash_pt: Vector3 = (p_cam.global_position - Vector3(0.0, 0.20, 0.0) + ai_node.global_position + Vector3(0.0, 1.1, 0.0)) * 0.5
		_spawn_melee_shockwave(clash_pt)
		if p_floor_y <= 2.0:
			KiSmokeFX.spawn_smoke(get_tree(), Vector3(clash_pt.x, p_floor_y + 0.15, clash_pt.z), 0.85)

	# Instanciar la cúpula holográfica anime con las cajas de impacto secuenciales
	active_target_dome = MeleeTargetDomeClass.new()
	var target_scene_dome: Node = get_tree().current_scene if (is_inside_tree() and get_tree()) else null
	if target_scene_dome == null:
		target_scene_dome = get_parent().get_parent() if (is_player and get_parent() and get_parent().get_parent()) else get_parent()
	if target_scene_dome:
		target_scene_dome.add_child(active_target_dome)
	active_target_dome.set("attacker_damage_mult", fu_dmg_mult)
	active_target_dome.set("defender_is_defenseless", live_vuln)
	active_target_dome.setup(self, opponent, duration, allowed_hits)
	active_target_dome.bullet_time_completed.connect(_on_bullet_time_completed.bind(opponent))
	active_target_dome.finisher_triggered.connect(_on_bullet_time_finisher.bind(opponent))
	active_target_dome.perfect_parry_triggered.connect(_on_perfect_parry_turnover)
	if active_target_dome.has_signal("meteor_smash_completed"):
		active_target_dome.meteor_smash_completed.connect(_on_meteor_smash_completed.bind(opponent))

	# Pulso háptico inicial y log en HUD
	var my_origin = get_parent() if is_player else null
	if is_player and my_origin:
		for hand_name in ["LeftHand", "RightHand"]:
			var ctrl = my_origin.get_node_or_null(hand_name)
			if ctrl and ctrl.has_method("trigger_haptic_pulse"):
				ctrl.trigger_haptic_pulse("haptic", 180.0, 0.7, 0.15, 0.0)

	_log_combat_event("⚡ ¡COMBATE MELEE SECUENCIAL! (%d golpes disponibles en %.1fs)" % [allowed_hits, duration], "success")
	var gss = _get_gesture_tree()
	if gss and gss.has_signal("phase_changed"):
		gss.emit_signal("phase_changed", "¡FASE DE ATAQUE MELEE!")


## Callback al completarse el Bloqueo Perfecto: Inversión de Roles instantánea
func _on_perfect_parry_turnover(new_attacker: Node3D, new_defender: Node3D) -> void:
	if new_attacker == self:
		_log_combat_event("⚡ ¡BLOQUEO PERFECTO! ¡CONTRAATAQUE INICIADO!", "success")
		var gss = _get_gesture_tree()
		if gss and gss.has_signal("phase_changed"):
			gss.emit_signal("phase_changed", "¡BLOQUEO PERFECTO! ¡CONTRAATACA!")
	else:
		_log_combat_event("⚠️ ¡EL RIVAL EJECUTÓ BLOQUEO PERFECTO! ¡DEFENSA OBLIGATORIA!", "warning")
		var gss = _get_gesture_tree()
		if gss and gss.has_signal("phase_changed"):
			gss.emit_signal("phase_changed", "¡EL RIVAL HIZO PARRY! ¡DEFIENDE!")


## Callback al finalizar la secuencia completa de Melee Rítmico (sin repetir cobro de daño ya aplicado en la cúpula)
func _on_bullet_time_completed(recorded_hits: Array, _launch_vector: Vector3, opponent: Node3D) -> void:
	var final_atk: Node3D = self
	var final_def: Node3D = opponent
	var custom_sep_dist: float = -1.0
	var custom_sep_reason: String = ""
	if active_target_dome and is_instance_valid(active_target_dome):
		var c_sep_v: Variant = active_target_dome.get("_custom_separation_dist")
		if c_sep_v != null:
			custom_sep_dist = float(c_sep_v)
		var c_reason_v: Variant = active_target_dome.get("_custom_separation_reason")
		if c_reason_v != null:
			custom_sep_reason = String(c_reason_v)
		var d_atk: Variant = active_target_dome.get("attacker")
		var d_def: Variant = active_target_dome.get("defender")
		if d_atk is Node3D and is_instance_valid(d_atk) and d_def is Node3D and is_instance_valid(d_def):
			final_atk = d_atk as Node3D
			final_def = d_def as Node3D
		if bool(active_target_dome.get("is_active")):
			active_target_dome.set("is_active", false)
			active_target_dome.queue_free()
	active_target_dome = null

	is_in_bullet_time = false
	is_blocking = false
	velocity = Vector3.ZERO
	is_knocked_back = false
	for fighter_r in [opponent, final_atk, final_def]:
		if fighter_r and is_instance_valid(fighter_r) and fighter_r.has_method("set"):
			fighter_r.set("is_in_bullet_time", false)
			fighter_r.set("is_blocking", false)
			fighter_r.set("velocity", Vector3.ZERO)
			fighter_r.set("is_knocked_back", false)

	if recorded_hits.is_empty():
		if custom_sep_dist > 0.0:
			var sep_msg: String = custom_sep_reason if custom_sep_reason != "" else "↩️ Intercambio melee finalizado. Separación táctica."
			final_atk._log_combat_event(sep_msg, "info")
			final_atk._separate_fighters_to_canonical_distance(final_def, custom_sep_dist)
		else:
			final_atk._log_combat_event("↩️ Secuencia melee cancelada o sin impactos. Retornando a distancia táctica.", "info")
			final_atk._separate_fighters_to_canonical_distance(final_def, 8.0)
	elif not is_match_over and final_atk and is_instance_valid(final_atk) and final_def and is_instance_valid(final_def):
		final_atk._log_combat_event("⚔️ Intercambio melee concluido (%d acciones). ¡Iniciando Bullet-Time de seguimiento!" % recorded_hits.size(), "success")
		var fu_vec: Vector3 = _launch_vector if _launch_vector.length_squared() > 0.1 else (final_def.global_position - final_atk.global_position).normalized() * 18.0 + Vector3.UP * 5.0
		final_atk._launch_and_start_followup(final_def, fu_vec, 1.0, "melee_combo")
	else:
		final_atk._log_combat_event("⚔️ Intercambio melee concluido (%d acciones resueltas). Separación táctica." % recorded_hits.size(), "info")
		final_atk._separate_fighters_to_canonical_distance(final_def, 8.0)
	var dd_m1: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_m1 and dd_m1.mini_scene_controller:
		dd_m1.mini_scene_controller.notify_melee_completed()


## Callback al activarse un Finisher (Martillazo al suelo, Ataque Cargado v3 Atrás/Arriba, o Ki Break)
func _on_bullet_time_finisher(finisher_name: String, swing_velocity: float, recorded_hits: Array, launch_vector: Vector3, opponent: Node3D) -> void:
	var strike_atk: Node3D = self
	var strike_def: Node3D = opponent
	var hammer_paid: bool = false
	if active_target_dome and is_instance_valid(active_target_dome):
		hammer_paid = bool(active_target_dome.get("hammer_ki_paid"))
		var d_atk: Variant = active_target_dome.get("last_finisher_attacker")
		var d_def: Variant = active_target_dome.get("last_finisher_victim")
		if d_atk is Node3D and is_instance_valid(d_atk) and d_def is Node3D and is_instance_valid(d_def):
			strike_atk = d_atk
			strike_def = d_def

	is_in_bullet_time = false
	is_blocking = false
	for fighter_f in [opponent, strike_atk, strike_def]:
		if fighter_f and is_instance_valid(fighter_f) and fighter_f.has_method("set"):
			fighter_f.set("is_in_bullet_time", false)
			fighter_f.set("is_blocking", false)
	if active_target_dome and is_instance_valid(active_target_dome) and bool(active_target_dome.get("is_active")):
		active_target_dome.set("is_active", false)
		active_target_dome.queue_free()
	active_target_dome = null

	if finisher_name == "hammer_strike":
		strike_atk._execute_hammer_strike_finisher(strike_def, swing_velocity, recorded_hits, launch_vector, hammer_paid)
	elif finisher_name in ["charged_v3_up", "charged_v3_back", "ki_break_launch", "sim_parry_launch"]:
		strike_atk._execute_charged_v3_or_ki_break_finisher(strike_def, finisher_name, swing_velocity, launch_vector)
	else:
		_separate_fighters_to_canonical_distance(opponent, 8.0)
	var dd_m2: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_m2 and dd_m2.mini_scene_controller:
		dd_m2.mini_scene_controller.notify_melee_completed()


func _on_meteor_smash_completed(p_atk: Node3D, p_vic: Node3D, crater_pos: Vector3, _bound_opp: Node3D) -> void:
	is_in_bullet_time = false
	if _bound_opp and is_instance_valid(_bound_opp) and _bound_opp.has_method("set"):
		_bound_opp.set("is_in_bullet_time", false)
	active_target_dome = null
	var atk_node: Node3D = p_atk if (p_atk and is_instance_valid(p_atk)) else self
	var vic_node: Node3D = p_vic if (p_vic and is_instance_valid(p_vic)) else _bound_opp
	if atk_node and is_instance_valid(atk_node) and atk_node.has_method("apply_meteor_crater_setup"):
		atk_node.apply_meteor_crater_setup(vic_node, crater_pos)
	var dd_ms: DramaticDirector = DramaticDirector.get_active(get_tree())
	if dd_ms and dd_ms.mini_scene_controller:
		dd_ms.mini_scene_controller.notify_melee_completed()


## Aplica la caída en cráter de Meteor Smash (víctima aturdida 3.5s y atacante elevado 11m listo para Super)
func apply_meteor_crater_setup(victim: Node3D, crater_pos: Vector3) -> void:
	if not victim or not is_instance_valid(victim):
		return
	var cx: float = clampf(crater_pos.x, -74.0, 74.0)
	var cz: float = clampf(crater_pos.z, -74.0, 74.0)
	var ground_y: float = get_ground_elevation(Vector3(cx, 0.0, cz))
	var ground_pt := Vector3(cx, ground_y, cz)

	var atk_root: Node3D = get_spatial_root()
	var vic_root: Node3D = victim.get_parent() as Node3D if (bool(victim.get("is_player")) and victim.get_parent() is Node3D) else victim
	var back_dir: Vector3 = atk_root.global_position - ground_pt
	back_dir.y = 0.0
	if back_dir.length_squared() < 0.04:
		back_dir = -atk_root.global_transform.basis.z
		back_dir.y = 0.0
	back_dir = back_dir.normalized() if back_dir.length_squared() > 0.001 else Vector3.BACK

	if vic_root and is_instance_valid(vic_root):
		vic_root.global_position = ground_pt
		_clamp_to_arena(vic_root)
	victim.set("velocity", Vector3.ZERO)
	victim.set("is_knocked_back", false)
	victim.set("is_blocking", false)
	victim.set("is_in_bullet_time", false)
	var stun_sec: float = 3.5
	if has_meta("pending_meteor_crater_stun"):
		stun_sec = clampf(float(get_meta("pending_meteor_crater_stun")), 2.8, 4.0)
		remove_meta("pending_meteor_crater_stun")
	victim.set("ground_crater_stun_timer", stun_sec)
	victim.set("is_staggered", true)
	victim.set("stagger_timer", maxf(float(victim.get("stagger_timer")) if victim.get("stagger_timer") != null else 0.0, stun_sec))
	if victim.get("procedural_animator"):
		victim.procedural_animator.trigger_hit_flinch(1.4, Vector3.UP)

	var perch_xz := Vector3(clampf(ground_pt.x + back_dir.x * 14.5, -74.0, 74.0), 0.0, clampf(ground_pt.z + back_dir.z * 14.5, -74.0, 74.0))
	var perch_ground: float = get_ground_elevation(perch_xz)
	if atk_root and is_instance_valid(atk_root):
		atk_root.global_position = Vector3(perch_xz.x, maxf(ground_y, perch_ground) + 5.2, perch_xz.z)
		_clamp_to_arena(atk_root, true)
	velocity = Vector3.ZERO
	is_knocked_back = false
	is_in_bullet_time = false

	if is_inside_tree() and get_tree():
		var dd_c: DramaticDirector = DramaticDirector.get_active(get_tree())
		if dd_c:
			dd_c.spawn_persistent_crater(ground_pt + Vector3(0.0, 0.04, 0.0), 1.35, true)
		ZenkaiVFXManager.spawn_zenkai_crater_decal(get_tree(), ground_pt + Vector3(0.0, 0.05, 0.0), 3.1, Color(0.78, 0.46, 0.18, 0.90))
		var adm_c: ArenaDestructionManager = ArenaDestructionManager.get_active(get_tree())
		if adm_c:
			adm_c.apply_floor_seismic_impact(ground_pt, victim, self, 28.0)
			adm_c.spawn_debris_burst(ground_pt + Vector3.UP * 0.4, 8, 1.2)
		KiSmokeFX.spawn_smoke_screen(get_tree(), ground_pt + Vector3(0.0, 0.5, 0.0), 3.5, 1.7)
	_spawn_melee_shockwave(ground_pt + Vector3(0.0, 0.35, 0.0))

	_log_combat_event("🔥 ¡RIVAL EN EL CRÁTER! ¡REMÁTALO CON UN SUPER ATAQUE! (+35% carga)", "success")
	var gss = _get_gesture_tree()
	if gss and gss.has_signal("phase_changed"):
		gss.emit_signal("phase_changed", "🔥 ¡RIVAL EN EL CRÁTER! ¡LANZA TU SUPER!")
	if is_in_zenkai_state and not is_match_over:
		trigger_zenkai_match_finish(self, victim, "Caída del Meteoro Zenkai")


## Ejecuta el demoledor Martillazo de Dragon Ball Z como Finisher de corte en Bullet-Time
func _execute_hammer_strike_finisher(opponent: Node3D, swing_velocity: float, recorded_hits: Array, launch_vector: Vector3 = Vector3.ZERO, already_paid_in_dome: bool = false) -> void:
	if not opponent or not is_instance_valid(opponent):
		return

	var my_origin = get_parent() if is_player else null
	var my_pos = my_origin.global_position if my_origin else global_position
	var fwd = (opponent.global_position - my_pos).normalized()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else -global_transform.basis.z

	# 1. Consumo único de Ki para Martillazo desde KiEconomyConfig (evitar doble cobro si ya se pagó en cúpula)
	var cfg_hm: KiEconomyConfig = KiEconomyConfig.get_default()
	var ki_cost: float = float(cfg_hm.melee_hammer_cost) if cfg_hm.get("melee_hammer_cost") != null else 15.0
	var ki_spent: float = 0.0
	if already_paid_in_dome:
		ki_spent = ki_cost
	elif current_ki >= ki_cost:
		current_ki -= ki_cost
		_mark_ki_spent()
		ki_spent = ki_cost
	else:
		ki_spent = current_ki
		var ki_debt = ki_cost - current_ki
		current_ki = 0.0
		_mark_ki_spent()
		var floor_hm: float = maxf(get_active_max_np() * secured_np_threshold_ratio, 100.0)
		current_np = maxf(current_np - ki_debt * 35.0, floor_hm)
	_notify_stats()

	# 2. Factores cinéticos y ratio diferencial de BP
	var v_clean: float = clampf(swing_velocity, 2.0, 5.5)

	var bp_atk: float = maxf(current_np, 1000.0)
	var bp_def: float = maxf(opponent.get("current_np") if opponent.get("current_np") != null else 10000.0, 1000.0)
	var ratio_bp: float = clampf(sqrt(bp_atk / bp_def), 0.35, 3.0)

	# El atacante NO se mueve jamás tras el martillazo
	velocity = Vector3.ZERO
	is_knocked_back = false

	# 3. Daño primario directo (omitido si ya lo aplicó MeleeTargetDome._resolve_unblocked_hit)
	var base_dmg = 550.0 + ki_spent * 8.0
	var bp_dmg_mult = pow(bp_atk / bp_def, 0.6)
	var combo_bonus = 1.0 + float(recorded_hits.size()) * 0.20
	var direct_damage = base_dmg * bp_dmg_mult * combo_bonus
	if is_in_zenkai_state:
		direct_damage *= 2.0

	var hit_pos = opponent.global_position + Vector3(0.0, 1.1, 0.0)

	# 4. Efectos audiovisuales y hápticos
	if procedural_animator and procedural_animator.has_method("trigger_melee_strike"):
		procedural_animator.trigger_melee_strike(4)
	_spawn_melee_shockwave(hit_pos)

	if is_player and my_origin:
		for h in ["LeftHand", "RightHand"]:
			var ctrl = my_origin.get_node_or_null(h)
			if ctrl and ctrl.has_method("trigger_haptic_pulse"):
				ctrl.trigger_haptic_pulse("haptic", 220.0, 1.0, 0.30, 0.0)

	# Flinch con espina y cabeza arqueadas hacia atrás
	if opponent.get("procedural_animator"):
		opponent.procedural_animator.trigger_hit_flinch(1.4, -Vector3.UP)

	# 5. Aplicar daño primario únicamente si no se aplicó ya en la cúpula
	if opponent.has_method("set"):
		opponent.set("is_blocking", false)
	if not already_paid_in_dome and opponent.has_method("take_hit"):
		opponent.take_hit(direct_damage, Vector3.ZERO, false, true)
		increase_np(direct_damage * 0.70)

	# 6. Cálculo cinético de aplastamiento diagonal hacia el suelo (nunca recto vertical para permitir apuntar remate)
	var ki_mult: float = clampf(1.0 + (ki_spent / 25.0) * 0.45, 1.0, 1.35)
	var swing_mult: float = clampf(v_clean / 2.2, 0.85, 1.35)
	var final_speed: float = clampf(28.0 * clampf(ratio_bp, 0.75, 1.45) * ki_mult * swing_mult, 24.0, 40.0)

	var opp_pos_cur: Vector3 = opponent.get_parent().global_position if (opponent.get("is_player") and opponent.get_parent() is Node3D) else opponent.global_position
	var ground_h: float = get_ground_elevation(opp_pos_cur)
	var height_above_ground: float = opp_pos_cur.y - ground_h
	var final_impulse: Vector3 = build_hammer_launch_impulse(fwd, final_speed, height_above_ground)
	if height_above_ground <= 2.5:
		_spawn_ground_crash_vfx(Vector3(opp_pos_cur.x, ground_h + 0.05, opp_pos_cur.z), false)
	if opponent.get("is_player") and opponent.get_parent() is Node3D:
		var p_orig_hm: Node3D = opponent.get_parent()
		p_orig_hm.global_position.y = maxf(p_orig_hm.global_position.y, ground_h + 0.35)
	else:
		opponent.global_position.y = maxf(opp_pos_cur.y, ground_h + 0.95)
	if opponent.has_method("set"):
		opponent.set("is_in_bullet_time", false)
	if opponent.has_method("launch_ballistic"):
		opponent.launch_ballistic(final_impulse, 1.35, 14.0)
	else:
		opponent.set("knockback_drag", 9.0)
		opponent.set("velocity", final_impulse)
		opponent.set("is_knocked_back", true)
		opponent.set("is_ballistic_launch", true)
	if bool(opponent.get("is_player")) and opponent.has_method("begin_air_brake"):
		opponent.begin_air_brake(final_impulse.length(), direct_damage, bp_atk, 9.0)

	is_in_bullet_time = false
	is_in_followup_bullet_time = false
	if opponent.has_method("set"):
		opponent.set("is_in_bullet_time", false)
	active_target_dome = null

	_log_combat_event("🔨 ¡MARTILLAZO DBZ CONTRA EL SUELO! Impacto a %.1f m/s (BP Ratio: %.2f)." % [final_speed, ratio_bp], "success")
	print("[HammerFinisher] Martillazo al suelo conectado: daño=%.0f NP, vel=%.1f m/s." % [direct_damage, final_speed])
	_check_transformation_unlocks()

	# Si el atacante estaba en Estado Zenkai, el Martillazo conectado cierra el combate; si no, activa secuencia / Rebote Z
	if is_in_zenkai_state and not is_match_over:
		var gss_z = _get_gesture_tree()
		if gss_z and gss_z.has_signal("phase_changed"):
			gss_z.emit_signal("phase_changed", "¡FASE LIBRE! (MARTILLAZO ZENKAI)")
		trigger_zenkai_match_finish(self, opponent, "Martillazo Zenkai")
	elif not is_match_over:
		var opp_already_crashed: bool = bool(opponent.get("is_defenseless_crash"))
		_start_followup_controller(opponent, 1.45, "hammer_strike", not opp_already_crashed)


## Ejecuta lanzamiento direccional (Ataque Cargado v3 Atrás/Arriba/Lateral o Golpe Fuerte por Ki == 0)
func _execute_charged_v3_or_ki_break_finisher(opponent: Node3D, mode: String, swing_velocity: float, launch_vector: Vector3 = Vector3.ZERO) -> void:
	if not opponent or not is_instance_valid(opponent):
		return

	var my_origin = get_parent() if is_player else null
	var my_pos = my_origin.global_position if my_origin else global_position
	var fwd = (opponent.global_position - my_pos).normalized()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else -global_transform.basis.z
	var side_ax: Vector3 = fwd.cross(Vector3.UP).normalized()

	var bp_atk: float = maxf(current_np, 1000.0)
	var bp_def: float = maxf(opponent.get("current_np") if opponent.get("current_np") != null else 10000.0, 1000.0)
	var ratio_bp: float = clampf(sqrt(bp_atk / bp_def), 0.78, 1.38)
	var v_mult: float = clampf(swing_velocity / 2.6, 0.88, 1.25)

	velocity = Vector3.ZERO
	is_knocked_back = false
	is_ballistic_launch = false
	ballistic_elapsed = 0.0

	var launch_dir: Vector3 = (fwd * 3.8 + Vector3.UP * 0.55).normalized()
	if launch_vector.length_squared() > 0.1:
		launch_dir = launch_vector.normalized()
	elif mode == "charged_v3_up":
		launch_dir = (fwd * 2.7 + Vector3.UP * 1.45).normalized()

	var h_dir_v3: Vector3 = Vector3(launch_dir.x, 0.0, launch_dir.z)
	h_dir_v3 = h_dir_v3.normalized() if h_dir_v3.length_squared() > 0.01 else fwd

	var mode_tag: String = "HACIA ATRÁS"
	var horiz_speed: float
	var vert_speed: float
	var is_upward_diag: bool = (mode == "charged_v3_up") or (launch_dir.y > 0.35)
	if is_upward_diag:
		mode_tag = "DIAGONAL ARRIBA"
		horiz_speed = clampf(28.0 * ratio_bp * v_mult, 25.0, 35.0)
		vert_speed = clampf(9.2 * ratio_bp, 7.6, 11.2)
	else:
		if absf(launch_dir.dot(side_ax)) > 0.45:
			mode_tag = "LATERAL"
		var kb_boost: float = 1.0
		if mode == "ki_break_launch":
			kb_boost = 1.10
			mode_tag = "IMBLOQUEABLE (SIN KI)"
		elif mode == "sim_parry_launch":
			mode_tag = "PARRY DECISIVO"
		horiz_speed = clampf(30.0 * ratio_bp * v_mult * kb_boost, 26.0, 39.5)
		vert_speed = clampf(7.8 * ratio_bp, 6.5, 10.2)

	var opp_is_player: bool = bool(opponent.get("is_player"))
	if opp_is_player:
		horiz_speed = minf(horiz_speed, 33.0)
		vert_speed = minf(vert_speed, 10.0)

	var final_impulse: Vector3 = clamp_launch_angle_diagonal(h_dir_v3 * horiz_speed + Vector3.UP * vert_speed, 28.0, h_dir_v3)
	var final_speed: float = final_impulse.length()

	var hit_pos: Vector3 = opponent.global_position + Vector3(0.0, 1.1, 0.0)
	if procedural_animator and procedural_animator.has_method("trigger_melee_strike"):
		procedural_animator.trigger_melee_strike(2 if mode == "charged_v3_up" else 5)
	_spawn_melee_shockwave(hit_pos)

	if opponent.get("procedural_animator"):
		opponent.procedural_animator.trigger_hit_flinch(1.1, -fwd)

	if is_player and my_origin:
		for h in ["LeftHand", "RightHand"]:
			var ctrl = my_origin.get_node_or_null(h)
			if ctrl and ctrl.has_method("trigger_haptic_pulse"):
				ctrl.trigger_haptic_pulse("haptic", 200.0, 1.0, 0.22, 0.0)

	is_in_bullet_time = false
	is_in_followup_bullet_time = false
	if opponent.has_method("set"):
		opponent.set("is_in_bullet_time", false)
	active_target_dome = null

	if not opp_is_player:
		var g_v3: float = get_ground_elevation(opponent.global_position)
		opponent.global_position.y = maxf(opponent.global_position.y, g_v3 + 0.85)

	if opponent.has_method("launch_ballistic"):
		opponent.launch_ballistic(final_impulse, 1.18, 10.5)
	else:
		opponent.set("knockback_drag", 12.0)
		opponent.set("velocity", final_impulse)
		opponent.set("is_knocked_back", true)
	if opp_is_player and opponent.has_method("begin_air_brake"):
		opponent.begin_air_brake(final_speed, 550.0, bp_atk, 12.0)

	_log_combat_event("💥 ¡GOLPE LANZADOR (%s)! Rival expulsado a %.1f m/s." % [mode_tag, final_speed], "success")
	var gss = _get_gesture_tree()
	if gss and gss.has_signal("phase_changed"):
		gss.emit_signal("phase_changed", "¡FASE LIBRE! (%s)" % mode_tag)

	# Zenkai K.O. solo por remates claros (V3), nunca por Parry suelto ni por simple falta de Ki (ki_break_launch)
	if is_in_zenkai_state and not is_match_over and mode != "sim_parry_launch" and mode != "ki_break_launch":
		trigger_zenkai_match_finish(self, opponent, "Remate Zenkai (%s)" % mode_tag)
	elif not is_match_over:
		var s_f: float = 1.35 if is_upward_diag else 1.20
		_start_followup_controller(opponent, s_f, mode_tag, true)


## Separa a los combatientes garantizando la distancia canónica de combate (8.0m) sin disparar knockback ni repulsión
func _separate_fighters_to_canonical_distance(opponent: Node3D, target_distance: float = 8.0) -> void:
	if not opponent or not is_instance_valid(opponent):
		return

	# Blindaje físico durante el Desenganche Z para que _process_mutual_body_collision no aplique empuje de 9 m/s encima del Tween
	_tactical_separation_timer = 0.75
	_proximity_repulsion_cooldown = maxf(_proximity_repulsion_cooldown, 0.90)
	if opponent.has_method("set"):
		opponent.set("_tactical_separation_timer", 0.75)
		var opp_rc: Variant = opponent.get("_proximity_repulsion_cooldown")
		opponent.set("_proximity_repulsion_cooldown", maxf(float(opp_rc) if opp_rc != null else 0.0, 0.90))
	velocity = Vector3.ZERO
	is_knocked_back = false
	is_ballistic_launch = false
	ballistic_elapsed = 0.0
	is_flying_to_opponent = false
	opponent.set("velocity", Vector3.ZERO)
	opponent.set("is_knocked_back", false)
	opponent.set("is_ballistic_launch", false)
	opponent.set("ballistic_elapsed", 0.0)
	opponent.set("is_flying_to_opponent", false)

	# Si la IA es quien ejecutó la acción, la IA retrocede respecto al jugador para mantener el espacio de combate
	if not is_player:
		var opp_origin = opponent.get_parent() if opponent.get("is_player") else null
		var opp_cam = opp_origin.get_node_or_null("XRCamera3D") if opp_origin else null
		var p_head = opp_cam.global_position if opp_cam else (opp_origin.global_position if opp_origin else opponent.global_position)
		var p_h = Vector3(p_head.x, 0.0, p_head.z)
		var ai_h = Vector3(global_position.x, 0.0, global_position.z)
		var current_d = ai_h.distance_to(p_h)
		if current_d >= target_distance:
			return
		var away_dir = (ai_h - p_h).normalized()
		if away_dir.length_squared() < 0.01:
			away_dir = global_transform.basis.z
			away_dir.y = 0.0
			away_dir = away_dir.normalized() if away_dir.length_squared() > 0.01 else Vector3.FORWARD
		var target_ai_pos = p_h + away_dir * target_distance
		target_ai_pos.y = get_ground_elevation(target_ai_pos)

		if is_inside_tree() and get_tree():
			KiSmokeFX.spawn_smoke(get_tree(), global_position + Vector3(0.0, 0.25, 0.0), 0.90)
		play_character_action_audio("common.dodge_vanish", false)
		if procedural_animator and procedural_animator.has_method("trigger_melee_block"):
			procedural_animator.trigger_melee_block(1)
		var tw_self = create_tween()
		tw_self.tween_property(self, "global_position", target_ai_pos, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_self.tween_callback(func(): _clamp_to_arena(self))
		print("[Combat] Separación canónica: IA retrocedió suavemente a %.1fm del jugador." % target_distance)
		return

	# Si el jugador ejecutó la acción (atacante), el oponente IA es quien se aleja
	var my_origin = get_parent() if is_player else null
	var cam: Camera3D = my_origin.get_node_or_null("XRCamera3D") if my_origin else null

	var p_pos = cam.global_position if cam else (my_origin.global_position if my_origin else global_position)
	var p_h = Vector3(p_pos.x, 0.0, p_pos.z)
	var opp_h = Vector3(opponent.global_position.x, 0.0, opponent.global_position.z)

	var current_dist = p_h.distance_to(opp_h)
	if current_dist >= target_distance:
		print("[Combat] Combatientes ya a distancia adecuada (%.1fm >= %.1fm). Sin reajuste necesario." % [current_dist, target_distance])
		return

	var fwd_dir = (opp_h - p_h).normalized()
	if fwd_dir.length_squared() < 0.01:
		fwd_dir = -cam.global_transform.basis.z if cam else -global_transform.basis.z
		fwd_dir.y = 0.0
		fwd_dir = fwd_dir.normalized() if fwd_dir.length_squared() > 0.01 else Vector3.FORWARD

	# Destino canónico del oponente IA: exactamente a target_distance frente a la cabeza del jugador
	var target_opp_pos = p_h + fwd_dir * target_distance
	target_opp_pos.y = get_ground_elevation(target_opp_pos)

	if opponent.is_inside_tree() and opponent.get_tree():
		KiSmokeFX.spawn_smoke(opponent.get_tree(), opponent.global_position + Vector3(0.0, 0.25, 0.0), 0.90)
	if opponent.has_method("play_character_action_audio"):
		opponent.play_character_action_audio("common.dodge_vanish", false)
	var opp_anim: Variant = opponent.get("procedural_animator")
	if opp_anim and opp_anim.has_method("trigger_melee_block"):
		opp_anim.trigger_melee_block(1)

	# Desplazamiento limpio y suave del oponente IA hacia la distancia canónica (0.35s)
	var tw_opp = opponent.create_tween()
	tw_opp.tween_property(opponent, "global_position", target_opp_pos, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_opp.tween_callback(func(): _clamp_to_arena(opponent))
	print("[Combat] Separación canónica garantizada: Oponente reubicado a %.1fm." % target_distance)


## Inicia la secuencia de lanzamiento aéreo y activa el Follow-Up Bullet-Time tras 1 segundo
func _launch_and_start_followup(opponent: Node3D, launch_vector: Vector3, strike_factor: float = 1.0, reason: String = "") -> void:
	if not opponent or not is_instance_valid(opponent):
		return

	# Asegurar componente de elevación aérea y propulsión horizontal enérgica
	var h_comp = Vector3(launch_vector.x, 0.0, launch_vector.z)
	var h_dir = h_comp.normalized() if h_comp.length_squared() > 0.01 else -global_transform.basis.z
	h_dir.y = 0.0
	h_dir = h_dir.normalized()

	var bp_atk: float = maxf(current_np, 1000.0)
	var bp_def: float = maxf(opponent.get("current_np") if opponent.get("current_np") != null else 10000.0, 1000.0)
	var ratio_bp: float = clampf(sqrt(bp_atk / bp_def), 0.78, 1.35)
	var ki_mult: float = 1.0 + (current_ki / maxf(get_max_ki(), 1.0)) * 0.16

	var horiz_speed: float
	var vert_speed: float
	if launch_vector.y > 4.0:
		horiz_speed = clampf(28.0 * ratio_bp * ki_mult, 25.0, 35.0)
		vert_speed = clampf(9.2 * ratio_bp, 7.6, 11.2)
	else:
		horiz_speed = clampf(28.0 * ratio_bp * ki_mult, 25.0, 36.0)
		vert_speed = clampf(7.6 * ratio_bp, 6.2, 9.6)
	if bool(opponent.get("is_player")):
		horiz_speed = minf(horiz_speed, 32.0)
		vert_speed = minf(vert_speed, 10.0)
	var final_impulse: Vector3 = clamp_launch_angle_diagonal(h_dir * horiz_speed + Vector3.UP * vert_speed, 28.0, h_dir)

	var ground_h = get_ground_elevation(opponent.global_position)
	if opponent.get("is_player"):
		var p_orig = opponent.get_parent()
		if p_orig is Node3D:
			p_orig.global_position.y = maxf(p_orig.global_position.y, ground_h)
	else:
		opponent.global_position.y = maxf(opponent.global_position.y, ground_h + 0.85)

	if opponent.has_method("launch_ballistic"):
		opponent.launch_ballistic(final_impulse, 1.18, 10.5)
	else:
		opponent.set("knockback_drag", 12.0)
		opponent.set("velocity", final_impulse)
		opponent.set("is_knocked_back", true)

	_start_followup_controller(opponent, maxf(strike_factor, ratio_bp), reason, true)


func _start_followup_controller(opponent: Node3D, strike_factor: float = 1.0, reason: String = "", award_launch_bonus: bool = true) -> void:
	if is_match_over or not opponent or not is_instance_valid(opponent):
		return
	if active_followup_controller and is_instance_valid(active_followup_controller):
		active_followup_controller.queue_free()
		active_followup_controller = null
	var ctrl: Node3D = FollowUpSequenceControllerClass.new()
	ctrl.name = "FollowUpSequenceController"
	var target_parent: Node = get_tree().current_scene if (is_inside_tree() and get_tree() and get_tree().current_scene) else get_parent()
	if target_parent:
		target_parent.add_child(ctrl)
	else:
		add_sibling(ctrl)
	ctrl.start_sequence(self, opponent, strike_factor, reason, award_launch_bonus)


func _start_followup_airborne_sequence(opponent: Node3D, launch_vector: Vector3) -> void:
	_launch_and_start_followup(opponent, launch_vector, 1.0, "melee_launch")


## Finaliza el Follow-Up Bullet-Time
func _end_followup_bullet_time(timed_out: bool = false) -> void:
	if active_followup_controller and is_instance_valid(active_followup_controller):
		if active_followup_controller.has_method("_finish_sequence"):
			active_followup_controller._finish_sequence("external_end", timed_out)
		return
	if not is_in_followup_bullet_time:
		return
	is_in_followup_bullet_time = false
	Engine.time_scale = 1.0
	_hide_followup_decision_banner()

	var target_opp = opponent_airborne_target
	opponent_airborne_target = null
	if timed_out:
		combat_chain_depth = 0

	if target_opp and is_instance_valid(target_opp):
		var my_origin = get_parent() if is_player else null
		var cam: Camera3D = my_origin.get_node_or_null("XRCamera3D") if my_origin else null
		var p_pos = cam.global_position if cam else (my_origin.global_position if my_origin else global_position)
		var current_dist = p_pos.distance_to(target_opp.global_position)

		if timed_out or current_dist < 6.5:
			_separate_fighters_to_canonical_distance(target_opp, 8.0)
			_log_combat_event("Secuencia aérea concluida. Separación táctica restablecida (8.0m).", "info")
		else:
			target_opp.set("velocity", Vector3.ZERO)
			target_opp.set("is_knocked_back", false)
			target_opp.set("is_ballistic_launch", false)
			target_opp.set("ballistic_elapsed", 0.0)


func get_chain_ki_multiplier() -> float:
	if combat_chain_depth <= 1:
		return 1.0
	var step: float = KiEconomyConfig.get_default().chain_ki_cost_step
	return 1.0 + float(combat_chain_depth - 1) * step


func start_post_super_followup(opponent: Node3D) -> bool:
	if is_match_over or not opponent or not is_instance_valid(opponent):
		return false
	if bool(opponent.get("is_match_over")):
		return false
	if combat_chain_depth >= 6:
		return false
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	var min_ki: float = float(cfg.post_super_followup_min_ki) if cfg.get("post_super_followup_min_ki") != null else 12.0
	if current_ki < min_ki:
		return false
	if opponent.has_method("enter_airborne_launched") and int(opponent.get("vulnerability_state")) == VulnerabilityState.NONE:
		opponent.enter_airborne_launched(maxf(current_np, 1000.0), 1.25, 26.0)
	_start_followup_controller(opponent, 1.25, "post_super", true)
	return true


func start_counter_melee_reversal(opponent: Node3D, use_z_dash: bool = false, stagger_sec: float = 0.55, reason: String = "counter_reversal") -> bool:
	if is_match_over or not opponent or not is_instance_valid(opponent):
		return false
	if bool(opponent.get("is_match_over")) or is_in_bullet_time or bool(opponent.get("is_in_bullet_time")):
		return false
	combat_chain_depth = 0
	opponent.set("combat_chain_depth", 0)
	vulnerability_state = VulnerabilityState.NONE
	is_defenseless_crash = false
	crashed_stamped_timer = 0.0
	is_knocked_back = false
	is_ballistic_launch = false
	air_juggle_suspend_timer = 0.0
	opponent.set("is_staggered", true)
	opponent.set("stagger_timer", maxf(stagger_sec, 0.35))
	_log_combat_event("⚡ ¡CONTRAATAQUE! TURNO INVERTIDO (%s)" % reason, "success")
	if use_z_dash:
		var my_p: Vector3 = get_spatial_root().global_position if has_method("get_spatial_root") else global_position
		var opp_p: Vector3 = opponent.get_spatial_root().global_position if opponent.has_method("get_spatial_root") else opponent.global_position
		var can_dash: bool = _get_opponent() == opponent and my_p.distance_to(opp_p) > 3.2
		if can_dash:
			is_target_locked = true
			start_flight_to_opponent()
			if is_flying_to_opponent:
				pending_followup_bonus_hits = max(pending_followup_bonus_hits, 1)
				_dash_speed_mult = maxf(_dash_speed_mult, 1.85)
				return true
	pending_followup_bonus_hits = max(pending_followup_bonus_hits, 1)
	_start_melee_bullet_time(opponent)
	return is_in_bullet_time


func trigger_explosive_wave_chain_break() -> bool:
	if is_match_over:
		return false
	if vulnerability_state == VulnerabilityState.CRASHED_STAMPED or is_defenseless_crash:
		return false
	if vulnerability_state == VulnerabilityState.AIRBORNE_LAUNCHED:
		return false
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	if current_ki < cfg.melee_explosive_wave_cost:
		return false
	var opp: Node3D = _get_opponent()
	if opp and is_instance_valid(opp):
		var opp_fu: Variant = opp.get("active_followup_controller")
		if opp_fu != null and is_instance_valid(opp_fu) and opp_fu.has_method("is_in_intro_pause") and bool(opp_fu.is_in_intro_pause()):
			return false
	var in_opp_chain: bool = opp != null and is_instance_valid(opp) and bool(opp.get("is_in_followup_bullet_time"))
	if not in_opp_chain and not is_knocked_back and not is_air_brake_active:
		return false

	consume_ki(cfg.melee_explosive_wave_cost)
	velocity = Vector3.ZERO
	is_knocked_back = false
	is_air_brake_active = false
	combat_chain_depth = 0

	var my_pos: Vector3 = get_parent().global_position if (is_player and get_parent()) else global_position
	_spawn_melee_shockwave(my_pos + Vector3.UP * 1.0)
	KiSmokeFX.spawn_smoke(get_tree(), my_pos, 1.3)
	play_character_action_audio("common.furia_activate", false, "common.dodge_vanish")

	if opp and is_instance_valid(opp):
		if opp.has_method("_end_followup_bullet_time"):
			opp._end_followup_bullet_time(false)
		opp.set("combat_chain_depth", 0)
		if opp.has_method("_stop_flight"):
			opp._stop_flight()
		var push_dir: Vector3 = (opp.global_position - my_pos)
		push_dir.y = 0.0
		push_dir = push_dir.normalized() if push_dir.length_squared() > 0.01 else -global_transform.basis.z
		if opp.has_method("apply_knockback"):
			opp.apply_knockback(push_dir, 18.0)

	_log_combat_event("💥 ¡ONDA EXPANSIVA! Cadena enemiga cortada (-%d Ki)" % int(cfg.melee_explosive_wave_cost), "warning")
	return true


func execute_shunkan_ido_flank() -> bool:
	if is_match_over or is_in_bullet_time or is_in_beam_sequence or is_in_beam_clash or is_flying_to_opponent:
		return false
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	if current_ki < cfg.melee_vanish_cost:
		return false
	var opp: Node3D = _get_opponent()
	if not opp or not is_instance_valid(opp):
		return false
	consume_ki(cfg.melee_vanish_cost)
	var opp_pos: Vector3 = opp.global_position
	var side_sign: float = -1.0 if randf() < 0.5 else 1.0
	var to_me: Vector3 = (global_position - opp_pos)
	to_me.y = 0.0
	var base_dir: Vector3 = to_me.normalized() if to_me.length_squared() > 0.01 else Vector3.BACK
	var flank_dir: Vector3 = base_dir.rotated(Vector3.UP, side_sign * deg_to_rad(135.0))
	var dest: Vector3 = opp_pos + flank_dir * 11.5
	dest.y = get_ground_elevation(dest)
	if is_player and get_parent() is Node3D:
		var orig: Node3D = get_parent() as Node3D
		orig.global_position = Vector3(dest.x, maxf(orig.global_position.y, dest.y), dest.z)
		_clamp_to_arena(orig)
	else:
		global_position = Vector3(dest.x, maxf(global_position.y, dest.y), dest.z)
		_clamp_to_arena(self)
	_spawn_melee_shockwave(dest + Vector3.UP * 1.0)
	play_character_action_audio("common.dodge_vanish", false)
	_log_combat_event("⚡ ¡SHUNKAN IDŌ! Teletransporte táctico (-%d Ki)" % int(cfg.melee_vanish_cost), "info")
	return true


func _show_followup_decision_banner() -> void:
	_hide_followup_decision_banner()
	if not is_player or not is_inside_tree():
		return
	var orig: Node = get_parent()
	var cam: Camera3D = orig.get_node_or_null("XRCamera3D") as Camera3D if orig else null
	if not cam or not is_instance_valid(cam):
		return
	var anchor := Node3D.new()
	anchor.name = "FollowUpDecisionBanner"
	anchor.position = Vector3(0.0, 0.26, -1.20)
	cam.add_child(anchor)

	var lbl := Label3D.new()
	lbl.text = "⚡ ¡BULLET-TIME DE SEGUIMIENTO! (4.0s)\nPuño al frente: Meteor Chase | Súper: Carga Rápida | Gatillo: Renzoku x3"
	lbl.font_size = 24
	lbl.pixel_size = 0.00125
	lbl.no_depth_test = true
	lbl.render_priority = 122
	lbl.modulate = Color(1.0, 0.90, 0.25)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
	anchor.add_child(lbl)
	_followup_banner_node = anchor


func _hide_followup_decision_banner() -> void:
	if _followup_banner_node and is_instance_valid(_followup_banner_node):
		_followup_banner_node.queue_free()
	_followup_banner_node = null


## Genera la onda de choque expansiva del impacto físico masivo vía ZenkaiVFXManager
func _spawn_melee_shockwave(pos: Vector3) -> void:
	if not is_inside_tree() or not get_tree():
		return
	ZenkaiVFXManager.spawn_zenkai_explosion(get_tree(), pos, 1, Color(1.0, 0.92, 0.35, 0.95), false)
	ZenkaiVFXManager.spawn_zenkai_impact_flash(get_tree(), pos, Color(1.0, 0.96, 0.55, 1.0), 1.1)


## Genera el cráter visual y destello tras estrellarse contra el suelo (Ring o Llanura)
func _spawn_ground_crash_vfx(pos: Vector3, is_stone_ring: bool) -> void:
	if not is_inside_tree() or not get_tree():
		return
	var crater_col: Color = Color(0.95, 0.88, 0.65, 0.92) if is_stone_ring else Color(0.80, 0.68, 0.48, 0.88)
	ZenkaiVFXManager.spawn_zenkai_crater_decal(get_tree(), pos, 2.2, crater_col)
	ZenkaiVFXManager.spawn_zenkai_impact_flash(get_tree(), pos + Vector3.UP * 0.25, Color(1.0, 0.85, 0.45, 0.95), 1.35)


## Genera un destello visual en el punto del impacto de la ráfaga vía ZenkaiVFXManager
func _spawn_flurry_spark(pos: Vector3) -> void:
	if not is_inside_tree() or not get_tree():
		return
	ZenkaiVFXManager.spawn_zenkai_impact_flash(get_tree(), pos, Color(1.0, 0.85, 0.25, 0.95), 0.45)


func _ensure_character_audio_players() -> void:
	if char_voice_player == null or not is_instance_valid(char_voice_player):
		char_voice_player = AudioStreamPlayer3D.new()
		char_voice_player.name = "CharVoicePlayer3D"
		char_voice_player.unit_size = 7.0
		char_voice_player.max_distance = 40.0
		char_voice_player.position = Vector3(0.0, 1.4, 0.0)
		add_child(char_voice_player)
	if char_sfx_player == null or not is_instance_valid(char_sfx_player):
		char_sfx_player = AudioStreamPlayer3D.new()
		char_sfx_player.name = "CharSfxPlayer3D"
		char_sfx_player.unit_size = 7.0
		char_sfx_player.max_distance = 40.0
		char_sfx_player.position = Vector3(0.0, 1.1, 0.0)
		add_child(char_sfx_player)


func play_character_action_audio(action_or_suffix: String, is_voice: bool = true, fallback_action: String = "") -> void:
	_ensure_character_audio_players()
	var target_player: AudioStreamPlayer3D = char_voice_player if is_voice else char_sfx_player
	if not target_player or not is_instance_valid(target_player):
		return
	var act_id: String = action_or_suffix
	if not ("." in act_id):
		var c_name: String = character_data.character_name if character_data else "Goku"
		act_id = AudioActionManager.get_character_action_id(c_name, action_or_suffix)
	if not AudioActionManager.has_action_sounds(act_id) and not fallback_action.is_empty():
		act_id = fallback_action
	if not AudioActionManager.has_action_sounds(act_id):
		return
	target_player.pitch_scale = randf_range(0.95, 1.05)
	AudioActionManager.play_action(act_id, target_player)
	if is_voice:
		_mouth_voice_timer = 0.45
