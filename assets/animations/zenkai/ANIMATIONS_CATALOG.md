# Catálogo Maestro de Animaciones `.spa`, Audio, VFX y Hooks (Goku y Vegeta)

> **Fuente de verdad multi-squad (`3B` Animaciones · `4A` VFX · `4B` Audio · `1A/1B` Combate).**
> Todos los nombres `.spa` fueron verificados en los `*_battle_ioram.pak` originales de *Dragon Ball Zenkai Battle Royale* (`USRDIR`), todos los `action_id` de audio contra `assets/audio/audio_actions.json` y todos los VFX contra `scripts/ZenkaiVFXManager.gd` / `scripts/KiSmokeFX.gd`.

---

## Arquitectura de Librerías y Convenciones

### Librerías `AnimationLibrary` objetivo (sin modificar ningún `.glb`)
| Personaje | Recurso destino | Rig de compilación (`rest_q`) | Formas cubiertas |
|---|---|---|---|
| **Goku** | `res://assets/animations/zenkai/goku_zenkai_anims.res` | `21_goku1_body.glb` | Base, SSJ, SSJ3, SSB *(diff `<= 0.05°`)* |
| **Vegeta** | `res://assets/animations/zenkai/vegeta_zenkai_anims.res` | `23_vegeta2_body.glb` | Base, SSJ, Super Vegeta, SSB, Ultra Ego *(diff `<= 6.24°` vs Goku)* |

### Leyenda de columnas
- **Boca (`set_mouth_expression`):** `0` = `G` (cerrada/seria) · `1` = `H` (esfuerzo/media) · `2` = `I` (grito abierto).
- **VR 1P (`vr_1p_mask`):**
  - `IA/3P` = En jugador VR 1P se omite (manos/brazos guiados por OpenXR Hand Tracking + IK); corre full-body (62 huesos) en IA y 3ra persona.
  - `Lower` = En jugador VR 1P solo anima piernas/cadera (`RESERVE`, `WAIST`, `THIGH_*`, `CLANK_*`, pies); brazos siguen al Hand Tracking.
  - `Full` = Full-body en IA/3P y opcional en cinemáticas/KO.
- **Socket VFX (`vfx_socket`):** hueso del `Skeleton3D` Zenkai donde ancla el efecto (`EFFECT_L`, `EFFECT_R`, `WRIST_L+WRIST_R` punto medio, `WAIST`, `RESERVE`, `HEAD`, `Ground`).
- **Pipeline de extracción:** `decompress_stpz(raw)` desde `USRDIR` → `decode_quat64` orden `[w(3),z(2),y(1),x(0)]` con continuidad hemisférica → `build_zenkai_anim_library.gd` (`(rest_q * spa_q).normalized()` + traslación `RESERVE` proyectada al espacio padre).

---

## 1. Estados Base, Movimiento y Carga de Ki (10 clips)

