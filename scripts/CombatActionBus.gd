extends Node
## Contrato de acciones de combate de alto nivel (PC/VR parity).
## PC (DesktopXRSimulator) y Quest producen las mismas acciones tras resolver input.
## Gancho futuro para online: serializar action_id + payload (sin poses OpenXR crudas).
## No implementa networking.

signal action_emitted(action_id: StringName, payload: Dictionary)

const MOVE := &"MOVE"
const PUNCH := &"PUNCH"
const GUARD := &"GUARD"
const KI_CHARGE := &"KI_CHARGE"
const KI_BLAST := &"KI_BLAST"
const SUPER_START := &"SUPER_START"
const SUPER_FIRE := &"SUPER_FIRE"
const TRANSFORM := &"TRANSFORM"
const Z_VANISH := &"Z_VANISH"
const TELEPORT := &"TELEPORT"
const DETERMINATION := &"DETERMINATION"
const AIR_BRAKE := &"AIR_BRAKE"
const HAMMER := &"HAMMER"
const MENU := &"MENU"
const BEAM_HOLD := &"BEAM_HOLD"
const BEAM_DEFLECT := &"BEAM_DEFLECT"
const BEAM_BLOCK := &"BEAM_BLOCK"


func emit_action(action_id: StringName, payload: Dictionary = {}) -> void:
	action_emitted.emit(action_id, payload)
