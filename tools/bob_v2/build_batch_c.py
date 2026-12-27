"""Build & verify Batch C (7 Marvel Heroes & Villains) using Bob 1.3.1 (tools/bob_v2/archetypes.py):
1. blink_runner   (small_fast) - Quicksilver
2. solar_archer   (normal)     - Hawkeye
3. frost_sentinel (normal)     - Iceman
4. pyro_nova      (floating)   - Human Torch
5. psion_blade    (small_fast) - Psylocke
6. star_knight    (floating)   - Nova
7. titan_colossus (huge)       - Sentinel (scale=1.04)
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path
from typing import Dict, List

sys.path.insert(0, str(Path(__file__).resolve().parent))

from archetypes import (
    MODELS_DIR,
    PIPES_DIR,
    REQUIRED_CLIPS,
    HeroConfig,
    build_hero,
    mat_expr,
    render_silhouette_sheet,
)

OUT_DIR = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/47b0e7df-c494-4b28-aa71-07d2de18ef3b"
)
COMBINED_SHEET_OUT = OUT_DIR / "step3_batch_c_sheet.png"
SILHOUETTE_TMP = PIPES_DIR / "_batch_c_silhouettes.png"
COLOR_TMP = PIPES_DIR / "_batch_c_color.png"


# ---------------------------------------------------------------------------
# 1. blink_runner (small_fast, Quicksilver)
# ---------------------------------------------------------------------------
def make_blink_runner() -> HeroConfig:
    cobalt = (0.12, 0.44, 0.94)
    silver = (0.86, 0.91, 0.98)
    cyan = (0.20, 0.94, 1.00)
    skin = (0.88, 0.70, 0.58)
    hair_white = (0.94, 0.97, 1.00)
    bolt_glow = (0.94, 0.98, 1.00)

    hair_mat = mat_expr("br_hair", hair_white, metallic=0.06, roughness=0.58)
    silver_mat = mat_expr("br_silver", silver, metallic=0.14, roughness=0.52)
    cobalt_mat = mat_expr("br_cobalt", cobalt, metallic=0.08, roughness=0.60)
    bolt_emit = mat_expr("br_bolt", bolt_glow, emissive=True)
    cyan_emit = mat_expr("br_cyan_aura", cyan, emissive=True)

    extra = f"""
# Bold swept-back supersonic white-silver hair mane (unmistakable windblown speedster head!)
_br_hair_cap = icosphere(0.224, 3) | scale(1.03, 1.06, 0.80) | move(0, 0.01, 1.54)
_br_crest_c = tube([(0, -0.15, 1.62), (0, 0.06, 1.73), (0, 0.28, 1.76), (0, 0.48, 1.68)], [0.092, 0.102, 0.072, 0.016], segs=12)
_br_crest_u = tube([(0, -0.05, 1.67), (0, 0.16, 1.82), (0, 0.38, 1.82)], [0.068, 0.056, 0.014], segs=10)
_br_wing_l = tube([(0.15, -0.06, 1.52), (0.25, 0.14, 1.61), (0.31, 0.38, 1.60)], [0.068, 0.056, 0.015], segs=10)
_br_lower_l = tube([(0.16, -0.02, 1.43), (0.23, 0.16, 1.47), (0.26, 0.34, 1.43)], [0.052, 0.044, 0.013], segs=10)
_br_hair = join(
  _br_hair_cap,
  _br_crest_c,
  _br_crest_u,
  _br_wing_l, _br_wing_l | mirror(x),
  _br_lower_l, _br_lower_l | mirror(x)
) | remesh(0.024)
br_hair = _br_hair | bind(p, "head") | smooth(45) | {hair_mat}

# Sleek silver speedster collar & aerodynamic back fin on chest
_br_collar = torus(0.145, 0.030, segs=20) | scale(1.1, 1.0, 0.80) | move(0, -0.02, 1.15)
_br_back_fin = box(0.048, 0.22, 0.32, at=(0, 0.19, 1.02), rot=(-30, 0, 0)) | bevel(all, 0.014)
br_trim = join(_br_collar, _br_back_fin) | bind(p, "chest") | smooth(40) | {silver_mat}

# Iconic glowing silver diagonal lightning chest bolt tucked cleanly across cobalt torso
_br_bolt_2d = extrude2d([
  ( 0.14,  0.185),
  ( 0.04,  0.185),
  (-0.07,  0.025),
  ( 0.01,  0.025),
  (-0.13, -0.185),
  (-0.03, -0.185),
  ( 0.09, -0.015),
  ( 0.01, -0.015)
], -0.022, 0.022)
br_chest_bolt = _br_bolt_2d | rot(90, 0, 0) | move(0, -0.148, 0.95) | bind(p, "chest") | {bolt_emit}

# Sleek forearm aerodynamic speed-fins (explicit L/R to prevent mirror bleed!)
br_arm_fin_l = (
  tube([(0.44, -0.08, 0.80), (0.50, 0.02, 0.84), (0.54, 0.14, 0.88)], [0.036, 0.028, 0.008], segs=8)
  | bind(p, "forearm_l") | {cyan_emit}
)
br_arm_fin_r = (
  tube([(-0.44, -0.08, 0.80), (-0.50, 0.02, 0.84), (-0.54, 0.14, 0.88)], [0.036, 0.028, 0.008], segs=8)
  | bind(p, "forearm_r") | {cyan_emit}
)

# Cyan speed-aura boots: bold swept heel energy wings + glowing ankle speed rings!
_br_boot_wing_l = join(
  tube([(0.16, 0.05, 0.16), (0.22, 0.22, 0.24), (0.26, 0.42, 0.32)], [0.038, 0.030, 0.008], segs=8),
  tube([(0.16, 0.05, 0.10), (0.21, 0.20, 0.15), (0.24, 0.36, 0.20)], [0.030, 0.024, 0.008], segs=8),
  torus(0.122, 0.024, segs=20) | move(0.12, -0.01, 0.17),
  torus(0.135, 0.022, segs=20) | rot(12, 0, 0) | move(0.12, -0.05, 0.06)
)
br_boot_aura_l = _br_boot_wing_l | bind(p, "foot_l") | {cyan_emit}
_br_boot_wing_r = join(
  tube([(-0.16, 0.05, 0.16), (-0.22, 0.22, 0.24), (-0.26, 0.42, 0.32)], [0.038, 0.030, 0.008], segs=8),
  tube([(-0.16, 0.05, 0.10), (-0.21, 0.20, 0.15), (-0.24, 0.36, 0.20)], [0.030, 0.024, 0.008], segs=8),
  torus(0.122, 0.024, segs=20) | move(-0.12, -0.01, 0.17),
  torus(0.135, 0.022, segs=20) | rot(12, 0, 0) | move(-0.12, -0.05, 0.06)
)
br_boot_aura_r = _br_boot_wing_r | bind(p, "foot_r") | {cyan_emit}

# Cobalt speed-stripe shoulder fins over cyan shoulder accent
br_speed_shoulder = join(
  box(0.06, 0.16, 0.12, at=(0.24, 0.04, 1.15), rot=(-22, -16, 0)) | bevel(all, 0.014) | mirror(x)
) | bind(p, "chest") | smooth(35) | {cobalt_mat}
"""
    return HeroConfig(
        hero_id="blink_runner",
        archetype="small_fast",
        main_color=cobalt,
        secondary_color=silver,
        accent_color=cyan,
        skin_color=skin,
        hair_color=hair_white,
        eye_color=(0.94, 0.98, 1.00),
        eye_emissive=False,
        metallic=0.10,
        roughness=0.58,
        shoulder_pad_scale=1.08,
        gauntlet_scale=1.06,
        boot_scale=1.14,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 2. solar_archer (normal, Hawkeye)
# ---------------------------------------------------------------------------
def make_solar_archer() -> HeroConfig:
    purple = (0.48, 0.18, 0.76)
    slate_navy = (0.22, 0.26, 0.42)
    solar_gold = (0.98, 0.78, 0.22)
    skin = (0.86, 0.68, 0.56)
    hair_brown = (0.52, 0.36, 0.22)
    visor_glow = (0.96, 0.90, 1.00)
    bow_glow = (1.00, 0.78, 0.18)
    arrow_glow = (1.00, 0.95, 0.56)

    purple_mat = mat_expr("sa_purple", purple, metallic=0.06, roughness=0.66)
    navy_mat = mat_expr("sa_navy", slate_navy, metallic=0.10, roughness=0.60)
    gold_mat = mat_expr("sa_gold", solar_gold, metallic=0.14, roughness=0.54)
    hair_mat = mat_expr("sa_hair", hair_brown, metallic=0.04, roughness=0.76)
    visor_emit = mat_expr("sa_visor_glow", visor_glow, emissive=True)
    bow_emit = mat_expr("sa_bow_glow", bow_glow, emissive=True)
    arrow_emit = mat_expr("sa_arrow_glow", arrow_glow, emissive=True)
    fletch_mat = mat_expr("sa_fletch", (0.92, 0.28, 0.88), metallic=0.05, roughness=0.60)

    extra = f"""
