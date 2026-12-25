"""Batch B sculpted comic-hero & sentinel drone models for Skyforge Tactics (Blender 4.0.2).

Builds 8 original assets into assets/models/:
  1. storm.glb        - Gale Matron
  2. thanos.glb       - Overlord Krath
  3. loki.glb         - Trickster Vesh
  4. magneto.glb      - Magnar
  5. doctor_doom.glb  - Iron Regent
  6. ultron.glb       - Cinder Engine
  7. venom.glb        - Gloomfang
  8. minion_drone.glb - Hover Pod

Usage:
  blender --background --python tools/blender/build_batch_b.py
  blender --background --python tools/blender/build_batch_b.py -- --only storm,minion_drone
"""

from __future__ import annotations

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from hero_builder import (  # noqa: E402
    HeroRig,
    _basis_from_dir,
    _set_smooth,
    clear_scene,
    hex_color,
    make_material,
)

PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models")


def _out(unit_id: str) -> str:
    return os.path.join(OUT_DIR, f"{unit_id}.glb")


# ---------------------------------------------------------------------------
# Local Batch B Helpers (workarounds for clean hems, collars & tunic flaps)
# ---------------------------------------------------------------------------

def _add_clean_cape_with_hem(
    rig: HeroRig,
    length: float,
    width_top: float,
    width_bot: float,
    color,
    trim_color,
    clasp: bool = True,
) -> None:
    """Add a cape via HeroRig plus a full-width non-z-fighting bottom hem bar."""
    rig.add_cape(
        length=length,
        width_top=width_top,
        width_bot=width_bot,
        color=color,
        accent_trim=None,
        tattered=False,
        clasp=clasp,
    )
    if trim_color is None:
        return
    d = rig.dims
    s = d["s"]
    y0 = d["chest_back_y"] + 0.02 * s
    z0 = d["shoulder_z"] + 0.02 * s
    l = float(length) * s
    bot_z = max(0.05, z0 - l)
    mid_z = bot_z + l * 0.11
    bot_y = y0 + 0.34 * s
    mid_y = y0 + 0.30 * s
    # Match cape curvature cleanly and sit slightly proud behind/around the hem (zero notch!)
    y_off = 0.018 * s
    rig.add_ribbon(
        "CapeHemClean",
        [(0.0, mid_y + y_off, mid_z), (0.0, bot_y + y_off, bot_z)],
        [width_bot * 0.96 * s, width_bot * 1.02 * s],
        0.044 * s,
        trim_color,
        bone="Cape",
        arch=0.046 * s,
        tattered_bottom=False,
        cols=6,
    )


def _add_clean_tunic_skirt(
    rig: HeroRig,
    length: float,
    color,
    trim_color=None,
) -> None:
    """Split front/side tunic flaps & back panel pushed cleanly forward of the knees."""
    d = rig.dims
    s = d["s"]
    bp = d["bp"]
    z0 = d["pelvis_z"] + 0.03 * s
    l = float(length) * s
    # Full back drape
    rig.add_ribbon(
        "SkirtBack",
        [
            (0.0, bp["hip_d"] * s * 0.96, z0),
            (0.0, bp["hip_d"] * s * 1.38, z0 - l * 0.5),
            (0.0, bp["hip_d"] * s * 1.72, max(0.10, z0 - l)),
        ],
        [bp["hip_w"] * s * 1.95, bp["hip_w"] * s * 2.55, bp["hip_w"] * s * 3.05],
        0.022 * s, color, bone="Pelvis", arch=0.045 * s, cols=4,
    )
    # Left/Right front split coat panels flared clearly ahead of stance knees (zero clip!)
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        pts = [
            (sgn * 0.145 * s, -bp["hip_d"] * s * 1.15, z0),
            (sgn * 0.225 * s, -bp["hip_d"] * s * 1.56, z0 - l * 0.48),
            (sgn * 0.295 * s, -bp["hip_d"] * s * 1.88, max(0.12, z0 - l * 0.92)),
        ]
        rig.add_ribbon(
            f"SkirtFlap_{side}", pts,
            [0.19 * s, 0.23 * s, 0.27 * s],
            0.024 * s, color, bone="Pelvis", arch=-0.022 * s, cols=2,
        )
        if trim_color is not None:
            hem_pts = [
                (
                    pts[-2][0] * 0.22 + pts[-1][0] * 0.78,
                    pts[-2][1] * 0.22 + pts[-1][1] * 0.78,
                    pts[-2][2] * 0.22 + pts[-1][2] * 0.78,
                ),
                pts[-1],
            ]
            rig.add_ribbon(
                f"SkirtHem_{side}", hem_pts,
                [0.265 * s, 0.285 * s],
                0.036 * s, trim_color, bone="Pelvis", arch=-0.022 * s, cols=2,
            )


