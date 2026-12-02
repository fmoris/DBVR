# Squad 3A — Gestos VR & Tracking OpenXR (`xr-gestures`)

## Misión
Mantener el motor gestual biométrico libre de botones (Trie-State-Machine GSS v3), la configuración OpenXR de 26 huesos, el escalado métrico 1:1 del jugador VR y el sistema de puntería/lock-on por Ki.

## Propiedad Exclusiva de Archivos
- `scripts/GesturePhaseTree.gd`
- `xr_setup.gd`
- `scripts/ki_sense_and_lockon.gd`
- `scripts/character_instance.gd` (exclusivamente la sección de manos OpenXR, IK de brazos 1ra persona y escala métrica)

## Fronteras (NO modificar directamente)
- **NO** editar poses ni clips de animación de la IA (`3b-character-animations`).
- **NO** escribir shaders ni mallas procedurales de esferas de carga: delegar a `ZenkaiVFXManager.build_zenkai_orb_visual` (`4a-vfx-shaders`).

## Skills Asignadas
- `xr-development`
- `godot-platform-vr`
- `gdscript-advanced`
- `godot-signal-architecture`

## Invariantes Críticas
- Rutas OpenXR canónicas: `/user/hand_tracker/left` y `/user/hand_tracker/right`.
- Estaturas canónicas 1:1 en metros (Goku 1.75m, Vegeta 1.64m).
- Todo arranque headless debe funcionar con `--xr-mode off` sin colgarse.
- PC Play/Test: sin OpenXR se arranca `DesktopXRSimulator`; lecturas de input XR de combate pasan por `XRInputUtil` (nunca APIs crudas del mando).
- **Visión 1ra persona anti-clipping (`character_instance.gd`):** nunca adelantar `XRCamera3D`; desplazar `body_mesh_instance` hacia atrás `FP_TORSO_BACK_OFFSET = 0.20m` (más hasta `+0.06m` extra al mirar abajo), clamar altura vertical a `minf(floor_y, cam_world.y - (_fp_neck_rest_height + 0.14))` y ocultar cabeza/pelo/rostro mediante `_configure_first_person_head_hiding()` (incluyendo `"HEAD"` en mayúsculas tras transformaciones en `_swap_body_mesh_for_path()`).
- **Escaneo Saiyan (`ki_sense_and_lockon.gd`):** pointer periférico solo distancia/dirección (sin BP/KI). Con fijación + edge `ax_button` → `present_power_scan()` / `power_scan_presented`. Sin fijación + X → ping de flecha. Con lock, ese edge **no** debe transformar (Hybrid lo salta).

## Gate de Verificación
```powershell
& "D:\Download\Godot_v4.8-beta2_win64.exe\Godot_v4.8-beta2_win64_console.exe" --headless --xr-mode off --path "d:\Mis Documentos\dbzvr" --quit-after 3
```
