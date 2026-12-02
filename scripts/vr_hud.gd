@tool
extends Node3D

# --- Ancla FOV (overlay en XRCamera3D; NO CanvasLayer — no se ve en HMD OpenXR) ---
@export var distance_from_camera: float = 0.82
@export var horizontal_offset: float = -0.20
@export var vertical_offset: float = -0.18
@export var tilt_angle_degrees: float = 8.0
@export var yaw_angle_degrees: float = 8.0
@export var enable_debug_tooltip: bool = false

@onready var sub_viewport: SubViewport = $SubViewport
@onready var hud_mesh: MeshInstance3D = $HUDMesh

# --- Elementos de la Interfaz Canónica de Dragon Ball (Micro-HUD Jugador fijo al FOV) ---
const ZENKAI_UI_DIR: String = "res://assets/ui_zenkai/"
const HexPortraitUtil = preload("res://scripts/hex_portrait_util.gd")
const HUD_VIEWPORT_SIZE := Vector2i(420, 280)
const HUD_MESH_SIZE := Vector2(0.255, 0.170)
const POWER_SCAN_DURATION: float = 3.0
var _ui_tex_cache: Dictionary = {}
var _screen_hud_layout: Control = null

var scouter_panel: Panel = null
var _player_hex_rect: TextureRect = null
var _player_hex_halo: TextureRect = null
var _enemy_hex_rect: TextureRect = null
var _enemy_hex_halo: TextureRect = null
var _rival_form_label: Label = null
var player_badge_label: Label = null
var rival_scouter_label: Label = null
var bp_title_label: Label = null
var bp_value_label: Label = null
var threshold_labels: Array[Label] = []
var _threshold_icons: Array[TextureRect] = []
var ki_text_label: Label = null
var ki_cost_label: Label = null
var ki_progress_bar: ProgressBar = null
var _ki_ring: TextureProgressBar = null
var guard_badge_label: Label = null
var zenkai_badge_label: Label = null
var action_status_label: Label = null
var status_pill_panel: PanelContainer = null
var status_pill_label: Label = null
var status_pill_style: StyleBoxFlat = null
var dramatic_bonus_panel: PanelContainer = null
var dramatic_bonus_label: Label = null
var _cooldowns_panel: PanelContainer = null
var super_cooldowns_label: Label = null
var _power_slots_hbox: HBoxContainer = null
var _power_slot_icons: Array[TextureRect] = []
var _power_slot_overlays: Array[Label] = []
var _transform_hint_panel: PanelContainer = null
var _transform_hint_style: StyleBox = null
var transform_hint_label: Label = null
var _scouter_panel_style: StyleBoxFlat = null
var _scan_panel: PanelContainer = null
var _scan_label: Label = null
var _scan_timer: float = 0.0
var _last_scan_text: String = ""
var _corner_hud_ready: bool = false
var _power_scan_connected: bool = false

var gesture_tree_ref: Node = null
var player_instance: Node = null
var enemy_instance: Node = null

# --- Estado del Combate Dinámico ---
var ki_max: float = 100.0
var ki_current: float = 50.0 
var np_max: float = 20000.0
var np_current: float = 9000.0

var is_recharging: bool = false
var is_heavy_recharge: bool = false
var zenkai_pulse_timer: float = 0.0
var _pulse_redraw_accum: float = 0.0
var _status_override_timer: float = 0.0
var _status_override_text: String = ""
var _status_override_color: Color = Color(1.0, 0.92, 0.45)
var _was_low_ki: bool = false
var _vignette_mesh: MeshInstance3D = null
var _vignette_mat: ShaderMaterial = null
var _hit_vignette_timer: float = 0.0
var _vignette_pulse_t: float = 0.0
var _last_np_for_vignette: float = -1.0
var _last_approach_pct: int = -1
const VRVignetteShader = preload("res://shaders/vr_vignette.gdshader")

# --- Historial de Depuración VR ---
var debug_history: Array[String] = []

# --- Nodos Procedimentales del Debug Tooltip (Cámara flotante superior) ---
var tooltip_viewport: SubViewport = null
var tooltip_mesh: MeshInstance3D = null
var tooltip_debug_logs: RichTextLabel = null
var tooltip_live_joints: Label = null

# --- Nodos Procedimentales de la Guía de Movimientos (Cámara flotante abajo a la derecha) ---
var moves_guide_viewport: SubViewport = null
var moves_guide_mesh: MeshInstance3D = null
var moves_guide_label: RichTextLabel = null
var moves_guide_mode_label: Label = null
var current_controller_mode: bool = true


var left_wrist_node: Node3D = null
var is_wrist_mode: bool = false
var wrist_hud_scale: float = 0.0

# Cachés de nodos/posiciones para Zero Allocations en hot paths (90 FPS VR)
var _cached_xr_origin: XROrigin3D = null
var _cached_left_ctrl: XRController3D = null
var _cached_camera: Camera3D = null
var _wrist_pos_cache: Vector3 = Vector3.ZERO
var _palm_pos_cache: Vector3 = Vector3.ZERO

# Caché dirty-flag para eliminar asignaciones de texto y redraws redundantes del SubViewport (90 FPS VR)
var _hud_dirty: bool = true
var _last_ki_int: int = -1
var _last_max_ki_int: int = -1
var _last_np_int: int = -1
var _last_np_pct_tier: int = -1
var _last_bp_mult: float = -1.0
var _last_recharging: bool = false
var _last_enemy_np_int: int = -1
var _last_player_np_comp: int = -1
var _last_enemy_mult: float = -1.0
var _last_guard_state: int = -1
var _last_zenkai_state: bool = false
var _last_zenkai_comeback: bool = false
var _last_furia_state: bool = false
var _last_buff_text: String = ""
var _last_dramatic_hud_text: String = ""
var _last_cooldowns_hud_text: String = ""
var _cd_hud_timer: float = 0.0
var _last_transform_hint_text: String = ""
var _last_status_override_active: bool = false
var _last_player_hex_path: String = ""
var _last_enemy_hex_path: String = ""
var _last_rival_form_text: String = ""

func _ready() -> void:
	if not sub_viewport or not hud_mesh:
		return

	# Material overlay VR: sin depth test, prioridad alta (debajo de prompts 126+)
	var mat := StandardMaterial3D.new()
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = sub_viewport.get_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = 110
	hud_mesh.material_override = mat

	sub_viewport.size = HUD_VIEWPORT_SIZE
	sub_viewport.transparent_bg = true
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if hud_mesh.mesh is QuadMesh:
		(hud_mesh.mesh as QuadMesh).size = HUD_MESH_SIZE

	_ensure_viewport_hud_layout()
	_build_dragon_ball_hud()

	if not Engine.is_editor_hint():
		call_deferred("_anchor_hud_to_camera")
		if enable_debug_tooltip:
			call_deferred("_setup_debug_tooltip")
		call_deferred("_setup_moves_guide_hud")
		call_deferred("_connect_voice_combat_signals")
		call_deferred("_connect_power_scan_signals")


func _connect_voice_combat_signals() -> void:
	if not VoiceCombatManager:
		return
	if not VoiceCombatManager.shout_started.is_connected(_on_voice_shout_started):
		VoiceCombatManager.shout_started.connect(_on_voice_shout_started)
	if not VoiceCombatManager.power_phase1_chant_detected.is_connected(_on_voice_phase1_chant):
		VoiceCombatManager.power_phase1_chant_detected.connect(_on_voice_phase1_chant)
	if not VoiceCombatManager.power_phase2_release_detected.is_connected(_on_voice_phase2_release):
		VoiceCombatManager.power_phase2_release_detected.connect(_on_voice_phase2_release)


func _on_voice_shout_started(_intensity: float) -> void:
	_status_override_text = "GRITO KI ACTIVO"
	_status_override_color = Color(0.45, 0.95, 1.0)
	_status_override_timer = 1.4


func _on_voice_phase1_chant(power_id: String) -> void:
	_status_override_text = "CARGA VOZ: %s..." % power_id.replace("_", " ").to_upper()
	_status_override_color = Color(0.45, 0.95, 1.0)
	_status_override_timer = 2.0


func _on_voice_phase2_release(power_id: String, is_perfect_combo: bool) -> void:
	if is_perfect_combo:
		_status_override_text = "¡%s PERFECTO +20%%!" % power_id.replace("_", " ").to_upper()
		_status_override_color = Color(1.0, 0.88, 0.25)
	else:
		_status_override_text = "¡REMATE VOZ +8%%!"
		_status_override_color = Color(1.0, 0.72, 0.25)
	_status_override_timer = 2.4


func _exit_tree() -> void:
	if tooltip_mesh and is_instance_valid(tooltip_mesh):
		tooltip_mesh.queue_free()
	tooltip_mesh = null
	if moves_guide_mesh and is_instance_valid(moves_guide_mesh):
		moves_guide_mesh.queue_free()
	moves_guide_mesh = null


func _ensure_viewport_hud_layout() -> Control:
	if sub_viewport == null or not is_instance_valid(sub_viewport):
		return null
	var layout: Control = sub_viewport.get_node_or_null("HUDLayout") as Control
	if layout == null:
		layout = Control.new()
		layout.name = "HUDLayout"
		layout.set_anchors_preset(Control.PRESET_FULL_RECT)
		layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_viewport.add_child(layout)
	else:
		layout.set_anchors_preset(Control.PRESET_FULL_RECT)
		layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_hud_layout = layout
	return layout


func _finalize_screen_hud() -> void:
	# Compat: misma ruta que anclar a cámara.
	_anchor_hud_to_camera()


