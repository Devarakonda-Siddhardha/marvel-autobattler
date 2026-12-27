"""Build & verify the first 3 prototype heroes using Bob 1.3.1 (tools/bob_v2/archetypes.py):
1. iron_man       (normal)
2. hulk           (huge)
3. doctor_strange (robed)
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

SILHOUETTE_OUT = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/47b0e7df-c494-4b28-aa71-07d2de18ef3b/"
    "step3_silhouettes_3.png"
)
COLOR_PREVIEW_OUT = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/"
    "jetski_remote_agents_3p_devbox/47b0e7df-c494-4b28-aa71-07d2de18ef3b/"
    "step3_preview_3.png"
)


def make_iron_man() -> HeroConfig:
    crimson = (0.78, 0.14, 0.14)
    gold = (0.94, 0.74, 0.18)
    cyan = (0.20, 0.94, 1.00)
    slate = (0.24, 0.28, 0.34)

    gold_mat = mat_expr("im_gold", gold, metallic=0.15, roughness=0.52)
    red_mat = mat_expr("im_red", crimson, metallic=0.14, roughness=0.54)
    slate_mat = mat_expr("im_slate", slate, metallic=0.12, roughness=0.60)
    cyan_glow = mat_expr("im_cyan", cyan, emissive=True)

    extra = f"""
# Big sculpted gold faceplate + brow crest + ear pods on oversized helmet
_im_faceplate = join(
  box(0.32, 0.12, 0.36, at=(0, -0.185, 1.67)) | bevel(all, 0.048, segs=3),
  box(0.24, 0.10, 0.12, at=(0, -0.20, 1.49)) | bevel(all, 0.032, segs=2)
)
im_faceplate = _im_faceplate | bind(p, "head") | smooth(40) | {gold_mat}

_im_crest = join(
  box(0.14, 0.34, 0.10, at=(0, 0.02, 1.94)) | bevel(all, 0.032, segs=2),
  cyl(0.085, 0.06, axis=x, at=(0.235, 0, 1.68)) | mirror(x)
)
im_helmet_crest = _im_crest | bind(p, "head") | smooth(40) | {red_mat}

# Glowing cyan eyes cut clearly across the gold faceplate
_im_eye_l = box(0.088, 0.05, 0.036, at=(0.086, -0.242, 1.71), rot=(0, 0, -10)) | bevel(all, 0.008)
im_eyes = join(_im_eye_l, _im_eye_l | mirror(x)) | bind(p, "head") | {cyan_glow}

# Iconic glowing cyan Arc Reactor + chest armor collar frame
im_arc_frame = cyl(0.115, 0.06, at=(0, -0.195, 1.16), rot=(90, 0, 0)) | bind(p, "chest") | {slate_mat}
im_arc_core = cyl(0.082, 0.075, at=(0, -0.205, 1.16), rot=(90, 0, 0)) | bind(p, "chest") | {cyan_glow}

# Twin angled back flight stabilizer fins & jetpack thrusters (distinct armored silhouette!)
_im_jetpack = join(
  box(0.34, 0.16, 0.34, at=(0, 0.21, 1.16)) | bevel(all, 0.04, segs=2),
  box(0.18, 0.07, 0.30, at=(0.24, 0.26, 1.32), rot=(14, -22, 18)) | bevel(all, 0.02) | mirror(x)
)
im_jetpack = _im_jetpack | bind(p, "chest") | smooth(40) | {red_mat}
im_thrusters = join(
  cyl(0.062, 0.12, at=(0.11, 0.24, 0.97)) | mirror(x)
) | bind(p, "chest") | {cyan_glow}

