"""Build & verify Batch A (7 Marvel Heroes) using Bob 1.3.1 (tools/bob_v2/archetypes.py):
1. spider_man      (small_fast)
2. wolverine       (small_fast)
3. black_panther   (small_fast)
4. captain_america (normal)
5. thor            (normal)
6. scarlet_witch   (robed)
7. storm           (floating)
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from archetypes import (
    HeroConfig,
    build_hero,
    mat_expr,
    render_silhouette_sheet,
)

ART_DIR = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/47b0e7df-c494-4b28-aa71-07d2de18ef3b"
)
SHEET_OUT = ART_DIR / "step3_batch_a_sheet.png"
SIL_TMP = ART_DIR / "_batch_a_sil.png"
PREV_TMP = ART_DIR / "_batch_a_prev.png"


def make_spider_man() -> HeroConfig:
    scarlet = (0.84, 0.14, 0.16)
    cobalt = (0.16, 0.34, 0.78)
    slate = (0.18, 0.21, 0.28)
    white = (0.96, 0.98, 1.00)

    slate_mat = mat_expr("sp_slate", slate, metallic=0.06, roughness=0.64)
    white_mat = mat_expr("sp_white", white, metallic=0.04, roughness=0.52)
    red_mat = mat_expr("sp_red", scarlet, metallic=0.06, roughness=0.60)
    silver_mat = mat_expr("sp_web", (0.78, 0.84, 0.90), metallic=0.14, roughness=0.52)

    # small_fast head: hz=1.44, rx=0.215, ry=0.205, rz=0.235, hy=-0.02
    # hand_l: (0.52, -0.12, 0.68)
    extra = f"""
# Big expressive Spider-Man white masked lenses with bold dark-slate rims
_sp_rim_l = box(0.118, 0.055, 0.095, at=(0.088, -0.205, 1.455), rot=(0, -14, -18)) | bevel(all, 0.022, segs=2)
sp_eye_rims = join(_sp_rim_l, _sp_rim_l | mirror(x)) | bind(p, "head") | smooth(40) | {slate_mat}
_sp_lens_l = box(0.088, 0.065, 0.068, at=(0.088, -0.214, 1.455), rot=(0, -14, -18)) | bevel(all, 0.018, segs=2)
sp_eye_lenses = join(_sp_lens_l, _sp_lens_l | mirror(x)) | bind(p, "head") | smooth(40) | {white_mat}

# Bold chest spider emblem
_sp_spider = join(
  icosphere(0.055, 2) | scale(0.85, 0.55, 1.15) | move(0, -0.155, 0.94),
  box(0.18, 0.03, 0.024, at=(0, -0.155, 0.97), rot=(0, 22, 0)),
  box(0.18, 0.03, 0.024, at=(0, -0.155, 0.97), rot=(0, -22, 0)),
  box(0.17, 0.03, 0.022, at=(0, -0.155, 0.91), rot=(0, -18, 0)),
  box(0.17, 0.03, 0.022, at=(0, -0.155, 0.91), rot=(0, 18, 0))
)
sp_chest_emblem = _sp_spider | bind(p, "chest") | {slate_mat}

# Chunky web-shooter wrist cuffs + red shoulder mantle
_cuff_l = cyl(0.108, 0.075, at=(0.48, -0.10, 0.73), rot=(18, -36, 0), segs=16)
sp_web_cuffs = join(_cuff_l, _cuff_l | mirror(x)) | bind(p, ["forearm_l", "forearm_r"]) | {silver_mat}
_sp_back_emblem = icosphere(0.075, 2) | scale(1.0, 0.45, 1.25) | move(0, 0.135, 0.95)
sp_back_spider = _sp_back_emblem | bind(p, "chest") | {red_mat}
"""
    return HeroConfig(
        hero_id="spider_man",
        archetype="small_fast",
        main_color=scarlet,
        secondary_color=cobalt,
        accent_color=scarlet,
        skin_color=scarlet,
        eye_color=white,
        eye_emissive=True,
        metallic=0.06,
        roughness=0.60,
        shoulder_pad_scale=0.82,
        gauntlet_scale=1.08,
        boot_scale=1.08,
        extra_pipe=extra,
    )


def make_wolverine() -> HeroConfig:
    yellow = (0.94, 0.76, 0.14)
    cobalt = (0.16, 0.36, 0.76)
    navy = (0.16, 0.22, 0.36)  # Rich dark navy (NO pure black!)
    skin = (0.86, 0.68, 0.54)
    crimson = (0.82, 0.16, 0.16)
    claw_silver = (0.86, 0.90, 0.95)

    navy_mat = mat_expr("wolv_navy", navy, metallic=0.06, roughness=0.62)
    skin_mat = mat_expr("wolv_skin", skin, metallic=0.04, roughness=0.68)
    crimson_mat = mat_expr("wolv_red", crimson, metallic=0.08, roughness=0.58)
    claw_mat = mat_expr("wolv_claw", claw_silver, metallic=0.15, roughness=0.52)
    white_mat = mat_expr("wolv_eye", (0.96, 0.98, 1.0), metallic=0.04, roughness=0.52)

    # small_fast: head_z=1.44, hand_l=(0.52, -0.12, 0.68)
    extra = f"""