# Iconic pointed Hawkeye purple mask with flaring wing-horns + brow crest + crisp glowing eye slits!
_sa_mask_band = box(0.47, 0.32, 0.18, at=(0, -0.06, 1.74)) | bevel(all, 0.045, segs=2)
_sa_mask_nose = box(0.078, 0.09, 0.15, at=(0, -0.215, 1.67)) | bevel(all, 0.020)
_sa_mask_wing_l = extrude2d([
  (0.15, 0.00), (0.27, 0.02), (0.44, 0.28), (0.25, 0.17), (0.14, 0.12)
], -0.038, 0.038) | rot(82, 0, -14) | move(0.02, -0.09, 1.77)
_sa_mask_horn_c = cone(0.062, 0.012, 0.19, segs=8, at=(0, -0.17, 1.94), rot=(12, 0, 0))
_sa_mask = join(
  _sa_mask_band,
  _sa_mask_nose,
  _sa_mask_horn_c,
  _sa_mask_wing_l, _sa_mask_wing_l | mirror(x)
) | remesh(0.022)
sa_mask = _sa_mask | bind(p, "head") | smooth(35) | {purple_mat}

# Glowing masked marksman eye-lenses set cleanly proud on front of purple mask!
_sa_eye_l = box(0.095, 0.055, 0.045, at=(0.090, -0.228, 1.735), rot=(0, 0, -12)) | bevel(all, 0.010)
sa_mask_eyes = join(_sa_eye_l, _sa_eye_l | mirror(x)) | bind(p, "head") | {visor_emit}

# Swept sandy hair poking cleanly out the open top of the cowl
_sa_hair = join(
  icosphere(0.215, 2) | scale(1.02, 1.04, 0.62) | move(0, 0.03, 1.89),
  box(0.20, 0.22, 0.11, at=(0, -0.04, 1.96), rot=(14, 0, 0)) | bevel(all, 0.035)
) | remesh(0.024)
sa_hair = _sa_hair | bind(p, "head") | smooth(45) | {hair_mat}

# Clean tactical diagonal quiver strap + bold golden Hawkeye chest V-chevron
_sa_strap = tube([(-0.26, 0.16, 1.32), (-0.10, -0.195, 1.18), (0.16, -0.17, 0.80), (0.21, 0.13, 0.72)], 0.032, segs=10)
_sa_chev = extrude2d([
  ( 0.18,  0.07), ( 0.14,  0.07), ( 0.00, -0.06), (-0.14,  0.07),
  (-0.18,  0.07), ( 0.00, -0.12)
], -0.020, 0.020) | rot(90, 0, 0) | move(0, -0.205, 1.16)
sa_chest_harness = join(_sa_strap, _sa_chev) | bind(p, "chest") | smooth(35) | {gold_mat}

# Large angled tactical shoulder quiver on back with 5 tall fanned arrow shafts & vivid fletchings!
_sa_quiver_body = cyl(0.11, 0.72, segs=16, at=(-0.22, 0.24, 1.24), rot=(-10, 28, 0))
_sa_quiver_rim = torus(0.118, 0.026, segs=16) | rot(-10, 28, 0) | move(-0.37, 0.21, 1.56)
sa_quiver = _sa_quiver_body | bind(p, "chest") | smooth(35) | {navy_mat}
sa_quiver_rim = _sa_quiver_rim | bind(p, "chest") | smooth(35) | {gold_mat}

_sa_arrow_shafts = join(
  cyl(0.017, 0.38, segs=8, at=(-0.44, 0.20, 1.72), rot=(-12, 36, 0)),
  cyl(0.017, 0.40, segs=8, at=(-0.38, 0.24, 1.76), rot=(-8, 26, 0)),
  cyl(0.017, 0.38, segs=8, at=(-0.32, 0.26, 1.78), rot=(-4, 16, 0)),
  cyl(0.017, 0.36, segs=8, at=(-0.49, 0.16, 1.65), rot=(-16, 46, 0)),
  cyl(0.017, 0.34, segs=8, at=(-0.53, 0.14, 1.58), rot=(-18, 54, 0))
)
sa_quiver_arrows = _sa_arrow_shafts | bind(p, "chest") | {gold_mat}

_sa_fletches = join(
  box(0.095, 0.032, 0.15, at=(-0.51, 0.18, 1.87), rot=(-12, 36, 0)) | bevel(all, 0.008),
  box(0.095, 0.032, 0.15, at=(-0.43, 0.24, 1.92), rot=(-8, 26, 0)) | bevel(all, 0.008),
  box(0.095, 0.032, 0.15, at=(-0.35, 0.27, 1.94), rot=(-4, 16, 0)) | bevel(all, 0.008),
  box(0.095, 0.032, 0.15, at=(-0.57, 0.14, 1.79), rot=(-16, 46, 0)) | bevel(all, 0.008),
  box(0.095, 0.032, 0.15, at=(-0.62, 0.12, 1.70), rot=(-18, 54, 0)) | bevel(all, 0.008)
)
sa_quiver_fletch = _sa_fletches | bind(p, "chest") | {fletch_mat}

# HUGE smooth glowing recurve energy bow held boldly forward in LEFT hand (hand_l)!
# Rotated outward (+28 deg Z) & pitched (-28 deg X) so in idle pose the bow stands tall & arrow aims forward-outward with ZERO torso clip!
_bow_riser = join(
  box(0.088, 0.12, 0.34, at=(0, -0.04, 0)) | bevel(all, 0.022),
  box(0.115, 0.16, 0.085, at=(0, -0.07, 0.15)) | bevel(all, 0.018),
  box(0.115, 0.16, 0.085, at=(0, -0.07, -0.15)) | bevel(all, 0.018)
)
_bow_limbs = join(
  tube([
    (0, -0.06,  0.15),
    (0, -0.16,  0.28),
    (0, -0.25,  0.44),
    (0, -0.26,  0.60),
    (0, -0.18,  0.74),
    (0, -0.10,  0.84),
    (0, -0.17,  0.94)
  ], [0.052, 0.049, 0.046, 0.042, 0.037, 0.032, 0.024], segs=12),
  tube([
    (0, -0.06, -0.15),
    (0, -0.15, -0.26),
    (0, -0.23, -0.40),
    (0, -0.24, -0.52),
    (0, -0.16, -0.62),
    (0, -0.09, -0.70),
    (0, -0.15, -0.78)
  ], [0.052, 0.049, 0.046, 0.042, 0.037, 0.032, 0.024], segs=12)
)
_bow_string = tube([
  (0, -0.16,  0.92),
  (0,  0.08,  0.04),
  (0, -0.14, -0.76)
], 0.020, segs=8)
_bow_arrow = join(
  cyl(0.022, 0.78, segs=10, at=(0, -0.30, 0.04), rot=(90, 0, 0)),
  cone(0.068, 0.008, 0.22, segs=6, at=(0, -0.74, 0.04), rot=(-90, 0, 0))
)
sa_bow_riser = _bow_riser | rot(-28, 0, -18) | move(0.76, -0.18, 0.88) | bind(p, "hand_l") | smooth(35) | {navy_mat}
sa_bow_energy = _bow_limbs | rot(-28, 0, -18) | move(0.76, -0.18, 0.88) | bind(p, "hand_l") | smooth(40) | {bow_emit}
sa_bow_arrow = join(_bow_string, _bow_arrow) | rot(-28, 0, -18) | move(0.76, -0.18, 0.88) | bind(p, "hand_l") | {arrow_emit}