def _add_curved_collar(
    rig: HeroRig,
    color,
    trim_color,
    height: float = 0.20,
    radius: float = 0.22,
    segs: int = 12,
    start_deg: float = 8.0,
    end_deg: float = 172.0,
    flare: float = 0.09,
    bone: str = "Chest",
    name: str = "CurvedCollar",
) -> None:
    """Build a sculpted curved half-ring armored collar wrapping back & sides of neck."""
    d = rig.dims
    s = d["s"]
    z0 = d["shoulder_z"] + 0.01 * s
    h = height * s
    r0 = radius * s
    r1 = (radius + flare) * s
    thick = 0.026 * s

    bm = bmesh.new()
    bot_in, bot_out, top_in, top_out = [], [], [], []
    for i in range(segs + 1):
        t = i / segs
        ang = math.radians(start_deg + (end_deg - start_deg) * t)
        # Note: angle 90° is +Y (back), 0° is +X (left), 180° is -X (right)
        cx, sy = math.cos(ang), math.sin(ang)
        arch_z = math.sin(t * math.pi) * 0.055 * s
        bot_in.append(bm.verts.new((cx * (r0 - thick * 0.5), sy * (r0 - thick * 0.5), z0)))
        bot_out.append(bm.verts.new((cx * (r0 + thick * 0.5), sy * (r0 + thick * 0.5), z0)))
        top_in.append(bm.verts.new((cx * (r1 - thick * 0.5), sy * (r1 - thick * 0.5) + 0.03 * s, z0 + h + arch_z)))
        top_out.append(bm.verts.new((cx * (r1 + thick * 0.5), sy * (r1 + thick * 0.5) + 0.03 * s, z0 + h + arch_z)))

    for i in range(segs):
        bm.faces.new((bot_in[i], bot_in[i + 1], top_in[i + 1], top_in[i]))
        bm.faces.new((bot_out[i + 1], bot_out[i], top_out[i], top_out[i + 1]))
        bm.faces.new((top_in[i], top_in[i + 1], top_out[i + 1], top_out[i]))
        bm.faces.new((bot_out[i], bot_out[i + 1], bot_in[i + 1], bot_in[i]))
    bm.faces.new((bot_out[0], bot_in[0], top_in[0], top_out[0]))
    bm.faces.new((bot_in[-1], bot_out[-1], top_out[-1], top_in[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = rig._new_obj_from_bm(bm, f"{rig.name}_{name}")
    rig._register(obj, bone, rig.mat(color), smooth=True)

    if trim_color is not None:
        rig.add_torus_part(
            f"{name}Rim", r0 + 0.01 * s, 0.015 * s,
            (0.0, 0.01 * s, z0 + 0.012 * s), trim_color, bone=bone,
            rot=(0.12, 0.0, 0.0), major_segs=18, minor_segs=5,
        )


# ---------------------------------------------------------------------------
# 1. Gale Matron (storm.glb)
# ---------------------------------------------------------------------------

def build_storm() -> dict:
    """Gale Matron: Pearl-white & gold flowing tempest cape, floating silver wind-collar,
    glowing storm-blue eyes & gold circlet, windswept silver-white hair plumes."""
    rig = HeroRig(
        name="storm",
        height=2.0,
        build="mystic",
        stance="mystic",
        palette={
            "primary": hex_color("#EDF2F8"),    # pearl-white armor/bodice
            "secondary": hex_color("#E2B848"),  # royal brushed gold
            "dark": hex_color("#1F2B44"),       # storm-slate undersuit
            "accent": hex_color("#24B8FF"),     # vivid storm-blue glow
            "metal": hex_color("#D2DFEE"),      # floating wind-silver
            "cloth": hex_color("#F5F8FC"),      # flowing pearl-white cape
            "skin": hex_color("#784E37"),       # warm bronze complexion
            "glow_strength": 3.4,
        },
    )
    rig.build_base_body(
        armor_style="robe",
        chest_plate=True,
        abs_plates=False,
        belt=True,
        shoulder_style="winged",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="bare",
        bare_arms=False,
        belt_color="secondary",
        boot_color="secondary",
        gauntlet_color="secondary",
        head_color="skin",
    )
    rig.add_visor_or_eyes(style="glow_eyes", color="accent")

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    # Gold brow circlet + centered storm-blue diamond crest
    rig.add_torus_part(
        "GoldCirclet", hr * 1.04, 0.014 * s,
        (0.0, -0.006 * s, hz + hr * 0.44),
        "secondary", bone="Head", rot=(0.12, 0.0, 0.0), major_segs=18, minor_segs=5,
    )
    rig.add_poly_plate(
        "CircletCrest",
        [(0.0, 0.072 * s), (0.036 * s, 0.0), (0.0, -0.036 * s), (-0.036 * s, 0.0)],
        0.016 * s, (0.0, -hr * 0.99, hz + hr * 0.56),
        "accent", bone="Head", rot=(-0.10, 0.0, 0.0), bevel=0.003 * s,
    )
    for sgn, sd in ((1.0, "L"), (-1.0, "R")):
        rig.add_poly_plate(
            f"CircletWing_{sd}",
            [(sgn * 0.02 * s, 0.0), (sgn * 0.11 * s, 0.05 * s), (sgn * 0.08 * s, 0.09 * s), (0.0, 0.04 * s)],
            0.014 * s, (sgn * hr * 0.65, -hr * 0.54, hz + hr * 0.46),
            "secondary", bone="Head", rot=(0.0, 0.0, sgn * 0.48), bevel=0.002 * s,
        )

    # Windswept pearl-white hair cap & sweeping back locks
    rig.add_sphere_part(
        "HairCap", hr * 1.07, (0.0, hr * 0.16, hz + hr * 0.28),
        "cloth", bone="Head", scale=(1.04, 1.15, 0.98), segs=12, rings=7,
    )
    for i, ox in enumerate((-0.07, 0.0, 0.07)):
        pts = [
            (ox * s, hr * 0.35, hz + hr * 0.62),
            (ox * 1.35 * s, hr * 1.25, hz + hr * 0.38 - abs(ox) * 0.2),
            (ox * 1.75 * s, hr * 2.05, hz - hr * 0.05),
            (ox * 1.95 * s, hr * 2.40, hz - hr * 0.60),
        ]
        rig.add_ribbon(
            f"HairLock_{i}", pts,
            [0.105 * s, 0.12 * s, 0.085 * s, 0.032 * s],
            0.020 * s, "cloth", bone="Head", arch=0.016 * s, cols=2,
        )

    # Sleek floating silver wind-collar curving around shoulders & behind neck
    _add_curved_collar(rig, color="metal", trim_color="secondary", height=0.22, radius=0.23, flare=0.11, name="WindCollar")
    rig.add_torus_part(
        "WindCollarRing", 0.30 * s, 0.013 * s,
        (0.0, 0.07 * s, d["shoulder_z"] + 0.10 * s),
        "metal", bone="Chest", rot=(0.32, 0.0, 0.0), major_segs=20, minor_segs=5,
    )
    rig.add_torus_part(
        "WindCollarHalo", 0.42 * s, 0.009 * s,
        (0.0, 0.19 * s, d["head_z"] + 0.08 * s),
        "accent", bone="Chest", rot=(1.32, 0.10, 0.0), major_segs=22, minor_segs=5,
    )
    for sgn, side in ((1.0, "L"), (-1.0, "R")):
        rig.add_poly_plate(
            f"WindVane_{side}",
            [(0.0, 0.0), (sgn * 0.15 * s, 0.12 * s), (sgn * 0.11 * s, 0.27 * s), (sgn * 0.03 * s, 0.14 * s)],
            0.016 * s, (sgn * 0.29 * s, 0.14 * s, d["shoulder_z"] + 0.14 * s),
            "metal", bone="Chest", rot=(-0.22, sgn * 0.25, -sgn * 0.18), bevel=0.003 * s,
        )

    _add_clean_tunic_skirt(rig, length=0.72, color="dark", trim_color="secondary")
    _add_clean_cape_with_hem(rig, length=1.28, width_top=0.48, width_bot=1.02, color="cloth", trim_color="secondary", clasp=True)
    # Clean centered storm diamond crest right on front sternum
    diamond_pts = [(0.0, 0.098 * s), (0.068 * s, 0.0), (0.0, -0.098 * s), (-0.068 * s, 0.0)]
    rig.add_poly_plate(
        "EmblemFrame", [(x * 1.18, z * 1.18) for x, z in diamond_pts], 0.022 * s,
        (0.0, d["chest_front_y"] - 0.070 * s, d["chest_z"] + 0.035 * s),
        "secondary", bone="Chest", rot=(0.12, 0.0, 0.0),
    )
    rig.add_poly_plate(
        "EmblemCore", diamond_pts, 0.028 * s,
        (0.0, d["chest_front_y"] - 0.078 * s, d["chest_z"] + 0.035 * s),
        "accent", bone="Chest", rot=(0.12, 0.0, 0.0),
    )
    rig.add_aura_orbs(side="both", radius=0.066, count=2, color="accent")
    rig.add_floating_shards(count=4, radius=0.58, height_offset=0.14, color="accent", shape="crystal")

    return rig.finalize_and_export(_out("storm"), anim_style="mystic")


# ---------------------------------------------------------------------------
# 2. Overlord Krath (thanos.glb)
# ---------------------------------------------------------------------------

def build_thanos() -> dict:
    """Overlord Krath: Towering royal-violet cosmic warlord in gold-trimmed obsidian
    battle armor, spiked crown helm, oversized golden void-gauntlet with cosmic cores."""
    rig = HeroRig(
        name="thanos",
        height=2.32,
        build="colossus",
        stance="heavy",
        palette={
            "primary": hex_color("#342E4C"),    # lit deep obsidian-indigo armor
            "secondary": hex_color("#E6B940"),  # imperial burnished gold
            "dark": hex_color("#1A1726"),       # dark slate undersuit
            "accent": hex_color("#9F2BFF"),     # cosmic royal-violet glow
            "metal": hex_color("#CFA03E"),      # antique gold-bronze
            "cloth": hex_color("#5E1B75"),      # royal violet war-sash
            "skin": hex_color("#734898"),       # royal-violet titan skin
            "glow_strength": 3.4,
        },
    )
    rig.build_base_body(
        armor_style="plated",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="pauldron",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="helmet",
        skirt_tassets=True,
        belt_color="secondary",
        boot_color="primary",
        gauntlet_color="primary",
        head_color="skin",
    )
    rig.add_visor_or_eyes(style="angry_eyes", color="accent")

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    # Seamless spiked gold crown helm (zero floating rings!)
    rig.add_torus_part(
        "CrownBand", hr * 1.06, 0.022 * s,
        (0.0, -0.01 * s, hz + hr * 0.44),
        "secondary", bone="Head", rot=(0.14, 0.0, 0.0), major_segs=18, minor_segs=5,
    )
    crown_pts = [
        (-hr * 0.96, 0.0), (-hr * 1.08, hr * 0.78), (-hr * 0.56, hr * 0.40),
        (-hr * 0.36, hr * 0.98), (0.0, hr * 1.28), (hr * 0.36, hr * 0.98),
        (hr * 0.56, hr * 0.40), (hr * 1.08, hr * 0.78), (hr * 0.96, 0.0),
    ]
    rig.add_poly_plate(
        "WarlordCrown", crown_pts, 0.028 * s,
        (0.0, -hr * 0.78, hz + hr * 0.38),
        "secondary", bone="Head", rot=(-0.18, 0.0, 0.0), bevel=0.005 * s,
    )
    rig.add_sphere_part(
        "CrownVoidGem", 0.032 * s, (0.0, -hr * 0.90, hz + hr * 0.74),
        "accent", bone="Head", scale=(0.85, 0.5, 1.3), segs=8, rings=6,
    )
    # Side gold crown-helm horns cleanly anchored to the crown band
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_cone_part(
            f"CrownHorn_{side}", 0.044 * s, 0.008 * s, 0.28 * s,
            (sgn * hr * 0.92, -hr * 0.16, hz + hr * 0.92),
            "secondary", bone="Head", rot=(-0.22, sgn * 0.38, 0.0), segs=8,
        )

    # Extra gold pauldron spikes + sleek curved obsidian/gold gorget collar
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        sh = d[f"shoulder_{side.lower()}"]
        rig.add_cone_part(
            f"PauldronSpike_{side}", 0.036 * s, 0.006 * s, 0.18 * s,
            sh + Vector((sgn * 0.12 * s, -0.02 * s, 0.15 * s)),
            "secondary", bone=f"Arm{side}", rot=(0.0, sgn * 0.56, 0.0), segs=6,
        )
        # Gold knee rim accents for richer leg readability
        kn = d[f"knee_{side.lower()}"]
        rig.add_sculpted_box(
            f"KneeGold_{side}", (d["bp"]["shin_r"] * s * 1.62, 0.026 * s, 0.032 * s),
            kn + Vector((0.0, -d["bp"]["shin_r"] * s * 1.08, 0.045 * s)),
            "secondary", bone=f"Shin{side}", bevel=0.005 * s,
        )

    _add_curved_collar(rig, color="primary", trim_color="secondary", height=0.18, radius=0.25, flare=0.08, name="GorgetCollar")
    rig.add_chest_emblem(shape="hex", color="accent", frame_color="secondary", scale=1.22)
    rig.add_sash(color="cloth", trim_color="secondary", tattered=False, length=0.48)

    # Oversized Golden Void-Gauntlet on Left Arm (ForearmL)
    gold_gaunt = make_material(
        "thanos_VoidGauntletGold", hex_color("#F2C23B"),
        metallic=0.92, roughness=0.20,
    )
    el = d["elbow_l"]
    ha = d["hand_l"]
    fore_dir = (ha - el).normalized()
    basis = _basis_from_dir(fore_dir)
    rig.add_segment_limb(
        "VoidBracer", el + fore_dir * (0.04 * s), ha - fore_dir * (0.02 * s),
        d["bp"]["forearm_r"] * s * 1.36, d["bp"]["forearm_r"] * s * 1.24,
        gold_gaunt, bone="ForearmL", segs=10, bulge=1.08,
    )
    rig.add_torus_part(
        "VoidCuffRim", d["bp"]["forearm_r"] * s * 1.36, 0.024 * s,
        el + fore_dir * (0.07 * s), "secondary", bone="ForearmL",
        rot=basis.to_euler(), major_segs=14, minor_segs=6,
    )
    fist_r = d["bp"]["fist_r"] * s * 1.22
    fist_center = ha + fore_dir * (0.03 * s)
    rig.add_sculpted_box(
        "VoidFist", (fist_r * 1.56, fist_r * 1.82, fist_r * 1.56),
        fist_center, gold_gaunt, bone="ForearmL",
        rot=(0.15, 0.14, 0.0), bevel=fist_r * 0.28, bevel_segs=2,
    )

    # 5 Distinct Glowing Cosmic Cores clearly mounted OUTSIDE the front/outer faces of VoidFist!
    core_colors = [
        ("Ruby", "#FF2444"),
        ("Azure", "#1AA8FF"),
        ("Emerald", "#18EE66"),
        ("Amber", "#FF9A0C"),
        ("Violet", "#B83BFF"),
    ]
    # Note: character faces -Y and Left hand is +X! Put central gem on front-outer corner (-Y, +X)
    # and knuckle gems arrayed clearly proud of the front (-Y) and outer (+X) faces!
    hx_half = fist_r * 0.78
    hy_half = fist_r * 0.91
    gem_offsets = [
        Vector((-hx_half * 0.58, -hy_half - 0.015 * s, fist_r * 0.36)),   # front knuckle 1 (Ruby)
        Vector((hx_half * 0.08, -hy_half - 0.018 * s, fist_r * 0.42)),    # front knuckle 2 (Azure)
        Vector((hx_half * 0.72, -hy_half - 0.012 * s, fist_r * 0.32)),    # front knuckle 3 (Emerald)
        Vector((hx_half + 0.015 * s, -hy_half * 0.28, fist_r * 0.30)),    # outer knuckle 4 (Amber)
        Vector((hx_half + 0.022 * s, -hy_half * 0.18, -fist_r * 0.10)),   # central back-of-hand Void Core (Violet)
    ]
    for idx, ((cname, hex_c), off) in enumerate(zip(core_colors, gem_offsets)):
        gmat = make_material(
            f"thanos_Core_{cname}", hex_color(hex_c),
            metallic=0.05, roughness=0.14,
            emission=hex_color(hex_c), emission_strength=3.8,
        )
        radius = (0.044 if idx == 4 else 0.029) * s
        pos = fist_center + off
        rig.add_sphere_part(
            f"VoidBezel_{cname}", radius * 1.28, pos - off.normalized() * (0.012 * s),
            "dark", bone="ForearmL", segs=8, rings=6,
        )
        rig.add_sphere_part(
            f"VoidCore_{cname}", radius, pos,
            gmat, bone="ForearmL", segs=8, rings=6,
        )

    # Orbiting cosmic motes around the void-gauntlet
    rig.add_aura_orbs(side="L", radius=0.046, count=2, color="accent")

    return rig.finalize_and_export(_out("thanos"), anim_style="heavy")


# ---------------------------------------------------------------------------
# 3. Trickster Vesh (loki.glb)
# ---------------------------------------------------------------------------

def build_loki() -> dict:
    """Trickster Vesh: Emerald & gold layered sorcerer tunic, dramatic curved twin-horn
    gold crown, glowing emerald illusion scepter (staff)."""
    rig = HeroRig(
        name="loki",
        height=2.02,
        build="mystic",
        stance="mystic",
        palette={
            "primary": hex_color("#0F6E40"),    # rich emerald tunic
            "secondary": hex_color("#E6BC48"),  # bright regal gold
            "dark": hex_color("#12231B"),       # pine-obsidian leather
            "accent": hex_color("#14E84E"),     # vivid emerald glow
            "metal": hex_color("#E7C560"),      # polished gold-brass
            "cloth": hex_color("#0A4E2E"),      # deep emerald cloak
            "skin": hex_color("#E2C5B0"),       # fair sorcerer skin
            "glow_strength": 3.2,
        },
    )
    rig.build_base_body(
        armor_style="coat",
        chest_plate=True,
        abs_plates=False,
        belt=True,
        shoulder_style="layered",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="cowl",
        belt_color="secondary",
        boot_color="dark",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="glow_eyes", color="accent")

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    # Fitted gold brow crown circlet with central chevron crest
    rig.add_torus_part(
        "CrownBand", hr * 1.04, 0.018 * s,
        (0.0, -0.01 * s, hz + hr * 0.42),
        "secondary", bone="Head", rot=(0.14, 0.0, 0.0), major_segs=18, minor_segs=5,
    )
    rig.add_poly_plate(
        "CrownFront",
        [(-hr * 0.72, 0.0), (-hr * 0.30, hr * 0.42), (0.0, hr * 0.72),
         (hr * 0.30, hr * 0.42), (hr * 0.72, 0.0), (0.0, -hr * 0.16)],
        0.022 * s, (0.0, -hr * 0.90, hz + hr * 0.42),
        "secondary", bone="Head", rot=(-0.18, 0.0, 0.0), bevel=0.004 * s,
    )
    rig.add_sphere_part(
        "CrownGem", 0.024 * s, (0.0, -hr * 0.98, hz + hr * 0.62),
        "accent", bone="Head", scale=(0.8, 0.5, 1.3), segs=8, rings=6,
    )

    # Dramatic curved twin-horn gold crown sculpted via tapered loft rings
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        horn_rings = [
            {"c": (sgn * hr * 0.74, -hr * 0.44, hz + hr * 0.64), "rx": 0.044 * s, "ry": 0.038 * s, "rot": (-0.35, sgn * 0.45, 0.0)},
            {"c": (sgn * hr * 1.24, -hr * 0.24, hz + hr * 1.20), "rx": 0.036 * s, "ry": 0.032 * s, "rot": (-0.15, sgn * 0.58, 0.0)},
            {"c": (sgn * hr * 1.62, -hr * 0.08, hz + hr * 1.98), "rx": 0.028 * s, "ry": 0.025 * s, "rot": (0.28, sgn * 0.42, 0.0)},
            {"c": (sgn * hr * 1.66, -hr * 0.46, hz + hr * 2.74), "rx": 0.019 * s, "ry": 0.017 * s, "rot": (0.58, sgn * 0.14, 0.0)},
            {"c": (sgn * hr * 1.44, -hr * 0.94, hz + hr * 3.22), "rx": 0.006 * s, "ry": 0.006 * s, "rot": (0.85, -sgn * 0.18, 0.0)},
        ]
        rig.add_loft(f"CurvedHorn_{side}", horn_rings, "secondary", bone="Head", segs=8)

    _add_curved_collar(rig, color="primary", trim_color="secondary", height=0.16, radius=0.20, flare=0.07, name="SorcererCollar")
    _add_clean_tunic_skirt(rig, length=0.80, color="primary", trim_color="secondary")
    _add_clean_cape_with_hem(rig, length=1.24, width_top=0.44, width_bot=0.90, color="cloth", trim_color="secondary", clasp=True)
    rig.add_chest_emblem(shape="diamond", color="accent", frame_color="secondary", scale=1.08)

    rig.add_ribbon(
        "BackHair",
        [(0.0, hr * 0.78, hz + hr * 0.12), (0.0, hr * 1.05, hz - hr * 0.65), (0.0, hr * 1.15, hz - hr * 1.25)],
        [0.19 * s, 0.21 * s, 0.15 * s], 0.026 * s, "dark", bone="Head", arch=0.02 * s, cols=2,
    )

    # Glowing emerald illusion scepter (balanced length=1.18 so orb frames shoulder/horns!)
    staff_len = 1.18
    rig.add_hammer_or_axe(
        side="R", style="staff", length=staff_len,
        color="secondary", head_color="metal", glow_color="accent",
    )
    tilt_x, tilt_y = -0.15, -0.18
    rot_m = Euler((tilt_x, tilt_y, 0.0)).to_matrix()
    axis = rot_m @ Vector((0.0, 0.0, 1.0))
    top_pt = d["hand_r"] + axis * (staff_len * s * 0.76)
    for sgn, sd in ((1.0, "L"), (-1.0, "R")):
        prong_off = rot_m @ Vector((sgn * 0.14 * s, 0.0, 0.16 * s))
        rig.add_cone_part(
            f"StaffProng_{sd}", 0.026 * s, 0.005 * s, 0.22 * s,
            top_pt + prong_off, "secondary", bone="WeaponR",
            rot=(tilt_x, tilt_y - sgn * 0.26, 0.0), segs=6,
        )

    rig.add_aura_orbs(side="L", radius=0.062, count=2, color="accent")

    return rig.finalize_and_export(_out("loki"), anim_style="mystic")


# ---------------------------------------------------------------------------
# 4. Magnar (magneto.glb)
# ---------------------------------------------------------------------------

def build_magneto() -> dict:
    """Magnar: Deep crimson & imperial violet armored mantle, sweeping cape,
    open-faced crested helm, orbiting levitating steel shards."""
    rig = HeroRig(
        name="magneto",
        height=2.04,
        build="armored",
        stance="mystic",
        palette={
            "primary": hex_color("#921834"),    # deep crimson armor
            "secondary": hex_color("#6C2596"),  # imperial violet mantle/trim
            "dark": hex_color("#1C1226"),       # dark plum undersuit
            "accent": hex_color("#CC2EFF"),     # vivid magenta-violet magnetic pulse
            "metal": hex_color("#C6D2E2"),      # levitating polished steel
            "cloth": hex_color("#5E1B86"),      # sweeping imperial violet cape
            "skin": hex_color("#D8B29A"),       # stern open-faced visage
            "glow_strength": 3.4,
        },
    )
    rig.build_base_body(
        armor_style="plated",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="layered",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="bare",
        skirt_tassets=True,
        belt_color="secondary",
        boot_color="secondary",
        gauntlet_color="secondary",
        head_color="skin",
    )
    rig.add_visor_or_eyes(style="angry_eyes", color="accent")

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    # Open-faced crested sovereign helm (brow raised cleanly so glowing eyes pop!)
    rig.add_sphere_part(
        "HelmDome", hr * 1.12, (0.0, hr * 0.14, hz + hr * 0.28),
        "primary", bone="Head", scale=(1.06, 1.16, 0.94), segs=12, rings=7,
    )
    rig.add_sculpted_box(
        "HelmBrowArch", (hr * 1.66, hr * 0.68, hr * 0.20),
        (0.0, -hr * 0.54, hz + hr * 0.50),
        "primary", bone="Head", rot=(-0.20, 0.0, 0.0), bevel=0.008 * s, curve_y=0.075 * s,
    )
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_sculpted_box(
            f"HelmCheek_{side}", (hr * 0.28, hr * 0.74, hr * 0.88),
            (sgn * hr * 0.78, -hr * 0.34, hz - hr * 0.10),
            "primary", bone="Head", rot=(0.18, sgn * 0.16, -sgn * 0.28), bevel=0.006 * s,
        )
        rig.add_sculpted_box(
            f"HelmTrim_{side}", (hr * 0.14, hr * 0.54, hr * 0.62),
            (sgn * hr * 0.68, -hr * 0.64, hz - hr * 0.06),
            "secondary", bone="Head", rot=(0.22, sgn * 0.22, -sgn * 0.34), bevel=0.004 * s,
        )
    rig.add_crown_or_horns(style="crest", color="secondary", scale=1.08)

    _add_curved_collar(rig, color="secondary", trim_color="primary", height=0.22, radius=0.24, flare=0.10, name="MantleCollar")
    _add_clean_cape_with_hem(rig, length=1.30, width_top=0.52, width_bot=1.02, color="cloth", trim_color="primary", clasp=True)
    # Clean raised magnetic chevron emblem proud of chest plate
    chev_pts = [(-0.095 * s, 0.048 * s), (0.0, -0.022 * s), (0.095 * s, 0.048 * s),
                (0.095 * s, 0.0), (0.0, -0.078 * s), (-0.095 * s, 0.0)]
    rig.add_poly_plate(
        "EmblemChevronFrame", [(x * 1.15, z * 1.15) for x, z in chev_pts], 0.024 * s,
        (0.0, d["chest_front_y"] - 0.078 * s, d["chest_z"] + 0.04 * s),
        "secondary", bone="Chest", rot=(0.12, 0.0, 0.0),
    )
    rig.add_poly_plate(
        "EmblemChevronCore", chev_pts, 0.028 * s,
        (0.0, d["chest_front_y"] - 0.086 * s, d["chest_z"] + 0.04 * s),
        "metal", bone="Chest", rot=(0.12, 0.0, 0.0),
    )
    rig.add_arcane_rings(location="wrists", count=1, radius=0.17, color="accent")
    rig.add_floating_shards(count=8, radius=0.64, height_offset=0.08, color="metal", shape="crystal")

    return rig.finalize_and_export(_out("magneto"), anim_style="mystic")


# ---------------------------------------------------------------------------
# 5. Iron Regent (doctor_doom.glb)
# ---------------------------------------------------------------------------

def build_doctor_doom() -> dict:
    """Iron Regent: Forest-emerald hooded war-cloak over gunmetal steel plate armor,
    riveted iron mask with glowing green slit eyes, twin gold cloak clasps, emerald aura orbs."""
    rig = HeroRig(
        name="doctor_doom",
        height=2.08,
        build="armored",
        stance="heavy",
        palette={
            "primary": hex_color("#5E6A75"),    # gunmetal steel plate armor
            "secondary": hex_color("#8C99A6"),  # brushed iron highlights
            "dark": hex_color("#21272E"),       # dark steel undersuit
            "accent": hex_color("#18E838"),     # vivid emerald arcane energy
            "metal": hex_color("#788592"),      # forged iron
            "cloth": hex_color("#125E34"),      # forest-emerald war-cloak
            "glow_strength": 3.2,
        },
    )
    rig.build_base_body(
        armor_style="plated",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="pauldron",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="helmet",
        skirt_tassets=True,
        belt_color="cloth",
        boot_color="primary",
        gauntlet_color="primary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="slit", color="accent")

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    gold_mat = make_material(
        "doctor_doom_ClaspGold", hex_color("#E2B644"),
        metallic=0.90, roughness=0.24,
    )

    # Riveted iron mask details (vertical brow plate + rim rivets around jaw/cheeks)
    rig.add_sculpted_box(
        "MaskGrill", (hr * 0.72, 0.052 * s, hr * 0.36),
        (0.0, -hr * 0.90, hz - hr * 0.36),
        "dark", bone="Head", rot=(0.08, 0.0, 0.0), bevel=0.005 * s,
    )
    for ox in (-0.36, -0.18, 0.0, 0.18, 0.36):
        rig.add_sculpted_box(
            f"GrillBar_{ox:.2f}", (hr * 0.06, 0.056 * s, hr * 0.30),
            (ox * hr * 1.1, -hr * 0.93, hz - hr * 0.36),
            "secondary", bone="Head", bevel=0.002 * s,
        )
    for sgn in (-1.0, 1.0):
        for rz in (-0.54, -0.22, 0.34):
            rig.add_sphere_part(
                f"MaskRivet_{'L' if sgn > 0 else 'R'}_{rz:.2f}", 0.014 * s,
                (sgn * hr * 0.62, -hr * 0.78, hz + rz * hr),
                "secondary", bone="Head", segs=6, rings=5,
            )

    # Open-front sculpted forest-emerald hood (frames back, sides & top overhang; leaves face fully clear)
    rig.add_sphere_part(
        "HoodBack", hr * 1.24, (0.0, hr * 0.36, hz + hr * 0.14),
        "cloth", bone="Head", scale=(1.10, 0.95, 1.18), segs=12, rings=8,
    )
    rig.add_sculpted_box(
        "HoodVisorTop", (hr * 2.28, hr * 1.48, hr * 0.36),
        (0.0, -hr * 0.28, hz + hr * 0.96),
        "cloth", bone="Head", rot=(0.14, 0.0, 0.0), bevel=0.045 * s,
        taper_top=0.84, taper_bottom=1.08, curve_y=0.06 * s,
    )
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_sculpted_box(
            f"HoodSide_{side}", (hr * 0.38, hr * 1.42, hr * 1.98),
            (sgn * hr * 0.96, -hr * 0.12, hz + hr * 0.02),
            "cloth", bone="Head", rot=(0.06, -sgn * 0.12, -sgn * 0.18),
            bevel=0.04 * s, taper_top=0.86, taper_bottom=1.18,
        )
    rig.add_cone_part(
        "HoodPeak", hr * 0.80, 0.03 * s, hr * 1.18,
        (0.0, hr * 1.08, hz + hr * 0.36),
        "cloth", bone="Head", rot=(1.22, 0.0, 0.0), segs=8,
    )

    # Twin Gold Cloak Clasps + Connecting Gold Chain Bar across sternum
    clasp_y = d["chest_front_y"] - 0.055 * s
    clasp_z = d["shoulder_z"] - 0.015 * s
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_sphere_part(
            f"GoldClasp_{side}", 0.058 * s,
            (sgn * 0.22 * s, clasp_y, clasp_z),
            gold_mat, bone="Chest", scale=(1.0, 0.45, 1.0), segs=12, rings=6,
        )
        rig.add_torus_part(
            f"GoldClaspRim_{side}", 0.062 * s, 0.012 * s,
            (sgn * 0.22 * s, clasp_y - 0.008 * s, clasp_z),
            gold_mat, bone="Chest", rot=(math.pi * 0.5, 0.0, 0.0), major_segs=14, minor_segs=5,
        )
    rig.add_segment_limb(
        "CloakChain", (-0.20 * s, clasp_y - 0.018 * s, clasp_z),
        (0.20 * s, clasp_y - 0.018 * s, clasp_z),
        0.014 * s, 0.014 * s, gold_mat, bone="Chest", segs=6, bulge=0.65,
    )

    _add_clean_tunic_skirt(rig, length=0.80, color="cloth", trim_color=gold_mat)
    _add_clean_cape_with_hem(rig, length=1.32, width_top=0.52, width_bot=1.00, color="cloth", trim_color=gold_mat, clasp=False)
    rig.add_chest_emblem(shape="rune", color="accent", frame_color=gold_mat, scale=0.92)
    rig.add_aura_orbs(side="both", radius=0.072, count=2, color="accent")

    return rig.finalize_and_export(_out("doctor_doom"), anim_style="mystic")


# ---------------------------------------------------------------------------
# 6. Cinder Engine (ultron.glb)
# ---------------------------------------------------------------------------

def build_ultron() -> dict:
    """Cinder Engine: Angular obsidian-titanium android chassis, horned mecha faceplate,
    glowing molten-orange chest turbine (core) and eye slit, vented shoulder armor & circuit glow lines."""
    rig = HeroRig(
        name="ultron",
        height=2.06,
        build="armored",
        stance="combat",
        palette={
            "primary": hex_color("#394250"),    # angular obsidian-titanium chassis
            "secondary": hex_color("#687485"),  # brushed dark titanium
            "dark": hex_color("#181C24"),       # carbon joints
            "accent": hex_color("#FF4500"),     # deep molten furnace-orange
            "metal": hex_color("#8D9BAD"),      # gunmetal chrome
            "glow_strength": 3.8,
        },
    )
    rig.build_base_body(
        armor_style="plated",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="vented",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="helmet",
        skirt_tassets=True,
        belt_color="dark",
        boot_color="primary",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="slit", color="accent")
    rig.add_crown_or_horns(style="horns", color="metal", scale=1.08)

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    # Horned mecha faceplate mouth furnace vent & sleek tucked ear-fins
    rig.add_sculpted_box(
        "MechaMouthVent", (hr * 0.86, 0.048 * s, hr * 0.22),
        (0.0, -hr * 0.90, hz - hr * 0.36),
        "accent", bone="Head", bevel=0.004 * s,
    )
    for ox in (-0.28, 0.0, 0.28):
        rig.add_sculpted_box(
            f"MouthTooth_{ox:.2f}", (hr * 0.08, 0.058 * s, hr * 0.24),
            (ox * hr * 1.1, -hr * 0.92, hz - hr * 0.36),
            "primary", bone="Head", bevel=0.002 * s,
        )
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_sculpted_box(
            f"MechaEarPod_{side}", (0.042 * s, 0.14 * s, 0.10 * s),
            (sgn * hr * 0.96, 0.02 * s, hz + hr * 0.06),
            "metal", bone="Head", rot=(-0.22, sgn * 0.12, 0.0), bevel=0.006 * s,
        )

    # Glowing molten-orange chest turbine core + radial turbine blades
    rig.add_chest_emblem(shape="core", color="accent", frame_color="metal", scale=1.32)
    core_loc = (0.0, d["chest_front_y"] - 0.072 * s, d["chest_z"] + 0.04 * s)
    for i in range(6):
        a = i * math.pi / 3.0
        rig.add_sculpted_box(
            f"TurbineVane_{i}", (0.014 * s, 0.022 * s, 0.058 * s),
            (core_loc[0] + math.cos(a) * 0.062 * s, core_loc[1], core_loc[2] + math.sin(a) * 0.062 * s),
            "dark", bone="Chest", rot=(0.0, -a + math.pi * 0.5, 0.0), bevel=0.002 * s,
        )

    # Circuit glow lines + forearm/shin furnace vents
    rig.add_body_runes(color="accent", style="circuits")
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        el = d[f"elbow_{side.lower()}"]
        ha = d[f"hand_{side.lower()}"]
        kn = d[f"knee_{side.lower()}"]
        an = d[f"ankle_{side.lower()}"]
        rig.add_sculpted_box(
            f"ArmCircuit_{side}", (0.020 * s, 0.022 * s, 0.16 * s),
            (el * 0.45 + ha * 0.55) + Vector((sgn * 0.078 * s, -0.025 * s, 0.0)),
            "accent", bone=f"Forearm{side}", rot=(-0.45, 0.0, 0.0), bevel=0.002 * s,
        )
        rig.add_sculpted_box(
            f"ShinCircuit_{side}", (0.020 * s, 0.024 * s, 0.18 * s),
            (kn * 0.45 + an * 0.55) + Vector((sgn * 0.02 * s, -d["bp"]["shin_r"] * s * 1.05, 0.0)),
            "accent", bone=f"Shin{side}", bevel=0.002 * s,
        )

    rig.add_shoulder_cannons(side="both", style="thruster", color="primary", glow_color="accent")
    rig.add_wrist_cannons(side="both", style="blaster", color="dark", glow_color="accent")

    return rig.finalize_and_export(_out("ultron"), anim_style="standard")


# ---------------------------------------------------------------------------
# 7. Gloomfang (venom.glb)
# ---------------------------------------------------------------------------

def build_venom() -> dict:
    """Gloomfang: Massive hunched oil-black void-beast with pale silver jagged rib-scars
    (cracks body runes), glowing white predatory eyes, razor-clawed gauntlets (NO spider symbol!)."""
    rig = HeroRig(
        name="venom",
        height=2.22,
        build="bulky",
        stance="brawler",
        palette={
            "primary": hex_color("#181C26"),    # slick oil-black carapace
            "secondary": hex_color("#2B3144"),  # dark slate-violet muscle sheen
            "dark": hex_color("#0B0D12"),       # abyssal oil-black
            "accent": hex_color("#DCE6F5"),     # pale silver-white eyes & rib-scars
            "metal": hex_color("#CFD8E6"),      # bone-silver razor claws
            "skin": hex_color("#1A1F2B"),       # glossy oil-black beast flesh
            "glow_strength": 3.0,
        },
    )
    skin_bsdf = rig.mats["skin"].node_tree.nodes.get("Principled BSDF")
    if skin_bsdf is not None:
        if "Roughness" in skin_bsdf.inputs:
            skin_bsdf.inputs["Roughness"].default_value = 0.25
        if "Metallic" in skin_bsdf.inputs:
            skin_bsdf.inputs["Metallic"].default_value = 0.30

    rig.build_base_body(
        armor_style="muscular",
        chest_plate=False,
        abs_plates=True,
        belt=False,
        shoulder_style="rocky",
        boot_style="none",
        gauntlet_style="none",
        head_style="stone",
        bare_arms=True,
        boot_color="skin",
        gauntlet_color="skin",
        head_color="skin",
    )

    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]

    # Swept predatory white eyes + fanged maw
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_poly_plate(
            f"PredatorEye_{side}",
            [
                (0.0, 0.0),
                (sgn * hr * 0.42, hr * 0.14),
                (sgn * hr * 0.62, hr * 0.46),
                (sgn * hr * 0.22, hr * 0.28),
            ],
            0.036 * s, (sgn * hr * 0.14, -hr * 0.90, hz + hr * 0.06),
            "accent", bone="Head", rot=(0.08, 0.0, -sgn * 0.18), bevel=0.002 * s,
        )
    rig.add_sculpted_box(
        "MawAbyss", (hr * 1.04, 0.06 * s, hr * 0.28),
        (0.0, -hr * 0.92, hz - hr * 0.42),
        "dark", bone="Head", bevel=0.006 * s,
    )
    for idx, ox in enumerate((-0.38, -0.19, 0.0, 0.19, 0.38)):
        rig.add_cone_part(
            f"FangTop_{idx}", 0.018 * s, 0.003 * s, 0.072 * s,
            (ox * hr, -hr * 0.96, hz - hr * 0.34),
            "metal", bone="Head", rot=(math.pi, 0.0, 0.0), segs=5,
        )
        rig.add_cone_part(
            f"FangBot_{idx}", 0.015 * s, 0.003 * s, 0.062 * s,
            (ox * hr * 0.92, -hr * 0.95, hz - hr * 0.50),
            "metal", bone="Head", rot=(0.0, 0.0, 0.0), segs=5,
        )

    # Lowered & rear-set hunched beast back hump so predatory head projects cleanly forward!
    rig.add_sphere_part(
        "BeastHump", 0.25 * s, (0.0, d["chest_back_y"] * 0.92, d["shoulder_z"] - 0.01 * s),
        "skin", bone="Chest", scale=(1.22, 0.85, 0.65), segs=12, rings=7,
    )
    for i, ox in enumerate((-0.18, -0.06, 0.06, 0.18)):
        h_len = (0.28 if i in (1, 2) else 0.20) * s
        rig.add_cone_part(
            f"BackSpine_{i}", 0.050 * s, 0.008 * s, h_len,
            (ox * s, d["chest_back_y"] + 0.10 * s, d["shoulder_z"] - 0.02 * s),
            "secondary", bone="Chest", rot=(0.76, ox * 0.8, 0.0), segs=6,
        )

    # Asymmetric pale silver jagged void-fracture scars (clearly NOT a spider symbol!)
    py = d["chest_front_y"] - 0.048 * s
    scar_specs = [
        # (name, size, loc, rot, bone) — broken asymmetric slashes & lateral rib gashes
        ("ScarDiagTopL", (0.18 * s, 0.022 * s, 0.020 * s), (0.16 * s, py + 0.008 * s, d["chest_z"] + 0.03 * s), (0.10, 0.56, -0.22), "Chest"),
        ("ScarDiagMidL", (0.14 * s, 0.022 * s, 0.018 * s), (0.19 * s, py + 0.018 * s, d["chest_z"] - 0.11 * s), (0.10, 0.24, -0.26), "Chest"),
        ("ScarSideR1", (0.15 * s, 0.020 * s, 0.018 * s), (-0.19 * s, py + 0.032 * s, d["chest_z"] + 0.03 * s), (0.10, -0.34, 0.34), "Chest"),
        ("ScarSideR2", (0.13 * s, 0.020 * s, 0.018 * s), (-0.15 * s, py + 0.022 * s, d["chest_z"] - 0.13 * s), (0.08, -0.46, 0.24), "Spine"),
        ("ScarAbSlash", (0.17 * s, 0.020 * s, 0.018 * s), (0.04 * s, py + 0.030 * s, d["pelvis_z"] + 0.18 * s), (0.05, 0.34, 0.08), "Spine"),
    ]
    for sc_name, sc_size, sc_loc, sc_rot, sc_bone in scar_specs:
        rig.add_sculpted_box(sc_name, sc_size, sc_loc, "accent", bone=sc_bone, rot=sc_rot, bevel=0.002 * s)
    # Also keep arm/leg crack runes (skip symmetrical chest V-lines!)
    for sgn in (1.0, -1.0):
        hi = d[f"hip_{'l' if sgn > 0 else 'r'}"]
        kn = d[f"knee_{'l' if sgn > 0 else 'r'}"]
        mid = (hi + kn) * 0.5 + Vector((sgn * d["bp"]["thigh_r"] * s * 0.85, -d["bp"]["thigh_r"] * s * 0.45, 0.0))
        rig.add_sculpted_box(
            f"CrackLeg_{'L' if sgn > 0 else 'R'}", (0.020 * s, 0.024 * s, 0.22 * s),
            mid, "accent", bone=f"Leg{'L' if sgn > 0 else 'R'}", rot=(0.08, sgn * 0.14, 0.0), bevel=0.003 * s,
        )
        sh = d[f"shoulder_{'l' if sgn > 0 else 'r'}"]
        el = d[f"elbow_{'l' if sgn > 0 else 'r'}"]
        rig.add_sculpted_box(
            f"CrackArm_{'L' if sgn > 0 else 'R'}", (0.020 * s, 0.022 * s, 0.18 * s),
            (sh + el) * 0.5 + Vector((sgn * d["bp"]["arm_r"] * s * 0.72, -d["bp"]["arm_r"] * s * 0.45, 0.0)),
            "accent", bone=f"Arm{'L' if sgn > 0 else 'R'}", rot=(0.2, sgn * 0.24, 0.0), bevel=0.003 * s,
        )

    # Armored razor-clawed gauntlets & 4 long bone-silver claws per hand
    for side in ("L", "R"):
        el = d[f"elbow_{side.lower()}"]
        ha = d[f"hand_{side.lower()}"]
        mid = el * 0.42 + ha * 0.58
        rig.add_segment_limb(
            f"ClawCuff_{side}", mid, ha,
            d["bp"]["forearm_r"] * s * 1.18, d["bp"]["forearm_r"] * s * 1.08,
            "secondary", bone=f"Forearm{side}", segs=9, bulge=1.08,
        )
    rig.add_blade_or_claws(side="both", style="claws", length=0.34, color="metal", glow_color="accent", count=4)

    return rig.finalize_and_export(_out("venom"), anim_style="brawler")


# ---------------------------------------------------------------------------
# 8. Hover Pod (minion_drone.glb)
# ---------------------------------------------------------------------------

def _add_drone_part(
    bm: bmesh.types.BMesh,
    name: str,
    bone: str,
    mat: bpy.types.Material,
    parts_list: list[tuple[bpy.types.Object, str]],
    smooth: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    _set_smooth(obj.data, smooth)
    parts_list.append((obj, bone))
    return obj


def _bm_sphere(radius: float, loc, scale=(1, 1, 1), rot=(0, 0, 0), segs=16, rings=10) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=float(radius))
    m = (
        Matrix.Translation(Vector(loc))
        @ Euler(rot).to_matrix().to_4x4()
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    )
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def _bm_box(size, loc, rot=(0, 0, 0), bevel: float = 0.0, taper_top: float = 1.0) -> bmesh.types.BMesh:
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        t = taper_top if v.co.z > 0 else 1.0
        v.co.x *= sx * t
        v.co.y *= sy * (0.5 + 0.5 * t)
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    m = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _bm_cone(r1: float, r2: float, depth: float, loc, rot=(0, 0, 0), segs=14, scale=(1, 1, 1)) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=float(r1), radius2=float(r2), depth=float(depth),
    )
    m = (
        Matrix.Translation(Vector(loc))
        @ Euler(rot).to_matrix().to_4x4()
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    )
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _bm_torus(major_r: float, minor_r: float, loc, rot=(0, 0, 0), major_segs=24, minor_segs=8) -> bmesh.types.BMesh:
    bm = bmesh.new()
    rings = []
    for i in range(major_segs):
        a = 2.0 * math.pi * i / major_segs
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for j in range(minor_segs):
            b = 2.0 * math.pi * j / minor_segs
            rr = major_r + minor_r * math.cos(b)
            ring.append(bm.verts.new((rr * ca, rr * sa, minor_r * math.sin(b))))
        rings.append(ring)
    for i in range(major_segs):
        ni = (i + 1) % major_segs
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    m = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _create_drone_action(arm_obj: bpy.types.Object, action_name: str, end_frame: int, keyframes: dict) -> bpy.types.Action:
    action = bpy.data.actions.new(name=action_name)
    action.use_fake_user = True
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = action

    pb = arm_obj.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"
        b.rotation_euler = (0.0, 0.0, 0.0)
        b.location = (0.0, 0.0, 0.0)

    for bname, keys in keyframes.items():
        if bname not in pb:
            continue
        pbone = pb[bname]
        for entry in keys:
            if len(entry) == 2:
                frame, rot_deg = entry
                loc = None
            else:
                frame, rot_deg, loc = entry
            pbone.rotation_euler = tuple(math.radians(a) for a in rot_deg)
            pbone.keyframe_insert(data_path="rotation_euler", frame=frame)
            if loc is not None:
                pbone.location = loc
                pbone.keyframe_insert(data_path="location", frame=frame)

    if action.fcurves:
        for fc in action.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"

    track = arm_obj.animation_data.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(action_name, 1, action)
    strip.name = action_name
    strip.action_frame_start = 1
    strip.action_frame_end = end_frame
    arm_obj.animation_data.action = None
    return action


def build_minion_drone() -> dict:
    """Hover Pod: Sleek hovering spherical gunmetal sentinel turret (~1.24 tall,
    hovering cleanly above ground with repulsor bottom at Z=0.40), glowing crimson
    optic lens, twin side blasters, stabilizing hover ring, and 5 NLA animations."""
    clear_scene()
    name = "minion_drone"

    m_hull = make_material(f"{name}_Hull", hex_color("#46505C"), metallic=0.72, roughness=0.28)
    m_trim = make_material(f"{name}_Trim", hex_color("#7E8C9C"), metallic=0.86, roughness=0.22)
    m_dark = make_material(f"{name}_Dark", hex_color("#181D24"), metallic=0.45, roughness=0.46)
    m_crimson = make_material(
        f"{name}_CrimsonGlow", hex_color("#E6101E"),
        metallic=0.05, roughness=0.14,
        emission=hex_color("#E6101E"), emission_strength=3.2,
    )
    m_thruster = make_material(
        f"{name}_ThrusterGlow", hex_color("#FF5008"),
        metallic=0.05, roughness=0.18,
        emission=hex_color("#FF5008"), emission_strength=3.4,
    )

    parts: list[tuple[bpy.types.Object, str]] = []
    cz = 0.80

    # Spherical gunmetal chassis + layered armor panels
    _add_drone_part(_bm_sphere(0.285, (0.0, 0.0, cz), scale=(1.04, 1.08, 0.94), segs=18, rings=12),
                    "ChassisCore", "Body", m_hull, parts)
    _add_drone_part(_bm_sphere(0.295, (0.0, 0.03, cz + 0.055), scale=(0.98, 0.96, 0.72), segs=14, rings=8),
                    "TopCrownPlate", "Body", m_trim, parts)
    _add_drone_part(_bm_torus(0.296, 0.022, (0.0, 0.0, cz - 0.015), major_segs=24, minor_segs=6),
                    "EquatorBand", "Body", m_dark, parts)
    _add_drone_part(_bm_torus(0.145, 0.024, (0.0, -0.275, cz + 0.01), rot=(math.pi * 0.5, 0.0, 0.0), major_segs=20, minor_segs=6),
                    "OpticBezel", "Body", m_dark, parts)
    _add_drone_part(_bm_torus(0.128, 0.011, (0.0, -0.288, cz + 0.01), rot=(math.pi * 0.5, 0.0, 0.0), major_segs=20, minor_segs=5),
                    "OpticTrim", "Body", m_trim, parts)
    _add_drone_part(_bm_box((0.30, 0.14, 0.052), (0.0, -0.24, cz + 0.135), rot=(-0.24, 0.0, 0.0), bevel=0.012, taper_top=0.80),
                    "OpticBrow", "Body", m_hull, parts)
    _add_drone_part(_bm_sphere(0.105, (0.0, -0.285, cz + 0.01), scale=(1.0, 0.42, 1.0), segs=14, rings=8),
                    "OpticBacking", "Body", m_dark, parts)
    _add_drone_part(_bm_sphere(0.082, (0.0, -0.308, cz + 0.01), scale=(1.0, 0.45, 1.0), segs=14, rings=8),
                    "OpticLens", "Body", m_crimson, parts)
    for sgn, sd in ((1.0, "L"), (-1.0, "R")):
        _add_drone_part(_bm_box((0.06, 0.025, 0.022), (sgn * 0.19, -0.22, cz + 0.04), rot=(0.0, -sgn * 0.25, sgn * 0.45), bevel=0.003),
                        f"CheekLight_{sd}", "Body", m_crimson, parts)

    # Dorsal swept sentinel fin + rear telemetry antennae
    _add_drone_part(_bm_box((0.042, 0.28, 0.175), (0.0, 0.04, cz + 0.31), rot=(-0.38, 0.0, 0.0), bevel=0.008, taper_top=0.45),
                    "DorsalFin", "Body", m_hull, parts)
    _add_drone_part(_bm_box((0.022, 0.16, 0.048), (0.0, 0.06, cz + 0.39), rot=(-0.32, 0.0, 0.0), bevel=0.004),
                    "DorsalGlowStrip", "Body", m_crimson, parts)
    for sgn, sd in ((1.0, "L"), (-1.0, "R")):
        _add_drone_part(_bm_cone(0.012, 0.004, 0.24, (sgn * 0.11, 0.16, cz + 0.30), rot=(0.55, sgn * 0.18, 0.0), segs=6),
                        f"Antenna_{sd}", "Body", m_trim, parts)

    # Twin rear exhaust thrusters
    for sgn, sd in ((1.0, "L"), (-1.0, "R")):
        _add_drone_part(_bm_cone(0.068, 0.052, 0.14, (sgn * 0.13, 0.285, cz - 0.02), rot=(math.pi * 0.5, 0.0, 0.0), segs=12),
                        f"RearNozzle_{sd}", "Body", m_dark, parts)
        _add_drone_part(_bm_sphere(0.044, (sgn * 0.13, 0.34, cz - 0.02), scale=(1.0, 0.45, 1.0), segs=10, rings=6),
                        f"RearGlow_{sd}", "Body", m_thruster, parts)

    # Twin Side Blasters
    for sgn, sd in ((1.0, "L"), (-1.0, "R")):
        bname = f"Weapon{sd}"
        _add_drone_part(_bm_box((0.12, 0.10, 0.075), (sgn * 0.31, -0.02, cz - 0.02), bevel=0.012),
                        f"Pylon_{sd}", bname, m_dark, parts)
        _add_drone_part(_bm_box((0.105, 0.36, 0.125), (sgn * 0.39, -0.10, cz - 0.02), bevel=0.016, taper_top=0.86),
                        f"BlasterBody_{sd}", bname, m_hull, parts)
        _add_drone_part(_bm_box((0.115, 0.20, 0.032), (sgn * 0.39, -0.08, cz - 0.02), bevel=0.004),
                        f"BlasterStrip_{sd}", bname, m_crimson, parts)
        for dz in (0.026, -0.026):
            _add_drone_part(_bm_cone(0.026, 0.020, 0.18, (sgn * 0.39, -0.34, cz - 0.02 + dz), rot=(-math.pi * 0.5, 0.0, 0.0), segs=10),
                            f"Barrel_{sd}_{dz:+.2f}", bname, m_trim, parts)
            _add_drone_part(_bm_sphere(0.018, (sgn * 0.39, -0.43, cz - 0.02 + dz), scale=(1.0, 0.45, 1.0), segs=8, rings=6),
                            f"MuzzleGlow_{sd}_{dz:+.2f}", bname, m_crimson, parts)

    # Stabilizing Hover Ring + underside repulsor cone
    rz = 0.51
    _add_drone_part(_bm_torus(0.32, 0.026, (0.0, 0.0, rz), major_segs=26, minor_segs=8),
                    "HoverRingOuter", "HoverRing", m_trim, parts)
    _add_drone_part(_bm_torus(0.275, 0.014, (0.0, 0.0, rz - 0.016), major_segs=22, minor_segs=6),
                    "HoverRingGlow", "HoverRing", m_crimson, parts)
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        vx, vy = math.cos(a) * 0.31, math.sin(a) * 0.31
        _add_drone_part(_bm_box((0.085, 0.036, 0.072), (vx, vy, rz + 0.035), rot=(0.0, 0.0, a), bevel=0.006),
                        f"HoverVane_{i}", "HoverRing", m_hull, parts)
    _add_drone_part(_bm_cone(0.145, 0.095, 0.14, (0.0, 0.0, 0.50), segs=14),
                    "RepulsorCone", "Body", m_dark, parts)
    _add_drone_part(_bm_sphere(0.088, (0.0, 0.0, 0.435), scale=(1.0, 1.0, 0.40), segs=12, rings=6),
                    "RepulsorCore", "Body", m_thruster, parts)

    # Armature
    arm_data = bpy.data.armatures.new(f"{name}_ArmatureData")
    arm_obj = bpy.data.objects.new(f"{name}_Rig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def make_b(bname: str, head, tail, parent: str | None = None):
        b = eb.new(bname)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent and parent in eb:
            b.parent = eb[parent]
            b.use_connect = False
        b.align_roll(Vector((0.0, -1.0, 0.0)))
        return b

    make_b("Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.40))
    make_b("Body", (0.0, 0.0, cz), (0.0, 0.0, 1.08), "Root")
    make_b("HoverRing", (0.0, 0.0, rz), (0.0, 0.0, 0.62), "Body")
    make_b("WeaponL", (0.39, -0.02, cz - 0.02), (0.39, -0.26, cz - 0.02), "Body")
    make_b("WeaponR", (-0.39, -0.02, cz - 0.02), (-0.39, -0.26, cz - 0.02), "Body")

    bpy.ops.object.mode_set(mode="OBJECT")

    objs_to_join = []
    for obj, bname in parts:
        vg = obj.vertex_groups.new(name=bname)
        all_v = [v.index for v in obj.data.vertices]
        if all_v:
            vg.add(all_v, 1.0, "REPLACE")
        objs_to_join.append(obj)

    bpy.ops.object.select_all(action="DESELECT")
    for o in objs_to_join:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs_to_join[0]
    bpy.ops.object.join()
    mesh_obj = bpy.context.view_layer.objects.active
    mesh_obj.name = f"{name}_Mesh"
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    _create_drone_action(arm_obj, "idle_loop", 24, {
        "Body": [
            (1, (0, 0, 0), (0, 0, 0.0)),
            (7, (2, 2, 7), (0, 0, 0.055)),
            (13, (0, 0, 0), (0, 0, 0.015)),
            (19, (-2, -2, -7), (0, 0, -0.045)),
            (24, (0, 0, 0), (0, 0, 0.0)),
        ],
        "HoverRing": [(1, (0, 0, 0)), (13, (3, 0, 180)), (24, (0, 0, 360))],
        "WeaponL": [(1, (0, 0, 0)), (13, (-4, 0, 0)), (24, (0, 0, 0))],
        "WeaponR": [(1, (0, 0, 0)), (13, (4, 0, 0)), (24, (0, 0, 0))],
    })

    _create_drone_action(arm_obj, "walk_loop", 20, {
        "Body": [
            (1, (14, -4, 0), (0, -0.02, 0.04)),
            (6, (18, 0, 3), (0, -0.02, -0.02)),
            (11, (14, 4, 0), (0, -0.02, 0.04)),
            (16, (18, 0, -3), (0, -0.02, -0.02)),
            (20, (14, -4, 0), (0, -0.02, 0.04)),
        ],
        "HoverRing": [(1, (-10, 0, 0)), (11, (-10, 0, 180)), (20, (-10, 0, 360))],
        "WeaponL": [(1, (-8, 0, 0)), (11, (-4, 0, 0)), (20, (-8, 0, 0))],
        "WeaponR": [(1, (-4, 0, 0)), (11, (-8, 0, 0)), (20, (-4, 0, 0))],
    })

    _create_drone_action(arm_obj, "attack", 16, {
        "Body": [
            (1, (0, 0, 0), (0, 0, 0)),
            (4, (-6, 0, 0), (0, 0.04, 0.02)),
            (7, (8, 0, -4), (0, 0.07, 0.0)),
            (11, (8, 0, 4), (0, 0.07, 0.0)),
            (16, (0, 0, 0), (0, 0, 0)),
        ],
        "WeaponR": [
            (1, (0, 0, 0), (0, 0, 0)),
            (4, (-4, 0, 0), (0, 0, 0)),
            (7, (-14, 0, 0), (0, 0.09, 0)),
            (11, (0, 0, 0), (0, 0, 0)),
            (16, (0, 0, 0), (0, 0, 0)),
        ],
        "WeaponL": [
            (1, (0, 0, 0), (0, 0, 0)),
            (7, (-4, 0, 0), (0, 0, 0)),
            (11, (-14, 0, 0), (0, 0.09, 0)),
            (16, (0, 0, 0), (0, 0, 0)),
        ],
        "HoverRing": [(1, (0, 0, 0)), (7, (8, 0, 120)), (16, (0, 0, 0))],
    })

    _create_drone_action(arm_obj, "cast", 20, {
        "Body": [
            (1, (0, 0, 0), (0, 0, 0)),
            (7, (-10, 0, 0), (0, 0.04, 0.14)),
            (12, (12, 0, 0), (0, -0.06, 0.06)),
            (20, (0, 0, 0), (0, 0, 0)),
        ],
        "WeaponL": [(1, (0, 0, 0)), (7, (0, -24, 18)), (12, (10, 0, 0)), (20, (0, 0, 0))],
        "WeaponR": [(1, (0, 0, 0)), (7, (0, 24, -18)), (12, (10, 0, 0)), (20, (0, 0, 0))],
        "HoverRing": [(1, (0, 0, 0)), (10, (0, 0, 360)), (20, (0, 0, 720))],
    })

    _create_drone_action(arm_obj, "death", 18, {
        "Body": [
            (1, (0, 0, 0), (0, 0, 0)),
            (5, (-28, 18, 16), (0, 0.08, 0.04)),
            (11, (-62, 34, 24), (0, 0.20, -0.26)),
            (18, (-82, 48, 28), (0, 0.28, -0.52)),
        ],
        "HoverRing": [(1, (0, 0, 0)), (8, (18, 12, 95)), (18, (24, 20, 140))],
        "WeaponL": [(1, (0, 0, 0)), (18, (35, -18, 0))],
        "WeaponR": [(1, (0, 0, 0)), (18, (35, 18, 0))],
    })

    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_mesh = mesh_obj.evaluated_get(depsgraph).to_mesh()
    eval_mesh.calc_loop_triangles()
    tris = len(eval_mesh.loop_triangles)
    verts = len(eval_mesh.vertices)
    mesh_obj.evaluated_get(depsgraph).to_mesh_clear()
    bone_count = len(arm_obj.data.bones)

    out_path = os.path.abspath(_out("minion_drone"))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    for b in arm_obj.pose.bones:
        b.rotation_euler = (0.0, 0.0, 0.0)
        b.location = (0.0, 0.0, 0.0)

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_animations=True,
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="Animation",
        export_animation_mode="NLA_TRACKS",
        export_optimize_animation_size=True,
        export_def_bones=True,
        export_skins=True,
        export_materials="EXPORT",
        export_normals=True,
        export_tangents=False,
    )

    action_names = ["idle_loop", "walk_loop", "attack", "cast", "death"]
    size_bytes = os.path.getsize(out_path)
    info = {
        "name": name,
        "filepath": out_path,
        "bytes": size_bytes,
        "kb": round(size_bytes / 1024.0, 1),
        "tris": tris,
        "verts": verts,
        "bones": bone_count,
        "actions": action_names,
    }
    print(f"[build_batch_b] Exported {info['name']}: {info['kb']} KB | {tris} tris | {verts} verts | {bone_count} bones | actions={action_names}")
    return info


BUILDERS = {
    "storm": build_storm,
    "thanos": build_thanos,
    "loki": build_loki,
    "magneto": build_magneto,
    "doctor_doom": build_doctor_doom,
    "ultron": build_ultron,
    "venom": build_venom,
    "minion_drone": build_minion_drone,
}


def main() -> None:
    argv = sys.argv
    only: list[str] = []
    if "--" in argv:
        extra = argv[argv.index("--") + 1:]
        if "--only" in extra:
            idx = extra.index("--only")
            if idx + 1 < len(extra):
                only = [x.strip() for x in extra[idx + 1].split(",") if x.strip()]

    targets = only if only else list(BUILDERS.keys())
    results = []
    for key in targets:
        if key not in BUILDERS:
            raise ValueError(f"Unknown Batch B unit: {key}")
        results.append(BUILDERS[key]())

    print("=== BATCH B SUMMARY ===")
    for r in results:
        status = "OK" if r["kb"] < 400.0 else "LARGE"
        print(f"  [{status}] {r['name']}.glb: {r['kb']} KB | {r['tris']} tris | {r['verts']} verts | {r['bones']} bones")


if __name__ == "__main__":
    main()