# HUGE iconic flared Wolverine dark-navy mask wing-ears (instantly readable at 80px!)
_wolv_wing_l = box(0.16, 0.24, 0.26, at=(0.24, -0.02, 1.58), rot=(-18, -28, -14)) | bevel(all, 0.032, segs=2)
_wolv_wing_tip_l = cone(0.095, 0.018, 0.26, at=(0.31, 0.04, 1.72), rot=(-26, -34, 0), segs=12)
wolv_mask_wings = join(_wolv_wing_l, _wolv_wing_tip_l) | mirror(x) | bind(p, "head") | smooth(35) | {navy_mat}

# Exposed lower jaw + fierce white masked eye slits
wolv_jaw = box(0.24, 0.14, 0.14, at=(0, -0.175, 1.32)) | bevel(all, 0.035, segs=2) | bind(p, "head") | smooth(45) | {skin_mat}
_wolv_eye_l = box(0.085, 0.045, 0.045, at=(0.088, -0.215, 1.465), rot=(0, 0, -18)) | bevel(all, 0.01)
wolv_eyes = join(_wolv_eye_l, _wolv_eye_l | mirror(x)) | bind(p, "head") | {white_mat}

# Tiger stripes on chest sides + crimson belt buckle
_stripe_l = join(
  box(0.11, 0.18, 0.045, at=(0.16, -0.04, 0.96), rot=(0, 12, 0)),
  box(0.10, 0.16, 0.042, at=(0.15, -0.04, 0.84), rot=(0, 10, 0))
)
wolv_stripes = join(_stripe_l, _stripe_l | mirror(x)) | bind(p, "chest") | {navy_mat}
wolv_buckle = box(0.13, 0.09, 0.11, at=(0, -0.14, 0.62)) | bevel(all, 0.025) | bind(p, "hips") | {crimson_mat}

# Bare muscular forearms bridging shoulder to cobalt gloves
_bare_arm_l = tube([(0.26, -0.03, 1.04), (0.42, -0.07, 0.83)], [0.082, 0.076], segs=14)
wolv_forearms = join(_bare_arm_l, _bare_arm_l | mirror(x)) | bind(p, ["arm_l", "forearm_l", "arm_r", "forearm_r"]) | smooth(45) | {skin_mat}