# Tactical forearm archer guard on right arm
sa_bracer_r = box(0.14, 0.16, 0.14, at=(-0.60, -0.09, 0.82), rot=(0, 26, 0)) | bevel(all, 0.028) | bind(p, "forearm_r") | smooth(35) | {purple_mat}
"""
    return HeroConfig(
        hero_id="solar_archer",
        archetype="normal",
        main_color=purple,
        secondary_color=slate_navy,
        accent_color=solar_gold,
        skin_color=skin,
        hair_color=hair_brown,
        eye_color=visor_glow,
        eye_emissive=True,
        metallic=0.08,
        roughness=0.62,
        shoulder_pad_scale=0.92,
        gauntlet_scale=1.06,
        boot_scale=1.02,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 3. frost_sentinel (normal, Iceman)
# ---------------------------------------------------------------------------
def make_frost_sentinel() -> HeroConfig:
    glacier_cyan = (0.38, 0.82, 0.98)
    snow_white = (0.88, 0.96, 1.00)
    arctic_blue = (0.18, 0.48, 0.88)
    ice_skin = (0.60, 0.90, 1.00)
    eye_ice = (0.90, 0.99, 1.00)

    ice_mat = mat_expr("fs_ice", snow_white, metallic=0.14, roughness=0.52)
    cyan_mat = mat_expr("fs_cyan", glacier_cyan, metallic=0.12, roughness=0.52)
    deep_ice_mat = mat_expr("fs_deep", arctic_blue, metallic=0.14, roughness=0.54)
    ice_emit = mat_expr("fs_glow", (0.62, 0.96, 1.00), emissive=True)

    # 6-point faceted crystal frost-star for chest emblem
    frost_star = (
        "( 0.00,  0.17), ( 0.045,  0.075), ( 0.145,  0.085), ( 0.075,  0.00),"
        "( 0.145, -0.085), ( 0.045, -0.075), ( 0.00, -0.17), (-0.045, -0.075),"
        "(-0.145, -0.085), (-0.075,  0.00), (-0.145,  0.085), (-0.045,  0.075)"
    )

    extra = f"""
# Jagged spiky crown of faceted ice shards growing organically out of cranium!
_fs_crown_base = icosphere(0.235, 2) | scale(1.02, 1.02, 0.56) | move(0, 0.02, 1.84)
_fs_crown = join(
  _fs_crown_base,
  cone(0.092, 0.010, 0.36, segs=5, at=( 0.00,  0.00, 2.02), rot=(-10, 0, 0)),
  cone(0.080, 0.010, 0.34, segs=5, at=( 0.13,  0.02, 1.98), rot=(-12, -22, 0)),
  cone(0.080, 0.010, 0.34, segs=5, at=(-0.13,  0.02, 1.98), rot=(-12,  22, 0)),
  cone(0.074, 0.010, 0.28, segs=5, at=( 0.20,  0.04, 1.88), rot=(-14, -42, 0)),
  cone(0.074, 0.010, 0.28, segs=5, at=(-0.20,  0.04, 1.88), rot=(-14,  42, 0)),
  cone(0.076, 0.010, 0.32, segs=5, at=( 0.07,  0.12, 1.96), rot=(-28, -14, 0)),
  cone(0.076, 0.010, 0.32, segs=5, at=(-0.07,  0.12, 1.96), rot=(-28,  14, 0)),
  cone(0.064, 0.010, 0.22, segs=5, at=( 0.00, -0.05, 1.96), rot=( 14, 0, 0))
)
fs_ice_crown = _fs_crown | bind(p, "head") | flat() | {ice_mat}

# Spiky crystalline ice clusters on BOTH shoulders (explicit L/R to avoid mirror bleed!)
_fs_sh_l = join(
  cone(0.095, 0.010, 0.38, segs=5, at=(0.39, 0.00, 1.44), rot=(-8, -32, 0)),
  cone(0.080, 0.010, 0.30, segs=5, at=(0.45, 0.04, 1.36), rot=(-14, -54, 0)),
  cone(0.072, 0.010, 0.28, segs=5, at=(0.30, 0.08, 1.46), rot=(-22, -16, 0))
)
_fs_sh_r = join(
  cone(0.095, 0.010, 0.38, segs=5, at=(-0.39, 0.00, 1.44), rot=(-8,  32, 0)),
  cone(0.080, 0.010, 0.30, segs=5, at=(-0.45, 0.04, 1.36), rot=(-14,  54, 0)),
  cone(0.072, 0.010, 0.28, segs=5, at=(-0.30, 0.08, 1.46), rot=(-22,  16, 0))
)
fs_shoulder_l = _fs_sh_l | bind(p, "arm_l") | flat() | {ice_mat}
fs_shoulder_r = _fs_sh_r | bind(p, "arm_r") | flat() | {ice_mat}

# Crisp 6-point arctic crystal chest crest + dorsal frost shards
_fs_chest_back = extrude2d([{frost_star}], -0.028, 0.028) | scale(1.15, 1.15, 1.0) | rot(90, 0, 0) | move(0, -0.192, 1.16)
_fs_back_shards = cone(0.064, 0.010, 0.24, segs=5, at=(0.14, 0.18, 1.24), rot=(-40, -18, 0)) | mirror(x)
fs_chest_armor = join(_fs_chest_back, _fs_back_shards) | bind(p, "chest") | flat() | {deep_ice_mat}
fs_chest_core = extrude2d([{frost_star}], -0.036, 0.036) | scale(0.74, 0.74, 1.0) | rot(90, 0, 0) | move(0, -0.200, 1.16) | bind(p, "chest") | flat() | {ice_emit}

# Chunky jagged ice knuckle-spikes on RIGHT gauntlet (massive frost punch!)
_fs_fist_r = join(
  cone(0.075, 0.010, 0.24, segs=5, at=(-0.74, -0.18, 0.72), rot=(65, 22, 0)),
  cone(0.068, 0.010, 0.22, segs=5, at=(-0.64, -0.20, 0.68), rot=(72, 8, 0)),
  cone(0.072, 0.010, 0.26, segs=5, at=(-0.66, 0.04, 0.86), rot=(-28, 34, 0))
)
fs_gauntlet_spikes_r = _fs_fist_r | bind(p, "hand_r") | flat() | {ice_mat}

