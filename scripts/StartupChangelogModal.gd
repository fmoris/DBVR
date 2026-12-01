extends Node3D
class_name StartupChangelogModal

## Ventana modal diegética 3D al inicio del juego con los últimos cambios aplicados.
## Pausa el árbol de escena hasta que el jugador la cierra con Trigger / A / B, iniciando el combate.
## BUILD_ID debe cambiarse en cada APK para verificar que los lentes corren la compilación nueva.

const BUILD_ID: String = "MELEE-OVERHAUL-2026-11-30c"
const BUILD_BRANCH: String = "fix/melee-stability-p0"

var viewport: SubViewport = null
var panel_mesh: MeshInstance3D = null

var _left_ctrl: XRController3D = null
var _right_ctrl: XRController3D = null
var _desktop_sim: Node = null
var _camera: Camera3D = null

var _input_grace_timer: float = 0.35
var _prev_pressed: bool = true
var _is_closing: bool = false
var _desktop_mode: bool = false


static func spawn_if_needed(tree: SceneTree, cam: Camera3D, l_ctrl: XRController3D, r_ctrl: XRController3D) -> Node3D:
	if not tree:
		return null
	var root_scene: Node = tree.current_scene if tree.current_scene else tree.root
	if not root_scene:
		return null
	if root_scene.has_meta("startup_changelog_shown"):
		return null
	root_scene.set_meta("startup_changelog_shown", true)

	var modal_script: Script = load("res://scripts/StartupChangelogModal.gd") as Script
	var modal: Node3D = modal_script.new() as Node3D
	modal.name = "StartupChangelogModal"
	modal.process_mode = Node.PROCESS_MODE_ALWAYS
	root_scene.add_child.call_deferred(modal)
	modal.call_deferred("setup", cam, l_ctrl, r_ctrl)
	return modal


func setup(cam: Camera3D, l_ctrl: XRController3D, r_ctrl: XRController3D) -> void:
	_camera = cam
	_left_ctrl = l_ctrl
	_right_ctrl = r_ctrl
	_desktop_mode = not OS.has_feature("android")
	_refresh_desktop_sim()
	if not _camera and get_viewport():
		_camera = get_viewport().get_camera_3d()

	_build_ui()
	_position_in_front_of_camera()
	if get_tree():
		get_tree().paused = true
	set_process_input(true)
	set_process_unhandled_input(true)


func _refresh_desktop_sim() -> void:
	if _desktop_sim and is_instance_valid(_desktop_sim):
		return
	if _left_ctrl and is_instance_valid(_left_ctrl):
		var origin: Node = _left_ctrl.get_parent()
		if origin:
			_desktop_sim = origin.get_node_or_null("DesktopXRSimulator")
	if (not _desktop_sim) and get_tree() and get_tree().current_scene:
		_desktop_sim = get_tree().current_scene.find_child("DesktopXRSimulator", true, false)