func _anchor_hud_to_camera() -> bool:
	is_wrist_mode = false
	wrist_hud_scale = 0.0

	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if camera == null and is_inside_tree():
		var scene_n: Node = get_tree().current_scene if get_tree() else null
		if scene_n:
			camera = scene_n.find_child("XRCamera3D", true, false) as Camera3D
	if camera == null:
		_corner_hud_ready = false
		set_process(true)
		return false

	_cached_camera = camera
	# Reparentar el nodo VRHUD completo para conservar ViewportTexture relativo al SubViewport.
	if get_parent() != camera:
		var old_parent: Node = get_parent()
		if old_parent:
			old_parent.remove_child(self)
		camera.add_child(self)

	position = Vector3(horizontal_offset, vertical_offset, -distance_from_camera)
	rotation = Vector3(deg_to_rad(tilt_angle_degrees), deg_to_rad(yaw_angle_degrees), 0.0)
	if hud_mesh and is_instance_valid(hud_mesh):
		hud_mesh.visible = true
		hud_mesh.scale = Vector3.ONE
		hud_mesh.position = Vector3.ZERO
	if sub_viewport and is_instance_valid(sub_viewport):
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_corner_hud_ready = true
	_hud_dirty = true
	set_process(true)
	_connect_gesture_signals()
	print("[VRHUD] Micro-HUD FOV anclado a cámara (abajo-izquierda, x=%.2f)." % horizontal_offset)
	return true


func _connect_power_scan_signals() -> void:
	if _power_scan_connected:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var lockon: Node = tree.root.find_child("KiSenseAndLockOn", true, false)
	if lockon == null:
		return
	if lockon.has_signal("power_scan_presented") and not lockon.power_scan_presented.is_connected(_on_power_scan_presented):
		lockon.power_scan_presented.connect(_on_power_scan_presented)
	if lockon.has_signal("target_locked_state_changed") and not lockon.target_locked_state_changed.is_connected(_on_target_locked_state_changed):
		lockon.target_locked_state_changed.connect(_on_target_locked_state_changed)
	_power_scan_connected = true


func _on_power_scan_presented(readout: Dictionary) -> void:
	var rival: String = String(readout.get("name", "RIVAL")).to_upper()
	var bp_i: int = int(readout.get("bp", 0))
	var ki_i: int = int(readout.get("ki", 0))
	var ki_max_i: int = int(readout.get("ki_max", 100))
	var mult: float = float(readout.get("mult", 1.0))
	var mult_tag: String = (" x%.1f" % mult) if mult > 1.01 else ""
	var scan_txt: String = "SCAN %s\nBP %s%s\nKI %d/%d" % [rival, _format_compact_bp(bp_i), mult_tag, ki_i, ki_max_i]
	_scan_timer = POWER_SCAN_DURATION
	if _scan_label and _scan_label.text != scan_txt:
		_scan_label.text = scan_txt
		_last_scan_text = scan_txt
		_hud_dirty = true
	if _scan_panel and not _scan_panel.visible:
		_scan_panel.visible = true
		_hud_dirty = true


func _on_target_locked_state_changed(is_locked: bool) -> void:
	if is_locked:
		return
	_scan_timer = 0.0
	if _scan_panel and _scan_panel.visible:
		_scan_panel.visible = false
		_hud_dirty = true


func _reparent_to_camera_fallback() -> void:
	_anchor_hud_to_camera()


func _get_ui_tex(fn: String) -> Texture2D:
	if fn.is_empty():
		return null
	if _ui_tex_cache.has(fn):
		return _ui_tex_cache[fn] as Texture2D
	var path: String = fn if fn.begins_with("res://") else (ZENKAI_UI_DIR + fn)
	var tex: Texture2D = ResourceLoader.load(path) as Texture2D if ResourceLoader.exists(path) else null
	_ui_tex_cache[fn] = tex
	return tex


static func resolve_hex_portrait_path(char_name: String, form_name: String = "") -> String:
	return HexPortraitUtil.resolve_path(char_name, form_name)


# -----------------------------------------------------------------
# CONSTRUCCIÓN DEL MICRO-HUD JUGADOR (esquina FOV, sin stats de rival)
# -----------------------------------------------------------------
# MICRO-HUD JUGADOR MINIMAL (pantalla fija, sin recuadro azul)
# Layout mockup: hex + anillo KI | iconos supers
#                 BP compacto
# -----------------------------------------------------------------
func _build_dragon_ball_hud() -> void:
	var hud_layout: Control = _ensure_viewport_hud_layout()
	if hud_layout == null:
		return

	for child in hud_layout.get_children():
		child.queue_free()

	bp_title_label = null
	ki_cost_label = null
	guard_badge_label = null
	zenkai_badge_label = null
	action_status_label = null
	_player_hex_rect = null
	_player_hex_halo = null
	_enemy_hex_rect = null
	_enemy_hex_halo = null
	_rival_form_label = null
	rival_scouter_label = null
	ki_progress_bar = null
	ki_text_label = null
	_ki_ring = null
	_cooldowns_panel = null
	super_cooldowns_label = null
	_power_slots_hbox = null
	_power_slot_icons.clear()
	_power_slot_overlays.clear()
	_transform_hint_panel = null
	_transform_hint_style = null
	_threshold_icons.clear()
	threshold_labels.clear()
	_scan_panel = null
	_scan_label = null
	scouter_panel = null
	_scouter_panel_style = null
	player_badge_label = null

	var root_box := VBoxContainer.new()
	root_box.name = "MinimalPlayerHud"
	root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_box.alignment = BoxContainer.ALIGNMENT_END
	root_box.add_theme_constant_override("separation", 4)
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layout.add_child(root_box)

	# Pill de estado (acercamiento melee, etc.): texto con outline, casi sin caja
	status_pill_panel = PanelContainer.new()
	status_pill_panel.name = "StatusPillPanel"
	status_pill_style = StyleBoxFlat.new()
	status_pill_style.bg_color = Color(0.0, 0.0, 0.0, 0.18)
	status_pill_style.border_width_left = 0
	status_pill_style.border_width_top = 0
	status_pill_style.border_width_right = 0
	status_pill_style.border_width_bottom = 0
	status_pill_style.corner_radius_top_left = 6
	status_pill_style.corner_radius_top_right = 6
	status_pill_style.corner_radius_bottom_left = 6
	status_pill_style.corner_radius_bottom_right = 6
	status_pill_style.content_margin_left = 6
	status_pill_style.content_margin_right = 6
	status_pill_style.content_margin_top = 1
	status_pill_style.content_margin_bottom = 1
	status_pill_panel.add_theme_stylebox_override("panel", status_pill_style)
	status_pill_panel.visible = false
	root_box.add_child(status_pill_panel)

	status_pill_label = Label.new()
	status_pill_label.text = ""
	var pill_set := LabelSettings.new()
	pill_set.font_size = 15
	pill_set.font_color = Color(1.0, 0.78, 0.28)
	pill_set.outline_size = 4
	pill_set.outline_color = Color(0.0, 0.0, 0.0, 0.95)
	status_pill_label.label_settings = pill_set
	status_pill_panel.add_child(status_pill_label)

	var row := HBoxContainer.new()
	row.name = "PortraitAndPowersRow"
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_child(row)

	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 0)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left_col)

	# Hex más grande + anillo KI grueso estilo mockup
	var p_hex_stack := Control.new()
	p_hex_stack.name = "PlayerHexStack"
	p_hex_stack.custom_minimum_size = Vector2(128, 128)
	p_hex_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(p_hex_stack)

	_ki_ring = TextureProgressBar.new()
	_ki_ring.name = "PlayerKiRing"
	_ki_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ki_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ki_ring.max_value = 100.0
	_ki_ring.value = 50.0
	_ki_ring.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_ki_ring.radial_initial_angle = 270.0
	_ki_ring.radial_fill_degrees = 360.0
	_ki_ring.nine_patch_stretch = true
	_ki_ring.texture_under = _get_ui_tex("target_normal.png")
	_ki_ring.texture_progress = _get_ui_tex("target_normal.png")
	_ki_ring.tint_under = Color(0.05, 0.35, 0.45, 0.22)
	_ki_ring.tint_progress = Color(0.20, 0.98, 1.0, 1.0)
	p_hex_stack.add_child(_ki_ring)

	_player_hex_halo = TextureRect.new()
	_player_hex_halo.name = "PlayerHexHalo"
	_player_hex_halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player_hex_halo.offset_left = 8
	_player_hex_halo.offset_top = 8
	_player_hex_halo.offset_right = -8
	_player_hex_halo.offset_bottom = -8
	_player_hex_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_hex_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_hex_halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_player_hex_halo.texture = _get_ui_tex("target_normal.png")
	_player_hex_halo.modulate = Color(0.15, 0.95, 1.0, 0.55)
	p_hex_stack.add_child(_player_hex_halo)

	_player_hex_rect = TextureRect.new()
	_player_hex_rect.name = "PlayerHexPortrait"
	_player_hex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player_hex_rect.offset_left = 22
	_player_hex_rect.offset_top = 22
	_player_hex_rect.offset_right = -22
	_player_hex_rect.offset_bottom = -22
	_player_hex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_hex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_hex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_player_hex_rect.texture = _get_ui_tex("hex_vegeta_base.png")
	p_hex_stack.add_child(_player_hex_rect)

	player_badge_label = Label.new()
	player_badge_label.visible = false
	player_badge_label.text = ""
	var p_settings := LabelSettings.new()
	p_settings.font_size = 12
	p_settings.font_color = Color(0.0, 0.92, 1.0)
	player_badge_label.label_settings = p_settings
	left_col.add_child(player_badge_label)

	bp_value_label = Label.new()
	bp_value_label.text = "BP 10.0K"
	bp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bp_v_settings := LabelSettings.new()
	bp_v_settings.font_size = 28
	bp_v_settings.font_color = Color(0.22, 1.0, 0.42)
	bp_v_settings.outline_size = 5
	bp_v_settings.outline_color = Color(0.0, 0.0, 0.0, 0.98)
	bp_v_settings.shadow_size = 4
	bp_v_settings.shadow_color = Color(0.0, 0.0, 0.0, 0.75)
	bp_value_label.label_settings = bp_v_settings
	left_col.add_child(bp_value_label)

	ki_text_label = Label.new()
	ki_text_label.visible = false
	ki_text_label.text = ""
	left_col.add_child(ki_text_label)

	var thresh_row := HBoxContainer.new()
	thresh_row.visible = false
	thresh_row.add_theme_constant_override("separation", 2)
	left_col.add_child(thresh_row)
	var thresh_texts: Array[String] = ["25", "50", "75", "MAX"]
	var base_b_tex: Texture2D = _get_ui_tex("alert_base_b.png")
	for i in range(4):
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(28, 28)
		thresh_row.add_child(slot)
		var t_ico := TextureRect.new()
		t_ico.set_anchors_preset(Control.PRESET_FULL_RECT)
		t_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t_ico.texture = base_b_tex
		slot.add_child(t_ico)
		_threshold_icons.append(t_ico)
		var t_lbl := Label.new()
		t_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		t_lbl.text = thresh_texts[i]
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var t_set := LabelSettings.new()
		t_set.font_size = 10
		t_set.font_color = Color(0.75, 0.88, 0.95, 0.85)
		t_lbl.label_settings = t_set
		slot.add_child(t_lbl)
		threshold_labels.append(t_lbl)

	# Iconos circulares a la derecha del hex (como mockup)
	var powers_col := VBoxContainer.new()
	powers_col.alignment = BoxContainer.ALIGNMENT_CENTER
	powers_col.add_theme_constant_override("separation", 8)
	powers_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(powers_col)

	_cooldowns_panel = PanelContainer.new()
	_cooldowns_panel.name = "PowerIconsPanel"
	_cooldowns_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_cooldowns_panel.visible = false
	powers_col.add_child(_cooldowns_panel)

	_power_slots_hbox = HBoxContainer.new()
	_power_slots_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_power_slots_hbox.add_theme_constant_override("separation", 8)
	_cooldowns_panel.add_child(_power_slots_hbox)

	super_cooldowns_label = Label.new()
	super_cooldowns_label.visible = false
	_cooldowns_panel.add_child(super_cooldowns_label)

	for _i in range(4):
		var pslot := Control.new()
		pslot.custom_minimum_size = Vector2(48, 48)
		_power_slots_hbox.add_child(pslot)
		# Disco semitransparente detrás del icono (look circular del mockup)
		var disc := ColorRect.new()
		disc.set_anchors_preset(Control.PRESET_FULL_RECT)
		disc.offset_left = 2
		disc.offset_top = 2
		disc.offset_right = -2
		disc.offset_bottom = -2
		disc.color = Color(0.04, 0.12, 0.18, 0.55)
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pslot.add_child(disc)
		var ico := TextureRect.new()
		ico.set_anchors_preset(Control.PRESET_FULL_RECT)
		ico.offset_left = 6
		ico.offset_top = 6
		ico.offset_right = -6
		ico.offset_bottom = -6
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = _get_ui_tex("icon_burst.png")
		ico.modulate = Color(0.85, 0.98, 1.0, 1.0)
		pslot.add_child(ico)
		_power_slot_icons.append(ico)
		var ov := Label.new()
		ov.set_anchors_preset(Control.PRESET_FULL_RECT)
		ov.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ov.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ov_set := LabelSettings.new()
		ov_set.font_size = 15
		ov_set.font_color = Color(1.0, 0.92, 0.35)
		ov_set.outline_size = 3
		ov_set.outline_color = Color(0.0, 0.0, 0.0, 0.95)
		ov.label_settings = ov_set
		ov.text = ""
		pslot.add_child(ov)
		_power_slot_overlays.append(ov)
		pslot.visible = false

	_scan_panel = PanelContainer.new()
	_scan_panel.name = "PowerScanPanel"
	_scan_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_scan_panel.visible = false
	root_box.add_child(_scan_panel)

	_scan_label = Label.new()
	_scan_label.name = "PowerScanLabel"
	_scan_label.text = ""
	_scan_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var scan_set := LabelSettings.new()
	scan_set.font_size = 18
	scan_set.font_color = Color(0.45, 1.0, 0.70)
	scan_set.outline_size = 4
	scan_set.outline_color = Color(0.0, 0.0, 0.0, 0.95)
	_scan_label.label_settings = scan_set
	_scan_panel.add_child(_scan_label)

	dramatic_bonus_panel = PanelContainer.new()
	dramatic_bonus_panel.name = "DramaticBonusPanel"
	dramatic_bonus_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	dramatic_bonus_panel.visible = false
	root_box.add_child(dramatic_bonus_panel)

	dramatic_bonus_label = Label.new()
	dramatic_bonus_label.name = "DramaticBonusLabel"
	dramatic_bonus_label.text = ""
	dramatic_bonus_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var db_set := LabelSettings.new()
	db_set.font_size = 14
	db_set.font_color = Color(1.0, 0.93, 0.45)
	db_set.outline_size = 3
	db_set.outline_color = Color(0.0, 0.0, 0.0, 0.95)
	dramatic_bonus_label.label_settings = db_set
	dramatic_bonus_panel.add_child(dramatic_bonus_label)

	_transform_hint_panel = PanelContainer.new()
	_transform_hint_panel.name = "TransformHintPanel"
	_transform_hint_style = StyleBoxEmpty.new()
	_transform_hint_panel.add_theme_stylebox_override("panel", _transform_hint_style)
	_transform_hint_panel.visible = false
	root_box.add_child(_transform_hint_panel)

	transform_hint_label = Label.new()
	transform_hint_label.name = "TransformHintLabel"
	transform_hint_label.text = ""
	transform_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var th_set := LabelSettings.new()
	th_set.font_size = 13
	th_set.font_color = Color(0.85, 0.92, 1.0)
	th_set.outline_size = 3
	th_set.outline_color = Color(0.0, 0.0, 0.0, 0.95)
	transform_hint_label.label_settings = th_set
	_transform_hint_panel.add_child(transform_hint_label)