# BOLD GLACIER CRYSTAL SHIELD on left arm (forearm_l) - huge jagged faceted crystal kite-shield!
_fs_shield_body = extrude2d([
  ( 0.00,  0.46),
  ( 0.30,  0.22),
  ( 0.32, -0.10),
  ( 0.18, -0.36),
  ( 0.00, -0.48),
  (-0.18, -0.36),
  (-0.32, -0.10),
  (-0.30,  0.22)
], -0.055, 0.055)
_fs_shield_rim = join(
  cone(0.088, 0.010, 0.34, segs=5, at=( 0.00,  0.56, 0.00), rot=(-90, 0, 0)),
  cone(0.074, 0.010, 0.28, segs=5, at=( 0.34,  0.24, 0.00), rot=(-90, 0, -52)),
  cone(0.074, 0.010, 0.28, segs=5, at=(-0.34,  0.24, 0.00), rot=(-90, 0,  52)),
  cone(0.072, 0.010, 0.26, segs=5, at=( 0.28, -0.22, 0.00), rot=(-90, 0, -125)),
  cone(0.072, 0.010, 0.26, segs=5, at=(-0.28, -0.22, 0.00), rot=(-90, 0,  125)),
  cone(0.082, 0.010, 0.28, segs=5, at=( 0.00, -0.54, 0.00), rot=( 90, 0, 0))
)
_fs_shield_core = extrude2d([
  ( 0.00,  0.28),
  ( 0.17,  0.04),
  ( 0.00, -0.28),
  (-0.17,  0.04)
], -0.075, 0.075)
fs_shield_main = _fs_shield_body | rot(78, 0, -28) | move(0.76, -0.18, 0.88) | bind(p, "forearm_l") | flat() | {cyan_mat}
fs_shield_spikes = _fs_shield_rim | rot(78, 0, -28) | move(0.76, -0.18, 0.88) | bind(p, "forearm_l") | flat() | {ice_mat}
fs_shield_glow = _fs_shield_core | rot(78, 0, -28) | move(0.76, -0.18, 0.88) | bind(p, "forearm_l") | flat() | {ice_emit}
"""
    return HeroConfig(
        hero_id="frost_sentinel",
        archetype="normal",
        main_color=glacier_cyan,
        secondary_color=snow_white,
        accent_color=arctic_blue,
        skin_color=ice_skin,
        eye_color=eye_ice,
        eye_emissive=True,
        metallic=0.12,
        roughness=0.52,
        shoulder_pad_scale=1.18,
        gauntlet_scale=1.22,
        boot_scale=1.12,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 4. pyro_nova (floating, Human Torch)
# ---------------------------------------------------------------------------
def make_pyro_nova() -> HeroConfig:
    tangerine = (1.00, 0.52, 0.12)      # Bright incandescent tangerine-orange!
    bright_gold = (1.00, 0.82, 0.20)    # Radiant solar gold
    ember_red = (0.96, 0.30, 0.08)      # Vibrant fiery crimson-orange
    flame_skin = (1.00, 0.62, 0.16)     # Bright flame-orange head
    yellow_eye = (1.00, 0.99, 0.56)

    gold_emit = mat_expr("pn_gold_fire", (1.00, 0.86, 0.18), emissive=True)
    orange_emit = mat_expr("pn_orange_fire", (1.00, 0.50, 0.08), emissive=True)
    white_core_emit = mat_expr("pn_core_fire", (1.00, 0.97, 0.62), emissive=True)
    ember_mat = mat_expr("pn_ember", ember_red, metallic=0.04, roughness=0.56)

    extra = f"""
# Tall roaring spiky sculpted fire-crown hair seamlessly merging onto head!
_pn_crown_cap = icosphere(0.240, 2) | scale(1.03, 1.03, 0.62) | move(0, 0.02, 1.96)
_pn_flame_crown = join(
  _pn_crown_cap,
  tube([( 0.00, -0.04, 1.96), ( 0.00,  0.02, 2.22), ( 0.00,  0.10, 2.48)], [0.118, 0.075, 0.012], segs=10),
  tube([( 0.12, -0.04, 1.92), ( 0.22,  0.04, 2.18), ( 0.28,  0.14, 2.40)], [0.095, 0.060, 0.010], segs=10),
  tube([(-0.12, -0.04, 1.92), (-0.22,  0.04, 2.18), (-0.28,  0.14, 2.40)], [0.095, 0.060, 0.010], segs=10),
  tube([( 0.19,  0.00, 1.84), ( 0.30,  0.10, 2.02), ( 0.36,  0.22, 2.18)], [0.078, 0.048, 0.010], segs=10),
  tube([(-0.19,  0.00, 1.84), (-0.30,  0.10, 2.02), (-0.36,  0.22, 2.18)], [0.078, 0.048, 0.010], segs=10),
  tube([( 0.00,  0.10, 1.90), ( 0.00,  0.24, 2.14), ( 0.00,  0.34, 2.34)], [0.095, 0.060, 0.012], segs=10)
)
pn_fire_crown = _pn_flame_crown | bind(p, "head") | smooth(40) | {gold_emit}

_pn_flame_inner = join(
  cone(0.08, 0.01, 0.34, segs=8, at=( 0.00, -0.04, 2.16), rot=(-10, 0, 0)),
  cone(0.06, 0.01, 0.26, segs=8, at=( 0.13, -0.02, 2.10), rot=(-12, -20, 0)) | mirror(x)
)
pn_fire_core = _pn_flame_inner | bind(p, "head") | {white_core_emit}

# Blazing solar flame crest on chest + roaring shoulder & upper-back flame plumes
_pn_chest_flame = extrude2d([
  ( 0.00,  0.20),
  ( 0.075, 0.06),
  ( 0.135, 0.12),
  ( 0.105, -0.06),
  ( 0.00, -0.18),
  (-0.105, -0.06),
  (-0.135, 0.12),
  (-0.075, 0.06)
], -0.025, 0.025) | rot(90, 0, 0) | move(0, -0.168, 1.24)
pn_chest_emblem = _pn_chest_flame | bind(p, "chest") | {white_core_emit}

_pn_shoulder_flames = join(
  tube([(0.30, 0.02, 1.46), (0.41, 0.10, 1.66), (0.48, 0.20, 1.86)], [0.086, 0.054, 0.010], segs=10) | mirror(x),
  tube([(0.16, 0.15, 1.38), (0.24, 0.30, 1.58), (0.29, 0.44, 1.78)], [0.078, 0.046, 0.010], segs=10) | mirror(x)
)
pn_shoulder_fire = _pn_shoulder_flames | bind(p, "chest") | smooth(40) | {orange_emit}

# Sleek comic ember collar & chest flame-line trim
_pn_collar = torus(0.155, 0.030, segs=18) | scale(1.12, 1.0, 0.72) | move(0, 0, 1.48)
pn_ember_trim = _pn_collar | bind(p, "chest") | smooth(35) | {ember_mat}

# Fiery flame aura rings & incandescent fireball plumes around BOTH hands (explicit L/R!)
_pn_hand_aura_l = join(
  icosphere(0.145, 2),
  torus(0.205, 0.030, segs=20) | rot(62, 18, 0),
  torus(0.160, 0.022, segs=18) | rot(-48, -22, 0),
  tube([(0, 0, 0.04), (0.04, 0.04, 0.22), (0.07, 0.09, 0.38)], [0.068, 0.040, 0.010], segs=8),
  tube([(0, 0, 0.02), (-0.06, -0.02, 0.20), (-0.10, 0.04, 0.34)], [0.058, 0.034, 0.008], segs=8)
)
_pn_hand_aura_r = join(
  icosphere(0.145, 2),
  torus(0.205, 0.030, segs=20) | rot(62, -18, 0),
  torus(0.160, 0.022, segs=18) | rot(-48, 22, 0),
  tube([(0, 0, 0.04), (-0.04, 0.04, 0.22), (-0.07, 0.09, 0.38)], [0.068, 0.040, 0.010], segs=8),
  tube([(0, 0, 0.02), (0.06, -0.02, 0.20), (0.10, 0.04, 0.34)], [0.058, 0.034, 0.008], segs=8)
)
pn_hand_fire_l = _pn_hand_aura_l | move(0.67, -0.12, 1.08) | bind(p, "hand_l") | {gold_emit}
pn_hand_fire_r = _pn_hand_aura_r | move(-0.67, -0.12, 1.08) | bind(p, "hand_r") | {gold_emit}

# Fiery flame aura rings & incandescent flame trails around BOTH hovering boots (staying cleanly above Z=0.26!)
_pn_boot_aura_l = join(
  torus(0.150, 0.028, segs=20) | rot(20, 0, 0) | move(0.13, 0.00, 0.36),
  tube([(0.13, 0.06, 0.34), (0.14, 0.22, 0.30), (0.15, 0.40, 0.27)], [0.088, 0.056, 0.012], segs=10),
  tube([(0.17, 0.04, 0.38), (0.22, 0.18, 0.44), (0.26, 0.34, 0.52)], [0.058, 0.036, 0.010], segs=8)
)
pn_boot_fire_l = _pn_boot_aura_l | bind(p, "foot_l") | {orange_emit}
pn_boot_core_l = cone(0.052, 0.010, 0.24, segs=8, at=(0.14, 0.20, 0.32), rot=(-82, 0, 0)) | bind(p, "foot_l") | {gold_emit}

