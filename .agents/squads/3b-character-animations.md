# Squad 3B — Movimientos, Rigging & Animaciones (`character-animations`)

## Misión
Controlar el esqueleto de 18 huesos, poses de combate, transiciones suaves (`slerp`), ragdoll físico en runtime y calibración de ejes de modelos GLB de Goku y Vegeta.

## Propiedad Exclusiva de Archivos
- `scripts/ProceduralCombatAnimator.gd`
- `scripts/ZenkaiAnimationLoader.gd`
- `scripts/runtime_ragdoll_generator.gd`
- `assets/animations/zenkai/skeleton_axis_calibration.json`
- `assets/animations/zenkai/ANIMATIONS_CATALOG.md`
- `assets/animations/zenkai/*.res`
- `assets/animations/zenkai/*.json`

## Fronteras (NO modificar directamente)
- **NO** tocar detección de gestos VR (`3a-xr-gestures`) ni decisiones de IA (`2-ki-bp-systems`).
- **NO** activar modos experimentales sin validar visualmente primero en escritorio con `run_desktop_preview.ps1`.

## Skills Asignadas
- `animation-system`
- `godot-animation`
- `godot-physics-3d`
- `godot-gdscript-mastery`

## Invariantes Críticas
- Respetar el mapa empírico de ejes en `skeleton_axis_calibration.json` (`21_goku1_body.glb`).
- Cero alocaciones por frame en `ProceduralCombatAnimator.update()`.
- Validar siempre visualmente en `zenkai_showcase.tscn` antes de compilar APK.
- `ProceduralCombatAnimator._apply_look_at()` debe calcular la mirada desde el hueso `Head` en espacio mundo (`skeleton.to_global(get_bone_global_pose(head_idx).origin) + char_basis.y * 0.08`, nunca desde los pies `character_instance.global_position`) y compensar el pitch acumulado de torso/malla; además `character_instance.gd` solo suma `+1.45m` al `eye_target` cuando no hay `XRCamera3D` disponible (nunca sobre `o_cam.global_position`).
- Los rigs complejos (`skeleton.get_bone_count() > 100`, como `goku_optimized.glb` con 369 huesos y cadenas `*_JIGGLE_*`) y los de escala no unitaria (Vegeta) omiten `PhysicalBoneSimulator3D` de Jolt; en `_identify_ragdoll_bones()` `Hips`/`Pelvis` tiene prioridad sobre `Root`, y la caída KO usa la trayectoria parabólica procedural hasta `get_ground_elevation()` con `procedural_animator.enabled = false` mientras cae o yace.
- **Formato binario `.spa` Zenkai (verificado empíricamente):** los cuaterniones de 64 bits usan compresión *smallest-three* con `top4 = (rot >> 60) & 0x3` indicando el componente omitido (`0=x, 1=y, 2=z, 3=w`) y los 3 campos de 20 bits `(a, b, c)` empaquetados en orden descendente `[w(3), z(2), y(1), x(0)]`: `top4==3 -> (c,b,a,m)`, `top4==2 -> (c,b,m,a)`, `top4==1 -> (c,m,b,a)`, `top4==0 -> (m,c,b,a)`. En Godot se aplica `final_q = (rest_q * spa_q).normalized()` sobre el `Skeleton3D` sin modificar los `.glb`, y las traslaciones Maya Y-up de `RESERVE` se proyectan al espacio padre (`parent_world_q.inverse() * maya_delta`).
- **Auditoría de esqueletos Zenkai:** las formas de Goku (`21_goku1`, `42_goku_3`, `44_goku_5`) comparten `rest_q` idénticas (`<= 0.05°`), y las de Vegeta (`23_vegeta2`, `46_vegeta_6`, `47_vegeta_8`) comparten `rest_q` idénticas entre sí, pero Vegeta difiere hasta `6.24°` respecto a Goku (`ELBOW_R`/`HEAD`/`NECK`/`SHOULDER_L`). Por ello los `.spa` se almacenan como deltas `q_spa` y se compilan en `AnimationLibrary` (`.res`) usando las `rest_q` del esqueleto de cada personaje sin alterar los `.glb`.

## Gate de Verificación
```powershell
& "D:\Download\Godot_v4.8-beta2_win64.exe\Godot_v4.8-beta2_win64_console.exe" --headless --xr-mode off --path "d:\Mis Documentos\dbzvr" --check-only --script "res://scripts/ProceduralCombatAnimator.gd"
& "d:\Mis Documentos\dbzvr\run_desktop_preview.ps1"
```