func _connect_gesture_signals() -> void:
	update_ki(ki_current, ki_max)
	update_power_level(np_current, np_max)
	
	var gesture_tree = get_node_or_null("/root/cell_games_arena/GesturePhaseTree")
	if not gesture_tree:
		gesture_tree = get_tree().root.find_child("GesturePhaseTree", true, false)
		
	if gesture_tree:
		gesture_tree_ref = gesture_tree
		if gesture_tree.has_signal("ki_recharge_started"):
			if gesture_tree.ki_recharge_started.is_connected(_on_recharge_started):
				gesture_tree.ki_recharge_started.disconnect(_on_recharge_started)
			gesture_tree.ki_recharge_started.connect(_on_recharge_started)

		if gesture_tree.has_signal("ki_recharge_stopped"):
			if gesture_tree.ki_recharge_stopped.is_connected(_on_recharge_stopped):
				gesture_tree.ki_recharge_stopped.disconnect(_on_recharge_stopped)
			gesture_tree.ki_recharge_stopped.connect(_on_recharge_stopped)

		if gesture_tree.has_signal("ki_blast_fired"):
			if gesture_tree.ki_blast_fired.is_connected(_on_ki_blast_fired):
				gesture_tree.ki_blast_fired.disconnect(_on_ki_blast_fired)
			gesture_tree.ki_blast_fired.connect(_on_ki_blast_fired)

		if gesture_tree.has_signal("ki_blast_charging"):
			if gesture_tree.ki_blast_charging.is_connected(_on_ki_blast_charging):
				gesture_tree.ki_blast_charging.disconnect(_on_ki_blast_charging)
			gesture_tree.ki_blast_charging.connect(_on_ki_blast_charging)

		if gesture_tree.has_signal("gesture_logged"):
			if gesture_tree.gesture_logged.is_connected(log_gesture_event):
				gesture_tree.gesture_logged.disconnect(log_gesture_event)
			gesture_tree.gesture_logged.connect(log_gesture_event)

		if gesture_tree.has_signal("hand_states_updated"):
			if gesture_tree.hand_states_updated.is_connected(_on_hand_states_updated):
				gesture_tree.hand_states_updated.disconnect(_on_hand_states_updated)
			gesture_tree.hand_states_updated.connect(_on_hand_states_updated)

		if gesture_tree.has_signal("phase_changed"):
			if gesture_tree.phase_changed.is_connected(_on_phase_changed):
				gesture_tree.phase_changed.disconnect(_on_phase_changed)
			gesture_tree.phase_changed.connect(_on_phase_changed)

		var hybrid_ctrl = gesture_tree.get_node_or_null("HybridCombatController")
		if hybrid_ctrl:
			if hybrid_ctrl.controller_mode_changed.is_connected(_on_controller_mode_changed):
				hybrid_ctrl.controller_mode_changed.disconnect(_on_controller_mode_changed)
			hybrid_ctrl.controller_mode_changed.connect(_on_controller_mode_changed)
			_update_moves_guide_text(hybrid_ctrl.controllers_active)
		else:
			_update_moves_guide_text(true)

		print("[VRHUD] Señales de GesturePhaseTree vinculadas con éxito.")


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if moves_guide_mesh == null:
		_setup_moves_guide_hud()

	# Resolver cámara activa en caché sin búsquedas repetidas
	if _cached_camera == null or not is_instance_valid(_cached_camera) or not _cached_camera.is_inside_tree():
		_cached_camera = get_viewport().get_camera_3d()

	# Overlay FOV: reintentar ancla si la cámara aún no existía
	if not _corner_hud_ready:
		_anchor_hud_to_camera()
	if hud_mesh and is_instance_valid(hud_mesh) and not hud_mesh.visible and _corner_hud_ready:
		hud_mesh.visible = true
		hud_mesh.scale = Vector3.ONE
	if not _power_scan_connected:
		_connect_power_scan_signals()
	if _hud_dirty and sub_viewport and is_instance_valid(sub_viewport):
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_hud_dirty = false

	if _scan_timer > 0.0:
		_scan_timer = maxf(_scan_timer - delta, 0.0)
		if _scan_timer <= 0.0 and _scan_panel and _scan_panel.visible:
			_scan_panel.visible = false
			_hud_dirty = true

	# Cache LeftHand para háptica de Ki bajo
	if _cached_xr_origin == null or not is_instance_valid(_cached_xr_origin):
		_cached_xr_origin = get_node_or_null("/root/cell_games_arena/Player_XROrigin3D") as XROrigin3D
	if _cached_xr_origin and (_cached_left_ctrl == null or not is_instance_valid(_cached_left_ctrl)):
		_cached_left_ctrl = _cached_xr_origin.get_node_or_null("LeftHand") as XRController3D

	# Búsqueda dinámica única de la instancia del jugador
	if player_instance == null or not is_instance_valid(player_instance):
		var player = get_node_or_null("/root/cell_games_arena/Player_XROrigin3D/PlayerCharacterInstance")
		if player:
			player_instance = player
			player_instance.stats_changed.connect(_on_player_stats_changed)
			if player_instance.has_signal("transformation_unlocked"):
				player_instance.transformation_unlocked.connect(_on_transformation_unlocked)
			if player_instance.has_signal("furia_changed"):
				player_instance.furia_changed.connect(_on_player_furia_changed)
			if player_instance.has_signal("dramatic_buffs_changed"):
				player_instance.dramatic_buffs_changed.connect(_on_player_dramatic_buffs_changed)
			_on_player_stats_changed(player_instance.current_ki, player_instance.current_np, player_instance.is_in_zenkai_state)
			_update_moves_guide_text(current_controller_mode)
			_refresh_ki_cost_label()
			print("[VRHUD] Enlazado exitosamente al CharacterInstance del jugador.")

	# Búsqueda dinámica única del contrincante (Rival Scouter)
	if enemy_instance == null or not is_instance_valid(enemy_instance):
		var enemy = get_node_or_null("/root/cell_games_arena/EnemyCharacterInstance")
		if enemy:
			enemy_instance = enemy

	_update_combat_stats(delta)
	_update_dbz_hud_elements(delta)
	_update_vignette_overlay(delta)