# BIG gleaming triple Adamantium claws on BOTH hands (signature 80px silhouette!)
_claws_l = join(
  box(0.022, 0.36, 0.034, at=(0.51, -0.34, 0.63), rot=(16, 0, -10)) | bevel(all, 0.008),
  box(0.022, 0.39, 0.036, at=(0.56, -0.35, 0.64), rot=(16, 0, -10)) | bevel(all, 0.008),
  box(0.022, 0.36, 0.034, at=(0.61, -0.34, 0.63), rot=(16, 0, -10)) | bevel(all, 0.008)
)
_claws_r = join(
  box(0.022, 0.36, 0.034, at=(-0.51, -0.34, 0.63), rot=(16, 0, 10)) | bevel(all, 0.008),
  box(0.022, 0.39, 0.036, at=(-0.56, -0.35, 0.64), rot=(16, 0, 10)) | bevel(all, 0.008),
  box(0.022, 0.36, 0.034, at=(-0.61, -0.34, 0.63), rot=(16, 0, 10)) | bevel(all, 0.008)
)
wolv_claws_l = _claws_l | bind(p, "hand_l") | smooth(30) | {claw_mat}
wolv_claws_r = _claws_r | bind(p, "hand_r") | smooth(30) | {claw_mat}
"""
    return HeroConfig(
        hero_id="wolverine",
        archetype="small_fast",
        main_color=yellow,
        secondary_color=cobalt,
        accent_color=navy,
        skin_color=yellow,
        eye_color=(0.96, 0.98, 1.0),
        eye_emissive=True,
        metallic=0.08,
        roughness=0.62,
        shoulder_pad_scale=1.22,
        gauntlet_scale=1.12,
        boot_scale=1.10,
        extra_pipe=extra,
    )


def make_black_panther() -> HeroConfig:
    # Rich dark slate-indigo (lum >= 0.14 — NO pure black!)
    slate_indigo = (0.19, 0.21, 0.30)
    silver = (0.76, 0.80, 0.88)
    violet_glow = (0.74, 0.32, 1.00)

    indigo_mat = mat_expr("bp_indigo", slate_indigo, metallic=0.12, roughness=0.58)
    silver_mat = mat_expr("bp_silver", silver, metallic=0.15, roughness=0.52)
    violet_emit = mat_expr("bp_violet", violet_glow, emissive=True)

    # small_fast: head_z=1.44, hand_l=(0.52, -0.12, 0.68)
    extra = f"""
# Sharp pointed panther cowl ears (instantly recognizable cat-hero silhouette!)
_bp_ear_l = cone(0.075, 0.015, 0.18, at=(0.155, -0.01, 1.69), rot=(8, -16, 0), segs=12)
bp_ears = join(_bp_ear_l, _bp_ear_l | mirror(x)) | bind(p, "head") | smooth(35) | {indigo_mat}

# Glowing violet kinetic necklace claws around collar
_bp_neck = join(
  torus(0.175, 0.026, segs=22) | move(0, -0.02, 1.13),
  cone(0.028, 0.008, 0.09, at=(0.0, -0.185, 1.09), rot=(165, 0, 0), segs=10),
  cone(0.026, 0.008, 0.085, at=(0.075, -0.168, 1.10), rot=(165, 0, -18), segs=10) | mirror(x),
  cone(0.024, 0.008, 0.08, at=(0.135, -0.130, 1.11), rot=(165, 0, -34), segs=10) | mirror(x)
)
bp_necklace = _bp_neck | bind(p, "chest") | {silver_mat}

# Glowing violet kinetic chest & forearm energy veins
_bp_chest_glow = join(
  box(0.24, 0.04, 0.032, at=(0, -0.155, 0.99), rot=(0, 18, 0)),
  box(0.24, 0.04, 0.032, at=(0, -0.155, 0.99), rot=(0, -18, 0))
)
bp_chest_energy = _bp_chest_glow | bind(p, "chest") | {violet_emit}

# Gleaming silver Vibranium panther claws on both gauntlets
_bp_claws_l = join(
  cone(0.024, 0.006, 0.19, at=(0.50, -0.26, 0.62), rot=(98, 0, -12), segs=10),
  cone(0.025, 0.006, 0.21, at=(0.55, -0.27, 0.63), rot=(98, 0, -12), segs=10),
  cone(0.024, 0.006, 0.19, at=(0.60, -0.26, 0.62), rot=(98, 0, -12), segs=10)
)
_bp_claws_r = join(
  cone(0.024, 0.006, 0.19, at=(-0.50, -0.26, 0.62), rot=(98, 0, 12), segs=10),
  cone(0.025, 0.006, 0.21, at=(-0.55, -0.27, 0.63), rot=(98, 0, 12), segs=10),
  cone(0.024, 0.006, 0.19, at=(-0.60, -0.26, 0.62), rot=(98, 0, 12), segs=10)
)
bp_claws_l = _bp_claws_l | bind(p, "hand_l") | {silver_mat}
bp_claws_r = _bp_claws_r | bind(p, "hand_r") | {silver_mat}
"""
    return HeroConfig(
        hero_id="black_panther",
        archetype="small_fast",
        main_color=slate_indigo,
        secondary_color=silver,
        accent_color=violet_glow,
        skin_color=slate_indigo,
        eye_color=violet_glow,
        eye_emissive=True,
        metallic=0.12,
        roughness=0.58,
        shoulder_pad_scale=1.05,
        gauntlet_scale=1.15,
        boot_scale=1.10,
        extra_pipe=extra,
    )


def make_captain_america() -> HeroConfig:
    cobalt = (0.14, 0.34, 0.78)
    crimson = (0.82, 0.15, 0.16)
    white = (0.94, 0.96, 0.98)
    skin = (0.88, 0.70, 0.56)

    white_mat = mat_expr("cap_white", white, metallic=0.06, roughness=0.58)
    red_mat = mat_expr("cap_red", crimson, metallic=0.10, roughness=0.55)
    blue_mat = mat_expr("cap_blue", cobalt, metallic=0.10, roughness=0.56)
    skin_mat = mat_expr("cap_skin", skin, metallic=0.04, roughness=0.68)

    # normal: head_z=1.69, hand_l=(0.64, -0.07, 0.78), forearm_l=(0.49, -0.03, 1.00)
    extra = f"""
