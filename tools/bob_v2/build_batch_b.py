"""Build & visually verify Batch B (8 Marvel Villains + Ultron Drone) using Bob 1.3.1.

Models built into assets/models/:
  1. thanos.glb        (huge)     - Mad Titan with grooved chin, crested gold helm & Infinity Gauntlet
  2. loki.glb          (robed)    - Emerald/gold sorcerer robe, MASSIVE curved golden twin horns & glowing scepter
  3. magneto.glb       (floating) - Levitating crimson/purple armor, sweeping cape, open-face helm & orbiting metal shards
  4. doctor_doom.glb   (robed)    - Hooded emerald war-cloak, twin gold clasps, steel armor, riveted iron mask & arcane glow
  5. ultron.glb        (normal)   - Brushed gunmetal/slate android, horned open-jaw crimson faceplate, chest reactor & arm blasters
  6. venom.glb         (huge)     - Midnight-blue/plum symbiote beast (lum>=0.14), jagged white eyes, fanged grin, tongue & claws
  7. shadow_reaper.glb (robed)    - Hela: deep emerald-slate robes, HUGE multi-branched antler crown & glowing emerald necrosword
  8. minion_drone.glb  (floating) - Custom Bob 1.3.1 hovering gunmetal sentinel turret (~0.40m hover) with all 5 animation clips

Also generates a combined 80px Black Shape Silhouette Test + Full-Color Preview sheet at:
  /home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/47b0e7df-c494-4b28-aa71-07d2de18ef3b/step3_batch_b_sheet.png
"""

from __future__ import annotations

import json
import struct
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))

from archetypes import (
    BOB_BIN,
    MODELS_DIR,
    PIPES_DIR,
    REQUIRED_CLIPS,
    HeroConfig,
    build_hero,
    generate_pipe,
    get_archetype_spec,
    inspect_glb,
    mat_expr,
)

SHEET_OUT = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/47b0e7df-c494-4b28-aa71-07d2de18ef3b/"
    "step3_batch_b_sheet.png"
)


# ---------------------------------------------------------------------------
# 1. THANOS (huge)
# ---------------------------------------------------------------------------