| Clip ID | Loop | SPA Goku *(pak)* | SPA Vegeta *(pak)* | SFX (`audio_actions.json`) | Voz (`goku.*` / `vegeta.*`) | VFX (`ZenkaiVFXManager` / Shader) | Socket VFX | Boca | VR 1P | Trigger en código |
|---|:---:|---|---|---|---|---|---|:---:|---|---|
| `idle_ground` | Sí | `anim_00_goku_0_00_00_ground.mb` *(00_goku0)* | `anim_23_vegeta_2_00_00_ground.mb` *(23_vegeta2)* | — | — | Aura pasiva (si transformado) | `WAIST` | `0` | `Lower` | `update(..., false, false, false)` (en suelo) |
| `idle_fly` | Sí | `anim_00_goku_0_00_01_fly.mb` *(00_goku0)* | `anim_23_vegeta_2_00_01_fly.mb` *(23_vegeta2)* | `aura.*_loop` *(si forma)* | — | Aura pasiva + hover sutil | `WAIST` | `0` | `Lower` | `update(..., false, false, true)` (en aire) |
| `ki_charge_in` | No | `anim_00_goku_0_00_06_charge_in.mb` *(00_goku0)* | `anim_07_vegeta_1_00_06_charge_in.mb` *(23_vegeta2)* | `common.ki_charge_phase1` | `*.ki_charge_voice` | Encendido `zenkai_aura` + `KiSmokeFX` | `Ground` / `WAIST` | `1` | `Lower` | `set_ki_recharge_phase(1)` |
| `ki_charge_loop` | Sí | `anim_00_goku_0_00_07_charge_loop.mb` *(00_goku0)* | `anim_07_vegeta_1_00_07_charge_loop.mb` *(23_vegeta2)* | `common.ki_charge_phase2` | `*.ki_charge_voice` | `zenkai_aura` intensa + anillos suelo + rayos *(si SSJ2+)* | `Ground` / `WAIST` | `2` | `Lower` | `set_ki_recharge_phase(2)` |
| `ki_charge_out` | No | `anim_00_goku_0_00_08_charge_out.mb` *(00_goku0)* | `anim_07_vegeta_1_00_08_charge_out.mb` *(23_vegeta2)* | — | — | Fade-out de aura de carga | `WAIST` | `0` | `Lower` | `set_ki_recharge_phase(0)` |
| `dash_in` | No | `anim_00_goku_0_01_26_dash_in_ground_front.mb` *(00_goku0)* | `anim_07_vegeta_1_01_26_dash_in_ground_front.mb` *(23_vegeta2)* | `common.dash_fly` | `*.attack_effort` | `KiSmokeFX` impulso + anillo empuje | `Ground` | `1` | `Lower` | Inicio dash / acercamiento melee |
| `dash_fly_loop` | Sí | `anim_00_goku_0_01_42_dash_loop_fly_front.mb` *(00_goku0)* | `anim_07_vegeta_1_01_42_dash_loop_fly_front.mb` *(23_vegeta2)* | `common.dash_fly` | — | Estela de viento + aura aerodinámica *(gap VFX)* | `WAIST` | `1` | `Lower` | `is_flying_to_opponent` velocidad alta |
| `burst_dash_in` | No | `anim_00_goku_0_02_01_burst_dash_in.mb` *(00_goku0)* | `anim_07_vegeta_1_02_01_burst_dash_in.mb` *(23_vegeta2)* | `common.aura_burst` + `common.dash_fly` | `*.attack_effort` | `spawn_zenkai_impact_flash` + explosión aire + `KiSmokeFX` | `WAIST` | `2` | `Lower` | Melee Engage / Rush Dash / Follow-Up |
| `burst_dash_loop` | Sí | `anim_00_goku_0_02_02_burst_dash_loop.mb` *(00_goku0)* | `anim_07_vegeta_1_02_02_burst_dash_loop.mb` *(23_vegeta2)* | `common.dash_fly` | — | Aura turbo + estela de Ki | `WAIST` | `1` | `Lower` | Persecución en Follow-Up / Rush |
| `burst_dash_out` | No | `anim_00_goku_0_01_44_dash_brake_fly_front.mb` *(00_goku0)* | `anim_07_vegeta_1_02_03_burst_dash_out.mb` *(23_vegeta2)* | `common.dash_fly` *(baja)* | — | Anillo freno aéreo + `KiSmokeFX` | `Ground` / `WAIST` | `0` | `Lower` | Air-brake / llegada a cúpula melee |

---

## 2. Combate Melee, Guardias, Desvíos y Reacciones de Daño (15 clips)