# Exposed lower jaw + helmet wings on sides of Captain America's big head
cap_jaw = box(0.28, 0.16, 0.16, at=(0, -0.185, 1.54)) | bevel(all, 0.04, segs=2) | bind(p, "head") | smooth(45) | {skin_mat}
_cap_wing_l = box(0.06, 0.18, 0.12, at=(0.255, 0.01, 1.76), rot=(-18, 12, -16)) | bevel(all, 0.02)
cap_wings = join(_cap_wing_l, _cap_wing_l | mirror(x)) | bind(p, "head") | {white_mat}
cap_brow_a = box(0.09, 0.04, 0.09, at=(0, -0.228, 1.80)) | bevel(all, 0.012) | bind(p, "head") | {white_mat}

# Bold white chest star + red/white torso stripes
cap_chest_star = cyl(0.115, 0.05, at=(0, -0.195, 1.16), rot=(90, 0, 0), segs=5) | bind(p, "chest") | {white_mat}
_cap_stripe = join(
  box(0.085, 0.05, 0.22, at=(0.0, -0.185, 0.90)) | bevel(all, 0.012),
  box(0.085, 0.05, 0.22, at=(0.13, -0.165, 0.90)) | bevel(all, 0.012) | mirror(x)
)
cap_stripes = _cap_stripe | bind(p, "spine") | {red_mat}

# OVERSIZED iconic circular Vibranium Shield on left arm (unmistakable 80px silhouette!)
_sh_rot = (82, 0, -34)
_sh_pos = (0.76, -0.20, 0.94)
cap_shield_outer = cyl(0.46, 0.055, at=_sh_pos, rot=_sh_rot, segs=32) | bind(p, "forearm_l") | smooth(40) | {red_mat}
cap_shield_white = cyl(0.35, 0.068, at=_sh_pos, rot=_sh_rot, segs=28) | bind(p, "forearm_l") | smooth(40) | {white_mat}
cap_shield_red2 = cyl(0.24, 0.078, at=_sh_pos, rot=_sh_rot, segs=24) | bind(p, "forearm_l") | smooth(40) | {red_mat}
cap_shield_blue = cyl(0.145, 0.088, at=_sh_pos, rot=_sh_rot, segs=20) | bind(p, "forearm_l") | smooth(40) | {blue_mat}
cap_shield_star = cyl(0.095, 0.102, at=_sh_pos, rot=_sh_rot, segs=5) | bind(p, "forearm_l") | {white_mat}
"""
    return HeroConfig(
        hero_id="captain_america",
        archetype="normal",
        main_color=cobalt,
        secondary_color=crimson,
        accent_color=white,
        skin_color=cobalt,
        eye_color=(0.95, 0.96, 1.0),
        eye_emissive=False,
        metallic=0.10,
        roughness=0.56,
        shoulder_pad_scale=1.10,
        gauntlet_scale=1.12,
        boot_scale=1.14,
        extra_pipe=extra,
    )


def make_thor() -> HeroConfig:
    slate_blue = (0.20, 0.28, 0.44)
    silver = (0.76, 0.80, 0.86)
    crimson = (0.78, 0.14, 0.16)
    gold_hair = (0.94, 0.78, 0.28)
    skin = (0.88, 0.70, 0.56)
    leather = (0.46, 0.28, 0.16)

    silver_mat = mat_expr("thor_silver", silver, metallic=0.15, roughness=0.52)
    gold_mat = mat_expr("thor_hair", gold_hair, metallic=0.06, roughness=0.66)
    leather_mat = mat_expr("thor_leather", leather, metallic=0.05, roughness=0.72)
    lightning_emit = mat_expr("thor_bolt", (0.45, 0.92, 1.00), emissive=True)

    # normal: head_z=1.69, hand_r=(-0.64, -0.07, 0.78)
    extra = f"""