def make_thanos() -> HeroConfig:
    royal_purple = (0.49, 0.31, 0.63)   # Rich comic royal-purple Titan skin
    purple_ridge = (0.36, 0.21, 0.49)   # Deeper purple for grooved chin channels
    deep_navy = (0.18, 0.24, 0.44)      # Deep navy war-armor (lum=0.24)
    titan_gold = (0.94, 0.74, 0.20)     # Bold burnished Titan gold
    gauntlet_gold = (0.98, 0.80, 0.24)  # Gleaming bright Infinity Gauntlet gold
    eye_gold = (1.00, 0.88, 0.34)       # Piercing golden Titan eyes

    m_purple = mat_expr("th_skin", royal_purple, metallic=0.05, roughness=0.66)
    m_groove = mat_expr("th_groove", purple_ridge, metallic=0.05, roughness=0.72)
    m_navy = mat_expr("th_navy", deep_navy, metallic=0.13, roughness=0.58)
    m_gold = mat_expr("th_gld", titan_gold, metallic=0.15, roughness=0.52)
    m_gaunt = mat_expr("th_igld", gauntlet_gold, metallic=0.15, roughness=0.52)

    # 6 Infinity Stone glowing gems
    m_mind = mat_expr("th_mind", (1.00, 0.90, 0.14), emissive=True)
    m_space = mat_expr("th_space", (0.18, 0.68, 1.00), emissive=True)
    m_power = mat_expr("th_power", (0.86, 0.24, 1.00), emissive=True)
    m_reality = mat_expr("th_real", (1.00, 0.18, 0.20), emissive=True)
    m_soul = mat_expr("th_soul", (1.00, 0.54, 0.12), emissive=True)
    m_time = mat_expr("th_time", (0.20, 0.98, 0.40), emissive=True)

    extra = f"""
# --- THANOS GROOVED CHIN & HEAVY TITAN BROW (huge head center: 0, -0.12, 1.99) ---
_th_jaw_mass = join(
  box(0.42, 0.22, 0.21, at=(0, -0.24, 1.81)) | bevel(all, 0.05, segs=2),
  box(0.44, 0.15, 0.09, at=(0, -0.35, 2.09), rot=(8, 0, 0)) | bevel(all, 0.028, segs=2)
)
th_jaw = _th_jaw_mass | bind(p, "head") | smooth(40) | {m_purple}

# Iconic vertical grooved chin ridges
_th_grooves = join(
  box(0.026, 0.05, 0.19, at=(-0.105, -0.355, 1.80)) | bevel(all, 0.008),
  box(0.026, 0.05, 0.20, at=(-0.035, -0.362, 1.80)) | bevel(all, 0.008),
  box(0.026, 0.05, 0.20, at=( 0.035, -0.362, 1.80)) | bevel(all, 0.008),
  box(0.026, 0.05, 0.19, at=( 0.105, -0.355, 1.80)) | bevel(all, 0.008)
)
th_chin_grooves = _th_grooves | bind(p, "head") | smooth(30) | {m_groove}

# --- CRESTED GOLDEN TITAN WAR-HELM (open face + tall unmistakable central crest!) ---
_th_helm_dome = join(
  icosphere(0.325, 3) | scale(1.06, 1.08, 0.72) | move(0, -0.07, 2.15),
  box(0.56, 0.26, 0.34, at=(0, 0.08, 1.98)) | bevel(all, 0.06, segs=2),
  box(0.58, 0.14, 0.11, at=(0, -0.32, 2.14)) | bevel(all, 0.028, segs=2),
  box(0.10, 0.10, 0.13, at=(0, -0.37, 2.07)) | bevel(all, 0.022),
  box(0.11, 0.24, 0.34, at=(0.285, -0.20, 1.96), rot=(0, -10, 8)) | bevel(all, 0.028, segs=2) | mirror(x),
  box(0.12, 0.48, 0.22, at=(0, -0.10, 2.38), rot=(-12, 0, 0)) | bevel(all, 0.032, segs=2),
  box(0.10, 0.22, 0.18, at=(0, -0.30, 2.32), rot=(22, 0, 0)) | bevel(all, 0.025, segs=2)
) | remesh(0.030)
th_helm = _th_helm_dome | bind(p, "head") | smooth(40) | {m_gold}

# --- BOLD GOLD & DEEP-NAVY CHEST ARMOR CUIRASS + MASSIVE PEAKED PAULDRONS ---
_th_cuirass_navy = join(
  box(0.84, 0.62, 0.64, at=(0, -0.05, 1.34)) | bevel(all, 0.09, segs=2),
  box(0.70, 0.52, 0.30, at=(0, -0.02, 0.98)) | bevel(all, 0.07, segs=2)
) | remesh(0.036)
th_chest_navy = _th_cuirass_navy | bind(p, ["chest", "spine"]) | smooth(40) | {m_navy}

_th_cuirass_gold = join(
  # Sculpted golden Titan collar yoke + bold V-chevron pectoral plates!
  box(0.92, 0.66, 0.15, at=(0, -0.04, 1.66)) | bevel(all, 0.04, segs=2),
  box(0.46, 0.14, 0.13, at=(0.20, -0.34, 1.47), rot=(0, -18, -10)) | bevel(all, 0.032, segs=2) | mirror(x),
  box(0.40, 0.13, 0.11, at=(0.18, -0.34, 1.26), rot=(0, -18, -10)) | bevel(all, 0.028, segs=2) | mirror(x),
  # Central diamond breastplate & golden sternum spine
  box(0.24, 0.14, 0.24, at=(0, -0.37, 1.46), rot=(0, 45, 0)) | bevel(all, 0.03),
  box(0.18, 0.12, 0.44, at=(0, -0.345, 1.24)) | bevel(all, 0.028),
  # MASSIVE angled peaked Titan shoulder pauldrons!
  box(0.46, 0.48, 0.30, at=(0.56, -0.02, 1.72), rot=(0, -18, 0)) | bevel(all, 0.065, segs=2) | mirror(x),
  box(0.36, 0.42, 0.16, at=(0.64, -0.02, 1.84), rot=(0, -28, 0)) | bevel(all, 0.04, segs=2) | mirror(x)
) | remesh(0.034)
th_chest_gold = _th_cuirass_gold | bind(p, "chest") | smooth(40) | {m_gold}

# Armored gold waist tassets & belt buckle
_th_tassets = join(
  box(0.24, 0.12, 0.34, at=(0, -0.26, 0.72), rot=(12, 0, 0)) | bevel(all, 0.03),
  box(0.20, 0.34, 0.28, at=(0.37, 0.0, 0.74), rot=(0, 14, 0)) | bevel(all, 0.03) | mirror(x)
)
th_tassets = _th_tassets | bind(p, "hips") | smooth(40) | {m_gold}

# Heavy armored gold war-boots & knee guards (separate L/R bindings for crisp deformation)
_th_boot_l = join(
  cyl(0.205, 0.38, at=(0.265, -0.01, 0.29), segs=18),
  box(0.26, 0.16, 0.18, at=(0.26, -0.18, 0.46)) | bevel(all, 0.04),
  box(0.35, 0.52, 0.22, at=(0.27, -0.11, 0.11)) | bevel(all, 0.06, segs=2)
)
_th_boot_r = join(
  cyl(0.205, 0.38, at=(-0.265, -0.01, 0.29), segs=18),
  box(0.26, 0.16, 0.18, at=(-0.26, -0.18, 0.46)) | bevel(all, 0.04),
  box(0.35, 0.52, 0.22, at=(-0.27, -0.11, 0.11)) | bevel(all, 0.06, segs=2)
)
th_boot_l = _th_boot_l | bind(p, ["shin_l", "foot_l"]) | smooth(40) | {m_gold}
th_boot_r = _th_boot_r | bind(p, ["shin_r", "foot_r"]) | smooth(40) | {m_gold}

# Right forearm gold armored bracer (sleeker than left Infinity Gauntlet!)
th_bracer_r = join(
  tube([(-0.75, -0.08, 1.14), (-0.85, -0.14, 0.82)], [0.205, 0.225], segs=16)
) | bind(p, "forearm_r") | smooth(40) | {m_gold}

# --- OVERSIZED GLEAMING GOLDEN INFINITY GAUNTLET ON LEFT HAND (hand_l, +X!) ---
_th_ig_cuff = join(
  tube([(0.72, -0.07, 1.22), (0.85, -0.14, 0.80)], [0.24, 0.295], segs=18),
  torus(0.25, 0.048, segs=20) | rot(12, 24, 0) | move(0.73, -0.07, 1.19)
)
th_ig_forearm = _th_ig_cuff | bind(p, ["forearm_l", "hand_l"]) | smooth(40) | {m_gaunt}

_th_ig_fist = join(
  box(0.48, 0.50, 0.46, at=(0.91, -0.18, 0.66)) | bevel(all, 0.10, segs=3),
  box(0.42, 0.18, 0.14, at=(0.93, -0.38, 0.56)) | bevel(all, 0.04, segs=2),
  box(0.18, 0.22, 0.24, at=(0.74, -0.36, 0.69), rot=(15, 0, -18)) | bevel(all, 0.05, segs=2),
  cyl(0.095, 0.06, axis=x, at=(1.14, -0.24, 0.72), segs=16)
) | remesh(0.028)
th_ig_fist = _th_ig_fist | bind(p, "hand_l") | smooth(40) | {m_gaunt}

# 6 Colorful Glowing Infinity Stone Gem Studs positioned prominently on front-outer gauntlet face!
th_gem_mind    = icosphere(0.072, 2, at=(1.175, -0.24, 0.73)) | bind(p, "hand_l") | {m_mind}
th_gem_space   = icosphere(0.054, 2, at=(1.145, -0.37, 0.58)) | bind(p, "hand_l") | {m_space}
th_gem_power   = icosphere(0.054, 2, at=(1.165, -0.25, 0.56)) | bind(p, "hand_l") | {m_power}
th_gem_reality = icosphere(0.054, 2, at=(1.155, -0.12, 0.57)) | bind(p, "hand_l") | {m_reality}
th_gem_soul    = icosphere(0.054, 2, at=(1.125,  0.00, 0.60)) | bind(p, "hand_l") | {m_soul}
th_gem_time    = icosphere(0.058, 2, at=(0.88,  -0.44, 0.74)) | bind(p, "hand_l") | {m_time}
"""
    return HeroConfig(
        hero_id="thanos",
        archetype="huge",
        main_color=royal_purple,
        secondary_color=deep_navy,
        accent_color=titan_gold,
        skin_color=royal_purple,
        eye_color=eye_gold,
        eye_emissive=True,
        metallic=0.10,
        roughness=0.60,
        shoulder_pad_scale=1.10,
        gauntlet_scale=1.02,
        boot_scale=1.08,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 2. LOKI (robed)
# ---------------------------------------------------------------------------

def make_loki() -> HeroConfig:
    emerald = (0.14, 0.48, 0.24)
    cape_emerald = (0.12, 0.44, 0.22)
    burnished_gold = (0.94, 0.76, 0.22)
    skin = (0.88, 0.74, 0.64)
    hair_dark = (0.15, 0.18, 0.23)      # Sleek dark slate hair (lum=0.18)
    scepter_cyan = (0.24, 0.90, 1.00)
    eye_green = (0.34, 0.96, 0.52)

    m_gold = mat_expr("lk_gld", burnished_gold, metallic=0.15, roughness=0.52)
    m_emerald = mat_expr("lk_emr", (0.12, 0.36, 0.20), metallic=0.08, roughness=0.64)
    m_hair = mat_expr("lk_hair", hair_dark, metallic=0.05, roughness=0.72)
    m_cyan = mat_expr("lk_cyan", scepter_cyan, emissive=True)

    extra = f"""
# --- LOKI SLEEK SWEPT-BACK HAIR UNDER HELMET (robed head: 0, 0, 1.75) ---
_lk_hair = join(
  icosphere(0.245, 3) | scale(1.04, 1.08, 0.85) | move(0, 0.04, 1.78),
  box(0.36, 0.16, 0.30, at=(0, 0.17, 1.56), rot=(-12, 0, 0)) | bevel(all, 0.05, segs=2)
) | remesh(0.025)
lk_hair = _lk_hair | bind(p, "head") | smooth(45) | {m_hair}

# --- MASSIVE CURVED GOLDEN TWIN-HORN HELMET (HUGE UNMISTAKABLE SILHOUETTE!) ---
_lk_crown = join(
  icosphere(0.252, 3) | scale(1.04, 1.02, 0.64) | move(0, -0.01, 1.91),
  box(0.46, 0.12, 0.09, at=(0, -0.21, 1.87)) | bevel(all, 0.022),
  box(0.08, 0.09, 0.12, at=(0, -0.24, 1.81)) | bevel(all, 0.018),
  box(0.075, 0.18, 0.24, at=(0.225, -0.10, 1.74), rot=(0, -6, 10)) | bevel(all, 0.02) | mirror(x),
  # MASSIVE sweeping curved twin bull-horns soaring UP & WIDE to z=2.59m!
  tube(
    [
      (0.14, -0.16, 1.92),
      (0.28, -0.29, 1.97),
      (0.42, -0.31, 2.13),
      (0.48, -0.23, 2.34),
      (0.43, -0.10, 2.50),
      (0.32,  0.00, 2.59)
    ],
    [0.080, 0.070, 0.060, 0.048, 0.036, 0.020],
    segs=16
  ) | mirror(x)
) | remesh(0.024)
lk_helmet = _lk_crown | bind(p, "head") | smooth(45) | {m_gold}

# --- LAYERED EMERALD & BURNISHED-GOLD SORCERER CHEST ARMOR & SHOULDERS ---
_lk_armor = join(
  box(0.56, 0.34, 0.12, at=(0, -0.02, 1.38)) | bevel(all, 0.035, segs=2),
  box(0.38, 0.10, 0.28, at=(0, -0.175, 1.24)) | bevel(all, 0.028),
  box(0.46, 0.09, 0.08, at=(0, -0.19, 1.32)) | bevel(all, 0.02),
  box(0.34, 0.09, 0.08, at=(0, -0.19, 1.18)) | bevel(all, 0.02),
  box(0.24, 0.26, 0.12, at=(0.32, -0.01, 1.40), rot=(0, -22, 0)) | bevel(all, 0.032) | mirror(x),
  cyl(0.062, 0.05, at=(0.20, -0.17, 1.36), rot=(90, 0, 0), segs=16) | mirror(x)
)
lk_chest_gold = _lk_armor | bind(p, "chest") | smooth(40) | {m_gold}

_lk_lapels = join(
  box(0.14, 0.07, 0.72, at=(0.17, -0.22, 0.44), rot=(14, 0, -6)) | bevel(all, 0.02) | mirror(x)
)
lk_robe_layers = _lk_lapels | bind(p, ["hips", "spine"]) | smooth(40) | {m_emerald}

lk_bracer_l = tube([(0.49, -0.05, 1.11), (0.63, -0.13, 0.97)], [0.122, 0.142], segs=16) | bind(p, "forearm_l") | smooth(40) | {m_gold}
lk_bracer_r = tube([(-0.49, -0.05, 1.11), (-0.63, -0.13, 0.97)], [0.122, 0.142], segs=16) | bind(p, "forearm_r") | smooth(40) | {m_gold}

# --- TALL GLOWING BLUE/GOLD CHITAURI SCEPTER IN RIGHT HAND (hand_r, -X!) ---
# Robed idle pitches arm_r+forearm_r ~68 deg forward (+X rot), so tilt shaft backward (+Y with +Z)
# in rest pose so the scepter stands TALL & REGAL in idle pose!
_lk_scepter_gold = join(
  tube([(-0.68, -0.78, 0.42), (-0.68, -0.17, 0.94), (-0.74, 0.56, 1.56)], [0.038, 0.044, 0.052], segs=14),
  icosphere(0.068, 2, at=(-0.68, -0.78, 0.42)),
  cyl(0.090, 0.075, at=(-0.74, 0.56, 1.56), rot=(-48, 0, 0), segs=16),
  # Bold curved golden crescent prongs cradling the glowing Tesseract orb
  tube([(-0.74, 0.56, 1.56), (-0.92, 0.72, 1.66), (-0.90, 0.92, 1.82), (-0.76, 1.00, 1.94)], [0.044, 0.046, 0.036, 0.016], segs=12),
  tube([(-0.74, 0.56, 1.56), (-0.58, 0.70, 1.66), (-0.60, 0.90, 1.82), (-0.74, 1.00, 1.94)], [0.044, 0.044, 0.034, 0.016], segs=12)
) | remesh(0.022)
lk_scepter_gold = _lk_scepter_gold | bind(p, "hand_r") | smooth(40) | {m_gold}

_lk_scepter_glow = join(
  icosphere(0.130, 2, at=(-0.75, 0.78, 1.74)),
  cone(0.074, 0.014, 0.38, at=(-0.76, 0.98, 1.92), rot=(-48, 0, 0), segs=14)
)
lk_scepter_orb = _lk_scepter_glow | bind(p, "hand_r") | smooth(40) | {m_cyan}
"""
    return HeroConfig(
        hero_id="loki",
        archetype="robed",
        main_color=emerald,
        secondary_color=cape_emerald,
        accent_color=burnished_gold,
        skin_color=skin,
        hair_color=hair_dark,
        eye_color=eye_green,
        eye_emissive=True,
        metallic=0.12,
        roughness=0.58,
        has_cape=True,
        cape_color=cape_emerald,
        cape_trim_color=burnished_gold,
        high_collar=False,
        cape_width=1.08,
        cape_length=1.02,
        gauntlet_scale=1.02,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 3. MAGNETO (floating)
# ---------------------------------------------------------------------------

def make_magneto() -> HeroConfig:
    crimson = (0.76, 0.14, 0.20)
    royal_purple = (0.44, 0.18, 0.58)
    skin = (0.86, 0.71, 0.61)
    silver_metal = (0.68, 0.73, 0.80)      # Brushed metallic silver-steel shards (not flat white!)
    dark_face_shadow = (0.20, 0.16, 0.26)  # Deep plum shadow under brow arch (lum=0.18)
    eye_white = (0.98, 0.99, 1.00)
    mag_violet = (0.86, 0.36, 1.00)

    m_crimson = mat_expr("mg_crim", crimson, metallic=0.13, roughness=0.55)
    m_purple = mat_expr("mg_purp", royal_purple, metallic=0.11, roughness=0.60)
    m_silver = mat_expr("mg_slv", silver_metal, metallic=0.15, roughness=0.52)
    m_shadow = mat_expr("mg_shdw", dark_face_shadow, metallic=0.05, roughness=0.75)
    m_eye = mat_expr("mg_eye", eye_white, emissive=True)
    m_mag = mat_expr("mg_ener", mag_violet, emissive=True)

    extra = f"""
# --- ICONIC OPEN-FACE ARCHED CRIMSON MAGNETO HELMET (floating head: 0, 0, 1.81) ---
_mg_helm = join(
  icosphere(0.262, 3) | scale(1.06, 1.08, 0.84) | move(0, 0.03, 1.89),
  # Swept-forward arched cheek guards curving tightly around the lower face!
  box(0.11, 0.24, 0.30, at=(0.215, -0.11, 1.72), rot=(0, -8, 14)) | bevel(all, 0.03, segs=2) | mirror(x),
  # Signature sharp forward-arching brow hood (high enough so fierce white eyes shine cleanly!)
  box(0.46, 0.15, 0.10, at=(0, -0.17, 1.96), rot=(12, 0, 0)) | bevel(all, 0.028, segs=2),
  box(0.075, 0.10, 0.14, at=(0, -0.23, 1.88)) | bevel(all, 0.018),
  box(0.09, 0.34, 0.09, at=(0, 0.02, 2.10)) | bevel(all, 0.025, segs=2)
) | remesh(0.024)
mg_helmet = _mg_helm | bind(p, "head") | smooth(45) | {m_crimson}

# Iconic purple arched helmet trim band curving over crown & temples
_mg_helm_trim = tube(
  [(-0.24, -0.06, 1.78), (-0.23, -0.16, 1.95), (0, -0.21, 2.06), (0.23, -0.16, 1.95), (0.24, -0.06, 1.78)],
  0.032, segs=12
)
mg_helmet_trim = _mg_helm_trim | bind(p, "head") | smooth(40) | {m_purple}

# Comic shadow strip recessed behind bold piercing white Magneto eyes
mg_eye_shadow = box(0.32, 0.04, 0.085, at=(0, -0.212, 1.84)) | bevel(all, 0.01) | bind(p, "head") | {m_shadow}
mg_fierce_eyes = (box(0.088, 0.045, 0.036, at=(0.085, -0.236, 1.835), rot=(0, 0, -10)) | bevel(all, 0.008) | mirror(x)) | bind(p, "head") | {m_eye}

# --- ROYAL-PURPLE SHOULDER YOKE, CHEST HARNESS & CLOAK CLASPS ---
_mg_yoke = join(
  box(0.62, 0.34, 0.12, at=(0, -0.02, 1.44)) | bevel(all, 0.038, segs=2),
  # Sculpted V-harness instead of flat box so crimson chest armor shows boldly!
  box(0.28, 0.10, 0.22, at=(0, -0.168, 1.32), rot=(0, 45, 0)) | bevel(all, 0.028),
  cyl(0.072, 0.06, at=(0.24, -0.17, 1.42), rot=(90, 0, 0), segs=16) | mirror(x)
)
mg_chest_yoke = _mg_yoke | bind(p, "chest") | smooth(40) | {m_purple}

# --- ORBITING SILVER METAL RINGS & JAGGED TELEKINETIC STEEL SHARDS ---
_mg_orbit_ring = join(
  # Sweeping angled magnetic metal halo ring orbiting torso
  torus(0.76, 0.028, segs=28) | rot(26, 22, 0) | move(0, 0.0, 1.06),
  # Sculpted jagged diamond/spear metallic shards levitating around Magneto!
  join(cone(0.085, 0.008, 0.24, at=(0, 0, 0.12), segs=4), cone(0.085, 0.008, 0.18, at=(0, 0, -0.09), rot=(180, 0, 0), segs=4))
    | rot(20, -28, 12) | move(0.66, 0.06, 1.86),
  join(cone(0.080, 0.008, 0.22, at=(0, 0, 0.11), segs=4), cone(0.080, 0.008, 0.16, at=(0, 0, -0.08), rot=(180, 0, 0), segs=4))
    | rot(-16, 30, -10) | move(-0.64, 0.08, 1.80),
  join(cone(0.075, 0.008, 0.20, at=(0, 0, 0.10), segs=4), cone(0.075, 0.008, 0.14, at=(0, 0, -0.07), rot=(180, 0, 0), segs=4))
    | rot(36, 18, -24) | move(0.58, -0.34, 0.78),
  join(cone(0.075, 0.008, 0.20, at=(0, 0, 0.10), segs=4), cone(0.075, 0.008, 0.14, at=(0, 0, -0.07), rot=(180, 0, 0), segs=4))
    | rot(-28, -22, 16) | move(-0.56, 0.26, 0.74)
)
mg_orbit_metal = _mg_orbit_ring | bind(p, "chest") | smooth(25) | {m_silver}

# Orbiting metal shards + magnetic ring around BOTH levitating hands (explicit L/R, no mirror bleed!)
_mg_hand_shards_l = join(
  torus(0.20, 0.024, segs=20) | rot(65, 20, -25) | move(0.75, -0.18, 1.12),
  cone(0.062, 0.008, 0.30, at=(0.90, -0.26, 1.25), rot=(45, -30, 0), segs=4),
  cone(0.056, 0.008, 0.24, at=(0.80, -0.32, 0.94), rot=(-140, 20, 12), segs=4)
)
mg_shards_l = _mg_hand_shards_l | bind(p, "hand_l") | smooth(25) | {m_silver}

_mg_hand_shards_r = join(
  torus(0.20, 0.024, segs=20) | rot(65, -20, 25) | move(-0.75, -0.18, 1.12),
  cone(0.062, 0.008, 0.30, at=(-0.90, -0.26, 1.25), rot=(45, 30, 0), segs=4),
  cone(0.056, 0.008, 0.24, at=(-0.80, -0.32, 0.94), rot=(-140, -20, -12), segs=4)
)
mg_shards_r = _mg_hand_shards_r | bind(p, "hand_r") | smooth(25) | {m_silver}

mg_mag_l = torus(0.135, 0.018, segs=18) | rot(75, 0, -24) | move(0.75, -0.20, 1.11) | bind(p, "hand_l") | {m_mag}
mg_mag_r = torus(0.135, 0.018, segs=18) | rot(75, 0,  24) | move(-0.75, -0.20, 1.11) | bind(p, "hand_r") | {m_mag}
"""
    return HeroConfig(
        hero_id="magneto",
        archetype="floating",
        main_color=crimson,
        secondary_color=royal_purple,
        accent_color=royal_purple,
        skin_color=skin,
        eye_color=eye_white,
        eye_emissive=True,
        metallic=0.12,
        roughness=0.58,
        has_cape=True,
        cape_color=royal_purple,
        cape_trim_color=crimson,
        high_collar=True,
        cape_width=1.36,
        cape_length=0.80,
        shoulder_pad_scale=1.24,
        gauntlet_scale=1.12,
        boot_scale=1.10,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 4. DOCTOR DOOM (robed)
# ---------------------------------------------------------------------------

def make_doctor_doom() -> HeroConfig:
    forest_emerald = (0.12, 0.42, 0.22)
    cloak_emerald = (0.11, 0.38, 0.20)
    brushed_steel = (0.64, 0.68, 0.74)
    dark_steel = (0.32, 0.36, 0.42)
    doom_gold = (0.92, 0.74, 0.22)
    arcane_green = (0.20, 1.00, 0.44)

    m_emerald = mat_expr("dm_emr", forest_emerald, metallic=0.05, roughness=0.72)
    m_steel = mat_expr("dm_arm", brushed_steel, metallic=0.15, roughness=0.52)
    m_dsteel = mat_expr("dm_drm", dark_steel, metallic=0.14, roughness=0.58)
    m_gold = mat_expr("dm_gld", doom_gold, metallic=0.15, roughness=0.52)
    m_arcane = mat_expr("dm_arc", arcane_green, emissive=True)

    extra = f"""
# --- CUSTOM HEAD: RIVETED SILVER IRON FACEPLATE + OVERHANGING EMERALD WAR-HOOD ---
_dm_neck = cyl(0.11, 0.32, at=(0, 0, 1.54), segs=16)
_dm_face = join(
  icosphere(0.22, 3) | scale(0.98, 0.96, 1.08) | move(0, 0.0, 1.74),
  box(0.32, 0.14, 0.34, at=(0, -0.17, 1.71)) | bevel(all, 0.036, segs=2),
  box(0.28, 0.12, 0.15, at=(0, -0.20, 1.56)) | bevel(all, 0.028, segs=2),
  box(0.33, 0.10, 0.075, at=(0, -0.22, 1.83), rot=(8, 0, 0)) | bevel(all, 0.018),
  box(0.06, 0.08, 0.11, at=(0, -0.24, 1.74)) | bevel(all, 0.014)
) | remesh(0.020)
dm_iron_mask = join(_dm_neck, _dm_face) | bind(p, "head") | smooth(35) | {m_steel}

_dm_mask_detail = join(
  box(0.11, 0.05, 0.055, at=(0.082, -0.232, 1.78), rot=(0, 0, -8)) | mirror(x),
  box(0.024, 0.04, 0.095, at=(-0.072, -0.252, 1.57)),
  box(0.024, 0.04, 0.105, at=(-0.024, -0.256, 1.57)),
  box(0.024, 0.04, 0.105, at=( 0.024, -0.256, 1.57)),
  box(0.024, 0.04, 0.095, at=( 0.072, -0.252, 1.57)),
  sphere(0.016, segs=10, rings=6, at=(0.135, -0.225, 1.85)) | mirror(x),
  sphere(0.016, segs=10, rings=6, at=(0.145, -0.220, 1.72)) | mirror(x),
  sphere(0.016, segs=10, rings=6, at=(0.125, -0.235, 1.60)) | mirror(x)
)
dm_mask_rivets = _dm_mask_detail | bind(p, "head") | smooth(25) | {m_dsteel}

_dm_eye_l = box(0.078, 0.045, 0.034, at=(0.082, -0.248, 1.78), rot=(0, 0, -8)) | bevel(all, 0.008)
dm_eyes = (_dm_eye_l | mirror(x)) | bind(p, "head") | {m_arcane}

# BIG SCULPTED OVERHANGING EMERALD WAR-HOOD (bold peaked medieval silhouette!)
_dm_hood = join(
  loft([
    (1.42, [(0.36, 0.06), (0.30, 0.24), (0, 0.30), (-0.30, 0.24), (-0.36, 0.06), (-0.28, -0.14), (-0.18, -0.10), (-0.22, 0.14), (0, 0.20), (0.22, 0.14), (0.18, -0.10), (0.28, -0.14)]),
    (1.74, [(0.37, -0.02), (0.32, 0.22), (0, 0.31), (-0.32, 0.22), (-0.37, -0.02), (-0.29, -0.23), (-0.21, -0.16), (-0.24, 0.12), (0, 0.20), (0.24, 0.12), (0.21, -0.16), (0.29, -0.23)]),
    (2.05, [(0.30, -0.08), (0.24, 0.18), (0, 0.27), (-0.24, 0.18), (-0.30, -0.08), (-0.19, -0.29), (0, -0.34), (0.19, -0.29)])
  ], segs=24),
  cone(0.25, 0.045, 0.34, at=(0, 0.02, 2.10), rot=(-22, 0, 0), segs=16),
  box(0.48, 0.28, 0.10, at=(0, -0.15, 2.03), rot=(18, 0, 0)) | bevel(all, 0.035, segs=2)
) | remesh(0.028)
dm_hood = _dm_hood | bind(p, "head") | smooth(45) | {m_emerald}

# --- BRUSHED STEEL PLATE ARMOR + WIDE LAYERED PAULDRONS + CLEAN GAUNTLETS + BOOTS ---
_dm_steel_armor = join(
  box(0.58, 0.35, 0.36, at=(0, -0.02, 1.24)) | bevel(all, 0.06, segs=2),
  # Wide imposing layered brushed-steel shoulder pauldrons!
  icosphere(0.205, 2) | scale(1.26, 1.10, 0.90) | move(0.39, -0.01, 1.39) | mirror(x),
  box(0.26, 0.30, 0.11, at=(0.46, -0.01, 1.28), rot=(0, -28, 0)) | bevel(all, 0.03) | mirror(x)
) | remesh(0.028)
dm_plate_chest = _dm_steel_armor | bind(p, "chest") | smooth(40) | {m_steel}

# Thick clean riveted steel gauntlets enveloping forearms completely (zero green sleeve z-fighting!)
_dm_gaunt_l = join(
  tube([(0.47, -0.04, 1.13), (0.64, -0.14, 0.96)], [0.148, 0.168], segs=16),
  box(0.20, 0.22, 0.20, at=(0.68, -0.18, 0.94)) | bevel(all, 0.048, segs=2)
)
_dm_gaunt_r = join(
  tube([(-0.47, -0.04, 1.13), (-0.64, -0.14, 0.96)], [0.148, 0.168], segs=16),
  box(0.20, 0.22, 0.20, at=(-0.68, -0.18, 0.94)) | bevel(all, 0.048, segs=2)
)
dm_gauntlet_l = _dm_gaunt_l | bind(p, ["forearm_l", "hand_l"]) | smooth(40) | {m_steel}
dm_gauntlet_r = _dm_gaunt_r | bind(p, ["forearm_r", "hand_r"]) | smooth(40) | {m_steel}

# Armored steel greave boots poking boldly out beneath his emerald war-tunic
dm_boot_l = box(0.19, 0.32, 0.15, at=(0.15, -0.20, 0.08)) | bevel(all, 0.04, segs=2) | bind(p, "foot_l") | smooth(40) | {m_steel}
dm_boot_r = box(0.19, 0.32, 0.15, at=(-0.15, -0.20, 0.08)) | bevel(all, 0.04, segs=2) | bind(p, "foot_r") | smooth(40) | {m_steel}

# --- TWIN SIGNATURE GOLD SHOULDER CLOAK CLASPS & CHAIN ---
_dm_clasps = join(
  cyl(0.092, 0.055, at=(0.25, -0.19, 1.38), rot=(90, 0, 0), segs=18) | mirror(x),
  tube([(-0.23, -0.195, 1.36), (-0.11, -0.215, 1.30), (0, -0.22, 1.28), (0.11, -0.215, 1.30), (0.23, -0.195, 1.36)], 0.025, segs=10)
)
dm_gold_clasps = _dm_clasps | bind(p, "chest") | smooth(40) | {m_gold}

# --- BOLD GLOWING EMERALD ARCANE HAND ENERGY (Latverian Sorcery!) ---
_dm_orb_l = join(
  icosphere(0.145, 2, at=(0.82, -0.30, 0.98)),
  torus(0.25, 0.026, segs=24) | rot(72, 18, -22) | move(0.82, -0.30, 0.98)
)
dm_arcane_l = _dm_orb_l | bind(p, "hand_l") | smooth(40) | {m_arcane}

_dm_orb_r = join(
  icosphere(0.115, 2, at=(-0.79, -0.28, 0.96)),
  torus(0.20, 0.022, segs=22) | rot(72, -18, 22) | move(-0.79, -0.28, 0.96)
)
dm_arcane_r = _dm_orb_r | bind(p, "hand_r") | smooth(40) | {m_arcane}
"""
    return HeroConfig(
        hero_id="doctor_doom",
        archetype="robed",
        main_color=forest_emerald,
        secondary_color=brushed_steel,
        accent_color=doom_gold,
        skin_color=brushed_steel,
        eye_color=arcane_green,
        eye_emissive=True,
        metallic=0.14,
        roughness=0.56,
        has_cape=True,
        cape_color=cloak_emerald,
        cape_trim_color=doom_gold,
        high_collar=False,
        custom_head=True,
        cape_width=1.34,
        cape_length=1.02,
        gauntlet_scale=1.16,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 5. ULTRON (normal)
# ---------------------------------------------------------------------------

def make_ultron() -> HeroConfig:
    gunmetal = (0.58, 0.62, 0.68)       # Brushed gunmetal-silver chassis (lum=0.61)
    slate_steel = (0.30, 0.34, 0.42)    # Slate-steel armor joints & frame (lum=0.34, NO black!)
    bright_silver = (0.76, 0.80, 0.86)  # Highlight android faceplate & fins
    crimson_accent = (0.74, 0.14, 0.18) # Matte crimson accent trim
    crimson_glow = (1.00, 0.16, 0.18)   # Blazing crimson eyes, jaw furnace, reactor & blasters!

    m_silver = mat_expr("ul_slv", bright_silver, metallic=0.15, roughness=0.52)
    m_gun = mat_expr("ul_gun", gunmetal, metallic=0.15, roughness=0.54)
    m_slate = mat_expr("ul_slt", slate_steel, metallic=0.14, roughness=0.58)
    m_glow = mat_expr("ul_red", crimson_glow, emissive=True)

    extra = f"""
# --- CUSTOM HEAD: HORNED OPEN-JAW CRIMSON-GLOWING ULTRON ANDROID HEAD ---
_ul_neck = join(
  cyl(0.105, 0.30, at=(0, 0, 1.50), segs=16),
  torus(0.115, 0.024, segs=16) | move(0, 0, 1.46),
  torus(0.112, 0.022, segs=16) | move(0, 0, 1.52)
)
ul_neck = _ul_neck | bind(p, "head") | smooth(35) | {m_slate}

_ul_skull = join(
  icosphere(0.245, 3) | scale(1.02, 1.08, 0.90) | move(0, 0.02, 1.80),
  box(0.095, 0.38, 0.13, at=(0, 0.04, 2.02), rot=(-12, 0, 0)) | bevel(all, 0.024, segs=2),
  box(0.42, 0.15, 0.10, at=(0, -0.175, 1.855), rot=(10, 0, 0)) | bevel(all, 0.026, segs=2),
  box(0.12, 0.18, 0.24, at=(0.175, -0.15, 1.68), rot=(0, -8, 14)) | bevel(all, 0.026, segs=2) | mirror(x),
  box(0.32, 0.20, 0.095, at=(0, -0.16, 1.52)) | bevel(all, 0.026, segs=2),
  # Iconic vertical android mouth-grille teeth struts across open crimson jaw!
  box(0.028, 0.05, 0.15, at=(-0.085, -0.245, 1.62)) | bevel(all, 0.006),
  box(0.028, 0.05, 0.15, at=(-0.028, -0.252, 1.62)) | bevel(all, 0.006),
  box(0.028, 0.05, 0.15, at=( 0.028, -0.252, 1.62)) | bevel(all, 0.006),
  box(0.028, 0.05, 0.15, at=( 0.085, -0.245, 1.62)) | bevel(all, 0.006),
  # ICONIC ULTRON HORNED EAR-ANTENNAE!
  cyl(0.085, 0.075, axis=x, at=(0.245, -0.02, 1.74), segs=16) | mirror(x),
  tube(
    [(0.25, -0.02, 1.76), (0.37, -0.04, 1.86), (0.44, -0.02, 2.04), (0.40, 0.04, 2.16)],
    [0.056, 0.048, 0.038, 0.018],
    segs=12
  ) | mirror(x)
) | remesh(0.022)
ul_head = _ul_skull | bind(p, "head") | smooth(35) | {m_silver}

# Blazing crimson open-jaw inner mouth core, sharp prominent slanted eyes & ear energy cores!
_ul_face_glow = join(
  box(0.24, 0.13, 0.15, at=(0, -0.185, 1.62)) | bevel(all, 0.02),
  # Prominent forward-set slanted V-eyes clearly visible from top-down camera!
  box(0.115, 0.065, 0.046, at=(0.088, -0.254, 1.77), rot=(0, 0, -18)) | bevel(all, 0.010) | mirror(x),
  cyl(0.050, 0.092, axis=x, at=(0.26, -0.02, 1.74), segs=14) | mirror(x)
)
ul_head_glow = _ul_face_glow | bind(p, "head") | {m_glow}

# --- ANGULAR ROBOTIC CHEST PLATES, SPINE VENTS & GLOWING CRIMSON CHEST REACTOR ---
_ul_chest_armor = join(
  box(0.56, 0.34, 0.24, at=(0, -0.04, 1.24)) | bevel(all, 0.045, segs=2),
  box(0.44, 0.30, 0.18, at=(0, -0.03, 1.02)) | bevel(all, 0.04, segs=2),
  box(0.26, 0.24, 0.14, at=(0.38, 0.0, 1.44), rot=(0, -28, 0)) | bevel(all, 0.032) | mirror(x),
  box(0.18, 0.20, 0.24, at=(0.43, 0.02, 1.52), rot=(0, -18, 0)) | bevel(all, 0.028) | mirror(x),
  box(0.32, 0.18, 0.42, at=(0, 0.21, 1.18)) | bevel(all, 0.04, segs=2)
)
ul_chest_plates = _ul_chest_armor | bind(p, "chest") | smooth(35) | {m_slate}

_ul_reactor = join(
  box(0.22, 0.08, 0.16, at=(0, -0.218, 1.22)) | bevel(all, 0.022),
  box(0.14, 0.08, 0.14, at=(0, -0.222, 1.12), rot=(0, 45, 0)) | bevel(all, 0.018),
  box(0.08, 0.06, 0.04, at=(0.17, -0.205, 1.32), rot=(0, -22, 0)) | mirror(x),
  box(0.09, 0.07, 0.28, at=(0, 0.295, 1.20)) | bevel(all, 0.018)
)
ul_chest_glow = _ul_reactor | bind(p, "chest") | {m_glow}

# Mechanical knee armor caps & crimson knee nodes
ul_knee_l = box(0.12, 0.09, 0.12, at=(0.16, -0.11, 0.36)) | bevel(all, 0.02) | bind(p, "shin_l") | {m_slate}
ul_knee_r = box(0.12, 0.09, 0.12, at=(-0.16, -0.11, 0.36)) | bevel(all, 0.02) | bind(p, "shin_r") | {m_slate}

# --- CHUNKY ARM BLASTERS ON BOTH HANDS (explicit L/R bindings) ---
_ul_blaster_l = join(
  box(0.26, 0.34, 0.26, at=(0.71, -0.12, 0.78)) | bevel(all, 0.042, segs=2),
  cyl(0.062, 0.26, at=(0.76, -0.32, 0.84), rot=(90, 0, 0), segs=14),
  cyl(0.062, 0.26, at=(0.76, -0.32, 0.71), rot=(90, 0, 0), segs=14)
)
ul_blaster_l = _ul_blaster_l | bind(p, "hand_l") | smooth(35) | {m_gun}
ul_blaster_l_glow = join(
  cyl(0.044, 0.06, at=(0.76, -0.45, 0.84), rot=(90, 0, 0), segs=12),
  cyl(0.044, 0.06, at=(0.76, -0.45, 0.71), rot=(90, 0, 0), segs=12),
  box(0.06, 0.18, 0.06, at=(0.84, -0.14, 0.78))
) | bind(p, "hand_l") | {m_glow}

_ul_blaster_r = join(
  box(0.26, 0.34, 0.26, at=(-0.71, -0.12, 0.78)) | bevel(all, 0.042, segs=2),
  cyl(0.062, 0.26, at=(-0.76, -0.32, 0.84), rot=(90, 0, 0), segs=14),
  cyl(0.062, 0.26, at=(-0.76, -0.32, 0.71), rot=(90, 0, 0), segs=14)
)
ul_blaster_r = _ul_blaster_r | bind(p, "hand_r") | smooth(35) | {m_gun}
ul_blaster_r_glow = join(
  cyl(0.044, 0.06, at=(-0.76, -0.45, 0.84), rot=(90, 0, 0), segs=12),
  cyl(0.044, 0.06, at=(-0.76, -0.45, 0.71), rot=(90, 0, 0), segs=12),
  box(0.06, 0.18, 0.06, at=(-0.84, -0.14, 0.78))
) | bind(p, "hand_r") | {m_glow}
"""
    return HeroConfig(
        hero_id="ultron",
        archetype="normal",
        main_color=gunmetal,
        secondary_color=slate_steel,
        accent_color=crimson_accent,
        skin_color=gunmetal,
        eye_color=crimson_glow,
        eye_emissive=True,
        metallic=0.15,
        roughness=0.52,
        scale=1.02,
        custom_head=True,
        shoulder_pad_scale=1.08,
        gauntlet_scale=1.10,
        boot_scale=1.14,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 6. VENOM (huge)
# ---------------------------------------------------------------------------

def make_venom() -> HeroConfig:
    # Dark midnight-blue/plum-charcoal symbiote (strictly lum >= 0.14, NOT pitch black!)
    # lum(0.16, 0.17, 0.29) = 0.181; lum(0.21, 0.17, 0.32) = 0.199
    symbiote_main = (0.16, 0.17, 0.29)
    symbiote_plum = (0.21, 0.17, 0.32)
    symbiote_white = (0.95, 0.96, 1.00)
    tongue_crimson = (0.88, 0.14, 0.24)
    maw_red = (0.56, 0.12, 0.20)

    m_sym = mat_expr("vn_sym", symbiote_main, metallic=0.14, roughness=0.52)
    m_plum = mat_expr("vn_plm", symbiote_plum, metallic=0.14, roughness=0.52)
    m_white = mat_expr("vn_wht", symbiote_white, metallic=0.04, roughness=0.56)
    m_eye = mat_expr("vn_eye", symbiote_white, emissive=True)
    m_tongue = mat_expr("vn_tng", tongue_crimson, metallic=0.08, roughness=0.52)
    m_maw = mat_expr("vn_maw", maw_red, metallic=0.05, roughness=0.62)

    extra = f"""
# --- CUSTOM HEAD: MONSTROUS SYMBIOTE SKULL, HUGE JAGGED WHITE EYES, FANGS & CURVING TONGUE ---
_vn_skull = join(
  cyl(0.18, 0.36, at=(0, -0.09, 1.80), rot=(18, 0, 0), segs=16),
  icosphere(0.31, 3) | scale(1.00, 1.24, 0.90) | move(0, -0.14, 2.10),
  box(0.46, 0.34, 0.18, at=(0, -0.32, 1.97)) | bevel(all, 0.06, segs=2),
  box(0.42, 0.34, 0.14, at=(0, -0.31, 1.74), rot=(26, 0, 0)) | bevel(all, 0.048, segs=2),
  box(0.10, 0.20, 0.26, at=(0.22, -0.22, 1.86)) | bevel(all, 0.03) | mirror(x)
) | remesh(0.028)
vn_head = _vn_skull | bind(p, "head") | smooth(45) | {m_sym}

vn_maw = box(0.34, 0.24, 0.16, at=(0, -0.28, 1.86)) | bevel(all, 0.04) | bind(p, "head") | smooth(35) | {m_maw}

# HUGE CONTINUOUS SWEEPING JAGGED WHITE PREDATORY EYES (classic McFarlane Venom!)
_vn_eye_l = join(
  # Bold sweeping curved symbiote eye arc from inner brow up & back across temple
  tube(
    [
      (0.055, -0.495, 2.04),
      (0.140, -0.475, 2.11),
      (0.235, -0.405, 2.21),
      (0.290, -0.285, 2.29),
      (0.285, -0.165, 2.34)
    ],
    [0.034, 0.068, 0.074, 0.050, 0.018],
    segs=14
  ),
  # Sharp jagged lower eye flare notch
  tube(
    [(0.115, -0.485, 2.07), (0.215, -0.435, 2.12), (0.285, -0.345, 2.18)],
    [0.042, 0.046, 0.016],
    segs=10
  )
) | remesh(0.018)
vn_eyes = (_vn_eye_l | mirror(x)) | bind(p, "head") | smooth(40) | {m_eye}

# ROWS OF SHARP WHITE FANGS along upper & lower gaping grin!
_vn_fangs_half = join(
  cone(0.028, 0.004, 0.105, at=(0.042, -0.465, 1.89), rot=(180, 0, 0), segs=8),
  cone(0.030, 0.004, 0.115, at=(0.110, -0.445, 1.89), rot=(180, 0, -10), segs=8),
  cone(0.028, 0.004, 0.100, at=(0.172, -0.395, 1.90), rot=(180, 0, -20), segs=8),
  cone(0.026, 0.004, 0.090, at=(0.210, -0.325, 1.91), rot=(180, 0, -28), segs=8),
  cone(0.026, 0.004, 0.095, at=(0.045, -0.445, 1.79), rot=(18, 0, 0), segs=8),
  cone(0.028, 0.004, 0.105, at=(0.112, -0.420, 1.80), rot=(18, 0, -10), segs=8),
  cone(0.026, 0.004, 0.090, at=(0.170, -0.365, 1.82), rot=(16, 0, -20), segs=8)
)
vn_fangs = (_vn_fangs_half | mirror(x)) | bind(p, "head") | smooth(30) | {m_white}

# HUGE CURVING CRIMSON SYMBIOTE TONGUE lolling dramatically out of mouth!
_vn_tongue = tube(
  [
    (0.00, -0.25, 1.85),
    (0.02, -0.44, 1.83),
    (0.06, -0.58, 1.75),
    (0.04, -0.66, 1.63),
    (-0.02, -0.62, 1.54)
  ],
  [0.064, 0.056, 0.046, 0.034, 0.018],
  segs=14
)
vn_tongue = _vn_tongue | bind(p, "head") | smooth(45) | {m_tongue}

# --- MASSIVE HUNCHED SYMBIOTE SHOULDERS + WHIPPING BACK TENDRILS (WILD SILHOUETTE!) ---
_vn_hunch_tendrils = join(
  icosphere(0.32, 2) | scale(1.25, 1.0, 0.92) | move(0.34, 0.04, 1.78) | mirror(x),
  tube([(0.24, 0.14, 1.78), (0.46, 0.18, 2.08), (0.64, 0.10, 2.34), (0.56, -0.04, 2.48)], [0.072, 0.052, 0.036, 0.014], segs=12) | mirror(x),
  tube([(0.44, 0.12, 1.62), (0.74, 0.14, 1.84), (0.90, 0.04, 2.04), (0.86, -0.10, 2.16)], [0.064, 0.046, 0.032, 0.014], segs=12) | mirror(x)
) | remesh(0.030)
vn_tendrils = _vn_hunch_tendrils | bind(p, "chest") | smooth(45) | {m_plum}

# --- ICONIC WHITE CHEST & BACK SPIDER EMBLEM ---
_vn_spider = join(
  icosphere(0.115, 2) | scale(0.95, 0.45, 1.45) | move(0, -0.345, 1.24),
  icosphere(0.082, 2) | scale(1.0, 0.48, 1.05) | move(0, -0.355, 1.43),
  tube([(0.04, -0.35, 1.46), (0.24, -0.34, 1.62), (0.40, -0.26, 1.72)], [0.034, 0.030, 0.022], segs=10) | mirror(x),
  tube([(0.06, -0.35, 1.41), (0.30, -0.32, 1.48), (0.48, -0.22, 1.42)], [0.034, 0.028, 0.020], segs=10) | mirror(x),
  tube([(0.06, -0.34, 1.33), (0.28, -0.31, 1.28), (0.42, -0.22, 1.12)], [0.032, 0.028, 0.020], segs=10) | mirror(x),
  tube([(0.05, -0.33, 1.22), (0.22, -0.30, 1.08), (0.32, -0.22, 0.92)], [0.030, 0.026, 0.018], segs=10) | mirror(x),
  icosphere(0.125, 2) | scale(1.0, 0.42, 1.55) | move(0, 0.31, 1.32),
  tube([(0.05, 0.31, 1.42), (0.30, 0.28, 1.58)], [0.034, 0.022], segs=8) | mirror(x),
  tube([(0.06, 0.31, 1.30), (0.34, 0.26, 1.24)], [0.032, 0.020], segs=8) | mirror(x)
)
vn_spider = _vn_spider | bind(p, "chest") | smooth(35) | {m_white}

# --- GIANT CLAWED HANDS (EXPLICIT SEPARATE L & R - NO mirror(x) DUPLICATION!) ---
_vn_claws_l = join(
  cone(0.052, 0.008, 0.30, at=(0.98, -0.34, 0.46), rot=(148, -14, 0), segs=8),
  cone(0.054, 0.008, 0.32, at=(0.88, -0.38, 0.45), rot=(152, -4, 0), segs=8),
  cone(0.052, 0.008, 0.30, at=(0.78, -0.36, 0.47), rot=(148, 8, 0), segs=8),
  cone(0.050, 0.008, 0.26, at=(0.72, -0.34, 0.62), rot=(118, 28, 0), segs=8)
)
_vn_claws_r = join(
  cone(0.052, 0.008, 0.30, at=(-0.98, -0.34, 0.46), rot=(148, 14, 0), segs=8),
  cone(0.054, 0.008, 0.32, at=(-0.88, -0.38, 0.45), rot=(152, 4, 0), segs=8),
  cone(0.052, 0.008, 0.30, at=(-0.78, -0.36, 0.47), rot=(148, -8, 0), segs=8),
  cone(0.050, 0.008, 0.26, at=(-0.72, -0.34, 0.62), rot=(118, -28, 0), segs=8)
)
vn_claws_l = _vn_claws_l | bind(p, "hand_l") | smooth(35) | {m_plum}
vn_claws_r = _vn_claws_r | bind(p, "hand_r") | smooth(35) | {m_plum}

# Iconic crisp white rectangular patches on the back of Venom's massive hands
vn_patch_l = box(0.10, 0.18, 0.18, at=(1.08, -0.17, 0.70)) | bevel(all, 0.025) | bind(p, "hand_l") | {m_white}
vn_patch_r = box(0.10, 0.18, 0.18, at=(-1.08, -0.17, 0.70)) | bevel(all, 0.025) | bind(p, "hand_r") | {m_white}
"""
    return HeroConfig(
        hero_id="venom",
        archetype="huge",
        main_color=symbiote_main,
        secondary_color=symbiote_plum,
        accent_color=symbiote_main,
        skin_color=symbiote_main,
        eye_color=symbiote_white,
        eye_emissive=True,
        metallic=0.14,
        roughness=0.52,
        custom_head=True,
        shoulder_pad_scale=1.24,
        gauntlet_scale=1.18,
        boot_scale=1.08,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 7. SHADOW REAPER / HELA (robed)
# ---------------------------------------------------------------------------

def make_shadow_reaper() -> HeroConfig:
    emerald_slate = (0.14, 0.29, 0.26)   # Deep emerald-slate Goddess of Death robes (lum=0.24)
    dark_teal = (0.11, 0.40, 0.31)       # Deep dark-emerald cape & layered trim (lum=0.30)
    crown_obsidian = (0.14, 0.24, 0.24)  # Rich obsidian-teal antler headdress (lum=0.21, NOT black!)
    hela_jade = (0.20, 0.94, 0.56)       # Bright emerald-jade runes, eyes & Necrosword!
    pale_skin = (0.87, 0.80, 0.77)

    m_crown = mat_expr("hl_crn", crown_obsidian, metallic=0.14, roughness=0.54)
    m_jade = mat_expr("hl_jad", hela_jade, emissive=True)
    m_jade_mat = mat_expr("hl_jdm", (0.18, 0.78, 0.48), metallic=0.12, roughness=0.54)

    extra = f"""
# --- HUGE MULTI-BRANCHED ANTLER HEADDRESS CROWN (ICONIC 80px HELA SILHOUETTE!) ---
_hl_headdress = join(
  icosphere(0.252, 3) | scale(1.04, 1.06, 0.86) | move(0, 0.02, 1.84),
  box(0.42, 0.14, 0.10, at=(0, -0.19, 1.88), rot=(12, 0, 0)) | bevel(all, 0.025),
  box(0.08, 0.09, 0.13, at=(0, -0.235, 1.82)) | bevel(all, 0.018),
  box(0.08, 0.18, 0.26, at=(0.22, -0.09, 1.72), rot=(0, -8, 12)) | bevel(all, 0.022) | mirror(x),

  # 8 DRAMATIC MULTI-BRANCHED CURVED ANTLER BLADES (4 distinct prongs per side via mirror!)
  tube([(0.09, 0.02, 1.98), (0.15, 0.08, 2.28), (0.22, 0.14, 2.58)], [0.060, 0.044, 0.018], segs=12) | mirror(x),
  tube([(0.16, 0.00, 1.94), (0.34, 0.06, 2.22), (0.49, 0.14, 2.50)], [0.058, 0.042, 0.018], segs=12) | mirror(x),
  tube([(0.20, -0.02, 1.88), (0.45, 0.04, 2.08), (0.66, 0.12, 2.28)], [0.054, 0.038, 0.016], segs=12) | mirror(x),
  tube([(0.21, 0.02, 1.80), (0.44, 0.08, 1.90), (0.62, 0.16, 2.02)], [0.048, 0.034, 0.015], segs=12) | mirror(x),
  tube([(0.34, 0.06, 2.22), (0.28, 0.02, 2.44)], [0.034, 0.014], segs=10) | mirror(x)
) | remesh(0.024)
hl_crown = _hl_headdress | bind(p, "head") | smooth(40) | {m_crown}

hl_crown_glow = join(
  box(0.08, 0.06, 0.09, at=(0, -0.235, 1.92), rot=(0, 45, 0)) | bevel(all, 0.012),
  tube([(-0.22, -0.10, 1.90), (0, -0.22, 1.95), (0.22, -0.10, 1.90)], 0.016, segs=8)
) | bind(p, "head") | {m_jade}

# --- SPIKY EMERALD-SLATE GODDESS ARMOR & GLOWING CHEST VEINS ---
_hl_shoulders = join(
  box(0.28, 0.22, 0.12, at=(0.35, -0.01, 1.42), rot=(0, -32, 0)) | bevel(all, 0.025) | mirror(x),
  cone(0.068, 0.012, 0.24, at=(0.45, 0.02, 1.54), rot=(0, -42, 0), segs=8) | mirror(x)
)
hl_shoulder_fins = _hl_shoulders | bind(p, "chest") | smooth(35) | {m_crown}

hl_chest_veins = join(
  tube([(-0.24, -0.16, 1.36), (0, -0.20, 1.24), (0.24, -0.16, 1.36)], 0.024, segs=10),
  tube([(-0.18, -0.16, 1.18), (0, -0.19, 1.08), (0.18, -0.16, 1.18)], 0.022, segs=10),
  box(0.07, 0.05, 0.56, at=(0, -0.24, 0.52), rot=(14, 0, 0)) | bevel(all, 0.012)
) | bind(p, ["chest", "spine", "hips"]) | {m_jade_mat}

# --- OVERSIZED GLOWING EMERALD NECROSWORD IN RIGHT HAND (hand_r, -X!) ---
# Robed idle pitches arm_r+forearm_r ~68 deg forward (+X rot), so apply rot(-54, -22, 0) in rest pose
# so the massive glowing emerald broadsword towers boldly UP & OUT in idle pose!
_hl_sword_core_local = join(
  cyl(0.044, 0.36, at=(0, 0, -0.04), segs=12),
  icosphere(0.070, 2, at=(0, 0, -0.22)),
  box(0.44, 0.09, 0.11, at=(0, 0, 0.14)) | bevel(all, 0.025),
  cone(0.056, 0.012, 0.18, at=(0.22, 0, 0.22), rot=(0, 28, 0), segs=6) | mirror(x),
  box(0.11, 0.068, 1.02, at=(0, 0, 0.68)) | bevel(all, 0.018)
)
hl_necrosword_core = _hl_sword_core_local | rot(-54, -22, 0) | move(-0.67, -0.17, 0.94) | bind(p, "hand_r") | smooth(35) | {m_crown}

_hl_sword_blade_local = join(
  box(0.28, 0.042, 1.04, at=(0, 0, 0.70)) | bevel(all, 0.016),
  cone(0.160, 0.012, 0.44, at=(0, 0, 1.38), segs=4) | scale(1.0, 0.32, 1.0),
  cone(0.074, 0.012, 0.18, at=(0.15, 0, 0.56), rot=(0, 56, 0), segs=4) | scale(1.0, 0.38, 1.0) | mirror(x),
  cone(0.080, 0.012, 0.20, at=(0.16, 0, 0.92), rot=(0, 52, 0), segs=4) | scale(1.0, 0.38, 1.0) | mirror(x)
) | remesh(0.020)
hl_necrosword_glow = _hl_sword_blade_local | rot(-54, -22, 0) | move(-0.67, -0.17, 0.94) | bind(p, "hand_r") | smooth(30) | {m_jade}

# Conjured glowing emerald Necro-dagger in left hand (hand_l, +X)
_hl_dagger_local = join(
  cyl(0.032, 0.20, at=(0, 0, 0.0), segs=10),
  cone(0.084, 0.010, 0.56, at=(0, 0, 0.35), segs=4) | scale(1.0, 0.35, 1.0)
)
hl_dagger_l = _hl_dagger_local | rot(-44, 24, 0) | move(0.68, -0.17, 0.94) | bind(p, "hand_l") | smooth(30) | {m_jade}
"""
    return HeroConfig(
        hero_id="shadow_reaper",
        archetype="robed",
        main_color=emerald_slate,
        secondary_color=dark_teal,
        accent_color=hela_jade,
        skin_color=pale_skin,
        hair_color=crown_obsidian,
        eye_color=hela_jade,
        eye_emissive=True,
        metallic=0.12,
        roughness=0.56,
        has_cape=True,
        cape_color=(0.11, 0.40, 0.26),
        cape_trim_color=hela_jade,
        high_collar=False,
        cape_width=1.16,
        cape_length=1.04,
        gauntlet_scale=1.06,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 8. MINION DRONE (Custom Bob 1.3.1 Hovering Ultron Sentinel Turret)
# ---------------------------------------------------------------------------

def generate_minion_drone_pipe() -> str:
    """Custom Bob 1.3.1 hovering gunmetal sentinel turret (~0.40m hover, all 5 clips)."""
    m_steel = mat_expr("dr_hull", (0.50, 0.54, 0.60), metallic=0.15, roughness=0.54)
    m_slate = mat_expr("dr_core", (0.26, 0.30, 0.38), metallic=0.14, roughness=0.58)
    m_silver = mat_expr("dr_trim", (0.72, 0.76, 0.82), metallic=0.15, roughness=0.52)
    m_crimson = mat_expr("dr_glow", (1.00, 0.16, 0.18), emissive=True)
    m_hot = mat_expr("dr_hot", (1.00, 0.68, 0.42), emissive=True)

    return f"""# Unit: minion_drone | Custom Hovering Ultron Sentinel Turret (~0.40m hover) | Bob 1.3.1
clips(idle_loop=1.6, walk_loop=0.85, attack=0.75, cast=1.10, death=1.15, once=["attack", "cast", "death"])

rig = skeleton([
  ("root",     (0, 0, 0.0),      (0, 0, 0.40),      0),
  ("hull",     (0, 0, 0.78),     (0, 0, 1.32),      "root"),
  ("cannon_l", (0.46, 0.04, 0.96), (0.46, -0.46, 0.96), "hull"),
  ("fin_l",    (0.24, 0.08, 1.24), (0.48, 0.22, 1.66),  "hull"),
  ("thruster", (0, 0, 0.68),     (0, 0, 0.42),      "hull")
])

_w_idle = sin(2*pi*t/1.6)
_c_idle = cos(2*pi*t/1.6)
_w_walk = sin(2*pi*t/0.85)
_atk_l  = keys(t, [(0, 0), (0.14, -1.0, "out"), (0.30, 0.35, "spring"), (0.75, 0)])
_atk_r  = keys(t, [(0, 0), (0.34, 0), (0.48, -1.0, "out"), (0.64, 0.35, "spring"), (0.75, 0)])
_cast_p = keys(t, [(0, 0), (0.38, 1.0, "out"), (0.72, 1.15), (1.10, 0)])
_dead_p = keys(t, [(0, 0), (0.62, 1.0, "in"), (1.15, 1.0)])

p = (
  pose(rig,
    hull=(3*_w_idle, 4*_c_idle, 10*_c_idle),
    cannon_l=(4*_w_idle, 0, 0),
    cannon_r=(-4*_w_idle, 0, 0),
    fin_l=(0, -5*_w_idle, 0),
    fin_r=(0,  5*_w_idle, 0),
    move=(0, 0, 0.075*_w_idle)
  ) if clip == "idle_loop" else (
  pose(rig,
    hull=(16 + 3*_w_walk, 6*_w_walk, 0),
    cannon_l=(-10, 0, 0),
    cannon_r=(-10, 0, 0),
    fin_l=(14, 0, 0),
    fin_r=(14, 0, 0),
    thruster=(12, 0, 0),
    move=(0, 0, 0.055*_w_walk)
  ) if clip == "walk_loop" else (
  pose(rig,
    hull=(-10*(_atk_l + _atk_r)*0.5, 0, 12*(_atk_l - _atk_r)),
    cannon_l=(26*_atk_l, 0, 0),
    cannon_r=(26*_atk_r, 0, 0),
    fin_l=(-10*_atk_l, 0, 0),
    fin_r=(-10*_atk_r, 0, 0),
    move=(0, 0.12*max(0, -_atk_l - _atk_r), 0.03*(_atk_l + _atk_r))
  ) if clip == "attack" else (
  pose(rig,
    hull=(-14*_cast_p, 0, 0),
    cannon_l=(14*_cast_p, -22*_cast_p, 0),
    cannon_r=(14*_cast_p,  22*_cast_p, 0),
    fin_l=(0, -24*_cast_p, 0),
    fin_r=(0,  24*_cast_p, 0),
    move=(0, -0.06*_cast_p, 0.18*_cast_p)
  ) if clip == "cast" else
  pose(rig,
    hull=(74*_dead_p, 52*_dead_p, 28*_dead_p),
    cannon_l=(-38*_dead_p, 26*_dead_p, 0),
    cannon_r=(32*_dead_p, -28*_dead_p, 0),
    fin_l=(42*_dead_p, 35*_dead_p, 0),
    fin_r=(-34*_dead_p, -30*_dead_p, 0),
    move=(0, 0.18*_dead_p, -0.44*_dead_p)
  )))))

# --- ARMORED SENTINEL CORE HULL (cleanly hovering >= Z=0.40m!) ---
_dr_hull_outer = join(
  icosphere(0.36, 3) | scale(1.06, 1.08, 0.96) | move(0, 0.02, 1.02),
  box(0.68, 0.42, 0.18, at=(0, -0.14, 1.21), rot=(12, 0, 0)) | bevel(all, 0.048, segs=2),
  box(0.16, 0.44, 0.34, at=(0.31, -0.04, 0.96)) | bevel(all, 0.04, segs=2) | mirror(x),
  box(0.46, 0.38, 0.16, at=(0, -0.14, 0.77)) | bevel(all, 0.042, segs=2),
  box(0.44, 0.32, 0.36, at=(0, 0.28, 1.02)) | bevel(all, 0.06, segs=2)
) | remesh(0.026)
dr_hull = _dr_hull_outer | bind(p, "hull") | smooth(35) | {m_steel}

_dr_hull_trim = join(
  box(0.14, 0.56, 0.14, at=(0, 0.04, 1.38), rot=(-10, 0, 0)) | bevel(all, 0.032, segs=2),
  box(0.036, 0.08, 0.14, at=(-0.10, -0.34, 0.80)) | bevel(all, 0.008),
  box(0.036, 0.08, 0.14, at=( 0.00, -0.35, 0.80)) | bevel(all, 0.008),
  box(0.036, 0.08, 0.14, at=( 0.10, -0.34, 0.80)) | bevel(all, 0.008),
  cyl(0.13, 0.16, axis=x, at=(0.38, 0.02, 0.96), segs=16) | mirror(x)
)
dr_trim = _dr_hull_trim | bind(p, "hull") | smooth(35) | {m_silver}

_dr_core = join(
  cyl(0.185, 0.10, at=(0, -0.33, 1.03), rot=(90, 0, 0), segs=20),
  box(0.32, 0.12, 0.13, at=(0, -0.31, 0.80)) | bevel(all, 0.02),
  cyl(0.16, 0.12, at=(0, 0.44, 1.02), rot=(90, 0, 0), segs=16)
)
dr_core = _dr_core | bind(p, "hull") | smooth(30) | {m_slate}

# HUGE GLOWING CRIMSON CYCLOPS OPTIC EYE + jaw slit + rear vent glow!
dr_optic_glow = join(
  icosphere(0.145, 3) | scale(1.12, 0.52, 0.86) | move(0, -0.365, 1.03),
  box(0.24, 0.06, 0.08, at=(0, -0.335, 0.80)),
  cyl(0.10, 0.06, at=(0, 0.47, 1.02), rot=(90, 0, 0), segs=14)
) | bind(p, "hull") | smooth(40) | {m_crimson}

dr_optic_pupil = icosphere(0.056, 2) | scale(1.0, 0.5, 1.0) | move(0, -0.435, 1.03) | bind(p, "hull") | {m_hot}

# --- TWIN CHUNKY SIDE CANNONS (EXPLICIT SEPARATE L & R - NO mirror(x) BLEED!) ---
_dr_can_body_l = join(
  box(0.22, 0.48, 0.24, at=(0.54, -0.02, 0.96)) | bevel(all, 0.04, segs=2),
  cyl(0.052, 0.34, at=(0.54, -0.38, 1.01), rot=(90, 0, 0), segs=14),
  cyl(0.052, 0.34, at=(0.54, -0.38, 0.90), rot=(90, 0, 0), segs=14)
)
_dr_can_body_r = join(
  box(0.22, 0.48, 0.24, at=(-0.54, -0.02, 0.96)) | bevel(all, 0.04, segs=2),
  cyl(0.052, 0.34, at=(-0.54, -0.38, 1.01), rot=(90, 0, 0), segs=14),
  cyl(0.052, 0.34, at=(-0.54, -0.38, 0.90), rot=(90, 0, 0), segs=14)
)
dr_cannon_l = _dr_can_body_l | bind(p, "cannon_l") | smooth(35) | {m_slate}
dr_cannon_r = _dr_can_body_r | bind(p, "cannon_r") | smooth(35) | {m_slate}

_dr_can_shroud_l = join(
  box(0.25, 0.32, 0.14, at=(0.54, -0.08, 1.05)) | bevel(all, 0.028, segs=2),
  cyl(0.070, 0.08, at=(0.54, -0.48, 1.01), rot=(90, 0, 0), segs=14),
  cyl(0.070, 0.08, at=(0.54, -0.48, 0.90), rot=(90, 0, 0), segs=14)
)
_dr_can_shroud_r = join(
  box(0.25, 0.32, 0.14, at=(-0.54, -0.08, 1.05)) | bevel(all, 0.028, segs=2),
  cyl(0.070, 0.08, at=(-0.54, -0.48, 1.01), rot=(90, 0, 0), segs=14),
  cyl(0.070, 0.08, at=(-0.54, -0.48, 0.90), rot=(90, 0, 0), segs=14)
)
dr_shroud_l = _dr_can_shroud_l | bind(p, "cannon_l") | smooth(35) | {m_silver}
dr_shroud_r = _dr_can_shroud_r | bind(p, "cannon_r") | smooth(35) | {m_silver}

_dr_can_glow_l = join(
  cyl(0.044, 0.06, at=(0.54, -0.55, 1.01), rot=(90, 0, 0), segs=12),
  cyl(0.044, 0.06, at=(0.54, -0.55, 0.90), rot=(90, 0, 0), segs=12),
  box(0.05, 0.24, 0.05, at=(0.66, -0.04, 0.96))
)
_dr_can_glow_r = join(
  cyl(0.044, 0.06, at=(-0.54, -0.55, 1.01), rot=(90, 0, 0), segs=12),
  cyl(0.044, 0.06, at=(-0.54, -0.55, 0.90), rot=(90, 0, 0), segs=12),
  box(0.05, 0.24, 0.05, at=(-0.66, -0.04, 0.96))
)
dr_muzzle_l = _dr_can_glow_l | bind(p, "cannon_l") | {m_crimson}
dr_muzzle_r = _dr_can_glow_r | bind(p, "cannon_r") | {m_crimson}

# --- SWEPT TWIN ANTENNA / STABILIZER V-FINS (EXPLICIT SEPARATE L & R!) ---
_dr_fin_l = join(
  tube([(0.22, 0.06, 1.24), (0.38, 0.14, 1.44), (0.50, 0.22, 1.66)], [0.068, 0.054, 0.024], segs=10),
  box(0.09, 0.22, 0.26, at=(0.35, 0.15, 1.42), rot=(-20, -34, 8)) | bevel(all, 0.02)
)
_dr_fin_r = join(
  tube([(-0.22, 0.06, 1.24), (-0.38, 0.14, 1.44), (-0.50, 0.22, 1.66)], [0.068, 0.054, 0.024], segs=10),
  box(0.09, 0.22, 0.26, at=(-0.35, 0.15, 1.42), rot=(-20, 34, -8)) | bevel(all, 0.02)
)
dr_fin_l = _dr_fin_l | bind(p, "fin_l") | smooth(35) | {m_steel}
dr_fin_r = _dr_fin_r | bind(p, "fin_r") | smooth(35) | {m_steel}

dr_fin_tip_l = icosphere(0.036, 2, at=(0.50, 0.22, 1.67)) | bind(p, "fin_l") | {m_crimson}
dr_fin_tip_r = icosphere(0.036, 2, at=(-0.50, 0.22, 1.67)) | bind(p, "fin_r") | {m_crimson}

# --- BOTTOM REPULSOR THRUSTER CONE & HOVER RING (lowest point cleanly at Z=0.40m!) ---
_dr_thrust_metal = join(
  cone(0.24, 0.16, 0.24, at=(0, 0, 0.58), segs=20),
  torus(0.26, 0.038, segs=24) | move(0, 0, 0.49),
  box(0.50, 0.07, 0.07, at=(0, 0, 0.52)) | bevel(all, 0.015),
  box(0.07, 0.50, 0.07, at=(0, 0, 0.52)) | bevel(all, 0.015)
)
dr_thruster = _dr_thrust_metal | bind(p, "thruster") | smooth(35) | {m_slate}

dr_hover_glow = join(
  torus(0.15, 0.034, segs=20) | move(0, 0, 0.435),
  cyl(0.12, 0.04, at=(0, 0, 0.44), segs=16)
) | bind(p, "thruster") | {m_crimson}
"""


def build_minion_drone() -> dict:
    """Compile custom minion_drone.pipe -> assets/models/minion_drone.glb & verify 5 clips."""
    PIPES_DIR.mkdir(parents=True, exist_ok=True)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)

    pipe_path = PIPES_DIR / "minion_drone.pipe"
    glb_path = MODELS_DIR / "minion_drone.glb"

    pipe_src = generate_minion_drone_pipe()
    pipe_path.write_text(pipe_src, encoding="utf-8")

    proc = subprocess.run(
        [BOB_BIN, "eval", "--out", str(glb_path), str(pipe_path)],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        raise RuntimeError(
            f"Bob failed for minion_drone (rc={proc.returncode}):\n"
            f"STDOUT:\n{proc.stdout}\nSTDERR:\n{proc.stderr}"
        )

    info = inspect_glb(glb_path)
    missing = [c for c in REQUIRED_CLIPS if c not in info["animations"]]
    if missing:
        raise RuntimeError(f"minion_drone.glb missing clips: {missing} (got {info['animations']})")

    print(
        f"[OK] {'minion_drone':16s} ({'floating':10s}) -> {glb_path.name} "
        f"({info['bytes']:,} bytes, meshes={info['meshes']}, clips={info['animations']})"
    )
    return info


# ---------------------------------------------------------------------------
# Material, Animation & Bounds Validation Helpers (GLB JSON inspection)
# ---------------------------------------------------------------------------

def audit_glb(glb_path: Path, min_lum: float = 0.12) -> dict:
    """Verify all 5 animation clips (non-empty channels), matte material bounds, non-black colors & Y bounds."""
    raw = glb_path.read_bytes()
    chunk_len, _ = struct.unpack("<II", raw[12:20])
    gltf = json.loads(raw[20 : 20 + chunk_len])

    anims = [a.get("name", "") for a in gltf.get("animations", [])]
    missing = [c for c in REQUIRED_CLIPS if c not in anims]
    empty_anims = [a.get("name", "") for a in gltf.get("animations", []) if not a.get("channels")]

    # Compute overall mesh rest-pose Y min/max from glTF POSITION accessors (Godot Y = Bob Z)
    accessors = gltf.get("accessors", [])
    y_min = float("inf")
    y_max = float("-inf")
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            pos_idx = prim.get("attributes", {}).get("POSITION")
            if pos_idx is not None:
                acc = accessors[pos_idx]
                if "min" in acc and "max" in acc:
                    y_min = min(y_min, acc["min"][1])
                    y_max = max(y_max, acc["max"][1])

    mat_issues: List[str] = []
    for idx, m in enumerate(gltf.get("materials", [])):
        name = m.get("name", f"mat_{idx}")
        emissive = m.get("emissiveFactor", [0, 0, 0])
        is_emissive = any(v > 0.05 for v in emissive)
        pbr = m.get("pbrMetallicRoughness", {})
        metallic = pbr.get("metallicFactor", 0.0)
        roughness = pbr.get("roughnessFactor", 1.0)
        bc = pbr.get("baseColorFactor", [1.0, 1.0, 1.0, 1.0])
        if not is_emissive:
            if metallic > 0.151:
                mat_issues.append(f"{name}: metallic={metallic:.3f}>0.15")
            if roughness < 0.519:
                mat_issues.append(f"{name}: roughness={roughness:.3f}<0.52")
            srgb = [c ** (1.0 / 2.2) if c > 0 else 0.0 for c in bc[:3]]
            lum = 0.299 * srgb[0] + 0.587 * srgb[1] + 0.114 * srgb[2]
            if lum < min_lum - 0.005:
                mat_issues.append(f"{name}: sRGB lum={lum:.3f}<{min_lum}")

    return {
        "name": glb_path.stem,
        "bytes": len(raw),
        "meshes": len(gltf.get("meshes", [])),
        "skins": len(gltf.get("skins", [])),
        "animations": anims,
        "missing_clips": missing,
        "empty_anims": empty_anims,
        "mat_issues": mat_issues,
        "y_min": y_min,
        "y_max": y_max,
    }


# ---------------------------------------------------------------------------
# Combined 80px Black Shape Silhouette + 2x4 Color Preview Sheet Renderer
# ---------------------------------------------------------------------------

def render_unit_png(
    unit_id: str,
    pipe_src: str,
    cam_h: float,
    mid_z: float,
    out_png: Path,
    size: Tuple[int, int] = (512, 512),
) -> None:
    """Render any unit's idle pose (t=0) with transparent background via Bob 1.3.1 --fast."""
    lines = []
    for ln in pipe_src.splitlines():
        if ln.strip().startswith("clips("):
            lines.append('clip = "idle_loop"')
        else:
            lines.append(ln)
    lines.extend([
        f"render(size=({size[0]}, {size[1]}), fast=true, transparent=true)",
        f"camera(({1.38*cam_h:.3f}, {-2.75*cam_h:.3f}, {mid_z + 0.34*cam_h:.3f}), (0, 0, {mid_z:.3f}), fov=34)",
        'world(top=(0.76, 0.86, 0.98), horizon=(0.95, 0.94, 0.92), strength=1.15)',
        'sun(dir=(0.5, 0.9, -1.0), strength=2.4)',
    ])
    render_pipe = PIPES_DIR / f"_render_{unit_id}.pipe"
    render_pipe.write_text("\n".join(lines) + "\n", encoding="utf-8")

    proc = subprocess.run(
        [BOB_BIN, "eval", "-q", "--fast", "--render", str(out_png), str(render_pipe)],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"Bob render failed for {unit_id}:\n{proc.stdout}\n{proc.stderr}")


def render_batch_b_sheet(configs: List[HeroConfig], out_png: Path) -> Path:
    """Generate combined 80px Black Shape Silhouette strip + 2x4 high-res Color Preview sheet."""
    from PIL import Image, ImageDraw

    out_png.parent.mkdir(parents=True, exist_ok=True)
    rendered: List[Tuple[str, str, Image.Image]] = []

    for cfg in configs:
        spec = get_archetype_spec(cfg.archetype)
        H = spec["height"] * cfg.scale
        cam_h = max(H, 2.55) if cfg.hero_id in ("loki", "shadow_reaper", "venom", "thanos") else max(H, 2.20)
        mid_z = 1.24 if cfg.hero_id in ("loki", "shadow_reaper", "venom", "thanos") else (H * 0.52)
        tmp_png = PIPES_DIR / f"_shot_{cfg.hero_id}.png"
        render_unit_png(cfg.hero_id, generate_pipe(cfg), cam_h, mid_z, tmp_png, size=(512, 512))
        img = Image.open(tmp_png).convert("RGBA")
        bbox = img.getbbox()
        if bbox is None:
            raise RuntimeError(f"Empty render for {cfg.hero_id}")
        rendered.append((cfg.hero_id, cfg.archetype, img.crop(bbox)))

    drone_png = PIPES_DIR / "_shot_minion_drone.png"
    render_unit_png("minion_drone", generate_minion_drone_pipe(), cam_h=1.75, mid_z=1.02, out_png=drone_png, size=(512, 512))
    d_img = Image.open(drone_png).convert("RGBA")
    d_bbox = d_img.getbbox()
    if d_bbox is None:
        raise RuntimeError("Empty render for minion_drone")
    rendered.append(("minion_drone", "floating", d_img.crop(d_bbox)))

    sil_h = 80
    sil_cell_w = 165
    cols = 4
    rows = 2
    prev_cell_w = 340
    prev_cell_h = 340
    margin_x = 24
    sheet_w = max(margin_x * 2 + len(rendered) * sil_cell_w, margin_x * 2 + cols * prev_cell_w)
    sil_section_h = 34 + sil_h + 44
    prev_section_h = 34 + rows * (prev_cell_h + 36) + 20
    sheet_h = sil_section_h + prev_section_h

    sheet = Image.new("RGB", (sheet_w, sheet_h), (242, 244, 248))
    draw = ImageDraw.Draw(sheet)

    # --- Top Band: 80px Black Shape Silhouette Test ---
    draw.rectangle([0, 0, sheet_w, sil_section_h], fill=(248, 249, 252))
    draw.text(
        (margin_x, 8),
        "Batch B - 80px Black Shape Silhouette Test (8 Marvel Villains + Ultron Drone)",
        fill=(25, 28, 36),
    )
    sil_start_x = (sheet_w - len(rendered) * sil_cell_w) // 2
    for idx, (uid, arch, crop) in enumerate(rendered):
        cw, ch = crop.size
        scale = sil_h / float(ch)
        nw = max(1, int(round(cw * scale)))
        nh = sil_h
        resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
        alpha = resized.split()[3]
        black = Image.new("RGB", (nw, nh), (0, 0, 0))
        mask = alpha.point(lambda a: 255 if a > 24 else 0)

        cell_x = sil_start_x + idx * sil_cell_w
        cx = cell_x + (sil_cell_w - nw) // 2
        cy = 34
        sheet.paste(black, (cx, cy), mask)
        draw.text((cell_x + 12, 34 + sil_h + 6), f"{uid}\n({arch})", fill=(30, 32, 40))

    draw.line([(0, sil_section_h), (sheet_w, sil_section_h)], fill=(205, 210, 220), width=2)

    # --- Bottom Band: 2x4 High-Res Color Preview Grid ---
    prev_top = sil_section_h + 10
    draw.text((margin_x, prev_top), "Batch B - Full-Color Preview (Bob 1.3.1 --fast, Matte Lighting)", fill=(25, 28, 36))
    grid_start_x = (sheet_w - cols * prev_cell_w) // 2
    grid_top = prev_top + 26

    for idx, (uid, arch, crop) in enumerate(rendered):
        r = idx // cols
        c = idx % cols
        gx = grid_start_x + c * prev_cell_w
        gy = grid_top + r * (prev_cell_h + 36)

        draw.rectangle(
            [gx + 6, gy + 4, gx + prev_cell_w - 6, gy + prev_cell_h + 26],
            fill=(230, 235, 244),
            outline=(200, 208, 222),
            width=1,
        )
        cw, ch = crop.size
        scale = min((prev_cell_w - 28) / float(cw), (prev_cell_h - 18) / float(ch))
        nw, nh = int(round(cw * scale)), int(round(ch * scale))
        resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
        px = gx + (prev_cell_w - nw) // 2
        py = gy + 10 + (prev_cell_h - 18 - nh) // 2
        sheet.paste(resized, (px, py), resized)
        draw.text((gx + 18, gy + prev_cell_h + 4), f"{idx+1}. {uid} [{arch}]", fill=(22, 24, 34))

    sheet.save(out_png)
    return out_png


def main() -> None:
    configs = [
        make_thanos(),
        make_loki(),
        make_magneto(),
        make_doctor_doom(),
        make_ultron(),
        make_venom(),
        make_shadow_reaper(),
    ]

    print("=== Building Batch B (8 Marvel Villains + Drone) with Bob 1.3.1 ===")
    results = []
    for cfg in configs:
        info = build_hero(cfg)
        results.append(info)
    results.append(build_minion_drone())

    print("\n=== Auditing GLB JSON chunks (5 clips + matte/non-black rules + Y bounds) ===")
    all_ok = True
    for r in results:
        p = Path(r["path"])
        min_lum = 0.14 if p.stem == "venom" else 0.12
        audit = audit_glb(p, min_lum=min_lum)
        ok = not audit["missing_clips"] and not audit["empty_anims"] and not audit["mat_issues"]
        status = "PASS" if ok else "WARN"
        if not ok:
            all_ok = False
        print(
            f"[{status}] {audit['name']:16s} | {audit['bytes']:>9,} B | "
            f"meshes={audit['meshes']:2d} | skins={audit['skins']} | "
            f"Y=[{audit['y_min']:.2f}, {audit['y_max']:.2f}] | clips={audit['animations']}"
        )
        if audit["missing_clips"]:
            print(f"       MISSING CLIPS: {audit['missing_clips']}")
        if audit["empty_anims"]:
            print(f"       EMPTY CLIPS: {audit['empty_anims']}")
        if audit["mat_issues"]:
            print(f"       MATERIAL ISSUES: {audit['mat_issues']}")

    print(f"\n=== Rendering 80px Silhouette + Color Preview Sheet -> {SHEET_OUT} ===")
    render_batch_b_sheet(configs, SHEET_OUT)
    print(f"Saved preview sheet: {SHEET_OUT}")
    if not all_ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
