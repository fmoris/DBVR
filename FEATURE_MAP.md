# FEATURE_MAP.md — DBZVR (Godot 4.3+ / 4.8 VR OpenXR)

Mapa vivo de funcionalidades, escenas, recursos, shaders y puntos de entrada de **Dragon Ball Z VR** para Meta Quest 3 (90 FPS estables).

---

## 1. Escena Principal y Configuración XR

| Componente | Ruta | Responsabilidad |
|---|---|---|
| **Arena Cell Games (Main Scene)** | [cell_games_arena.tscn](file:///d:/Mis%20Documentos/dbzvr/cell_games_arena.tscn) | Escena raíz del combate 1v1 con `XROrigin3D`, `PlayerCharacterInstance`, `EnemyCharacterInstance`, `HybridCombatController` y `GesturePhaseTree`. |
| **XR Setup & Test Bootstrapper** | [xr_setup.gd](file:///d:/Mis%20Documentos/dbzvr/xr_setup.gd) | Inicialización OpenXR, VRS_XR, centrado HMD y lanzamiento automático de `DesktopXRSimulator` + `CombatSequenceRunner` con `--test-suite=all`. |
| **Meta Platform Autoload** | [MetaManager.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/MetaManager.gd) | Singleton de plataforma Meta Quest SDK. |
| **Audio Action Autoload** | [AudioActionManager.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/AudioActionManager.gd) | Precarga y caché O(1) de los 62 eventos de audio mapeados en `assets/audio/audio_actions.json`. |
| **Voice Combat Autoload** | [VoiceCombatManager.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/VoiceCombatManager.gd) | Captura de micrófono VR (`MicCapture` en [default_bus_layout.tres](file:///d:/Mis%20Documentos/dbzvr/default_bus_layout.tres)), calibración de ruido ambiente, detección de gritos/Kiai (Fase 1) y puente hacia plugin Android Vosk offline en Latino/Japonés ([DBZVRVoicePlugin.kt](file:///d:/Mis%20Documentos/dbzvr/addons/dbzvr_voice/android_src/DBZVRVoicePlugin.kt)) para bonos de recarga Ki, Melee, Súper Poderes y Choque de Haces. |

---

## 2. Personajes, Animaciones y Datos (`CharacterData`, `TransformationData`, `PowerData`)

| Componente | Ruta | Responsabilidad |
|---|---|---|
| **Instancia de Personaje (Jugador / IA)** | [character_instance.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/character_instance.gd) | Gestión de Ki escalable por transformación (`get_max_ki()` 100–220 + restauración `ki_transform_restore`), estados de vulnerabilidad post-lanzamiento (`VulnerabilityState`: `AIRBORNE_LAUNCHED` con estabilización vs `CRASHED_STAMPED` sin despertar + `+18 Ki`), Nivel de Poder (NP) con umbrales irreversibles (25/50/75/100%), perfil Anti-Snowball, Furia, Zenkai, desbloqueo justo de transformaciones, físicas balísticas y separación táctica. |
| **Animador de Combate 100% Zenkai SPA** | [ProceduralCombatAnimator.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/ProceduralCombatAnimator.gd) | Ejecuta animaciones Zenkai `.spa` al 100% sobre los 18 huesos en la IA (`_apply_pure_zenkai_full_body`, 41 clips mapeados) con fallback procedural seguro para el jugador VR. |
| **Cargador de Animaciones Zenkai (`.spa` ➔ `.json`)** | [ZenkaiAnimationLoader.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/ZenkaiAnimationLoader.gd) | Caché estático zero-allocation de pistas de cuaterniones extraídas de `[0]mList.par` (`res://assets/animations/zenkai/*.json`). |
| **Recurso de Personaje** | [character_data.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/resources/character_data.gd) | Definición base de personaje, modelos GLB, poderes y transformaciones. |
| **Recurso de Transformación** | [transformation_data.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/resources/transformation_data.gd) | Multiplicadores NP, drenaje de Ki, `ki_max_bonus`, `ki_transform_restore`, color de aura, `aura_vfx_path`, `has_bio_lightning`, `light_energy`, `light_range`, `aura_loop_action_id` y `anim_library_path`. |
| **Recurso de Poder / Técnica** | [power_data.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/resources/power_data.gd) | Costo de Ki, daño NP, `explosion_tier` (1..5), `charge_action_id`, `fire_action_id`, `impact_action_id` y `anim_clip_prefix`. |
| **Economía de Ki y Balance Canon** | [ki_economy_config.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/resources/ki_economy_config.gd), [ki_economy.tres](file:///d:/Mis%20Documentos/dbzvr/resources/ki_economy.tres) | Fuente única de verdad para recarga de Ki, reembolsos de melee, economía de seguimiento (`chain_ki_cost_step = 0.18`, `followup_launch_ki_bonus = 14.0`, `followup_crash_ki_bonus = 18.0`, costos de Melee/Martillo/Lluvia/Súper 2.4×), Z-Vanish, Kiai, Choques y cooldowns de eventos lore. |
| **Perfiles de Goku y Vegeta** | [goku.tres](file:///d:/Mis%20Documentos/dbzvr/resources/goku.tres), [goku_zenkai.tres](file:///d:/Mis%20Documentos/dbzvr/resources/goku_zenkai.tres), [vegeta.tres](file:///d:/Mis%20Documentos/dbzvr/resources/vegeta.tres) | Perfiles completos de Goku (Base, SSJ, SSJ2, SSJ3, SSB, Ultra Instinto) y Vegeta (Base, SSJ, Super Vegeta, SSB, Ultra Ego) con sus técnicas y referencias Zenkai. |

---

## 3. Combate, Gestos VR, Proyectiles, Melee y Secuencias de Super Haz

| Componente | Ruta | Responsabilidad |
|---|---|---|
| **Motor Gestual Biométrico (GSS v3)** | [GesturePhaseTree.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/GesturePhaseTree.gd) | Reconocimiento de poses en 2 fases (Recarga de Ki, Kamehameha, Galick Ho, Final Flash, Big Bang, Genkidama). |
| **Controlador Híbrido de Combate VR** | [HybridCombatController.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/HybridCombatController.gd) | Disparo de Ki Blasts, desvío físico con manos, guardia cruzada, frenado aéreo en `real_dt`, Súper Ataques en `real_dt` durante seguimiento (pose `0.08s`, carga `2.4×`), Approach Bar y Melee Dash/Chase. |
| **Secuencias Post-Lanzamiento Unificadas** | [FollowUpSequenceController.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/FollowUpSequenceController.gd) | Máquina de estados unificada en `real_dt` (`HITSTOP` pausa de `1.0s` con anuncio de siguiente secuencia, acciones disponibles para Atacante/Defensor y bloqueo de inputs +14 Ki ➔ `RAMP_TO_BT` `0.12×` ➔ `DECISION_WINDOW` 3.2s) con 4 minijuegos de ataque (incluyendo lanzamiento aéreo post-Súper/Choque acotado por `chain_depth < 6` y `post_super_followup_min_ki`) y defensas con **inversión Defensa ➔ Ataque** por timing Verde (Z-Vanish vs Martillo/Esfera abre **Cúpula Melee Ofensiva**; Devolución Perfecta de Esfera Cargada relanza al ex-atacante al aire e inicia Follow-Up invertido). |
| **Cúpula Melee Rítmico (VR + Simulador)** | [MeleeTargetDome.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/MeleeTargetDome.gd) | HUD **Cine Anime Minimalista** (`HexPortraitUtil` + `XRInputUtil`; sin `action_card`; VFX por tier; hitstop/`real_dt`; Ki reservado en barra; `melee_dome_complete_ki_bonus=12`) anclado al visor (`melee_visor_anchor` a `z = -1.06m`: flanco izq con 6 triángulos `alert_base_*` + pips, flanco der con `target_fight` + sello de acción, barra Ki inferior con retratos hexagonales dinámicos por forma vía `resolve_hex_portrait_path`, y cinta transitoria `info_obi` solo en callouts; cajas cuadradas de defensa con un solo ícono limpio del golpe entrante sin retícula solapada), Matriz Táctica v3 (iconos por zona `~👊`/`👊`/`⚡`/`🔥`/`🔨`), cobro real de Ki del golpe en Defensa al ejecutarse (reserva virtual en declaración para no cobrar golpes cancelados por Parry/Z-Vanish), `UNBLOCKABLE_KI_BREAK` blindado (grace `0.45s`, obliga a soltar Guardia X y recorrido real `evaluate_real_punch_motion`, y activa `TACTICAL_STANDOFF` si expira o cancelas), cero lanzamiento con `0` golpes en `SIMULTANEOUS_EXCHANGE`/turnos sin Ki, Z-Vanish defensivo estricto en Verde (`t_diff <= 0.28..-0.18` contra `⚡`/`🔥`/`🔨` con `Stick >= 0.50` o `Click`, fallo por `early_lockout` si se pulsa antes de Verde, corta ráfaga e invierte turno o dispara `Z_VANISH_WAR`, audio en cámara tras blink e indicador HUD `🕹️`), jabs sin intención/normales absorbidos que devuelven el turno (`should_jab_lack_intent_turnover`), Nv.1 rápido inmune a Parry/Choque/Z-Vanish con mayor retorno de Ki (`+8/+10`), Nv.2 cargado con alto BP (`300`, `+2 Ki`) que rompe 1 Mano, Nv.3 V3 y Martillo lanzan al instante al conectar, Martillo exclusivo de Stick `Z-Vanish` sin robo en Ámbar de Guardia X, Guardia X Tortuga (`+6/+10 Ki` y frena V3 por `-10 Ki` + `50%` chip + `75%` Guard Break), escalado Anti-Snowball y soporte `DesktopXRSimulator`. |
| **Radar de Ki y Fijación (Lock-On)** | [ki_sense_and_lockon.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/ki_sense_and_lockon.gd) | Sentido del Ki, puntero periférico y retícula 3D oficial Zenkai (`target_normal.png` girando al cargar y transición a `target_fight.png` al fijar objetivo). |
| **Eventos Dinámicos Lore Melee** | [MeleeLoreEventController.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/MeleeLoreEventController.gd) | Orquesta los **7 eventos** con HUD regresivo, SFX, háptica y escalado BP Anti-Snowball: `FIST_FLURRY_CLASH` (puño frontal cerrado `G+T`, pasivas Goku/Vegeta, Comeback Zenkai y salida a Desenganche si hay empate o `0` golpes), `METEOR_SMASH` (IA visible en altura, Guardia X al pecho, cráter apuntable), `Z_VANISH_WAR` (simetría 3/3 y sin doble blink ni lockout oculto), `GUARD_PRESSURE_BREAK` (puñetazo frontal anti-waggle y escape en 3 niveles `<16 Ki` incluyendo Desvío Desesperado 0 Ki), `EXPLOSIVE_WAVE` (máx. 1/cúpula, empuje `5.5–13.5m` y flinch), `SONIC_Z_BURST` dual-side (habilitado para jugador e IA atacando + bono `3/3`) y `TACTICAL_STANDOFF` ("Desenganche Z" con salto atrás neutro, escudo físico `_tactical_separation_timer` en [character_instance.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/character_instance.gd) y Respiro `+10 Ki` en agotamiento mutuo). |
| **Proyectiles de Ki (Rápidos / Cargados)** | [ProceduralKiProjectile.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/ProceduralKiProjectile.gd) | Física de vuelo, homing, desvío con manos (bloqueado si `unblockable_defenseless`), choques en aire y detonación AoE conectada a `ZenkaiVFXManager` (Tiers 1 y 2). |
| **Secuencia Bullet-Time de Super Haz** | [SuperBeamSequenceController.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/SuperBeamSequenceController.gd) | Bullet-Time adaptativo por diferencial de NP (bypass de defensa e impacto directo con `1.15×` daño si `defender_is_defenseless`), lanzamiento balístico aéreo en impacto directo con Follow-Up acotado, Z-Vanish/Desvío físico con contraataque `Z-Dash + Cúpula Melee`, contención, choque de haces y explosión Zenkai (Tiers 4 y 5). |
| **Choque de Poderes (Beam Clash)** | [BeamClashController.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/BeamClashController.gd) | Duelo de haces de energía entre atacante y defensor; lanza balísticamente por los aires al perdedor e inicia Follow-Up para el ganador (invirtiendo turno si gana el defensor). |
| **Inteligencia Artificial 1v1** | [CombatAIController.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/CombatAIController.gd) | Toma de decisiones reactiva del rival en Fase Libre, Melee Rush, Follow-Up Bullet-Time y transformaciones justas (bloqueo de Despertar Límite si el líder sigue en Base, umbral unificado `≥40%`). |

---

## 4. Efectos Visuales (Zenkai VFX), Shaders, Iluminación y Audio

| Componente | Ruta | Responsabilidad |
|---|---|---|
| **Gestor y Pool de VFX Zenkai Puros** | [ZenkaiVFXManager.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/ZenkaiVFXManager.gd) | Registro cacheado de 47 texturas reales `pebs_*` de Zenkai, fábrica de orbes/blasts (`build_zenkai_orb_visual`), impactos (`spawn_zenkai_impact_flash`), cráteres (`spawn_zenkai_crater_decal`), flipbooks 4×4 de explosión/rocas y pool de 5 cúpulas + 4 `OmniLight3D`. |
| **Humo Anime 4×4 Zenkai** | [KiSmokeFX.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/KiSmokeFX.gd) | Pool de emisores `CPUParticles3D` usando spritesheet 4×4 real de humo anime (`smoke_anime_white_4x4.png`, `kka_1_000`) en lugar de gradientes procedurales. |
| **Shader de Cúpula de Explosión y Bio-Rayos** | [ki_explosion_dome.gdshader](file:///d:/Mis%20Documentos/dbzvr/shaders/ki_explosion_dome.gdshader) | Shader espacial `unshaded` + `blend_add` con flujo de plasma dual, máscara de disolución y arcos bioeléctricos. |
| **Shaders de Aura, Haz y Onda de Choque** | [zenkai_aura.gdshader](file:///d:/Mis%20Documentos/dbzvr/shaders/zenkai_aura.gdshader), [ki_beam.gdshader](file:///d:/Mis%20Documentos/dbzvr/shaders/ki_beam.gdshader), [shockwave.gdshader](file:///d:/Mis%20Documentos/dbzvr/shaders/shockwave.gdshader) | Shaders alimentados con texturas reales de Zenkai (`aura_vertical_streaks.png`, `aura_flame_band.png`, `beam_core_strip.png`). Eliminado uso de `ki_sphere.gdshader` y `ki_corona.gdshader`. |
| **Catálogo de Partículas y Mallas Zenkai** | `res://assets/vfx_zenkai/{common,particles}/` | 47 texturas reales extraídas de `common_ioram/vram` y los 8 paquetes `effect/*_{goku,vegeta}_*` (descompresor `HLCS`/`0HCS`) organizadas en `aura/`, `lightning/`, `blast/`, `beam/`, `explosion/` e `impact/`. |
| **Catálogo HUD e Iconos Zenkai** | `res://assets/ui_zenkai/` | 37 sprites oficiales extraídos desde `gameui`, `targetIcon`, `gameui_tutorial` y `alerticon_chara_*` de DBZ Zenkai (retículas `target_fight`/`target_normal`, iconos `icon_fist`/`icon_ki_blast`/`icon_burst`, radar `scouter_radar`, `alert_base_*`, `finisher_lv0..2`, `info_obi` y 10 retratos hexagonales de Goku y Vegeta por transformación `hex_{goku,vegeta}_*.png`). |
| **Diccionario y Mapa de Audio Zenkai** | [audio_actions.json](file:///d:/Mis%20Documentos/dbzvr/assets/audio/audio_actions.json), [sound_dictionary.json](file:///d:/Mis%20Documentos/dbzvr/assets/audio/sfx_zenkai/sound_dictionary.json) | 62 acciones de audio pobladas al 100% con efectos `snd_dbgstr` y bancos `.nub` de Goku y Vegeta (`goku_zenkai/`, `vegeta_zenkai/`, `sfx_zenkai/`). |

---

## 5. Dirección Dramática, Arena Destructible y Pruebas en Escritorio

| Componente | Ruta | Responsabilidad |
|---|---|---|
| **Director Dramático Cinematográfico** | [DramaticDirector.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/DramaticDirector.gd) | Intros, Finishers K.O., eventos Zenkai, banners 3D, reset de estado estático entre combates y control de atmósfera/cámara lenta. |
| **HUD Holográfico de Muñeca Izquierda** | [vr_hud.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/vr_hud.gd), [vr_hud.tscn](file:///d:/Mis%20Documentos/dbzvr/vr_hud.tscn) | Micro-HUD Scouter diegético en la mano izquierda (`780×480` -> `0.178×0.110m`) con retratos hexagonales oficiales de Goku y Vegeta actualizados en vivo según su transformación, halos (`target_normal`/`target_fight`), fondo `scouter_radar`/`info_obi`, tubo de Ki (`indicator_base` + `icon_ki_blast`), insignias triangulares `alert_base_*` de umbrales (25/50/75/MAX), cooldowns y pistas de transformación. |
| **Destrucción de Arena e Impactos** | [ArenaDestructionManager.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/ArenaDestructionManager.gd) | Física de destrucción de rocas/pilares (`PillarSpire_*`), cráteres sísmicos (`METEOR_SMASH` y Martillazo), escombros y daño ambiental AoE. |
| **Simulador XR en Escritorio (PC Play/Test)** | [DesktopXRSimulator.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/debug/DesktopXRSimulator.gd) | Emulación VR en PC (1ª persona). **Combate:** `-Arena`/`-Play`. En cúpula: Numpad 8/4/5/6/1/3 = zonas; ataque LMB jab / RMB cargado / ambos martillo; defensa LMB Trigger / RMB Grip. Fuera: WASD, Ki Blast clicks, supers 1–5, etc. |
| **Puente de Input XR unificado** | [xr_input_util.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/xr_input_util.gd) | Toda lectura de botones/ejes XR de combate pasa aquí (OpenXR o DesktopXRSimulator). |
| **CombatActionBus (PC/VR parity; online later)** | [CombatActionBus.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/CombatActionBus.gd) | Autoload de acciones de alto nivel (`PUNCH`, `GUARD`, `KI_BLAST`, `SUPER_START`, `Z_VANISH`, `TELEPORT`, …). Mismo contrato PC/Quest; gancho futuro para netcode (sin ENet/RPC aún). |
| **Selector Interactivo de HUD Melee** | [MeleeHudPreview.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/MeleeHudPreview.gd), [melee_hud_preview.tscn](file:///d:/Mis%20Documentos/dbzvr/melee_hud_preview.tscn) | Vista 3D de escritorio para comparar 3 alternativas de HUD Melee VR (por defecto **3. Cine Anime Minimalista**) con selector `⚡ Forma` de retratos hexagonales, rotación de cámara y escenarios. |
| **Probador de Transparencia de Aura Ki** | [KiAuraPreview.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/KiAuraPreview.gd), [ki_aura_preview.tscn](file:///d:/Mis%20Documentos/dbzvr/ki_aura_preview.tscn) | Vista 3D de escritorio en 1ra persona VR y 3ra persona (`run_desktop_preview.ps1 -KiAura`) para comparar 6 grados de transparencia y despeje frontal VR (`opacity_mult`, `fp_center_clear`) en tiempo real. |
| **Runner Automatizado de Combate** | [CombatSequenceRunner.gd](file:///d:/Mis%20Documentos/dbzvr/scripts/tests/CombatSequenceRunner.gd) | Ejecuta secuencias automatizadas `--test-suite=all` sobre `DesktopXRSimulator` para validación en escritorio/headless, incluyendo suites ofensivas (`followup_melee`, `followup_hammer`, `followup_super`, `followup_barrage`, `followup_barrage_relaunch`, `followup_all`), defensivas (`followup_def_melee`, `followup_def_hammer`, `followup_def_super`, `followup_def_barrage`, `followup_def_all`) e inversiones Defensa ➔ Ataque (`followup_rev_hammer`, `followup_rev_barrage_return`, `followup_rev_barrage_vanish`, `followup_rev_super`, `followup_reversals_all`). |

---

## 6. Roadmap Online (documento; sin netcode aún)

| Hito | Notas |
|---|---|
| **Contrato listo** | `CombatActionBus` emite acciones post-input (mismo en PC y Quest). No sincronizar tracking OpenXR crudo. |
| **Vertical 1** | LAN 1v1 P2P (ENet), builds Windows; dos ventanas desktop como banco de prueba antes de lentes. |
| **Autoridad** | Host/servidor ligero; cliente envía `action_id` + timing; sync estado combate (Ki/NP/hitboxes) ~20–30 Hz; VFX locales. |
| **Después** | Cross-play Quest ↔ PC. |

---

## 7. Tooling de Build APK Fuera del Chat (0 Tokens) y Hooks

| Componente | Ruta | Responsabilidad |
|---|---|---|
| **Compilador e Instalador APK Standalone** | [build_apk.ps1](file:///d:/Mis%20Documentos/dbzvr/build_apk.ps1), [build_apk.bat](file:///d:/Mis%20Documentos/dbzvr/build_apk.bat) | Compila `builds/dbzvr.apk` con lockfile en `finally`, detiene el daemon de Gradle, valida `adb devices` y solicita confirmación explícita `[S/N]` antes de instalar en Meta Quest 3 (soporta `-DryRun`). |
| **Hook de Antigravity (`PostToolUse`)** | [hooks.json](file:///d:/Mis%20Documentos/dbzvr/.agents/hooks.json), [trigger_apk_build.ps1](file:///d:/Mis%20Documentos/dbzvr/.agents/hooks/trigger_apk_build.ps1) | Escucha `run_command` y abre `build_apk.ps1` en una ventana independiente de Windows solo tras un `git commit` exitoso con el marcador `[apk]` y sin lockfile activo (retorna `{}` en `< 1s`). |