# Winged Asgardian silver helm + big sweeping side wings (huge 80px silhouette!)
_thor_helm = join(
  icosphere(0.255, 3) | scale(1.04, 1.02, 0.76) | move(0, 0.01, 1.82),
  box(0.07, 0.08, 0.18, at=(0, -0.22, 1.78)) | bevel(all, 0.015)
) | remesh(0.028)
thor_helm = _thor_helm | bind(p, "head") | smooth(40) | {silver_mat}

_thor_wing_l = join(
  box(0.07, 0.20, 0.34, at=(0.30, 0.02, 1.96), rot=(-16, 24, -18)) | bevel(all, 0.022, segs=2),
  box(0.06, 0.15, 0.24, at=(0.35, 0.06, 2.08), rot=(-22, 28, -20)) | bevel(all, 0.018, segs=2)
)
thor_helm_wings = join(_thor_wing_l, _thor_wing_l | mirror(x)) | bind(p, "head") | smooth(35) | {silver_mat}

# Golden flowing hair & heroic beard
_thor_hair = join(
  box(0.42, 0.22, 0.32, at=(0, 0.12, 1.62)) | bevel(all, 0.06, segs=2),
  box(0.22, 0.12, 0.16, at=(0, -0.205, 1.50)) | bevel(all, 0.04, segs=2)
)
thor_hair_beard = _thor_hair | bind(p, "head") | smooth(45) | {gold_mat}

# Iconic 6 Asgardian silver chest armor discs
_discs = join(
  cyl(0.075, 0.045, at=(0.13, -0.19, 1.24), rot=(90, 0, 0), segs=16) | mirror(x),
  cyl(0.070, 0.045, at=(0.12, -0.195, 1.08), rot=(90, 0, 0), segs=16) | mirror(x),
  cyl(0.065, 0.045, at=(0.10, -0.185, 0.93), rot=(90, 0, 0), segs=16) | mirror(x)
)
thor_chest_discs = _discs | bind(p, "chest") | {silver_mat}

# OVERSIZED gleaming Mjolnir hammer held ready in right hand (signature 80px silhouette!)
_mj_handle = cyl(0.042, 0.56, at=(-0.68, -0.20, 0.84), rot=(72, 0, 12), segs=14)
thor_mjolnir_handle = _mj_handle | bind(p, "hand_r") | {leather_mat}
_mj_head = box(0.26, 0.44, 0.28, at=(-0.74, -0.44, 0.92), rot=(12, 0, 14)) | bevel(all, 0.045, segs=2)
thor_mjolnir_head = _mj_head | bind(p, "hand_r") | smooth(30) | {silver_mat}
_mj_rune = box(0.28, 0.12, 0.12, at=(-0.74, -0.44, 0.92), rot=(12, 0, 14))
thor_mjolnir_glow = _mj_rune | bind(p, "hand_r") | {lightning_emit}
"""
    return HeroConfig(
        hero_id="thor",
        archetype="normal",
        main_color=slate_blue,
        secondary_color=silver,
        accent_color=crimson,
        skin_color=skin,
        hair_color=gold_hair,
        eye_color=(0.45, 0.92, 1.00),
        eye_emissive=True,
        metallic=0.14,
        roughness=0.55,
        has_cape=True,
        cape_color=crimson,
        cape_trim_color=gold_hair,
        high_collar=False,
        cape_width=1.18,
        cape_length=0.96,
        shoulder_pad_scale=1.18,
        gauntlet_scale=1.14,
        boot_scale=1.12,
        extra_pipe=extra,
    )


def make_scarlet_witch() -> HeroConfig:
    scarlet = (0.82, 0.13, 0.18)
    crimson_dark = (0.48, 0.10, 0.18)
    rose_accent = (0.96, 0.34, 0.42)
    skin = (0.90, 0.72, 0.60)
    auburn = (0.42, 0.20, 0.16)
    chaos_glow = (1.00, 0.18, 0.28)

    scarlet_mat = mat_expr("sw_crown", scarlet, metallic=0.12, roughness=0.54)
    hair_mat = mat_expr("sw_hair", auburn, metallic=0.05, roughness=0.70)
    chaos_emit = mat_expr("sw_chaos", chaos_glow, emissive=True)

    # robed: head_z=1.75, hand_l=(0.65, -0.14, 0.96)
    extra = f"""