_pn_boot_aura_r = join(
  torus(0.150, 0.028, segs=20) | rot(20, 0, 0) | move(-0.13, 0.00, 0.36),
  tube([(-0.13, 0.06, 0.34), (-0.14, 0.22, 0.30), (-0.15, 0.40, 0.27)], [0.088, 0.056, 0.012], segs=10),
  tube([(-0.17, 0.04, 0.38), (-0.22, 0.18, 0.44), (-0.26, 0.34, 0.52)], [0.058, 0.036, 0.010], segs=8)
)
pn_boot_fire_r = _pn_boot_aura_r | bind(p, "foot_r") | {orange_emit}
pn_boot_core_r = cone(0.052, 0.010, 0.24, segs=8, at=(-0.14, 0.20, 0.32), rot=(-82, 0, 0)) | bind(p, "foot_r") | {gold_emit}
"""
    return HeroConfig(
        hero_id="pyro_nova",
        archetype="floating",
        main_color=tangerine,
        secondary_color=bright_gold,
        accent_color=ember_red,
        skin_color=flame_skin,
        eye_color=yellow_eye,
        eye_emissive=True,
        metallic=0.04,
        roughness=0.56,
        shoulder_pad_scale=0.80,
        gauntlet_scale=1.14,
        boot_scale=1.06,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 5. psion_blade (small_fast, Psylocke)
# ---------------------------------------------------------------------------
def make_psion_blade() -> HeroConfig:
    deep_indigo = (0.20, 0.17, 0.56)
    royal_violet = (0.48, 0.22, 0.74)
    crimson_sash = (0.88, 0.14, 0.44)
    skin = (0.90, 0.72, 0.62)
    hair_plum = (0.34, 0.14, 0.56)
    psi_magenta = (1.00, 0.16, 0.86)
    psi_core = (1.00, 0.70, 0.98)

    hair_mat = mat_expr("pb_hair", hair_plum, metallic=0.05, roughness=0.68)
    sash_mat = mat_expr("pb_sash", crimson_sash, metallic=0.05, roughness=0.68)
    indigo_mat = mat_expr("pb_indigo", deep_indigo, metallic=0.10, roughness=0.58)
    psi_emit = mat_expr("pb_psi_magenta", psi_magenta, emissive=True)
    psi_core_emit = mat_expr("pb_psi_core", psi_core, emissive=True)

    extra_bones = [
        ("pony_1", (0.0, 0.16, 1.62), (0.0, 0.34, 1.56), "head"),
        ("pony_2", 0, (0.0, 0.50, 1.24), "pony_1"),
        ("sash_1", (0.14, 0.10, 0.60), (0.32, 0.24, 0.44), "hips"),
        ("sash_2", 0, (0.44, 0.40, 0.22), "sash_1"),
    ]
    extra_jiggle = ["pony_1", "sash_1"]

    extra = f"""
# Sleek ninja hair cap + raised swept bangs (unobstructed glowing magenta eyes!) + DRAMATIC HIGH PONYTAIL (jiggling!)
_pb_hair_cap = join(
  icosphere(0.226, 3) | scale(1.04, 1.06, 0.82) | move(0, 0.02, 1.54),
  tube([(-0.16, -0.15, 1.57), (-0.04, -0.21, 1.60), (0.14, -0.17, 1.56)], [0.048, 0.054, 0.046], segs=10),
  tube([(-0.19, -0.10, 1.52), (-0.21, -0.12, 1.38)], [0.046, 0.026], segs=8),
  tube([( 0.19, -0.10, 1.52), ( 0.21, -0.12, 1.38)], [0.046, 0.026], segs=8)
) | remesh(0.024)
pb_hair_cap = _pb_hair_cap | bind(p, "head") | smooth(45) | {hair_mat}

pb_pony_tie = torus(0.080, 0.026, segs=16) | rot(60, 0, 0) | move(0, 0.14, 1.65) | bind(p, "head") | smooth(35) | {sash_mat}

_pb_ponytail = tube([
  (0.00, 0.14, 1.65),
  (0.00, 0.28, 1.76),
  (0.00, 0.43, 1.58),
  (0.00, 0.49, 1.36),
  (0.00, 0.55, 1.14)
], [0.072, 0.095, 0.088, 0.068, 0.024], segs=14)
pb_ponytail = _pb_ponytail | bind(p, ["head", "pony_1", "pony_2"]) | smooth(45) | {hair_mat}

# Sleek draped magenta-crimson ninja neck scarf + long trailing scarf ribbon
_pb_scarf = join(
  torus(0.160, 0.042, segs=20) | scale(1.12, 1.02, 0.62) | move(0, -0.02, 1.16),
  tube([(-0.14, 0.08, 1.15), (-0.30, 0.22, 1.12), (-0.46, 0.36, 1.00), (-0.56, 0.48, 0.86)], [0.056, 0.054, 0.046, 0.018], segs=10)
)
pb_scarf = _pb_scarf | bind(p, "chest") | smooth(45) | {sash_mat}

# Flowing magenta-crimson ninja waist sash tails (jiggling!)
_pb_sash_tails = join(
  tube([(0.12, 0.08, 0.62), (0.28, 0.20, 0.50), (0.40, 0.36, 0.32), (0.46, 0.46, 0.18)], [0.058, 0.056, 0.048, 0.022], segs=10),
  tube([(0.14, 0.04, 0.60), (0.24, 0.14, 0.42), (0.32, 0.26, 0.22)], [0.050, 0.046, 0.020], segs=10)
)
pb_sash_tails = _pb_sash_tails | bind(p, ["hips", "sash_1", "sash_2"]) | smooth(45) | {sash_mat}

# HUGE GLOWING NEON-MAGENTA PSYCHIC KATANA in right hand (hand_r)!
# Pitched back (-68 deg X) in bind pose so after small_fast's +76 deg forearm bend it sweeps DRAMATICALLY UP & OUT!
_katana_hilt = join(
  cyl(0.032, 0.28, segs=12, at=(0, 0, -0.10)),
  cyl(0.088, 0.032, segs=16, at=(0, 0, 0.05))
)
_katana_blade = tube([
  (0.00,  0.00, 0.06),
  (0.00, -0.02, 0.36),
  (0.00, -0.06, 0.68),
  (0.00, -0.12, 0.96),
  (0.00, -0.20, 1.18)
], [0.048, 0.046, 0.042, 0.034, 0.008], segs=8) | scale(0.42, 1.38, 1.0)
_katana_edge = tube([
  (0.00, -0.03, 0.08),
  (0.00, -0.06, 0.38),
  (0.00, -0.10, 0.70),
  (0.00, -0.16, 0.98),
  (0.00, -0.22, 1.18)
], [0.024, 0.024, 0.022, 0.018, 0.006], segs=8) | scale(0.35, 1.0, 1.0)

pb_katana_hilt = _katana_hilt | rot(-68, -26, 0) | move(-0.56, -0.14, 0.64) | bind(p, "hand_r") | smooth(35) | {indigo_mat}
pb_katana_blade = _katana_blade | rot(-68, -26, 0) | move(-0.56, -0.14, 0.64) | bind(p, "hand_r") | {psi_emit}
pb_katana_core = _katana_edge | rot(-68, -26, 0) | move(-0.56, -0.14, 0.64) | bind(p, "hand_r") | {psi_core_emit}