| Clip ID | Loop | SPA Goku *(pak)* | SPA Vegeta *(pak)* | SFX (`audio_actions.json`) | Voz (`goku.*` / `vegeta.*`) | VFX (`ZenkaiVFXManager` / Shader) | Socket VFX | Boca | VR 1P | Trigger en código |
|---|:---:|---|---|---|---|---|---|:---:|---|---|
| `rush_1` | No | `anim_00_goku_0_04_28_rush_B1_hit.mb` *(00_goku0)* | `anim_23_vegeta_2_04_28_rush_B1_hit.mb` *(23_vegeta2)* | `common.melee_swing` → `common.melee_hit_light` | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `0.85`) | `EFFECT_L` / `WRIST_L` | `1` | `IA/3P` | `trigger_melee_strike(0)` |
| `rush_2` | No | `anim_00_goku_0_04_31_rush_B2_hit.mb` *(00_goku0)* | `anim_23_vegeta_2_04_31_rush_B2_hit.mb` *(23_vegeta2)* | `common.melee_swing` → `common.melee_hit_light` | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `0.90`) | `EFFECT_R` / `WRIST_R` | `1` | `IA/3P` | `trigger_melee_strike(1)` |
| `rush_3` | No | `anim_00_goku_0_04_34_rush_B3_hit.mb` *(00_goku0)* | `anim_23_vegeta_2_04_34_rush_B3_hit.mb` *(23_vegeta2)* | `common.melee_swing` → `common.melee_hit_light` | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `1.00`) | `TOE1_R` / `WRIST_L` | `1` | `IA/3P` | `trigger_melee_strike(2)` |
| `rush_4` | No | `anim_00_goku_0_04_37_rush_B4_hit.mb` *(00_goku0)* | `anim_23_vegeta_2_04_37_rush_B4_hit.mb` *(23_vegeta2)* | `common.melee_swing` → `common.melee_hit_light` | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `1.10`) | `EFFECT_R` / `TOE1_L` | `2` | `IA/3P` | `trigger_melee_strike(3)` |
| `rush_5` | No | `anim_00_goku_0_04_40_rush_B5_hit.mb` *(00_goku0)* | `anim_23_vegeta_2_04_40_rush_B5_hit.mb` *(23_vegeta2)* | `common.melee_hit_heavy` | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `1.45`) + onda choque | `WRIST_L+WRIST_R` | `2` | `IA/3P` | `trigger_melee_strike(4)` (remate combo) |
| `heavy_smash` | No | `anim_00_goku_0_04_55_heavy_A1_hit.mb` *(00_goku0)* | `anim_23_vegeta_2_04_55_heavy_A1_hit.mb` *(23_vegeta2)* | `common.melee_hit_heavy` | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `1.70`) + `KiSmokeFX` | `EFFECT_R` / `WRIST_L+WRIST_R` | `2` | `IA/3P` | `trigger_melee_strike(5)` (golpe cargado / V3 / martillo) |
| `guard_passive` | Sí | `anim_00_goku_0_50_00_guard_passive.mb` *(00_goku0)* | `anim_23_vegeta_2_50_00_guard_passive.mb` *(23_vegeta2)* | `common.block_guard` | — | Escudo/chispas sutiles al bloquear | `WRIST_L+WRIST_R` | `0` | `IA/3P` | `is_blocking == true` / `trigger_melee_block(0)` |
| `guard_active` | Sí | `anim_00_goku_0_51_00_guard_active.mb` *(00_goku0)* | `anim_07_vegeta_1_51_00_guard_active.mb` *(23_vegeta2)* | `common.block_perfect` | `*.attack_effort` | `spawn_zenkai_impact_flash` (color blanco-celeste) + anillo | `WRIST_L+WRIST_R` | `1` | `IA/3P` | `trigger_melee_block(1)` (Bloqueo Predictivo / Parry) |
| `guard_break` | No | `anim_00_goku_0_29_00_damage_guardbreak.mb` *(00_goku0)* | `anim_07_vegeta_1_29_00_damage_guardbreak.mb` *(23_vegeta2)* | `common.melee_hit_heavy` *(gap: `common.guard_break`)* | `*.hurt_heavy` | `spawn_zenkai_explosion` (tier `2`) + chispas rotura | `WAIST` | `2` | `Lower` | Ruptura de guardia (sin Ki / Heavy / Hammer) |
| `repel_left` | No | `anim_00_goku_0_55_01_repel_left.mb` *(00_goku0)* | `anim_07_vegeta_1_55_01_repel_left.mb` *(23_vegeta2)* | `common.block_perfect` *(gap: `common.repel_ki`)* | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `1.3`) + anillo desvío | `EFFECT_L` / `WRIST_L` | `1` | `IA/3P` | Desvío de Ki Blast / haz (mano izquierda) |
| `repel_right` | No | `anim_00_goku_0_55_02_repel_right.mb` *(00_goku0)* | `anim_07_vegeta_1_55_02_repel_right.mb` *(23_vegeta2)* | `common.block_perfect` *(gap: `common.repel_ki`)* | `*.attack_effort` | `spawn_zenkai_impact_flash` (scale `1.3`) + anillo desvío | `EFFECT_R` / `WRIST_R` | `1` | `IA/3P` | Desvío de Ki Blast / haz (mano derecha) |
| `damage_light` | No | `anim_00_goku_0_22_00_damage_small_front_up.mb` *(00_goku0)* | `anim_07_vegeta_1_22_00_damage_small_front_up.mb` *(23_vegeta2)* | `common.melee_hit_light` | `*.hurt_light` | `spawn_zenkai_impact_flash` (en punto de impacto) | `SPINE2` | `1` | `Lower` | `trigger_hit_flinch(intensity < 0.5)` |
| `damage_heavy` | No | `anim_00_goku_0_24_00_damage_heavy_front.mb` *(00_goku0)* | `anim_07_vegeta_1_24_00_damage_heavy_front.mb` *(23_vegeta2)* | `common.melee_hit_heavy` | `*.hurt_heavy` | `spawn_zenkai_impact_flash` (scale `1.6`) + `KiSmokeFX` | `SPINE2` | `2` | `Lower` | `trigger_hit_flinch(intensity >= 0.5)` |
| `blow_spiral` | Sí | `anim_00_goku_0_32_00_blow_kirimomi.mb` *(00_goku0)* | `anim_07_vegeta_1_32_00_blow_kirimomi.mb` *(23_vegeta2)* | `common.dash_fly` | `*.hurt_heavy` | Estela de humo (`KiSmokeFX`) + cráter al tocar suelo (`spawn_zenkai_crater_decal`) | `WAIST` / `Ground` | `2` | `Full` *(solo IA/3P)* | Lanzamiento balístico (`is_ballistic_launch`) |
| `recover_kipup` | No | `anim_00_goku_0_45_02_recover_blow_full_front.mb` *(00_goku0)* | `anim_07_vegeta_1_45_02_recover_blow_full_front.mb` *(23_vegeta2)* | `common.dodge_vanish` *(gap: `common.recover_kipup`)* | `*.attack_effort` | Anillo estabilización aérea | `WAIST` | `1` | `Lower` | `trigger_getup_recovery()` / air-recovery |