# Oversized palm repulsor rings & glowing emitters on both gauntlets
im_repulsor_l = cyl(0.072, 0.06, at=(0.69, -0.165, 0.72), rot=(90, 0, 0)) | bind(p, "hand_l") | {cyan_glow}
im_repulsor_r = cyl(0.072, 0.06, at=(-0.69, -0.165, 0.72), rot=(90, 0, 0)) | bind(p, "hand_r") | {cyan_glow}
"""
    return HeroConfig(
        hero_id="iron_man",
        archetype="normal",
        main_color=crimson,
        secondary_color=gold,
        accent_color=gold,
        skin_color=crimson,
        eye_color=cyan,
        eye_emissive=True,
        metallic=0.14,
        roughness=0.54,
        shoulder_pad_scale=1.18,
        gauntlet_scale=1.18,
        boot_scale=1.12,
        extra_pipe=extra,
    )


def make_hulk() -> HeroConfig:
    moss_green = (0.30, 0.66, 0.24)
    purple = (0.44, 0.22, 0.58)
    hair_dark = (0.15, 0.18, 0.22)  # Rich dark charcoal-slate (NOT pure black!)
    belt_purple = (0.34, 0.16, 0.46)
    eye_white = (0.94, 0.98, 0.90)

    hair_mat = mat_expr("hulk_hair", hair_dark, metallic=0.04, roughness=0.78)
    green_mat = mat_expr("hulk_skin", moss_green, metallic=0.04, roughness=0.68)
    purple_mat = mat_expr("hulk_purple", purple, metallic=0.04, roughness=0.76)

    extra = f"""
# Heavy sculpted brow ridge + thick tousled comic hair cap on Hulk's big head
_hulk_hair = join(
  icosphere(0.305, 3) | scale(1.06, 1.04, 0.74) | move(0, 0.02, 2.16),
  box(0.46, 0.24, 0.14, at=(0, -0.16, 2.15), rot=(12, 0, 0)) | bevel(all, 0.045, segs=2),
  box(0.16, 0.14, 0.16, at=(0.24, -0.02, 2.24), rot=(0, -20, 12)) | bevel(all, 0.04) | mirror(x)
) | remesh(0.032)
hulk_hair = _hulk_hair | bind(p, "head") | smooth(45) | {hair_mat}

# Heavy angry brow & broad comic chin
_hulk_brow = join(
  box(0.42, 0.16, 0.10, at=(0, -0.25, 2.09), rot=(8, 0, 0)) | bevel(all, 0.032, segs=2),
  box(0.38, 0.20, 0.18, at=(0, -0.19, 1.80)) | bevel(all, 0.055, segs=2)
)
hulk_face_sculpt = _hulk_brow | bind(p, "head") | smooth(45) | {green_mat}

# Jagged torn-shorts fringe around thighs for unmistakable Hulk silhouette
_tatter_l = join(
  box(0.14, 0.12, 0.18, at=(0.30, -0.14, 0.42), rot=(14, -12, 10)) | bevel(all, 0.025),
  box(0.15, 0.12, 0.16, at=(0.14, -0.18, 0.40), rot=(-8, 10, -8)) | bevel(all, 0.025),
  box(0.14, 0.12, 0.18, at=(0.28, 0.14, 0.41), rot=(-12, -10, 8)) | bevel(all, 0.025)
)
hulk_tatters = join(_tatter_l, _tatter_l | mirror(x)) | bind(p, ["thigh_l", "thigh_r"]) | smooth(35) | {purple_mat}

# Giant knuckle ridges on Hulk's boulder fists
_knuck_l = join(
  icosphere(0.10, 2, at=(0.94, -0.28, 0.72)),
  icosphere(0.10, 2, at=(0.82, -0.30, 0.72))
)
hulk_knuckles = join(_knuck_l, _knuck_l | mirror(x)) | bind(p, ["hand_l", "hand_r"]) | smooth(45) | {green_mat}
"""
    return HeroConfig(
        hero_id="hulk",
        archetype="huge",
        main_color=moss_green,
        secondary_color=purple,
        accent_color=belt_purple,
        skin_color=moss_green,
        hair_color=hair_dark,
        eye_color=eye_white,
        eye_emissive=False,
        metallic=0.04,
        roughness=0.70,
        shoulder_pad_scale=1.18,
        gauntlet_scale=1.22,
        boot_scale=1.12,
        extra_pipe=extra,
    )


def make_doctor_strange() -> HeroConfig:
    sapphire_teal = (0.14, 0.34, 0.56)
    crimson_cloak = (0.76, 0.14, 0.16)
    amber_gold = (0.98, 0.76, 0.22)
    skin = (0.86, 0.68, 0.56)
    hair_slate = (0.18, 0.20, 0.26)
    silver_temple = (0.78, 0.80, 0.86)
    mandala_glow = (1.00, 0.72, 0.16)

    hair_mat = mat_expr("ds_hair", hair_slate, metallic=0.04, roughness=0.75)
    silver_mat = mat_expr("ds_silver", silver_temple, metallic=0.08, roughness=0.60)
    gold_mat = mat_expr("ds_gold", amber_gold, metallic=0.14, roughness=0.54)
    amber_emit = mat_expr("ds_amber", mandala_glow, emissive=True)
    green_eye_emit = mat_expr("ds_time", (0.28, 0.96, 0.45), emissive=True)

    extra = f"""
