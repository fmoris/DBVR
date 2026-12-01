# Squad 7 — QA, Preview Escritorio & Release APK (`qa-release-ops`)

## Misión
Operar las herramientas de validación rápida en escritorio (sin APK), pruebas automatizadas headless, auditoría de memoria/fugas, mantenimiento de `FEATURE_MAP.md`, Git-Flow y compilación controlada de `builds/dbzvr.apk`.

## Propiedad Exclusiva de Archivos
- `zenkai_showcase.tscn`
- `scripts/ZenkaiShowcaseViewer.gd`
- `run_desktop_preview.ps1`
- `build_apk.ps1`
- `build_apk.bat`
- `.agents/hooks.json`
- `.agents/hooks/trigger_apk_build.ps1` (SoT; Cursor llama el mismo vía `.cursor/hooks.json`)
- `.cursor/hooks.json` (adaptador fino; no duplicar lógica)
- `scripts/tests/CombatSequenceRunner.gd`
- `scripts/tests/test_followup_overhaul.gd`
- `scripts/tests/test_melee_full_suite.gd`
- `FEATURE_MAP.md`

## Fronteras (NO modificar directamente)
- **NO** parchear lógica de combate directamente sin coordinar con el squad dueño (`1a`–`6`).
- **NUNCA** desplegar ni instalar `builds/dbzvr.apk` en Meta Quest 3 por ADB sin autorización explícita del usuario.

## Skills Asignadas
- `godot-headless-workflow`
- `godot-auditor`
- `godot-code-review`
- `godot-debugging`
- `godot-performance`
- `mobile-development`
- `export-pipeline`

## Invariantes Críticas
- Todo cambio visual/animación/UI se valida primero en escritorio con `run_desktop_preview.ps1` antes de compilar APK.
- **PC Play/Test ≠ Showcase:** combate jugable en PC = `run_desktop_preview.ps1 -Arena` o `-Play` (main scene + DesktopXRSimulator). Default sin flags abre `zenkai_showcase.tscn` (solo VFX/calibración de huesos).
- **Cero builds APK dentro del chat:** nunca ejecutar `--export-debug "Android"` ni `adb install` en el chat; en su lugar, entregar al usuario la ruta/comando (`d:\Mis Documentos\dbzvr\build_apk.bat` o `& "d:\Mis Documentos\dbzvr\build_apk.ps1"`) o ofrecerle cerrar el commit con `[apk]` para disparar `.agents/hooks.json`.
- Todo export de APK (ejecutado vía `build_apk.ps1`) debe detener el Gradle daemon (`gradlew.bat --stop`) al terminar y limpiar `builds\.apk_build.lock` en `finally`.
- En PowerShell al compilar APK con `Start-Process -Wait`, pasar argumentos entrecomillados en `-ArgumentList @("--headless", "--xr-mode", "off", "--path", "`"$proj`"", "--export-debug", "`"Android`"", "`"$apk`"")` (evita que rutas con espacios rompan el argumento) y usar `;` (no `&&`) en PowerShell 5.1. Nunca hacer `git add .` para no colar `.uid` huérfanos no rastreados.
- Verificar `adb devices` antes de instalar cuando el usuario autorice el envío.

## Gate de Verificación
```powershell
& "D:\Download\Godot_v4.8-beta2_win64.exe\Godot_v4.8-beta2_win64_console.exe" --headless --xr-mode off --path "d:\Mis Documentos\dbzvr" --script "res://scripts/tests/test_followup_overhaul.gd"
& "D:\Download\Godot_v4.8-beta2_win64.exe\Godot_v4.8-beta2_win64_console.exe" --headless --xr-mode off --path "d:\Mis Documentos\dbzvr" --script "res://scripts/tests/test_melee_full_suite.gd"
& "D:\Download\Godot_v4.8-beta2_win64.exe\Godot_v4.8-beta2_win64_console.exe" --headless --xr-mode off --path "d:\Mis Documentos\dbzvr" --quit-after 3
& "D:\Download\Godot_v4.8-beta2_win64.exe\Godot_v4.8-beta2_win64_console.exe" --headless --xr-mode off --path "d:\Mis Documentos\dbzvr" "res://zenkai_showcase.tscn" --quit-after 2
```