func _ensure_vignette_overlay() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _vignette_mesh and is_instance_valid(_vignette_mesh):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam or not is_instance_valid(cam):
		return
	_vignette_mesh = MeshInstance3D.new()
	_vignette_mesh.name = "VRVignetteOverlay"
	var q := QuadMesh.new()
	q.size = Vector2(1.55, 1.15)
	_vignette_mesh.mesh = q
	_vignette_mesh.position = Vector3(0.0, 0.0, -0.35)
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VRVignetteShader
	_vignette_mat.set_shader_parameter("intensity", 0.0)
	_vignette_mesh.material_override = _vignette_mat
	_vignette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(_vignette_mesh)


func trigger_hit_vignette(duration_sec: float = 0.28) -> void:
	_hit_vignette_timer = maxf(_hit_vignette_timer, duration_sec)


func _update_vignette_overlay(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_ensure_vignette_overlay()
	if not _vignette_mat:
		return

	if _hit_vignette_timer > 0.0:
		_hit_vignette_timer = maxf(_hit_vignette_timer - delta, 0.0)

	var target_col := Color(0.0, 0.0, 0.0, 1.0)
	var target_intensity: float = 0.0
	var target_inner: float = 0.46

	if player_instance and is_instance_valid(player_instance):
		var cur_np_val: float = float(player_instance.current_np)
		if _last_np_for_vignette >= 0.0 and (_last_np_for_vignette - cur_np_val) >= 50.0:
			_hit_vignette_timer = 0.28
		_last_np_for_vignette = cur_np_val

		var e_np_val: float = float(enemy_instance.current_np) if (enemy_instance and is_instance_valid(enemy_instance)) else cur_np_val
		var cur_ki_val: float = float(player_instance.current_ki)
		var in_furia: bool = bool(player_instance.get("is_in_furia"))
		var in_zenkai: bool = bool(player_instance.get("is_in_zenkai_state"))
		var form_idx: int = int(player_instance.get("current_transformation_index")) if player_instance.get("current_transformation_index") != null else -1

		_vignette_pulse_t += delta * 5.0
		var pulse_01: float = (sin(_vignette_pulse_t) + 1.0) * 0.5

		if _hit_vignette_timer > 0.0:
			target_col = Color(1.0, 0.10, 0.08, 1.0)
			target_intensity = 0.92 * clampf(_hit_vignette_timer / 0.32, 0.35, 1.0)
			target_inner = 0.22
		elif in_furia or (e_np_val > 100.0 and cur_np_val < e_np_val * 0.70):
			target_col = Color(0.92, 0.06, 0.06, 1.0)
			target_intensity = 0.60 + pulse_01 * 0.28
			target_inner = 0.24 - pulse_01 * 0.04
		elif cur_ki_val < 15.0:
			target_col = Color(0.20, 0.35, 0.98, 1.0)
			target_intensity = 0.52 + pulse_01 * 0.24
			target_inner = 0.28
		elif in_zenkai or (e_np_val > 100.0 and cur_np_val > e_np_val * 1.35):
			target_col = Color(1.0, 0.85, 0.18, 1.0)
			target_intensity = 0.48 + pulse_01 * 0.22
			target_inner = 0.30
		elif form_idx >= 0:
			target_col = Color(1.0, 0.78, 0.15, 1.0)
			target_intensity = 0.38
			target_inner = 0.32

	_vignette_mat.set_shader_parameter("vignette_color", target_col)
	_vignette_mat.set_shader_parameter("intensity", target_intensity)
	_vignette_mat.set_shader_parameter("inner_radius", target_inner)


func _apply_pill_appearance(text_val: String, col: Color, border_col: Color) -> void:
	if not status_pill_panel or not status_pill_label:
		return
	if text_val == "":
		if status_pill_panel.visible:
			status_pill_panel.visible = false
			_hud_dirty = true
		return
	if not status_pill_panel.visible:
		status_pill_panel.visible = true
		_hud_dirty = true
	if status_pill_label.text != text_val:
		status_pill_label.text = text_val
		_hud_dirty = true
	if status_pill_label.label_settings and status_pill_label.label_settings.font_color != col:
		status_pill_label.label_settings.font_color = col
		_hud_dirty = true
	if status_pill_style and status_pill_style.border_color != border_col:
		status_pill_style.border_color = border_col
		_hud_dirty = true


func _refresh_hex_portraits() -> void:
	if player_instance and is_instance_valid(player_instance) and player_instance.get("character_data") != null:
		var p_cd: Resource = player_instance.character_data
		var p_name: String = String(p_cd.character_name)
		var p_tr: Resource = player_instance.get("current_transformation")
		var p_form: String = String(p_tr.form_name) if (p_tr and "form_name" in p_tr) else ""
		var p_hex: String = resolve_hex_portrait_path(p_name, p_form)
		if p_hex != _last_player_hex_path:
			_last_player_hex_path = p_hex
			if _player_hex_rect:
				_player_hex_rect.texture = _get_ui_tex(p_hex)
			_hud_dirty = true
		if _player_hex_halo:
			var p_halo_col := Color(0.10, 0.92, 1.0, 0.35)
			if p_tr and "aura_color" in p_tr:
				var ac: Color = p_tr.aura_color
				p_halo_col = Color(ac.r, ac.g, ac.b, 0.42)
			if _player_hex_halo.modulate != p_halo_col:
				_player_hex_halo.modulate = p_halo_col
				_hud_dirty = true


func _refresh_power_slots() -> void:
	if not player_instance or not is_instance_valid(player_instance) or not player_instance.has_method("get_super_cooldown_slots"):
		if _cooldowns_panel:
			_cooldowns_panel.visible = false
		return
	var slots: Array = player_instance.get_super_cooldown_slots()
	var visible_count: int = 0
	for i in range(_power_slot_icons.size()):
		var pslot: Control = _power_slot_icons[i].get_parent() as Control
		if i >= slots.size():
			if pslot:
				pslot.visible = false
			continue
		var info: Dictionary = slots[i] as Dictionary
		if pslot:
			pslot.visible = true
		visible_count += 1
		var icon_fn: String = String(info.get("icon", "icon_burst.png"))
		var tex: Texture2D = _get_ui_tex(icon_fn)
		if tex and _power_slot_icons[i].texture != tex:
			_power_slot_icons[i].texture = tex
			_hud_dirty = true
		var rem_cd: float = float(info.get("cd", 0.0))
		var locked: bool = bool(info.get("locked", false))
		var ready: bool = bool(info.get("ready", false))
		var overlay: String = ""
		var tint := Color(0.85, 0.98, 1.0, 1.0)
		if rem_cd > 0.05:
			overlay = "%.0f" % ceilf(rem_cd)
			tint = Color(0.50, 0.55, 0.60, 0.60)
		elif locked:
			overlay = "%d" % int(info.get("meter", 0.0))
			tint = Color(0.55, 0.55, 0.60, 0.45)
		elif ready:
			overlay = ""
			tint = Color(0.90, 1.0, 1.0, 1.0)
		if _power_slot_overlays[i].text != overlay:
			_power_slot_overlays[i].text = overlay
			_hud_dirty = true
		if _power_slot_icons[i].modulate != tint:
			_power_slot_icons[i].modulate = tint
			_hud_dirty = true
	if _cooldowns_panel:
		var should_show: bool = visible_count > 0
		if _cooldowns_panel.visible != should_show:
			_cooldowns_panel.visible = should_show
			_hud_dirty = true


func _update_dbz_hud_elements(delta: float) -> void:
	_refresh_hex_portraits()

	# 2. Expiración del pill transitorio de acción
	if _status_override_timer > 0.0:
		_status_override_timer = maxf(_status_override_timer - delta, 0.0)
		if _status_override_timer <= 0.0:
			_status_override_text = ""

	# 3. Actualizar único pill dinámico prioritario (Guardia Rota > Zenkai > Furia > Guardia > Buff Dramático > Acción transitoria)
	if player_instance and is_instance_valid(player_instance):
		var g_state: int = 2 if player_instance.get("is_guard_broken") else (1 if player_instance.get("is_blocking") else 0)
		var z_active: bool = bool(player_instance.get("is_in_zenkai_state"))
		var z_comeback: bool = bool(player_instance.get("is_comeback_zenkai")) or String(player_instance.get("zenkai_source")) == "comeback"
		var f_active: bool = bool(player_instance.get("is_in_furia"))
		var buff_text: String = player_instance.get_active_buff_summary() if player_instance.has_method("get_active_buff_summary") else ""
		var has_override: bool = _status_override_timer > 0.0 and _status_override_text != ""
		var app_val: Variant = player_instance.get("melee_approach_progress")
		var app_pct: int = int(roundf(clampf(float(app_val) if app_val != null else 0.0, 0.0, 1.0) * 100.0))
		var show_approach: bool = app_pct >= 5

		var state_changed: bool = (
			g_state != _last_guard_state
			or z_active != _last_zenkai_state
			or z_comeback != _last_zenkai_comeback
			or f_active != _last_furia_state
			or buff_text != _last_buff_text
			or has_override != _last_status_override_active
			or (show_approach and app_pct != _last_approach_pct)
			or (not show_approach and _last_approach_pct >= 5)
		)
		_last_guard_state = g_state
		_last_zenkai_state = z_active
		_last_zenkai_comeback = z_comeback
		_last_furia_state = f_active
		_last_buff_text = buff_text
		_last_status_override_active = has_override
		_last_approach_pct = app_pct if show_approach else -1

		if g_state == 2:
			_apply_pill_appearance("⚠ GUARDIA ROTA", Color(1.0, 0.25, 0.25), Color(1.0, 0.22, 0.22, 0.95))
		elif z_active:
			var z_pill_txt: String = "⚡ ZENKAI COMEBACK" if z_comeback else "🔥 ZENKAI DOMINIO"
			var col_z := Color(1.0, 0.65, 0.15) if z_comeback else Color(1.0, 0.45, 0.15)
			_pulse_redraw_accum += delta
			if _pulse_redraw_accum >= 0.08 or state_changed:
				zenkai_pulse_timer += _pulse_redraw_accum * 7.5
				_pulse_redraw_accum = 0.0
				var pulse_z: float = (sin(zenkai_pulse_timer) + 1.0) * 0.5
				col_z = Color(1.0, 0.35 + pulse_z * 0.60, 0.12)
				_apply_pill_appearance(z_pill_txt, col_z, col_z)
			elif state_changed:
				_apply_pill_appearance(z_pill_txt, col_z, col_z)
		elif f_active:
			var col_f := Color(1.0, 0.55, 0.15)
			_pulse_redraw_accum += delta
			if _pulse_redraw_accum >= 0.08 or state_changed:
				zenkai_pulse_timer += _pulse_redraw_accum * 6.5
				_pulse_redraw_accum = 0.0
				var pulse_f: float = (sin(zenkai_pulse_timer) + 1.0) * 0.5
				col_f = Color(1.0, 0.35 + pulse_f * 0.45, 0.10)
				_apply_pill_appearance("⚡ FURIA x2", col_f, col_f)
			elif state_changed:
				_apply_pill_appearance("⚡ FURIA x2", col_f, col_f)
		elif g_state == 1:
			_apply_pill_appearance("🛡 GUARDIA", Color(1.0, 0.92, 0.25), Color(1.0, 0.88, 0.20, 0.90))
		elif buff_text != "":
			var buff_col: Color = player_instance.get_active_buff_color() if player_instance.has_method("get_active_buff_color") else Color(0.2, 0.9, 1.0)
			_apply_pill_appearance("★ " + buff_text, buff_col, buff_col)
		elif has_override:
			_apply_pill_appearance(_status_override_text, _status_override_color, _status_override_color)
		elif show_approach:
			if app_pct >= 100:
				_apply_pill_appearance("⚔️ ¡MELEE INMINENTE!", Color(1.0, 0.22, 0.12), Color(1.0, 0.16, 0.08, 0.98))
			elif app_pct >= 80:
				_apply_pill_appearance("⚔️ ¡ACERCAMIENTO CRÍTICO: %d%%!" % app_pct, Color(1.0, 0.38, 0.10), Color(1.0, 0.28, 0.08, 0.96))
			else:
				_apply_pill_appearance("⚔️ ACERCAMIENTO MELEE: %d%%" % app_pct, Color(1.0, 0.72, 0.22), Color(1.0, 0.65, 0.15, 0.92))
		elif state_changed:
			_apply_pill_appearance("", Color.WHITE, Color.WHITE)

		# 4. Franja dedicada de Bonos Dramáticos concretos (siempre visible al ganar un bono)
		var dram_text: String = player_instance.get_dramatic_hud_text() if player_instance.has_method("get_dramatic_hud_text") else ""
		if dram_text != _last_dramatic_hud_text:
			_last_dramatic_hud_text = dram_text
			if dramatic_bonus_panel and dramatic_bonus_label:
				dramatic_bonus_panel.visible = (dram_text != "")
				dramatic_bonus_label.text = dram_text
			_hud_dirty = true

		# Borde dinámico del Scouter: Zenkai (oro pulsante) > Furia (naranja/rojo) > Forma > Base
		if _scouter_panel_style:
			var target_border := Color(0.0, 0.92, 0.68, 0.90)
			var p_tr_b: Resource = player_instance.get("current_transformation")
			if z_active:
				target_border = Color(1.0, 0.85, 0.15, 0.96)
				var p_z: float = (sin(zenkai_pulse_timer) + 1.0) * 0.5
				target_border = Color(1.0, 0.65 + p_z * 0.30, 0.10, 0.98)
			elif f_active:
				target_border = Color(1.0, 0.42, 0.12, 0.94)
				var p_f: float = (sin(zenkai_pulse_timer) + 1.0) * 0.5
				target_border = Color(1.0, 0.32 + p_f * 0.32, 0.08, 0.96)
			elif p_tr_b and "aura_color" in p_tr_b:
				var ac_b: Color = p_tr_b.aura_color
				target_border = Color(ac_b.r, ac_b.g, ac_b.b, 0.92)
			if _scouter_panel_style.border_color != target_border:
				_scouter_panel_style.border_color = target_border
				_hud_dirty = true

		# 4.5 Iconos de Súper Poderes con cooldown (actualizado cada 0.20s)
		_cd_hud_timer += delta
		if _cd_hud_timer >= 0.20 or _last_cooldowns_hud_text == "":
			_cd_hud_timer = 0.0
			_last_cooldowns_hud_text = "slots"
			_refresh_power_slots()

		# 5. Pista persistente de Transformación (desbloqueada / requisito / máxima)
		if transform_hint_label and player_instance.has_method("get_next_transformation_status"):
			var st: Dictionary = player_instance.get_next_transformation_status()
			var hint_str: String = ""
			var hint_col: Color = Color(0.72, 0.80, 0.92)
			if bool(st.get("has_next", false)):
				var f_name: String = String(st.get("form_name", ""))
				if bool(st.get("is_unlocked", false)):
					hint_str = "⚡ [A/X] o Puños Cintura ➔ %s (x%.1f)" % [f_name, float(st.get("multiplier", 1.0))]
					hint_col = Color(1.0, 0.90, 0.25)
				else:
					hint_str = "🔒 %s: %s" % [f_name, String(st.get("requirement_text", ""))]
					hint_col = Color(0.72, 0.80, 0.92)
			else:
				hint_str = "👑 FORMA MÁXIMA ([B/Y] Revertir)"
				hint_col = Color(0.85, 0.92, 1.0)
			if hint_str != _last_transform_hint_text:
				_last_transform_hint_text = hint_str
				transform_hint_label.text = hint_str
				if transform_hint_label.label_settings:
					transform_hint_label.label_settings.font_color = hint_col
				# Mockup: sin marco; hint oculto por defecto (solo pill/scan llevan feedback)
				if _transform_hint_panel:
					_transform_hint_panel.visible = false
				_hud_dirty = true


func _on_player_stats_changed(ki: float, np: float, _is_zenkai: bool) -> void:
	var max_ki: float = 100.0
	var max_np: float = 20000.0
	if player_instance and player_instance.character_data:
		max_ki = float(player_instance.get_max_ki()) if player_instance.has_method("get_max_ki") else float(player_instance.character_data.base_ki)
		max_np = player_instance.character_data.max_np
		if player_instance.current_transformation:
			max_np *= player_instance.current_transformation.np_multiplier

	update_ki(ki, max_ki)
	update_power_level(np, max_np)

	ki_current = ki
	np_current = np
	ki_max = max_ki
	np_max = max_np

	# Actualizar etiqueta compacta: PERSONAJE · FORMA
	if player_badge_label and player_instance and player_instance.character_data:
		var c_name: String = player_instance.character_data.character_name.to_upper()
		var form: String = "BASE"
		var form_col: Color = Color(0.0, 0.90, 1.0)
		if player_instance.current_transformation:
			form = player_instance.current_transformation.form_name.to_upper()
			form_col = player_instance.current_transformation.aura_color
		var next_badge: String = "%s · %s" % [c_name, form]
		if player_badge_label.text != next_badge:
			player_badge_label.text = next_badge
			_hud_dirty = true
		if player_badge_label.label_settings and player_badge_label.label_settings.font_color != form_col:
			player_badge_label.label_settings.font_color = form_col
			_hud_dirty = true
	_refresh_hex_portraits()


func _on_player_furia_changed(active: bool) -> void:
	if active:
		update_status_text("⚡ ¡FURIA DESATADA!", Color(1.0, 0.45, 0.12))


func _on_player_dramatic_buffs_changed() -> void:
	_hud_dirty = true


func _on_transformation_unlocked(form_name: String) -> void:
	update_status_text("⚡ DESPERTAR: %s" % form_name.to_upper(), Color(1.0, 0.9, 0.15))


func _on_phase_changed(new_phase_name: String) -> void:
	var upper_p: String = new_phase_name.to_upper()
	if "IDLE" in upper_p or "NEUTRAL" in upper_p:
		_status_override_timer = 0.0
		_status_override_text = ""
		return
	var col := Color(1.0, 0.92, 0.55)
	if "KAMEHAMEHA" in upper_p or "GALICK" in upper_p or "FINAL" in upper_p or "BIG BANG" in upper_p:
		col = Color(0.25, 0.85, 1.0)
	elif "RECARGA" in upper_p:
		col = Color(1.0, 0.85, 0.2)
	elif "MELEE" in upper_p:
		col = Color(1.0, 0.4, 0.3)
	update_status_text(upper_p, col)


func _on_recharge_started(is_heavy: bool) -> void:
	is_recharging = true
	is_heavy_recharge = is_heavy

func _on_recharge_stopped() -> void:
	is_recharging = false
	is_heavy_recharge = false

func _on_ki_blast_fired(_hand_side: int, _is_charged: bool) -> void:
	pass

func _on_ki_blast_charging(_hand_side: int, _charge_time: float, _delta: float) -> void:
	pass

func _update_combat_stats(_delta: float) -> void:
	if player_instance and is_instance_valid(player_instance):
		# La recarga de Ki y BP ahora vive exclusivamente en HybridCombatController / GesturePhaseTree
		# para evitar doble ganancia y respetar el techo de carga del 60% (Punto 8 y 9).
		ki_current = player_instance.current_ki
		np_current = player_instance.current_np
		
		var max_ki: float = float(player_instance.get_max_ki()) if player_instance.has_method("get_max_ki") else float(player_instance.character_data.base_ki)
		var max_np = player_instance.character_data.max_np
		if player_instance.current_transformation:
			max_np *= player_instance.current_transformation.np_multiplier
			
		update_ki(ki_current, max_ki)
		update_power_level(np_current, max_np)


# --- APIs Públicas para Actualización de la Interfaz ---

func update_ki(current: float, max_val: float) -> void:
	var cur_int: int = int(current)
	var max_int: int = int(max_val)
	if cur_int == _last_ki_int and max_int == _last_max_ki_int and is_recharging == _last_recharging:
		return

	# Alerta háptica periférica sutil cuando el Ki cae por debajo de 15 (umbral de Z-Vanish)
	if _last_ki_int >= 0 and current < 15.0 and not _was_low_ki and not is_recharging:
		_was_low_ki = true
		if _cached_left_ctrl and is_instance_valid(_cached_left_ctrl) and _cached_left_ctrl.has_method("trigger_haptic_pulse"):
			_cached_left_ctrl.trigger_haptic_pulse("haptic", 85.0, 0.35, 0.10, 0.0)
	elif current >= 20.0:
		_was_low_ki = false

	_last_ki_int = cur_int
	_last_max_ki_int = max_int
	_last_recharging = is_recharging
	_hud_dirty = true
	var ratio: float = clampf(current / max_val, 0.0, 1.0) if max_val > 0.0 else 0.0
	var percent: float = ratio * 100.0
	if ki_text_label:
		var bolt: String = " ⚡" if is_recharging else ""
		if max_val > 105.0:
			ki_text_label.text = "KI %d/%d%s" % [cur_int, max_int, bolt]
		else:
			ki_text_label.text = "KI %d%%%s" % [int(percent), bolt]
	# Anillo KI neon (mockup): fill fuerte cerca de 100%, casi invisible cerca de 0%
	if _ki_ring:
		_ki_ring.max_value = 100.0
		_ki_ring.value = percent
		var ring_a: float = clampf(pow(ratio, 0.85), 0.0, 1.0)
		if is_recharging:
			_ki_ring.tint_progress = Color(1.0, 0.90, 0.28, 0.35 + ring_a * 0.65)
		elif current < 15.0:
			_ki_ring.tint_progress = Color(1.0, 0.32, 0.22, 0.15 + ring_a * 0.70)
		else:
			_ki_ring.tint_progress = Color(0.22, 0.98, 1.0, 0.20 + ring_a * 0.80)
		_ki_ring.tint_under = Color(0.05, 0.30, 0.40, 0.08 + ring_a * 0.18)
		if _player_hex_halo:
			_player_hex_halo.modulate = Color(0.15, 0.95, 1.0, 0.18 + ring_a * 0.50)
	if ki_progress_bar:
		ki_progress_bar.max_value = max_val
		ki_progress_bar.value = current


func update_power_level(current: float, max_val: float) -> void:
	var cur_int: int = int(current)
	var mult: float = 1.0
	if player_instance and is_instance_valid(player_instance) and player_instance.has_method("get_transformation_multiplier"):
		mult = player_instance.get_transformation_multiplier()
	var percent: float = (current / max_val) * 100.0 if max_val > 0 else 0.0
	var tier_mask: int = (1 if percent >= 25.0 else 0) | (2 if percent >= 50.0 else 0) | (4 if percent >= 75.0 else 0) | (8 if percent >= 100.0 else 0)
	if cur_int == _last_np_int and tier_mask == _last_np_pct_tier and absf(mult - _last_bp_mult) <= 0.05:
		return
	var delta_dir: String = ""
	if _last_np_int >= 0:
		if cur_int > _last_np_int + 5:
			delta_dir = " ▲"
		elif cur_int < _last_np_int - 5:
			delta_dir = " ▼"
	_last_np_int = cur_int
	_last_np_pct_tier = tier_mask
	_last_bp_mult = mult
	_hud_dirty = true
	if bp_value_label:
		bp_value_label.text = "BP %s%s" % [_format_compact_bp(cur_int), delta_dir]

	# Actualizar insignias triangulares Zenkai de umbrales irreversibles (25%, 50%, 75%, MAX)
	var thresh_pcts: Array[float] = [25.0, 50.0, 75.0, 100.0]
	var tex_y: Texture2D = _get_ui_tex("alert_base_y.png")
	var tex_b: Texture2D = _get_ui_tex("alert_base_b.png")
	for i in range(threshold_labels.size()):
		var lbl: Label = threshold_labels[i]
		var unlocked: bool = percent >= thresh_pcts[i]
		if lbl.label_settings:
			lbl.label_settings.font_color = Color(1.0, 0.95, 0.40, 1.0) if unlocked else Color(0.75, 0.88, 0.95, 0.85)
		if i < _threshold_icons.size() and _threshold_icons[i]:
			var ico: TextureRect = _threshold_icons[i]
			if unlocked and tex_y:
				ico.texture = tex_y
				ico.modulate = Color(1.0, 1.0, 1.0, 0.96)
			elif not unlocked and tex_b:
				ico.texture = tex_b
				ico.modulate = Color(0.75, 0.85, 0.95, 0.42)


func update_status_text(text: String, color: Color = Color(0.9, 0.9, 0.9)) -> void:
	var clean_text: String = text.strip_edges()
	var upper_c: String = clean_text.to_upper()
	if clean_text == "" or "IDLE" in upper_c or "NEUTRAL" in upper_c:
		_status_override_timer = 0.0
		_status_override_text = ""
		return
	_status_override_text = clean_text.left(24)
	_status_override_color = color
	_status_override_timer = 1.8
	_last_status_override_active = false
	if status_pill_panel and status_pill_label and _last_guard_state != 2 and not _last_zenkai_state and not _last_furia_state and _last_guard_state != 1:
		_apply_pill_appearance(_status_override_text, color, color)


func _format_compact_bp(val: int) -> String:
	var abs_v: int = abs(val)
	if abs_v >= 1000000:
		return "%.2fM" % (float(val) / 1000000.0)
	if abs_v >= 1000:
		return "%.1fK" % (float(val) / 1000.0)
	return str(val)


func format_number_with_commas(n: int) -> String:
	var s = str(n)
	var res = ""
	var count = 0
	for i in range(s.length() - 1, -1, -1):
		res = s[i] + res
		count += 1
		if count == 3 and i > 0:
			res = "," + res
			count = 0
	return res


# --- Consola Debugger Tooltip Superior Flotante (Procedimental) ---
func _setup_debug_tooltip() -> void:
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return
		
	tooltip_viewport = SubViewport.new()
	tooltip_viewport.name = "VRDebugTooltipViewport"
	tooltip_viewport.size = Vector2i(900, 450)
	tooltip_viewport.transparent_bg = true
	tooltip_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(tooltip_viewport)
	
	var tooltip_layout = Control.new()
	tooltip_layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	tooltip_viewport.add_child(tooltip_layout)
	
	var panel = Panel.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.01, 0.01, 0.03, 0.65)
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 24
	style.corner_radius_bottom_left = 24
	style.corner_radius_bottom_right = 24
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 1.0, 1.0, 0.2)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	tooltip_layout.add_child(panel)
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)
	
	var debug_title = Label.new()
	debug_title.text = "GSS V3 - LIVE GESTURE DEBUGGER"
	var title_settings = LabelSettings.new()
	title_settings.font_size = 26
	title_settings.font_color = Color(1.0, 0.85, 0.0)
	debug_title.label_settings = title_settings
	vbox.add_child(debug_title)
	
	tooltip_debug_logs = RichTextLabel.new()
	tooltip_debug_logs.bbcode_enabled = true
	tooltip_debug_logs.fit_content = true
	tooltip_debug_logs.custom_minimum_size = Vector2(0, 220)
	tooltip_debug_logs.add_theme_font_size_override("normal_font_size", 20)
	vbox.add_child(tooltip_debug_logs)
	
	tooltip_live_joints = Label.new()
	tooltip_live_joints.text = "L: CONECTANDO...\nR: CONECTANDO..."
	var joints_settings = LabelSettings.new()
	joints_settings.font_size = 18
	joints_settings.font_color = Color(0.65, 0.75, 0.85, 0.85)
	tooltip_live_joints.label_settings = joints_settings
	vbox.add_child(tooltip_live_joints)
	
	tooltip_mesh = MeshInstance3D.new()
	tooltip_mesh.name = "VRDebugTooltipMesh"
	var quad = QuadMesh.new()
	quad.size = Vector2(0.95, 0.48)
	tooltip_mesh.mesh = quad
	
	var mat = StandardMaterial3D.new()
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tooltip_viewport.get_texture()
	mat.no_depth_test = true
	mat.render_priority = 101
	tooltip_mesh.material_override = mat
	
	camera.add_child(tooltip_mesh)
	tooltip_mesh.position = Vector3(0.0, 0.42, -1.65)
	tooltip_mesh.rotation = Vector3.ZERO
	tooltip_mesh.visible = false # Oculto por defecto para no saturar la vista
	
	_update_tooltip_logs()