# GLOWING NEON-MAGENTA PSIONIC HAND BLADE projecting forward-outward from left hand (hand_l)!
_psi_dagger = extrude2d([
  ( 0.00,  0.00),
  ( 0.092, 0.16),
  ( 0.070, 0.38),
  ( 0.00,  0.72),
  (-0.070, 0.38),
  (-0.092, 0.16)
], -0.024, 0.024)
_psi_dagger_core = extrude2d([
  ( 0.00,  0.04),
  ( 0.042, 0.18),
  ( 0.00,  0.64),
  (-0.042, 0.18)
], -0.032, 0.032)
_psi_wrist_aura = torus(0.118, 0.024, segs=18) | rot(90, 0, 0)
pb_hand_blade = _psi_dagger | rot(26, 18, -24) | move(0.56, -0.18, 0.64) | bind(p, "hand_l") | {psi_emit}
pb_hand_blade_core = join(_psi_dagger_core, _psi_wrist_aura) | rot(26, 18, -24) | move(0.56, -0.17, 0.64) | bind(p, "hand_l") | {psi_core_emit}
"""
    return HeroConfig(
        hero_id="psion_blade",
        archetype="small_fast",
        main_color=deep_indigo,
        secondary_color=royal_violet,
        accent_color=crimson_sash,
        skin_color=skin,
        hair_color=hair_plum,
        eye_color=psi_magenta,
        eye_emissive=True,
        metallic=0.08,
        roughness=0.62,
        shoulder_pad_scale=0.82,
        gauntlet_scale=0.98,
        boot_scale=0.98,
        extra_bones=extra_bones,
        extra_jiggle=extra_jiggle,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 6. star_knight (floating, Nova)
# ---------------------------------------------------------------------------
def make_star_knight() -> HeroConfig:
    cosmic_navy = (0.14, 0.22, 0.56)
    nova_gold = (0.96, 0.76, 0.18)
    crimson_star = (0.86, 0.18, 0.16)
    energy_gold = (1.00, 0.92, 0.44)
    visor_cyan = (0.58, 0.96, 1.00)

    gold_mat = mat_expr("sk_gold", nova_gold, metallic=0.15, roughness=0.52)
    navy_mat = mat_expr("sk_navy", cosmic_navy, metallic=0.12, roughness=0.56)
    crimson_mat = mat_expr("sk_crimson", crimson_star, metallic=0.10, roughness=0.56)
    gold_emit = mat_expr("sk_energy_gold", energy_gold, emissive=True)
    visor_emit = mat_expr("sk_visor", visor_cyan, emissive=True)

    # 8-point radiant starburst polygon helper
    star_pts = [
        "( 0.000,  0.195)", "( 0.044,  0.072)",
        "( 0.140,  0.140)", "( 0.072,  0.044)",
        "( 0.195,  0.000)", "( 0.072, -0.044)",
        "( 0.140, -0.140)", "( 0.044, -0.072)",
        "( 0.000, -0.195)", "(-0.044, -0.072)",
        "(-0.140, -0.140)", "(-0.072, -0.044)",
        "(-0.195,  0.000)", "(-0.072,  0.044)",
        "(-0.140,  0.140)", "(-0.044,  0.072)",
    ]
    star_pts_str = ", ".join(star_pts)

    extra = f"""
# CUSTOM HEAD: Iconic domed golden Nova centurion helmet + tall smooth star-crest + glowing visor!
_sk_neck = cyl(0.105, 0.24, segs=16, at=(0, 0, 1.58))
_sk_dome = icosphere(1.0, 3) | scale(0.245, 0.242, 0.270) | move(0, 0, 1.82)
_sk_jaw = box(0.32, 0.30, 0.24, at=(0, -0.05, 1.68)) | bevel(all, 0.072, segs=3)
_sk_brow = box(0.42, 0.20, 0.095, at=(0, -0.14, 1.91), rot=(10, 0, 0)) | bevel(all, 0.028, segs=2)
_sk_ear_pods = cyl(0.088, 0.075, axis=x, segs=16, at=(0.245, 0.00, 1.80)) | mirror(x)
_sk_helm_base = join(_sk_neck, _sk_dome, _sk_jaw, _sk_brow, _sk_ear_pods) | remesh(0.022)
_sk_fin = extrude2d([
  (-0.16, 0.00), (0.28, 0.02), (0.34, 0.20), (0.22, 0.28), (0.04, 0.26), (-0.18, 0.12)
], -0.034, 0.034) | rot(90, 0, 90) | move(0, 0.03, 2.02)
sk_helmet = join(_sk_helm_base, _sk_fin) | bind(p, "head") | smooth(42) | {gold_mat}

# Glowing cosmic visor band recessed crisply across helmet front
_sk_visor = box(0.33, 0.12, 0.092, at=(0, -0.206, 1.82)) | bevel(all, 0.024, segs=2)
sk_visor = _sk_visor | bind(p, "head") | smooth(35) | {visor_emit}

# Iconic Nova crimson star emblem on helmet forehead crest
_sk_helm_star = extrude2d([
  (0.00, 0.098), (0.030, 0.030), (0.098, 0.00), (0.030, -0.030),
  (0.00, -0.098), (-0.030, -0.030), (-0.098, 0.00), (-0.030, 0.030)
], -0.024, 0.024) | rot(82, 0, 0) | move(0, -0.228, 1.97)
sk_helm_star = _sk_helm_star | bind(p, "head") | {crimson_mat}

# Golden centurion armored chest harness + wide cosmic dorsal wing-fins!
_sk_chest_yoke = join(
  box(0.46, 0.34, 0.11, at=(0, -0.01, 1.43)) | bevel(all, 0.034, segs=2),
  box(0.22, 0.075, 0.42, at=(0.28, 0.22, 1.48), rot=(16, -28, 18)) | bevel(all, 0.022) | mirror(x),
  cyl(0.062, 0.05, at=(0.175, -0.172, 1.37), rot=(90, 0, 0)) | mirror(x)
)
sk_chest_harness = _sk_chest_yoke | bind(p, "chest") | smooth(40) | {gold_mat}

# Radiant 8-point Nova Starburst chest emblem (glowing gold!) cleanly below shoulder discs
_sk_starburst = extrude2d([{star_pts_str}], -0.032, 0.032) | rot(90, 0, 0) | move(0, -0.178, 1.15)
sk_chest_starburst = _sk_starburst | bind(p, "chest") | {gold_emit}
sk_chest_star_backing = cyl(0.135, 0.045, segs=16, at=(0, -0.166, 1.15), rot=(90, 0, 0)) | bind(p, "chest") | {navy_mat}

# Glowing cosmic Nova Force energy fists (enveloping gauntlets cleanly + orbiting cyan Nova ring!)
sk_fist_l = icosphere(0.165, 2, at=(0.67, -0.12, 1.08)) | bind(p, "hand_l") | {gold_emit}
sk_fist_r = icosphere(0.165, 2, at=(-0.67, -0.12, 1.08)) | bind(p, "hand_r") | {gold_emit}
sk_fist_ring_l = torus(0.195, 0.022, segs=22) | rot(68, 18, 0) | move(0.67, -0.12, 1.08) | bind(p, "hand_l") | {visor_emit}
sk_fist_ring_r = torus(0.195, 0.022, segs=22) | rot(68, -18, 0) | move(-0.67, -0.12, 1.08) | bind(p, "hand_r") | {visor_emit}

# Sleek gravimetric hover-thruster halo rings cleanly beneath hovering boots
sk_hover_l = torus(0.135, 0.024, segs=20) | rot(22, 0, 0) | move(0.13, -0.02, 0.30) | bind(p, "foot_l") | {visor_emit}
sk_hover_r = torus(0.135, 0.024, segs=20) | rot(22, 0, 0) | move(-0.13, -0.02, 0.30) | bind(p, "foot_r") | {visor_emit}
"""
    return HeroConfig(
        hero_id="star_knight",
        archetype="floating",
        main_color=cosmic_navy,
        secondary_color=nova_gold,
        accent_color=nova_gold,
        eye_color=visor_cyan,
        eye_emissive=True,
        metallic=0.15,
        roughness=0.52,
        custom_head=True,
        shoulder_pad_scale=1.24,
        gauntlet_scale=1.14,
        boot_scale=1.10,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 7. titan_colossus (huge, Sentinel, scale=1.04)
# ---------------------------------------------------------------------------
def make_titan_colossus() -> HeroConfig:
    s = 1.04
    royal_purple = (0.44, 0.20, 0.66)
    magenta_plum = (0.78, 0.22, 0.56)
    gunmetal_slate = (0.30, 0.34, 0.44)
    amber_glow = (1.00, 0.74, 0.10)

    purple_mat = mat_expr("tc_purple", royal_purple, metallic=0.15, roughness=0.52)
    plum_mat = mat_expr("tc_plum", magenta_plum, metallic=0.14, roughness=0.54)
    slate_mat = mat_expr("tc_slate", gunmetal_slate, metallic=0.15, roughness=0.52)
    amber_emit = mat_expr("tc_amber", amber_glow, emissive=True)

    extra = f"""