# Flowing voluminous auburn hair framing Scarlet Witch's big expressive head
_sw_hair = join(
  icosphere(0.255, 3) | scale(1.08, 1.04, 0.88) | move(0, 0.065, 1.86),
  box(0.46, 0.24, 0.46, at=(0, 0.13, 1.58)) | bevel(all, 0.08, segs=2)
) | remesh(0.030)
sw_hair = _sw_hair | bind(p, "head") | smooth(45) | {hair_mat}

# HUGE iconic twin-peaked Scarlet Witch crown tiara (instantly readable at 80px!)
_sw_crown = join(
  box(0.40, 0.08, 0.11, at=(0, -0.215, 1.88)) | bevel(all, 0.022),
  cone(0.095, 0.016, 0.34, at=(0.14, -0.215, 2.04), rot=(-10, -24, 0), segs=12) | mirror(x),
  cone(0.070, 0.014, 0.18, at=(0, -0.225, 1.98), rot=(-8, 0, 0), segs=12)
)
sw_tiara = _sw_crown | bind(p, "head") | smooth(35) | {scarlet_mat}

# Large glowing crimson Chaos Magic energy orbs & swirling hex rings around BOTH hands!
_hex_l = join(
  icosphere(0.165, 2, at=(0.74, -0.22, 0.98)),
  torus(0.24, 0.032, segs=22) | rot(68, 22, -20) | move(0.74, -0.22, 0.98)
)
_hex_r = join(
  icosphere(0.165, 2, at=(-0.74, -0.22, 0.98)),
  torus(0.24, 0.032, segs=22) | rot(68, -22, 20) | move(-0.74, -0.22, 0.98)
)
sw_chaos_l = _hex_l | bind(p, "hand_l") | {chaos_emit}
sw_chaos_r = _hex_r | bind(p, "hand_r") | {chaos_emit}
"""
    return HeroConfig(
        hero_id="scarlet_witch",
        archetype="robed",
        main_color=scarlet,
        secondary_color=crimson_dark,
        accent_color=rose_accent,
        skin_color=skin,
        hair_color=auburn,
        eye_color=chaos_glow,
        eye_emissive=True,
        metallic=0.08,
        roughness=0.64,
        has_cape=True,
        cape_color=crimson_dark,
        cape_trim_color=scarlet,
        high_collar=False,
        cape_width=1.18,
        cape_length=1.00,
        gauntlet_scale=1.08,
        extra_pipe=extra,
    )


def make_storm() -> HeroConfig:
    midnight_violet = (0.24, 0.18, 0.38)  # Rich deep violet (lum >= 0.18, NO pure black!)
    gold = (0.94, 0.76, 0.22)
    cloud_white = (0.94, 0.96, 1.00)
    skin = (0.44, 0.29, 0.22)
    storm_blue = (0.48, 0.90, 1.00)

    white_mat = mat_expr("st_white", cloud_white, metallic=0.04, roughness=0.68)
    gold_mat = mat_expr("st_gold", gold, metallic=0.14, roughness=0.54)
    blue_emit = mat_expr("st_blue", storm_blue, emissive=True)

    # floating: head_z=1.81, hand_l=(0.64, -0.10, 1.10), hover_z=0.30
    extra = f"""
# Big billowing cloud-white flowing hair + golden lightning tiara
_st_hair = join(
  icosphere(0.285, 3) | scale(1.22, 1.14, 0.96) | move(0, 0.05, 1.92),
  icosphere(0.24, 2) | scale(1.18, 0.85, 1.25) | move(0.18, 0.14, 1.72) | mirror(x),
  icosphere(0.26, 2) | scale(1.25, 0.80, 1.15) | move(0, 0.18, 1.66)
) | remesh(0.034)
st_hair = _st_hair | bind(p, "head") | smooth(45) | {white_mat}
st_tiara = join(
  box(0.30, 0.06, 0.065, at=(0, -0.22, 1.94)) | bevel(all, 0.015),
  cone(0.055, 0.012, 0.15, at=(0, -0.23, 2.02), rot=(-8, 0, 0), segs=10)
) | bind(p, "head") | {gold_mat}