func _on_hand_states_updated(left_desc: String, right_desc: String) -> void:
	if tooltip_live_joints:
		tooltip_live_joints.text = "L: %s\nR: %s" % [left_desc, right_desc]
		if tooltip_viewport and is_instance_valid(tooltip_viewport) and tooltip_mesh and tooltip_mesh.visible:
			tooltip_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func log_gesture_event(msg: String, type: String = "info") -> void:
	if not tooltip_debug_logs:
		return
	var time_dict = Time.get_time_dict_from_system()
	var time_str = "%02d:%02d:%02d" % [time_dict.hour, time_dict.minute, time_dict.second]
	
	var color_hex = "00ccff"
	match type:
		"success": color_hex = "00ff88"
		"info": color_hex = "00ccff"
		"warning": color_hex = "ffcc00"
		"error": color_hex = "ff3344"
		
	var log_line = "[color=#666677][%s][/color] [color=#%s]%s[/color]" % [time_str, color_hex, msg]
	debug_history.append(log_line)
	if debug_history.size() > 6:
		debug_history.pop_front()
	_update_tooltip_logs()


func _update_tooltip_logs() -> void:
	if not tooltip_debug_logs:
		return
	var text_block = ""
	for entry in debug_history:
		text_block += entry + "\n"
	tooltip_debug_logs.text = text_block
	if tooltip_viewport and is_instance_valid(tooltip_viewport):
		tooltip_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if (tooltip_mesh and tooltip_mesh.visible) else SubViewport.UPDATE_DISABLED