# CUSTOM SQUARED ROBOTIC SENTINEL HEAD (scale={s}, spans Z={1.74*s:.3f}..{2.42*s:.3f} -> >=26% height!)
_tc_neck = cyl({0.17*s:.4f}, {0.30*s:.4f}, segs=16, at=(0, {-0.11*s:.4f}, {1.78*s:.4f}))
_tc_head_block = box({0.56*s:.4f}, {0.50*s:.4f}, {0.62*s:.4f}, at=(0, {-0.12*s:.4f}, {2.04*s:.4f})) | bevel(all, {0.062*s:.4f}, segs=2)
_tc_brow_hood = box({0.60*s:.4f}, {0.54*s:.4f}, {0.16*s:.4f}, at=(0, {-0.14*s:.4f}, {2.24*s:.4f})) | bevel(all, {0.036*s:.4f}, segs=2)
_tc_crown_fin = box({0.14*s:.4f}, {0.42*s:.4f}, {0.14*s:.4f}, at=(0, {-0.10*s:.4f}, {2.38*s:.4f})) | bevel(all, {0.025*s:.4f})
_tc_ear_box = box({0.11*s:.4f}, {0.26*s:.4f}, {0.28*s:.4f}, at=({0.31*s:.4f}, {-0.12*s:.4f}, {2.06*s:.4f})) | bevel(all, {0.024*s:.4f}) | mirror(x)
tc_head_main = join(_tc_neck, _tc_head_block, _tc_brow_hood, _tc_crown_fin, _tc_ear_box) | remesh({0.030*s:.4f}) | bind(p, "head") | smooth(25) | {purple_mat}

# Magenta-plum Sentinel faceplate mask + twin tracking antennae
_tc_faceplate = box({0.42*s:.4f}, {0.10*s:.4f}, {0.42*s:.4f}, at=(0, {-0.35*s:.4f}, {2.02*s:.4f})) | bevel(all, {0.030*s:.4f})
_tc_antenna = cyl({0.026*s:.4f}, {0.24*s:.4f}, segs=8, at=({0.32*s:.4f}, {-0.10*s:.4f}, {2.30*s:.4f})) | mirror(x)
tc_head_trim = join(_tc_faceplate, _tc_antenna) | bind(p, "head") | smooth(25) | {plum_mat}

# Robotic mouth-grille bars in slate
_tc_mouth = join(
  box({0.26*s:.4f}, {0.08*s:.4f}, {0.038*s:.4f}, at=(0, {-0.38*s:.4f}, {1.90*s:.4f})),
  box({0.22*s:.4f}, {0.08*s:.4f}, {0.038*s:.4f}, at=(0, {-0.38*s:.4f}, {1.84*s:.4f}))
)
tc_head_grille = _tc_mouth | bind(p, "head") | {slate_mat}

# Fierce glowing golden-amber Sentinel robotic eyes!
_tc_eye_l = box({0.13*s:.4f}, {0.08*s:.4f}, {0.072*s:.4f}, at=({0.115*s:.4f}, {-0.39*s:.4f}, {2.09*s:.4f}), rot=(0, 0, -8)) | bevel(all, {0.012*s:.4f})
tc_eyes = join(_tc_eye_l, _tc_eye_l | mirror(x)) | bind(p, "head") | {amber_emit}

# ICONIC SENTINEL CHEST ENERGY REACTOR GRILLE (framed armored core + glowing amber bars)
_tc_chest_housing = join(
  box({0.58*s:.4f}, {0.14*s:.4f}, {0.40*s:.4f}, at=(0, {-0.33*s:.4f}, {1.38*s:.4f})) | bevel(all, {0.035*s:.4f}),
  box({0.64*s:.4f}, {0.16*s:.4f}, {0.12*s:.4f}, at=(0, {-0.30*s:.4f}, {1.62*s:.4f})) | bevel(all, {0.028*s:.4f})
)
tc_chest_frame = _tc_chest_housing | bind(p, "chest") | smooth(25) | {plum_mat}

_tc_reactor_glow = join(
  cyl({0.145*s:.4f}, {0.08*s:.4f}, segs=16, at=(0, {-0.39*s:.4f}, {1.38*s:.4f}), rot=(90, 0, 0)),
  box({0.46*s:.4f}, {0.06*s:.4f}, {0.055*s:.4f}, at=(0, {-0.385*s:.4f}, {1.49*s:.4f})),
  box({0.46*s:.4f}, {0.06*s:.4f}, {0.055*s:.4f}, at=(0, {-0.385*s:.4f}, {1.27*s:.4f}))
)
tc_chest_reactor = _tc_reactor_glow | bind(p, "chest") | {amber_emit}

_tc_reactor_slats = join(
  box({0.045*s:.4f}, {0.09*s:.4f}, {0.32*s:.4f}, at=({0.11*s:.4f}, {-0.395*s:.4f}, {1.38*s:.4f})) | mirror(x),
  box({0.045*s:.4f}, {0.09*s:.4f}, {0.32*s:.4f}, at=(0, {-0.395*s:.4f}, {1.38*s:.4f}))
)
tc_chest_bars = _tc_reactor_slats | bind(p, "chest") | {slate_mat}

# HUGE DUAL OVER-SHOULDER PLASMA CANNONS (angled up -16 deg X in bind pose -> level forward in idle!)
_tc_cannon_pod = join(
  box({0.28*s:.4f}, {0.50*s:.4f}, {0.26*s:.4f}, at=(0, {0.08*s:.4f}, 0)) | bevel(all, {0.042*s:.4f}),
  box({0.18*s:.4f}, {0.18*s:.4f}, {0.30*s:.4f}, at=(0, {0.08*s:.4f}, {-0.22*s:.4f})) | bevel(all, {0.030*s:.4f})
)
_tc_cannon_barrels = join(
  pipe({0.082*s:.4f}, {0.052*s:.4f}, {0.42*s:.4f}, segs=14, at=({-0.068*s:.4f}, {-0.32*s:.4f}, {0.02*s:.4f}), rot=(90, 0, 0)),
  pipe({0.082*s:.4f}, {0.052*s:.4f}, {0.42*s:.4f}, segs=14, at=({ 0.068*s:.4f}, {-0.32*s:.4f}, {0.02*s:.4f}), rot=(90, 0, 0))
)
_tc_cannon_muzzle = join(
  cyl({0.056*s:.4f}, {0.08*s:.4f}, segs=12, at=({-0.068*s:.4f}, {-0.50*s:.4f}, {0.02*s:.4f}), rot=(90, 0, 0)),
  cyl({0.056*s:.4f}, {0.08*s:.4f}, segs=12, at=({ 0.068*s:.4f}, {-0.50*s:.4f}, {0.02*s:.4f}), rot=(90, 0, 0))
)
tc_cannons_pod = join(
  _tc_cannon_pod | rot(-16, 0, 0) | move({ 0.58*s:.4f}, {0.04*s:.4f}, {2.02*s:.4f}),
  _tc_cannon_pod | rot(-16, 0, 0) | move({-0.58*s:.4f}, {0.04*s:.4f}, {2.02*s:.4f})
) | bind(p, "chest") | smooth(25) | {plum_mat}
tc_cannons_barrels = join(
  _tc_cannon_barrels | rot(-16, 0, 0) | move({ 0.58*s:.4f}, {0.04*s:.4f}, {2.02*s:.4f}),
  _tc_cannon_barrels | rot(-16, 0, 0) | move({-0.58*s:.4f}, {0.04*s:.4f}, {2.02*s:.4f})
) | bind(p, "chest") | smooth(25) | {slate_mat}
tc_cannons_glow = join(
  _tc_cannon_muzzle | rot(-16, 0, 0) | move({ 0.58*s:.4f}, {0.04*s:.4f}, {2.02*s:.4f}),
  _tc_cannon_muzzle | rot(-16, 0, 0) | move({-0.58*s:.4f}, {0.04*s:.4f}, {2.02*s:.4f})
) | bind(p, "chest") | {amber_emit}