func _build_ui() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(960, 720)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(root_ctrl)

	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.12, 0.95)
	style.border_width_left = 5
	style.border_width_top = 5
	style.border_width_right = 5
	style.border_width_bottom = 5
	style.border_color = Color(1.0, 0.84, 0.2, 0.98)
	style.set_corner_radius_all(22)
	style.set_content_margin_all(28)
	bg.add_theme_stylebox_override("panel", style)
	root_ctrl.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 12)
	bg.add_child(vbox)

	var title := Label.new()
	title.text = "DBZVR · CHANGELOG DE BUILD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t_set := LabelSettings.new()
	t_set.font_size = 30
	t_set.font_color = Color(1.0, 0.86, 0.2)
	t_set.outline_size = 4
	t_set.outline_color = Color(0.0, 0.0, 0.0, 0.9)
	title.label_settings = t_set
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "BUILD %s  ·  %s" % [BUILD_ID, BUILD_BRANCH]
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s_set := LabelSettings.new()
	s_set.font_size = 17
	s_set.font_color = Color(0.25, 0.92, 1.0)
	subtitle.label_settings = s_set
	vbox.add_child(subtitle)

	var hint := Label.new()
	hint.text = "Si NO ves este ID en Quest, no es la última APK."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var h_set := LabelSettings.new()
	h_set.font_size = 16
	h_set.font_color = Color(1.0, 0.45, 0.35)
	hint.label_settings = h_set
	vbox.add_child(hint)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = false
	body.scroll_active = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 19)
	body.add_theme_font_size_override("bold_font_size", 19)
	body.text = (
		"[color=#eaf4ff]"
		+ "[b][color=#ffd43b]Melee Overhaul (Squad 1A)[/color][/b]\n\n"
		+ "• [b]Hitstop[/b]: ya no pisa Bullet-Time de Follow-Up; timers de defensa/transición en real_dt.\n"
		+ "• [b]Parry mid-combo[/b]: cobra el Ki reservado de todas las notas (no Ki gratis).\n"
		+ "• [b]Air Brake mid-chase[/b]: meta defenseless stale se limpia si RECOVERED.\n"
		+ "• [b]VFX por tier[/b]: light / cargado+humo / V3 / martillo explosión; transición = melee_swing (no block_perfect).\n"
		+ "• [b]Fist Flurry IA[/b]: punches sintéticos escalados por BP; Meteor crater_decal; Goku/Vegeta copy.\n"
		+ "• [b]Balance[/b]: momentum dome Ki 18→12; gates Flurry/Sonic en ki_economy.\n"
		+ "• [b]HUD[/b]: Approach Bar 80%/100%; prompts bloqueados en secuencias; barra Ki muestra reserva.\n\n"
		+ "[color=#8ad4ff]Cierra con Trigger / A / B · Desktop: Space, Enter, Esc o Click.[/color]"
		+ "[/color]"
	)
	vbox.add_child(body)

	var btn_panel := PanelContainer.new()
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.08, 0.35, 0.55, 0.95)
	btn_style.border_width_left = 3
	btn_style.border_width_top = 3
	btn_style.border_width_right = 3
	btn_style.border_width_bottom = 3
	btn_style.border_color = Color(0.2, 0.95, 1.0, 1.0)
	btn_style.set_corner_radius_all(12)
	btn_style.set_content_margin_all(14)
	btn_panel.add_theme_stylebox_override("panel", btn_style)
	vbox.add_child(btn_panel)

	var btn_lbl := Label.new()
	btn_lbl.text = "SPACE / CLICK / ENTER / ESC — CERRAR E INICIAR" if _desktop_mode else "PULSA TRIGGER / A / B PARA CERRAR E INICIAR"
	btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b_set := LabelSettings.new()
	b_set.font_size = 22
	b_set.font_color = Color(1.0, 1.0, 1.0)
	btn_lbl.label_settings = b_set
	btn_panel.add_child(btn_lbl)

	panel_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.48, 1.10)
	panel_mesh.mesh = quad

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = 120
	mat.albedo_texture = viewport.get_texture()
	panel_mesh.material_override = mat
	add_child(panel_mesh)


func _position_in_front_of_camera() -> void:
	if not _camera or not is_instance_valid(_camera):
		global_position = Vector3(0.0, 1.45, -1.35)
		return
	var fwd: Vector3 = -_camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	global_position = _camera.global_position + fwd * 1.38 + Vector3(0.0, -0.04, 0.0)
	look_at(_camera.global_position, Vector3.UP)
	rotate_object_local(Vector3.UP, PI)


func _input(event: InputEvent) -> void:
	if _is_closing or _input_grace_timer > 0.0:
		return
	if _is_desktop_confirm_event(event):
		get_viewport().set_input_as_handled()
		_close_and_start()


func _unhandled_input(event: InputEvent) -> void:
	if _is_closing or _input_grace_timer > 0.0:
		return
	if _is_desktop_confirm_event(event):
		get_viewport().set_input_as_handled()
		_close_and_start()


func _is_desktop_confirm_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			return key_ev.keycode == KEY_SPACE \
				or key_ev.keycode == KEY_ENTER \
				or key_ev.keycode == KEY_KP_ENTER \
				or key_ev.keycode == KEY_ESCAPE \
				or key_ev.physical_keycode == KEY_SPACE
	if event is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		if mouse_ev.pressed and (mouse_ev.button_index == MOUSE_BUTTON_LEFT or mouse_ev.button_index == MOUSE_BUTTON_RIGHT):
			return true
	if event.is_action_pressed("ui_accept"):
		return true
	return false


func _process(delta: float) -> void:
	if _is_closing:
		return
	_position_in_front_of_camera()
	_refresh_desktop_sim()

	if _input_grace_timer > 0.0:
		_input_grace_timer -= delta
		_prev_pressed = _is_any_confirm_pressed()
		return

	var pressed: bool = _is_any_confirm_pressed()
	if pressed and not _prev_pressed:
		_close_and_start()
	_prev_pressed = pressed


func _is_any_confirm_pressed() -> bool:
	# Poll path (VR controllers / sticky keys). Desktop prefer _input events.
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ESCAPE):
		return true
	if _desktop_mode and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		return true
	for ctrl in [_left_ctrl, _right_ctrl]:
		if ctrl and is_instance_valid(ctrl):
			if XRInputUtil.button_pressed(ctrl, &"trigger_click", _desktop_sim, _left_ctrl) \
				or XRInputUtil.button_pressed(ctrl, &"ax_button", _desktop_sim, _left_ctrl) \
				or XRInputUtil.button_pressed(ctrl, &"by_button", _desktop_sim, _left_ctrl):
				return true
			if XRInputUtil.axis_float(ctrl, &"trigger", _desktop_sim, _left_ctrl) > 0.72:
				return true
	return false


func _close_and_start() -> void:
	_is_closing = true
	if get_tree():
		get_tree().paused = false
	queue_free()