# --- Guía de Movimientos y Controles (Abajo a la derecha) ---
func _setup_moves_guide_hud() -> void:
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return

	moves_guide_viewport = SubViewport.new()
	moves_guide_viewport.name = "VRMovesGuideViewport"
	moves_guide_viewport.size = Vector2i(900, 950)
	moves_guide_viewport.transparent_bg = true
	moves_guide_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(moves_guide_viewport)

	var layout = Control.new()
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	moves_guide_viewport.add_child(layout)

	var panel = Panel.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.08, 0.88)
	style.corner_radius_top_left = 22
	style.corner_radius_top_right = 22
	style.corner_radius_bottom_left = 22
	style.corner_radius_bottom_right = 22
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(0.2, 0.65, 1.0, 0.85)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	layout.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title = Label.new()
	title.text = "📜 GUÍA DE MOVIMIENTOS Z"
	var t_set = LabelSettings.new()
	t_set.font_size = 32
	t_set.font_color = Color(1.0, 0.85, 0.2)
	title.label_settings = t_set
	vbox.add_child(title)

	moves_guide_mode_label = Label.new()
	moves_guide_mode_label.text = "MODO: MANDOS QUEST 3"
	var m_set = LabelSettings.new()
	m_set.font_size = 22
	m_set.font_color = Color(0.3, 0.95, 1.0)
	moves_guide_mode_label.label_settings = m_set
	vbox.add_child(moves_guide_mode_label)

	moves_guide_label = RichTextLabel.new()
	moves_guide_label.bbcode_enabled = true
	moves_guide_label.fit_content = true
	moves_guide_label.custom_minimum_size = Vector2(0, 750)
	moves_guide_label.add_theme_font_size_override("normal_font_size", 24)
	vbox.add_child(moves_guide_label)

	moves_guide_mesh = MeshInstance3D.new()
	moves_guide_mesh.name = "VRMovesGuideMesh"
	var quad = QuadMesh.new()
	quad.size = Vector2(0.70, 0.62)
	moves_guide_mesh.mesh = quad

	var mat = StandardMaterial3D.new()
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = moves_guide_viewport.get_texture()
	mat.no_depth_test = true
	mat.render_priority = 100
	moves_guide_mesh.material_override = mat

	camera.add_child(moves_guide_mesh)
	moves_guide_mesh.position = Vector3(0.62, -0.15, -1.55)
	moves_guide_mesh.rotation = Vector3(deg_to_rad(10), deg_to_rad(-14), 0)
	moves_guide_mesh.visible = false # Oculto en combate para vista limpia e inmersiva

	_update_moves_guide_text(current_controller_mode)