# OVERSIZED MECHANICAL FIST ARMOR CUFFS, KNUCKLE PLATES & GLOWING PALM BLASTERS (explicit L/R!)
_tc_cuff_l = join(
  box({0.42*s:.4f}, {0.42*s:.4f}, {0.22*s:.4f}, at=({ 0.88*s:.4f}, {-0.15*s:.4f}, {0.92*s:.4f})) | bevel(all, {0.04*s:.4f}),
  box({0.38*s:.4f}, {0.14*s:.4f}, {0.24*s:.4f}, at=({ 0.90*s:.4f}, {-0.38*s:.4f}, {0.68*s:.4f})) | bevel(all, {0.03*s:.4f})
)
_tc_cuff_r = join(
  box({0.42*s:.4f}, {0.42*s:.4f}, {0.22*s:.4f}, at=({-0.88*s:.4f}, {-0.15*s:.4f}, {0.92*s:.4f})) | bevel(all, {0.04*s:.4f}),
  box({0.38*s:.4f}, {0.14*s:.4f}, {0.24*s:.4f}, at=({-0.90*s:.4f}, {-0.38*s:.4f}, {0.68*s:.4f})) | bevel(all, {0.03*s:.4f})
)
tc_cuff_l = _tc_cuff_l | bind(p, "hand_l") | smooth(25) | {slate_mat}
tc_cuff_r = _tc_cuff_r | bind(p, "hand_r") | smooth(25) | {slate_mat}

tc_palm_l = cyl({0.11*s:.4f}, {0.08*s:.4f}, segs=14, at=({ 0.90*s:.4f}, {-0.43*s:.4f}, {0.68*s:.4f}), rot=(90, 0, 0)) | bind(p, "hand_l") | {amber_emit}
tc_palm_r = cyl({0.11*s:.4f}, {0.08*s:.4f}, segs=14, at=({-0.90*s:.4f}, {-0.43*s:.4f}, {0.68*s:.4f}), rot=(90, 0, 0)) | bind(p, "hand_r") | {amber_emit}

# Heavy squared robotic magenta-plum kneepads (explicit L/R!)
tc_knee_l = box({0.28*s:.4f}, {0.20*s:.4f}, {0.22*s:.4f}, at=({ 0.26*s:.4f}, {-0.18*s:.4f}, {0.44*s:.4f})) | bevel(all, {0.04*s:.4f}) | bind(p, "shin_l") | smooth(25) | {plum_mat}
tc_knee_r = box({0.28*s:.4f}, {0.20*s:.4f}, {0.22*s:.4f}, at=({-0.26*s:.4f}, {-0.18*s:.4f}, {0.44*s:.4f})) | bevel(all, {0.04*s:.4f}) | bind(p, "shin_r") | smooth(25) | {plum_mat}
"""
    return HeroConfig(
        hero_id="titan_colossus",
        archetype="huge",
        main_color=royal_purple,
        secondary_color=magenta_plum,
        accent_color=gunmetal_slate,
        eye_color=amber_glow,
        eye_emissive=True,
        metallic=0.15,
        roughness=0.52,
        scale=s,
        custom_head=True,
        shoulder_pad_scale=1.18,
        gauntlet_scale=1.24,
        boot_scale=1.14,
        extra_pipe=extra,
    )


def get_all_configs() -> List[HeroConfig]:
    return [
        make_blink_runner(),
        make_solar_archer(),
        make_frost_sentinel(),
        make_pyro_nova(),
        make_psion_blade(),
        make_star_knight(),
        make_titan_colossus(),
    ]


def validate_glb_strict(glb_path: Path) -> Dict:
    """Strictly validate GLB JSON chunk for all 5 clips + matte/non-black material rules."""
    raw = glb_path.read_bytes()
    if len(raw) < 20 or raw[:4] != b"glTF":
        raise RuntimeError(f"Invalid GLB header: {glb_path}")
    chunk_len, _ = struct.unpack("<II", raw[12:20])
    data = json.loads(raw[20 : 20 + chunk_len])

    anims = [a.get("name", "") for a in data.get("animations", [])]
    missing = [c for c in REQUIRED_CLIPS if c not in anims]
    if missing:
        raise RuntimeError(f"{glb_path.name} missing required animations: {missing} (got {anims})")

    def _lin_to_srgb(v: float) -> float:
        v = max(0.0, min(1.0, float(v)))
        return 12.92 * v if v <= 0.0031308 else 1.055 * (v ** (1.0 / 2.4)) - 0.055

    violations = []
    for mat in data.get("materials", []):
        mname = mat.get("name", "unnamed")
        emissive = mat.get("emissiveFactor", [0, 0, 0])
        is_emissive = any(v > 0.05 for v in emissive)
        pbr = mat.get("pbrMetallicRoughness", {})
        metallic = pbr.get("metallicFactor", 0.0)
        roughness = pbr.get("roughnessFactor", 1.0)
        base_lin = pbr.get("baseColorFactor", [1, 1, 1, 1])
        base_srgb = [_lin_to_srgb(c) for c in base_lin[:3]]
        lum_srgb = 0.299 * base_srgb[0] + 0.587 * base_srgb[1] + 0.114 * base_srgb[2]
        if not is_emissive:
            if metallic > 0.155:
                violations.append(f"{mname}: metallic={metallic:.3f} > 0.15")
            if roughness < 0.515:
                violations.append(f"{mname}: roughness={roughness:.3f} < 0.52")
            if lum_srgb < 0.115:
                violations.append(f"{mname}: srgb_lum={lum_srgb:.3f} < 0.12 (srgb={base_srgb})")

    if violations:
        raise RuntimeError(f"Material rule violation in {glb_path.name}: {violations}")

    return {
        "name": glb_path.name,
        "bytes": len(raw),
        "meshes": len(data.get("meshes", [])),
        "materials": len(data.get("materials", [])),
        "skins": len(data.get("skins", [])),
        "animations": anims,
    }


def compose_combined_sheet(sil_png: Path, col_png: Path, out_png: Path) -> None:
    """Stack 80px black silhouettes strip (top) and full-color preview strip (bottom) cleanly."""
    from PIL import Image, ImageDraw

    sil = Image.open(sil_png).convert("RGB")
    col = Image.open(col_png).convert("RGB")

    target_w = max(sil.width, col.width)
    header_h = 30
    gap = 14
    total_h = header_h + sil.height + gap + col.height + 12

    canvas = Image.new("RGB", (target_w, total_h), (242, 244, 248))
    draw = ImageDraw.Draw(canvas)
    draw.text(
        (16, 8),
        "Batch C (7 Heroes) - Top: 80px Solid-Black Silhouettes (1:1 px) | Bottom: Full-Color 3/4 Previews",
        fill=(25, 28, 36),
    )

    sil_x = (target_w - sil.width) // 2
    col_x = (target_w - col.width) // 2
    canvas.paste(sil, (sil_x, header_h))
    canvas.paste(col, (col_x, header_h + sil.height + gap))
    out_png.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_png)


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Batch C (7 Marvel Heroes & Villains)")
    parser.add_argument("--only", nargs="*", help="Build only specific hero_ids")
    parser.add_argument("--no-sheet", action="store_true", help="Skip rendering silhouette/preview sheet")
    args = parser.parse_args()

    all_configs = get_all_configs()
    if args.only:
        wanted = set(args.only)
        configs = [c for c in all_configs if c.hero_id in wanted]
        if not configs:
            raise SystemExit(f"No matching hero_ids for {args.only}")
    else:
        configs = all_configs

    print(f"Building {len(configs)} Batch C heroes with Bob 1.3.1...")
    for cfg in configs:
        build_hero(cfg)
        glb_path = MODELS_DIR / f"{cfg.hero_id}.glb"
        v = validate_glb_strict(glb_path)
        print(
            f"  [VERIFIED] {v['name']:20s} {v['bytes']:>9,} B | "
            f"meshes={v['meshes']:2d} | mats={v['materials']:2d} | clips={v['animations']}"
        )

    if not args.no_sheet:
        sheet_configs = all_configs if not args.only else configs
        print("\nRendering 80px Black Shape Silhouette Test + Color Preview...")
        render_silhouette_sheet(
            sheet_configs,
            out_png=SILHOUETTE_TMP,
            silhouette_height_px=80,
            color_preview_png=COLOR_TMP,
        )
        compose_combined_sheet(SILHOUETTE_TMP, COLOR_TMP, COMBINED_SHEET_OUT)
        print(f"Combined sheet saved: {COMBINED_SHEET_OUT}")


if __name__ == "__main__":
    main()