---

## 3. Ki Blasts y Súper Ataques Característicos (16 clips)

| Clip ID | Loop | SPA Goku *(pak)* | SPA Vegeta *(pak)* | SFX (`audio_actions.json`) | Voz (`goku.*` / `vegeta.*`) | VFX (`ZenkaiVFXManager` / `ProceduralKiProjectile`) | Socket VFX | Boca | VR 1P | Trigger en código |
|---|:---:|---|---|---|---|---|---|:---:|---|---|
| `ki_blast_left` | No | `anim_00_goku_0_10_01_kidan_A1_fire_front.mb` *(00_goku0)* | `anim_07_vegeta_1_10_01_kidan_A1_fire_front.mb` *(23_vegeta2)* | `common.ki_blast_fire` | `*.attack_effort` | `build_zenkai_orb_visual` (r=`0.16`, sin rayos) + flash boca | `EFFECT_L` / `WRIST_L` | `1` | `IA/3P` | `trigger_ki_blast_shot(0)` |
| `ki_blast_right` | No | `anim_00_goku_0_10_03_kidan_A2_fire_front.mb` *(00_goku0)* | `anim_07_vegeta_1_10_03_kidan_A2_fire_front.mb` *(23_vegeta2)* | `common.ki_blast_fire` | `*.attack_effort` | `build_zenkai_orb_visual` (r=`0.16`, sin rayos) + flash boca | `EFFECT_R` / `WRIST_R` | `1` | `IA/3P` | `trigger_ki_blast_shot(1)` |
| `super1_in` | No | `anim_00_goku_0_80_00_Hissatsu1_in_front_kame.mb` *(00_goku0)* | `anim_07_vegeta_1_80_00_Hissatsu1_in_front_gyaric.mb` *(07_vegeta1)* | `common.ki_blast_charge` | `goku.kamehameha_charge` / `vegeta.galick_gun_charge` | Inicio `build_zenkai_orb_visual` (Goku azul / Vegeta violeta) | `WRIST_L+WRIST_R` | `1` | `Lower` | `set_super_pose("Kamehameha"/"Galick Ho", 1)` inicio |
| `super1_charge` | Sí | `anim_00_goku_0_80_01_Hissatsu1_charge_front_kame.mb` *(00_goku0)* | `anim_07_vegeta_1_80_01_Hissatsu1_charge_front_gyaric.mb` *(07_vegeta1)* | `common.ki_charge_phase2` | `goku.kamehameha_charge` / `vegeta.galick_gun_charge` | Orbe creciente + rayos (`has_lightning=true`) + luz dinámica | `WRIST_L+WRIST_R` | `2` | `Lower` | `set_super_pose("Kamehameha"/"Galick Ho", 1)` bucle |
| `super1_fire` | No | `anim_00_goku_0_80_02_Hissatsu1_fire_front_kame.mb` *(00_goku0)* | `anim_07_vegeta_1_80_02_Hissatsu1_fire_front_gyaric.mb` *(07_vegeta1)* | `common.aura_burst` | `goku.kamehameha_fire` / `vegeta.galick_gun_fire` | Haz `ki_beam.gdshader` + anillos boca + `KiSmokeFX` suelo | `WRIST_L+WRIST_R` | `2` | `Lower` | `set_super_pose("Kamehameha"/"Galick Ho", 2)` disparo |
| `super1_loop` | Sí | `anim_00_goku_0_80_03_Hissatsu1_loop_front_kame.mb` *(00_goku0)* | `anim_07_vegeta_1_80_03_Hissatsu1_loop_front_gyaric.mb` *(07_vegeta1)* | `common.beam_clash` | — | Sostén haz + vibración + choque (`BeamClashController`) | `WRIST_L+WRIST_R` | `2` | `Lower` | Beam Clash / sostenimiento de rayo |
| `super1_out` | No | `anim_00_goku_0_80_04_Hissatsu1_out_front_kame.mb` *(00_goku0)* | `anim_07_vegeta_1_80_04_Hissatsu1_out_front_gyaric.mb` *(07_vegeta1)* | — | — | Disipación haz + `KiSmokeFX` | `WRIST_L+WRIST_R` | `0` | `Lower` | `set_super_pose("", 0)` |
| `super2_in` | No | `anim_00_goku_0_82_00_Hissatsu3_in_front_genkiM.mb` *(00_goku0)* | `anim_07_vegeta_1_82_00_Hissatsu3_in_front_BBA.mb` *(23_vegeta2)* | `common.ki_blast_charge` | `goku.genkidama_charge` / `vegeta.big_bang_charge` | Inicio orbe (Goku sobre cabeza / Vegeta palma derecha) | `HEAD` *(+1.1m)* / `EFFECT_R` | `1` | `Lower` | `set_super_pose("Genkidama"/"Big Bang Attack", 1)` inicio |
| `super2_charge` | Sí | `anim_00_goku_0_82_01_Hissatsu3_charge_front_genkiM.mb` *(00_goku0)* | `anim_07_vegeta_1_82_01_Hissatsu3_charge_front_BBA.mb` *(23_vegeta2)* | `common.ki_charge_phase2` | `goku.genkidama_charge` / `vegeta.big_bang_charge` | `build_zenkai_orb_visual` masivo (r=`0.95` Genki / `0.42` BBA) + rayos | `HEAD` *(+1.1m)* / `EFFECT_R` | `2` | `Lower` | `set_super_pose("Genkidama"/"Big Bang Attack", 1)` bucle |
| `super2_fire` | No | `anim_00_goku_0_82_02_Hissatsu3_fire_front_genkiM.mb` *(00_goku0)* | `anim_07_vegeta_1_82_02_Hissatsu3_fire_front_BBA.mb` *(23_vegeta2)* | `common.aura_burst` | `goku.genkidama_fire` / `vegeta.big_bang_fire` | Lanzamiento proyectil masivo + `spawn_zenkai_explosion` (tier `4–5` al impacto) | `WRIST_L+WRIST_R` / `EFFECT_R` | `2` | `Lower` | `set_super_pose("Genkidama"/"Big Bang Attack", 2)` disparo |
| `super2_out` | No | `anim_00_goku_0_82_04_Hissatsu3_out_front_genkiM.mb` *(00_goku0)* | `anim_07_vegeta_1_82_04_Hissatsu3_out_front_BBA.mb` *(23_vegeta2)* | — | — | Fade-out residuos Ki | `WAIST` | `0` | `Lower` | `set_super_pose("", 0)` |
| `super3_in` | No | `anim_42_goku_3_80_01_honba_F_in.mb` *(42_goku_3)* | `anim_23_vegeta_2_81_00_Hissatsu2_in_front_FF.mb` *(23_vegeta2)* | `dramatic.transform_buildup` | `goku.kamehameha_charge` / `vegeta.final_flash_charge` | Doble orbe en manos + rayos dorados/celestes | `EFFECT_L` + `EFFECT_R` | `1` | `Lower` | `set_super_pose("Super Kamehameha"/"Final Flash", 1)` inicio |
| `super3_charge` | Sí | `anim_42_goku_3_80_02_honba_F_charge1.mb` *(42_goku_3)* | `anim_23_vegeta_2_81_01_Hissatsu2_charge_front_FF.mb` *(23_vegeta2)* | `common.ki_charge_phase2` | `goku.kamehameha_charge` / `vegeta.final_flash_charge` | `build_zenkai_orb_visual` de alto poder + aura eléctrica + temblor suelo | `WRIST_L+WRIST_R` | `2` | `Lower` | `set_super_pose("Super Kamehameha"/"Final Flash", 1)` bucle |
| `super3_fire` | No | `anim_42_goku_3_80_04_honba_F_fire.mb` *(42_goku_3)* | `anim_23_vegeta_2_81_02_Hissatsu2_fire_front_FF.mb` *(23_vegeta2)* | `common.ko_finisher` | `goku.kamehameha_fire` / `vegeta.final_flash_fire` | Haz grueso (`r=0.45+`) + `spawn_zenkai_crater_decal` + `KiSmokeFX` | `WRIST_L+WRIST_R` | `2` | `Lower` | `set_super_pose("Super Kamehameha"/"Final Flash", 2)` disparo |
| `super3_loop` | Sí | `anim_42_goku_3_80_05_honba_F_fire_loop.mb` *(42_goku_3)* | `anim_23_vegeta_2_81_03_Hissatsu2_loop_front_FF.mb` *(23_vegeta2)* | `common.beam_clash` | — | Sostén haz máximo / Beam Clash Finisher | `WRIST_L+WRIST_R` | `2` | `Lower` | Beam Clash / Finisher |
| `super3_out` | No | `anim_42_goku_3_80_07_honba_F_out.mb` *(42_goku_3)* | `anim_23_vegeta_2_81_04_Hissatsu2_out_front_FF.mb` *(23_vegeta2)* | — | — | Disipación + humo | `WRIST_L+WRIST_R` | `0` | `Lower` | `set_super_pose("", 0)` |