func _on_controller_mode_changed(is_controller: bool) -> void:
	current_controller_mode = is_controller
	if moves_guide_mesh and is_instance_valid(moves_guide_mesh):
		moves_guide_mesh.visible = false
	_update_moves_guide_text(is_controller)


func _get_power_cost_for_guide(tech_name: String, fallback_cost: int) -> int:
	if player_instance and is_instance_valid(player_instance) and player_instance.character_data:
		for p in player_instance.character_data.powers:
			if p and (String(p.power_name).to_lower() == tech_name.to_lower() or String(p.gesture_trigger).to_lower() == tech_name.to_lower()):
				return int(p.ki_cost)
	return fallback_cost


func _update_moves_guide_text(is_controller: bool) -> void:
	current_controller_mode = is_controller
	if not moves_guide_label:
		return

	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	var char_name_check: String = player_instance.character_data.character_name if (player_instance and is_instance_valid(player_instance) and player_instance.character_data) else "Vegeta"
	var is_vegeta_cost: bool = "VEGETA" in char_name_check.to_upper()
	var cost_blast: float = cfg.ki_blast_rapid_vegeta_cost if is_vegeta_cost else cfg.ki_blast_cost
	var cost_blast_chg: int = int(cfg.ki_blast_charged_cost)
	var cost_galick: int = _get_power_cost_for_guide("Galick Ho", 28)
	var cost_bigbang: int = _get_power_cost_for_guide("Big Bang Attack", 35)
	var cost_final: int = _get_power_cost_for_guide("Final Flash", 45)
	var cost_kame: int = _get_power_cost_for_guide("Kamehameha", 28)
	var cost_genki: int = _get_power_cost_for_guide("Genkidama", 45)

	var char_name = "Vegeta"
	if player_instance and is_instance_valid(player_instance) and player_instance.character_data:
		char_name = player_instance.character_data.character_name
	var is_vegeta = "VEGETA" in char_name.to_upper()

	if moves_guide_mode_label:
		var mode_str = "MANDOS QUEST 3 (HÍBRIDO)" if is_controller else "HAND TRACKING PURO"
		moves_guide_mode_label.text = "GUÍA: %s | %s" % [char_name.to_upper(), mode_str]

	var text = ""
	if is_controller:
		if is_vegeta:
			text += "[color=#ffe066][b]TÉCNICAS DE VEGETA (MANDOS QUEST):[/b][/color]\n"
			text += "• [color=#00e5ff]Ki Blast Bimanual [%.1f Ki]:[/color] Palmas extendidas + Gatillos L/R (Corta recargas y satura guardia)\n" % cost_blast
			text += "• [color=#00e5ff]Ki Blast Cargado [%d Ki]:[/color] Mantener Gatillo 0.45s -> Homing, quiebra Poise y abre Cortina de Humo\n" % cost_blast_chg
			text += "• [color=#ffcc00]Saturación & Humo:[/color] Satura al rival ➔ Melee Dash 0 Ki (+1/+2 golpes) o Super +25% vel.\n"
			text += "• [color=#00e5ff]Galick Ho [%d Ki]:[/color] Grips al hombro/costado (Carga) -> Empuja al frente\n" % cost_galick
			text += "• [color=#00e5ff]Big Bang Attack [%d Ki]:[/color] Brazo extendido + palma al frente + Grip (sin Gatillo)\n" % cost_bigbang
			text += "• [color=#00e5ff]Final Flash (SSJ) [%d Ki]:[/color] Brazos en cruz T-Pose con Grips -> Junta al frente\n" % cost_final
			text += "• [color=#00e5ff]Recarga Ki (2 Fases):[/color] Gatillos a hombros y descender a cintura\n"
			text += "• [color=#00e5ff]Guardia Cruzada (-85%% BP | -7~20 Ki):[/color] Ambos Puños (Grip+Gatillo) al pecho en 'X'\n"
			text += "• [color=#00e5ff]Semáforo / Desvío / Parry:[/color] Aro Verde = Desvío (+5 Ki) | Aro Dorado = Parry (+14 Ki)\n"
			text += "• [color=#00e5ff]Melee Táctico (4-7 Golpes):[/color] Rápido -5 | Cargado -11 | V3 -16 | Sónico +1.5 Ki\n"
			text += "• [color=#ffcc00]Z-Vanish / Onda Kiai (Melee):[/color] Stick o Click Stick (vs ⚡/🔥/🔨) [-%d Ki] | Abre brazos + 2 Grips [-%d Ki]\n" % [int(cfg.melee_vanish_cost), int(cfg.melee_explosive_wave_cost)]
			text += "• [color=#ffcc00]Eventos DBZ (Choque/Meteoro):[/color] Estrellar en Cráter = ¡Super +35%% Vel. Carga!\n"
			text += "• [color=#00e5ff]Melee Dash [%d Ki]:[/color] Puño cerrado (Grip+Gatillo) al frente | Stick Atrás = Cancelar\n" % int(cfg.melee_dash_cost)
			text += "• [color=#00e5ff]Frenado Aéreo:[/color] Agita ambos controles físicos rápido al salir lanzado\n"
			text += "• [color=#ffcc00]Finisher Martillazo DBZ [-%d Ki]:[/color] Ambos puños arriba 0.85s y bajar (Estrella contra el suelo)\n" % int(cfg.melee_hammer_cost)
			text += "• [color=#00e5ff]Movimiento / Altura:[/color] Stick Derecho (Pasos 3m) | Click Der = Subir / Izq = Bajar\n"
			text += "• [color=#00e5ff]Transformar / Base:[/color] Pulsa [A/X] o Puños a la Cintura (Grip+Trigger 1.2s) | [B/Y] Revertir\n"
			text += "• [color=#ff8833]Determinación (Furia, 1x):[/color] Brazos cruzados al pecho + Grips (sin Gatillos) 2.8s\n"
			text += "• [color=#ff5555]Último Aliento:[/color] Si lanzas sin Ki, quemarás Fuerza Vital (BP)\n"
			text += "• [color=#aaaaaa]Ocultar/Ver Guía:[/color] Click Joystick / Botón Menú\n"
		else:
			text += "[color=#ffe066][b]TÉCNICAS DE GOKU (MANDOS QUEST):[/b][/color]\n"
			text += "• [color=#00e5ff]Ki Blast Bimanual [%.1f Ki]:[/color] Palmas extendidas + Gatillos L/R (Corta recargas y satura guardia)\n" % cost_blast
			text += "• [color=#00e5ff]Ki Blast Cargado [%d Ki]:[/color] Mantener Gatillo 0.45s -> Homing curvo, quiebra Poise y abre Humo\n" % cost_blast_chg
			text += "• [color=#ffcc00]Saturación & Humo:[/color] Satura al rival ➔ Melee Dash 0 Ki (+1/+2 golpes) o Super +25% vel.\n"
			text += "• [color=#00e5ff]Kamehameha [%d Ki]:[/color] Grips en la cadera (Carga) -> Empuja ambas manos al frente\n" % cost_kame
			text += "• [color=#00e5ff]Genkidama (Base) [%d Ki]:[/color] Brazos al cielo con Grips -> Baja al frente\n" % cost_genki
			text += "• [color=#00e5ff]Recarga Ki (2 Fases):[/color] Gatillos a hombros y descender a cintura\n"
			text += "• [color=#00e5ff]Guardia Cruzada (-85%% BP | -7~20 Ki):[/color] Ambos Puños (Grip+Gatillo) al pecho en 'X'\n"
			text += "• [color=#00e5ff]Semáforo / Desvío / Parry:[/color] Aro Verde = Desvío (+5 Ki) | Aro Dorado = Parry (+14 Ki)\n"
			text += "• [color=#00e5ff]Melee Táctico (4-7 Golpes):[/color] Rápido -5 | Cargado -11 | V3 -16 | Sónico +1.5 Ki\n"
			text += "• [color=#ffcc00]Z-Vanish / Onda Kiai (Melee):[/color] Stick o Click Stick (vs ⚡/🔥/🔨) [-%d Ki] | Abre brazos + 2 Grips [-%d Ki]\n" % [int(cfg.melee_vanish_cost), int(cfg.melee_explosive_wave_cost)]
			text += "• [color=#ffcc00]Eventos DBZ (Choque/Meteoro):[/color] Estrellar en Cráter = ¡Super +35%% Vel. Carga!\n"
			text += "• [color=#00e5ff]Melee Dash [%d Ki]:[/color] Puño cerrado (Grip+Gatillo) al frente | Stick Atrás = Cancelar\n" % int(cfg.melee_dash_cost)
			text += "• [color=#00e5ff]Frenado Aéreo:[/color] Agita ambos controles físicos rápido al salir lanzado\n"
			text += "• [color=#ffcc00]Finisher Martillazo DBZ [-%d Ki]:[/color] Ambos puños arriba 0.85s y bajar (Estrella contra el suelo)\n" % int(cfg.melee_hammer_cost)
			text += "• [color=#00e5ff]Movimiento / Altura:[/color] Stick Derecho (Pasos 3m) | Click Der = Subir / Izq = Bajar\n"
			text += "• [color=#00e5ff]Transformar / Base:[/color] Pulsa [A/X] o Puños a la Cintura (Grip+Trigger 1.2s) | [B/Y] Revertir\n"
			text += "• [color=#ff8833]Determinación (Furia, 1x):[/color] Brazos cruzados al pecho + Grips (sin Gatillos) 2.8s\n"
			text += "• [color=#ff5555]Último Aliento:[/color] Si lanzas sin Ki, quemarás Fuerza Vital (BP)\n"
			text += "• [color=#aaaaaa]Ocultar/Ver Guía:[/color] Click Joystick / Botón Menú\n"
	else:
		if is_vegeta:
			text += "[color=#ffe066][b]GESTOS BIOMÉTRICOS DE VEGETA (HAND TRACKING):[/b][/color]\n"
			text += "• [color=#00e5ff]Ki Blast [%.1f Ki]:[/color] Brazo extendido al frente con palma abierta\n" % cost_blast
			text += "• [color=#00e5ff]Ki Blast Cargado [%d Ki]:[/color] Mantener brazo extendido al frente (crece esfera)\n" % cost_blast_chg
			text += "• [color=#00e5ff]Galick Ho [%d Ki]:[/color] Manos juntas al hombro -> Empuje con palmas al frente\n" % cost_galick
			text += "• [color=#00e5ff]Big Bang Attack [%d Ki]:[/color] Un brazo extendido palma abierta -> Empuje frontal\n" % cost_bigbang
			text += "• [color=#00e5ff]Final Flash (SSJ) [%d Ki]:[/color] Brazos en cruz abiertos -> Juntar palmas al frente\n" % cost_final
			text += "• [color=#00e5ff]Recarga Ki (2 Fases):[/color] Puños cruzados al pecho -> Puños a la cadera\n"
			text += "• [color=#00e5ff]Guardia / Desvío / Melee:[/color] Puños al pecho | Manotazo veloz | Puño al frente\n"
			text += "• [color=#00e5ff]Transformar:[/color] Manos a la cadera con Ki 100% y extender dedos\n"
			text += "• [color=#ff5555]Último Aliento:[/color] Si lanzas sin Ki, quemarás Fuerza Vital (BP)\n"
		else:
			text += "[color=#ffe066][b]GESTOS BIOMÉTRICOS DE GOKU (HAND TRACKING):[/b][/color]\n"
			text += "• [color=#00e5ff]Ki Blast [%.1f Ki]:[/color] Brazo extendido al frente con palma abierta\n" % cost_blast
			text += "• [color=#00e5ff]Ki Blast Cargado [%d Ki]:[/color] Mantener brazo extendido al frente (crece esfera)\n" % cost_blast_chg
			text += "• [color=#00e5ff]Kamehameha [%d Ki]:[/color] Manos juntas en cadera -> Empujar al frente\n" % cost_kame
			text += "• [color=#00e5ff]Genkidama (Base) [%d Ki]:[/color] Brazos elevados al cielo -> Bajar al frente\n" % cost_genki
			text += "• [color=#00e5ff]Recarga Ki (2 Fases):[/color] Puños cruzados al pecho -> Puños a la cadera\n"
			text += "• [color=#00e5ff]Guardia / Desvío / Melee:[/color] Puños cruzados | Manotazo veloz | Puñetazo\n"
			text += "• [color=#00e5ff]Transformar:[/color] Manos a la cadera con Ki 100% y extender dedos\n"
			text += "• [color=#ff5555]Último Aliento:[/color] Si lanzas sin Ki, quemarás Fuerza Vital (BP)\n"
	moves_guide_label.text = text
	if moves_guide_viewport and is_instance_valid(moves_guide_viewport):
		moves_guide_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if (moves_guide_mesh and moves_guide_mesh.visible) else SubViewport.UPDATE_DISABLED