# Wide flared white-and-gold wind cape WINGS connecting arms to waist (iconic 80px silhouette!)
_wing_l = loft([
  (0.96, [(0.16, 0.06), (0.38, 0.10), (0.64, 0.06), (0.60, 0.00), (0.16, 0.00)]),
  (1.22, [(0.22, 0.05), (0.58, 0.08), (0.94, 0.02), (0.88, -0.04), (0.22, -0.02)]),
  (1.42, [(0.26, 0.02), (0.54, 0.02), (0.76, -0.06), (0.70, -0.10), (0.24, -0.04)])
], segs=18)
st_wind_wings = join(_wing_l, _wing_l | mirror(x)) | bind(p, ["chest", "arm_l", "forearm_l", "arm_r", "forearm_r"]) | smooth(45) | {white_mat}

# Golden lightning collar & shoulder clasps
st_collar = torus(0.22, 0.036, segs=22) | move(0, 0, 1.48) | bind(p, "chest") | {gold_mat}

# Crackling storm-blue lightning arcs around both outstretched hands
_arc_l = join(
  torus(0.18, 0.026, segs=18) | rot(72, 18, -18) | move(0.70, -0.15, 1.10),
  box(0.04, 0.24, 0.04, at=(0.74, -0.18, 1.24), rot=(22, -24, 14))
)
_arc_r = join(
  torus(0.18, 0.026, segs=18) | rot(72, -18, 18) | move(-0.70, -0.15, 1.10),
  box(0.04, 0.24, 0.04, at=(-0.74, -0.18, 1.24), rot=(22, 24, -14))
)
st_lightning_l = _arc_l | bind(p, "hand_l") | {blue_emit}
st_lightning_r = _arc_r | bind(p, "hand_r") | {blue_emit}
"""
    return HeroConfig(
        hero_id="storm",
        archetype="floating",
        main_color=midnight_violet,
        secondary_color=cloud_white,
        accent_color=gold,
        skin_color=skin,
        hair_color=cloud_white,
        eye_color=storm_blue,
        eye_emissive=True,
        metallic=0.10,
        roughness=0.60,
        has_cape=True,
        cape_color=cloud_white,
        cape_trim_color=gold,
        high_collar=False,
        cape_width=1.28,
        cape_length=0.92,
        shoulder_pad_scale=1.08,
        gauntlet_scale=1.05,
        extra_pipe=extra,
    )


def build_combined_sheet(sil_path: Path, prev_path: Path, out_path: Path) -> None:
    """Stack 80px black silhouettes on top of full-color previews into one clean sheet."""
    from PIL import Image

    sil = Image.open(sil_path).convert("RGB")
    prev = Image.open(prev_path).convert("RGB")
    w = max(sil.width, prev.width)
    # Resize color preview proportionally to fit neatly if huge, keeping crisp readability
    max_w = 1800
    if prev.width > max_w:
        scale = max_w / float(prev.width)
        prev = prev.resize((max_w, int(round(prev.height * scale))), Image.Resampling.LANCZOS)
        w = max(sil.width, prev.width)

    combined = Image.new("RGB", (w, sil.height + prev.height + 16), (242, 244, 248))
    combined.paste(sil, ((w - sil.width) // 2, 0))
    combined.paste(prev, ((w - prev.width) // 2, sil.height + 16))
    combined.save(out_path)
    sil_path.unlink(missing_ok=True)
    prev_path.unlink(missing_ok=True)


def main() -> None:
    configs = [
        make_spider_man(),
        make_wolverine(),
        make_black_panther(),
        make_captain_america(),
        make_thor(),
        make_scarlet_witch(),
        make_storm(),
    ]
    for cfg in configs:
        build_hero(cfg)

    print("\nRendering Batch A 80px silhouettes + color preview sheet...")
    render_silhouette_sheet(
        configs,
        out_png=SIL_TMP,
        silhouette_height_px=80,
        color_preview_png=PREV_TMP,
    )
    build_combined_sheet(SIL_TMP, PREV_TMP, SHEET_OUT)
    print(f"Batch A sheet saved: {SHEET_OUT}")


if __name__ == "__main__":
    main()