---

## 4. Transformaciones, Zenkai / Estallido y Teletransporte (7 clips)

| Clip ID | Loop | SPA Goku *(pak)* | SPA Vegeta *(pak)* | SFX (`audio_actions.json`) | Voz (`goku.*` / `vegeta.*`) | VFX (`ZenkaiVFXManager` / Shader) | Socket VFX | Boca | VR 1P | Trigger en código |
|---|:---:|---|---|---|---|---|---|:---:|---|---|
| `transform_in` | No | `anim_00_goku_0_00_09_burst_in.mb` *(00_goku0)* | `anim_47_vegeta_8_82_01_change_in.mb` *(47_vegeta_8)* | `dramatic.transform_buildup` | `*.transform_ssj` | Aura concentrada + anillos de poder + `KiSmokeFX` | `Ground` / `WAIST` | `1` | `Lower` | `trigger_transformation_roar()` inicio |
| `transform_loop` | Sí | `anim_00_goku_0_00_10_burst_loop.mb` *(00_goku0)* | `anim_47_vegeta_8_82_02_change_loop.mb` *(47_vegeta_8)* | `aura.ssj_loop` / `aura.ssj2_ssj3_electric_loop` / `aura.divine_ssb_loop` | `*.transform_ssj` | Columna de aura + rayos bioeléctricos + luz intensa | `WAIST` | `2` | `Lower` | Carga previa al cambio de forma |
| `transform_out` | No | `anim_00_goku_0_00_11_burst_out.mb` *(00_goku0)* | `anim_47_vegeta_8_82_03_change_out.mb` *(47_vegeta_8)* | `common.aura_burst` | `*.transform_ssj` | `spawn_zenkai_explosion` (tier `3`) + swap de malla/color aura | `WAIST` / `Ground` | `2` | `Lower` | Culminación transformación (`_apply_transformation`) |
| `zenkai_burst_in` | No | `anim_44_goku_5Z_83_01_zenkai_in.mb` *(44_goku_5)* | `anim_47_vegeta_8Z_83_01_zenkai_in.mb` *(47_vegeta_8)* | `common.zenkai_activate` / `dramatic.determination_charge` | `*.dramatic_finish` / `vegeta.final_flash_charge` *(gap: `vegeta.final_explosion`)* | Domo energético creciente + rayos + luz dorada/divina | `WAIST` | `2` | `Lower` | Activación Estado Zenkai / Final Explosion carga |
| `zenkai_burst_out` | No | `anim_44_goku_5Z_83_03_zenkai_out.mb` *(44_goku_5)* | `anim_47_vegeta_8Z_83_03_zenkai_out.mb` *(47_vegeta_8)* | `dramatic.determination_burst` / `common.ko_finisher` | `*.dramatic_finish` / `vegeta.final_flash_fire` | `spawn_zenkai_explosion` (tier `5`, domo omnidireccional) + `spawn_zenkai_crater_decal` | `WAIST` / `Ground` | `2` | `Lower` | Estallido Zenkai / Final Explosion detonación |
| `kaioken_in` | No | `anim_00_00_in_kaiou.mb` *(00_goku0)* | `anim_46_vegeta_6_82_01_saiya_in.mb` *(46_vegeta_6)* | `common.furia_activate` | `goku.kaioken` / `vegeta.intro_taunt` | Explosión aura roja (Goku) / dorada-violeta (Vegeta) + `spawn_zenkai_impact_flash` | `WAIST` | `2` | `Lower` | Activación Kaioken / Furia Comeback |
| `teleport_vanish` | No | `anim_00_goku_0_90_00_Hissatsu11_in_tele.mb` *(00_goku0)* | `anim_47_vegeta_8_90_00_modori_in.mb` *(47_vegeta_8)* | `common.dodge_vanish` | — | Flash + afterimage rápido *(gap VFX)* | `WAIST` | `0` | `IA/3P` | Shunkan Ido / Z-Vanish |