# Swept-back dark slate hair + iconic silver temples + stylized goatee
_ds_hair = join(
  icosphere(0.248, 3) | scale(1.04, 1.06, 0.80) | move(0, 0.03, 1.88),
  box(0.32, 0.22, 0.12, at=(0, 0.06, 1.98), rot=(-12, 0, 0)) | bevel(all, 0.04, segs=2)
) | remesh(0.025)
ds_hair = _ds_hair | bind(p, "head") | smooth(45) | {hair_mat}

_ds_temples = join(
  box(0.065, 0.16, 0.13, at=(0.225, -0.03, 1.82)) | bevel(all, 0.02) | mirror(x)
)
ds_temples = _ds_temples | bind(p, "head") | smooth(40) | {silver_mat}

_ds_goatee = box(0.11, 0.08, 0.10, at=(0, -0.21, 1.56)) | bevel(all, 0.025)
ds_goatee = _ds_goatee | bind(p, "head") | smooth(40) | {hair_mat}

# Eye of Agamotto amulet on chest
ds_amulet_frame = cyl(0.095, 0.05, at=(0, -0.175, 1.24), rot=(90, 0, 0)) | bind(p, "chest") | {gold_mat}
ds_amulet_gem = cyl(0.052, 0.065, at=(0, -0.185, 1.24), rot=(90, 0, 0)) | bind(p, "chest") | {green_eye_emit}

# Large glowing amber Eldritch Mandalas orbiting both hands (instantly readable at 80px!)
_mandala_shape = join(
  torus(0.24, 0.028, segs=24),
  torus(0.14, 0.020, segs=20),
  box(0.34, 0.34, 0.024) | rot(0, 0, 45) | cut(box(0.27, 0.27, 0.06) | rot(0, 0, 45))
)
ds_mandala_l = _mandala_shape | rot(76, 0, -24) | move(0.76, -0.25, 0.96) | bind(p, "hand_l") | {amber_emit}
ds_mandala_r = _mandala_shape | rot(76, 0, 24) | move(-0.76, -0.25, 0.96) | bind(p, "hand_r") | {amber_emit}
"""
    return HeroConfig(
        hero_id="doctor_strange",
        archetype="robed",
        main_color=sapphire_teal,
        secondary_color=crimson_cloak,
        accent_color=amber_gold,
        skin_color=skin,
        hair_color=hair_slate,
        eye_color=(0.95, 0.96, 1.0),
        eye_emissive=False,
        metallic=0.08,
        roughness=0.66,
        has_cape=True,
        cape_color=crimson_cloak,
        cape_trim_color=amber_gold,
        high_collar=True,
        cape_width=1.22,
        cape_length=1.02,
        gauntlet_scale=1.08,
        extra_pipe=extra,
    )


def main() -> None:
    configs = [make_iron_man(), make_hulk(), make_doctor_strange()]
    results = []
    for cfg in configs:
        info = build_hero(cfg)
        results.append(info)

    print("\nRendering 80px Black Shape Silhouette Test + color preview...")
    render_silhouette_sheet(
        configs,
        out_png=SILHOUETTE_OUT,
        silhouette_height_px=80,
        color_preview_png=COLOR_PREVIEW_OUT,
    )
    print(f"Silhouette test saved: {SILHOUETTE_OUT}")
    print(f"Color preview saved:   {COLOR_PREVIEW_OUT}")


if __name__ == "__main__":
    main()