func toggle_moves_guide() -> void:
	if moves_guide_mesh and is_instance_valid(moves_guide_mesh):
		moves_guide_mesh.visible = not moves_guide_mesh.visible
		if moves_guide_viewport and is_instance_valid(moves_guide_viewport):
			moves_guide_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if moves_guide_mesh.visible else SubViewport.UPDATE_DISABLED


func _refresh_ki_cost_label() -> void:
	if not ki_cost_label or not player_instance or not is_instance_valid(player_instance) or not player_instance.character_data:
		return
	var cfg: KiEconomyConfig = KiEconomyConfig.get_default()
	var parts: Array[String] = ["BLAST: %d/%d" % [int(cfg.ki_blast_cost), int(cfg.ki_blast_charged_cost)]]
	for p in player_instance.character_data.powers:
		if not p or String(p.gesture_trigger) == "ki_blast":
			continue
		if String(p.power_name) == "Super Kamehameha":
			continue
		parts.append("%s: %d" % [String(p.power_name).to_upper(), int(p.ki_cost)])
	ki_cost_label.text = "[" + " | ".join(parts) + "]"
	_hud_dirty = true


func refresh_for_character_swap() -> void:
	_last_ki_int = -1
	_last_max_ki_int = -1
	_last_np_int = -1
	_last_np_pct_tier = -1
	_last_bp_mult = -1.0
	_last_enemy_np_int = -1
	_last_player_np_comp = -1
	_last_enemy_mult = -1.0
	_last_guard_state = -1
	_last_zenkai_state = false
	_last_furia_state = false
	_last_status_override_active = false
	_last_player_hex_path = ""
	_last_enemy_hex_path = ""
	_last_rival_form_text = ""
	_was_low_ki = false
	_status_override_timer = 0.0
	_status_override_text = ""
	_hud_dirty = true
	if player_instance and is_instance_valid(player_instance):
		_refresh_ki_cost_label()
		_on_player_stats_changed(player_instance.current_ki, player_instance.current_np, player_instance.is_in_zenkai_state)
	_refresh_hex_portraits()
	_update_moves_guide_text(current_controller_mode)
	if hud_mesh and is_instance_valid(hud_mesh):
		hud_mesh.visible = true
		hud_mesh.scale = Vector3.ONE
	if sub_viewport and is_instance_valid(sub_viewport):
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