---

## Brechas Detectadas (para Squads `4A` VFX y `4B` Audio)

### Audio (`Squad 4B` — `assets/audio/audio_actions.json`)
Ya existen 62 acciones que cubren ~92% de la tabla. Acciones opcionales recomendadas para pulido fino:
1. `common.guard_break` — rotura de cristal/escudo de Ki (hoy cae a `common.melee_hit_heavy`).
2. `common.repel_ki` — golpe seco metálico de desvío de ráfaga (hoy cae a `common.block_perfect`).
3. `common.recover_kipup` — swoosh corto de estabilización aérea (hoy cae a `common.dodge_vanish`).
4. `vegeta.final_explosion` — grito dedicado para Final Explosion si se extrae de los `.nub` (hoy reusa `vegeta.final_flash_*`).

### VFX (`Squad 4A` — `ZenkaiVFXManager.gd`)
1. **Estela de Dash / Burst Dash:** cono de aire/aura en `WAIST` durante `dash_fly_loop` y `burst_dash_loop`.
2. **Flash/Afterimage de Teletransporte:** destello corto en `WAIST` al disparar `teleport_vanish`.
3. **Anclaje por Socket:** exponer un helper en `CharacterInstance` (`get_vfx_socket_global_position(socket_name)`) que resuelva `EFFECT_L`, `EFFECT_R`, `WRIST_L+WRIST_R`, `WAIST`, `HEAD` y `Ground` directo desde el `Skeleton3D` para que los VFX sigan las manos exactas de las animaciones `.spa`.
