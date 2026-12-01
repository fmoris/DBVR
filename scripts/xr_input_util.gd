class_name XRInputUtil
extends Object
## Umbrales e identidad de controladores XR compartidos (Squad 1A).
## Una sola tabla documentada; cada contexto usa su const (no unificar números a ciegas).

# MeleeTargetDome / Lore — puño cerrado estricto
const DOME_FIST_GRIP: float = 0.50
const DOME_FIST_TRIGGER: float = 0.50

# Follow-Up minijuegos
const FOLLOWUP_FIST_GRIP: float = 0.40
const FOLLOWUP_GUARD: float = 0.45

# HybridCombatController — fases libres
const HYBRID_BLAST_TRIGGER: float = 0.35
const HYBRID_MELEE_FIST: float = 0.40
const HYBRID_GUARD: float = 0.45
const HYBRID_BLOCK_GRIP: float = 0.50
const HYBRID_SUPER_GATE: float = 0.65


static func is_left_controller(ctrl: XRController3D, left_ref: XRController3D) -> bool:
	if not ctrl or not is_instance_valid(ctrl):
		return false
	if left_ref and is_instance_valid(left_ref):
		return ctrl == left_ref
	return String(ctrl.name) == "LeftHand"


static func button_pressed(ctrl: XRController3D, action: StringName, desktop_sim: Node, left_ref: XRController3D) -> bool:
	if not ctrl or not is_instance_valid(ctrl):
		return false
	if desktop_sim and is_instance_valid(desktop_sim) and bool(desktop_sim.get("sim_active")):
		return bool(desktop_sim.call("get_button_pressed", is_left_controller(ctrl, left_ref), action))
	return ctrl.is_button_pressed(action)


static func axis_float(ctrl: XRController3D, action: StringName, desktop_sim: Node, left_ref: XRController3D) -> float:
	if not ctrl or not is_instance_valid(ctrl):
		return 0.0
	if desktop_sim and is_instance_valid(desktop_sim) and bool(desktop_sim.get("sim_active")):
		return float(desktop_sim.call("get_float", is_left_controller(ctrl, left_ref), action))
	return ctrl.get_float(action)


static func axis_vec2(ctrl: XRController3D, action: StringName, desktop_sim: Node, left_ref: XRController3D) -> Vector2:
	if not ctrl or not is_instance_valid(ctrl):
		return Vector2.ZERO
	if desktop_sim and is_instance_valid(desktop_sim) and bool(desktop_sim.get("sim_active")):
		var v: Variant = desktop_sim.call("get_vector2", is_left_controller(ctrl, left_ref), action)
		return v as Vector2 if v is Vector2 else Vector2.ZERO
	return ctrl.get_vector2(action)
