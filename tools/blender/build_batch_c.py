"""Batch C sculpted original comic-hero & villain models for Skyforge Tactics (Blender 4.0.2).

Builds 8 brand-new original heroes and villains into assets/models/:
  1. blink_runner.glb   - Quasar Dash (Crimson/gold aerodynamic speedster)
  2. solar_archer.glb   - Flarebow (Cobalt/amber tactical marksman)
  3. frost_sentinel.glb - Cryo Guard (Glacier-cyan & pearl-white ice warrior)
  4. pyro_nova.glb      - Solar Flare (Blazing orange/gold flame-flight hero)
  5. psion_blade.glb    - Mindblade (Midnight-purple & neon-magenta psychic assassin)
  6. star_knight.glb    - Star Warden (Sapphire & radiant gold cosmic paladin)
  7. shadow_reaper.glb  - Dusk Wraith (Obsidian & neon-emerald phantom villain)
  8. titan_colossus.glb - Siegebreaker (Gunmetal & molten-crimson siege mech-villain)

All designs are 100% original Skyforge Tactics characters.

Usage:
  blender --background --python tools/blender/build_batch_c.py
  blender --background --python tools/blender/build_batch_c.py -- --only blink_runner,shadow_reaper
"""

from __future__ import annotations

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from hero_builder import HeroRig, hex_color, make_material  # noqa: E402

PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models")


def _out(unit_id: str) -> str:
    return os.path.join(OUT_DIR, f"{unit_id}.glb")


def _open_hood_front(rig: HeroRig, cut_y_ratio: float = 0.25) -> None:
    """Push/remove front-most hood vertices so a recessed mask & glowing eyes read cleanly."""
    hood_obj = bpy.data.objects.get(f"{rig.name}_Hood")
    if hood_obj is None:
        return
    hr = rig.dims["head_r"]
    hz = rig.dims["head_z"]
    cut_y = -hr * cut_y_ratio
    bm = bmesh.new()
    bm.from_mesh(hood_obj.data)
    verts_to_remove = [
        v for v in bm.verts
        if v.co.y < cut_y and (hz - hr * 0.92) < v.co.z < (hz + hr * 0.62)
    ]
    if verts_to_remove:
        bmesh.ops.delete(bm, geom=verts_to_remove, context="VERTS")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(hood_obj.data)
        hood_obj.data.update()
    bm.free()


def _shift_part(rig: HeroRig, suffix: str, delta: tuple[float, float, float]) -> None:
    """Translate a named hero part object's vertices cleanly before rigging."""
    obj = bpy.data.objects.get(f"{rig.name}_{suffix}")
    if obj is None:
        return
    dvec = Vector(delta)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.translate(bm, verts=bm.verts, vec=dvec)
    bm.to_mesh(obj.data)
    obj.data.update()
    bm.free()


def _ground_part_min_z(rig: HeroRig, suffix: str, min_z: float = 0.0) -> None:
    """Ensure a named part does not sink below min_z in Blender Z-up space."""
    obj = bpy.data.objects.get(f"{rig.name}_{suffix}")
    if obj is None:
        return
    cur_min = min((v.co.z for v in obj.data.vertices), default=min_z)
    if cur_min < min_z:
        _shift_part(rig, suffix, (0.0, 0.0, min_z - cur_min))


def build_blink_runner() -> dict:
    """Quasar Dash: Crimson & gold aerodynamic comic speedster with swept lightning-ear
    helmet, glowing gold mono-visor, plasma chest bolt, streamlined boots, and aura orbs."""
    rig = HeroRig(
        name="blink_runner",
        height=1.88,
        build="nimble",
        stance="agile",
        palette={
            "primary": hex_color("#B8142C"),    # velocity crimson
            "secondary": hex_color("#E6B422"),  # brushed kinetic gold
            "dark": hex_color("#26121A"),       # deep burgundy-slate undersuit
            "accent": hex_color("#FFE14D"),     # blazing gold plasma
            "metal": hex_color("#F2C94C"),
            "cloth": hex_color("#961024"),
            "glow_strength": 5.4,
        },
    )
    rig.build_base_body(
        armor_style="sleek",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="winged",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="helmet",
        belt_color="secondary",
        boot_color="secondary",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="mono_visor", color="accent", frame_color="secondary")
    _shift_part(rig, "MonoVisor", (0.0, -0.022, 0.004))
    rig.add_crown_or_horns(style="ear_fins", color="secondary", glow_color="accent", scale=1.28)
    rig.add_chest_emblem(shape="chevron", color="dark", frame_color="secondary", scale=1.02)
    rig.add_aura_orbs(side="both", radius=0.048, count=2, color="accent")

    # Original speedster plasma chest bolt + sleek ankle/forearm aero-fins + back aero-pack
    d = rig.dims
    s = d["s"]
    bolt_pts = [
        (0.015 * s, 0.125 * s),
        (0.058 * s, 0.125 * s),
        (0.012 * s, 0.018 * s),
        (0.054 * s, 0.012 * s),
        (-0.030 * s, -0.125 * s),
        (-0.004 * s, -0.018 * s),
        (-0.050 * s, -0.012 * s),
    ]
    rig.add_poly_plate(
        "ChestBolt", bolt_pts, 0.026 * s,
        (0.0, d["chest_front_y"] - 0.094 * s, d["chest_z"] + 0.055 * s),
        "accent", bone="Chest", rot=(0.12, 0.0, 0.0), bevel=0.003 * s,
    )
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        # Swept ankle speed fins
        an = d[f"ankle_{side.lower()}"]
        fin_pts = [
            (0.0, 0.0), (0.085 * s, 0.04 * s), (0.145 * s, 0.115 * s), (0.055 * s, 0.08 * s),
        ]
        rig.add_poly_plate(
            f"AnkleFin_{side}", fin_pts, 0.016 * s,
            an + Vector((sgn * 0.078 * s, 0.02 * s, 0.04 * s)),
            "accent", bone=f"Shin{side}", rot=(0.0, 0.0, math.pi * 0.5 - sgn * 0.2), bevel=0.003 * s,
        )
        # Forearm aerodynamic winglet
        el = d[f"elbow_{side.lower()}"]
        ha = d[f"hand_{side.lower()}"]
        mid = el * 0.45 + ha * 0.55
        rig.add_poly_plate(
            f"ForearmFin_{side}", [(0.0, -0.04 * s), (0.095 * s, 0.02 * s), (0.045 * s, 0.07 * s)],
            0.014 * s, mid + Vector((sgn * 0.058 * s, 0.02 * s, 0.02 * s)),
            "secondary", bone=f"Forearm{side}", rot=(0.15, 0.0, math.pi * 0.5), bevel=0.002 * s,
        )
        # Kinetic thigh stripe
        hi = d[f"hip_{side.lower()}"]
        kn = d[f"knee_{side.lower()}"]
        rig.add_segment_limb(
            f"SpeedStripe_{side}",
            hi + Vector((sgn * 0.092 * s, -0.02 * s, -0.05 * s)),
            kn + Vector((sgn * 0.078 * s, -0.025 * s, 0.04 * s)),
            0.014 * s, 0.012 * s, "accent", bone=f"Leg{side}", segs=6, bulge=1.0,
        )
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    # Compact swept dorsal speed stabilizer
    rig.add_sculpted_box(
        "AeroSpine", (0.11 * s, 0.08 * s, 0.22 * s),
        (0.0, d["chest_back_y"] + 0.045 * s, d["chest_z"] + 0.04 * s),
        "secondary", bone="Chest", rot=(-0.22, 0.0, 0.0), bevel=0.012 * s, taper_bottom=0.68,
    )
    rig.add_sphere_part(
        "AeroCore", 0.036 * s,
        (0.0, d["chest_back_y"] + 0.092 * s, d["chest_z"] + 0.06 * s),
        "accent", bone="Chest", segs=8, rings=6,
    )
    return rig.finalize_and_export(_out("blink_runner"), anim_style="agile")


def build_solar_archer() -> dict:
    """Flarebow: Cobalt & amber tactical marksman with sleek mono-visor, back quiver,
    and glowing amber energy recurve bow."""
    rig = HeroRig(
        name="solar_archer",
        height=1.90,
        build="nimble",
        stance="archer",
        palette={
            "primary": hex_color("#184B96"),    # vibrant tactical cobalt
            "secondary": hex_color("#5E779A"),  # lighter brushed steel-blue harness
            "dark": hex_color("#141E2E"),       # midnight underlayer
            "accent": hex_color("#FFAE19"),     # solar amber energy
            "metal": hex_color("#A6BAD4"),      # anodized alloy bow limbs
            "cloth": hex_color("#204680"),
            "skin": hex_color("#D9AE8C"),
            "glow_strength": 5.2,
        },
    )
    rig.build_base_body(
        armor_style="sleek",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="pauldron",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="cowl",
        belt_color="dark",
        boot_color="dark",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="mono_visor", color="accent", frame_color="metal")
    _shift_part(rig, "MonoVisor", (0.0, -0.022, 0.002))
    rig.add_crown_or_horns(style="crest", color="secondary", glow_color="accent", scale=0.82)
    rig.add_chest_emblem(shape="diamond", color="accent", frame_color="secondary", scale=0.92)
    rig.add_energy_bow_and_quiver(side="L", bow_color="metal", glow_color="accent")
    rig.add_scarf(length=0.58, width=0.115, color="accent", tails=1)

    # Tactical bandolier strap, rangefinder ear-node, and hip arrow-cell pouches
    d = rig.dims
    s = d["s"]
    rig.add_segment_limb(
        "Bandolier",
        (-0.15 * s, d["chest_front_y"] - 0.04 * s, d["shoulder_z"] - 0.01 * s),
        (0.14 * s, d["chest_front_y"] - 0.03 * s, d["pelvis_z"] + 0.08 * s),
        0.024 * s, 0.024 * s, "dark", bone="Chest", segs=6, bulge=1.0,
    )
    for i in range(3):
        t = 0.25 + i * 0.25
        px = (-0.15 + 0.29 * t) * s
        pz = (d["shoulder_z"] - 0.01) * (1.0 - t) + (d["pelvis_z"] + 0.08) * t
        rig.add_sculpted_box(
            f"FlareCell_{i}", (0.036 * s, 0.032 * s, 0.048 * s),
            (px, d["chest_front_y"] - 0.062 * s, pz),
            "accent" if i == 1 else "metal", bone="Chest", rot=(0.12, 0.48, 0.0), bevel=0.004 * s,
        )
    # Right-side tactical rangefinder antenna on cowl
    hr = d["head_r"]
    rig.add_sculpted_box(
        "RangePod", (0.036 * s, 0.07 * s, 0.062 * s),
        (-hr * 1.02, -hr * 0.05, d["head_z"] + hr * 0.14),
        "metal", bone="Head", bevel=0.005 * s,
    )
    rig.add_segment_limb(
        "RangeAntenna",
        (-hr * 1.04, 0.0, d["head_z"] + hr * 0.35),
        (-hr * 1.06, 0.03 * s, d["head_z"] + hr * 1.25),
        0.008 * s, 0.004 * s, "accent", bone="Head", segs=5, bulge=1.0,
    )
    # Belt tactical pouches
    for sgn in (-1.0, 1.0):
        rig.add_sculpted_box(
            f"BeltPouch_{'L' if sgn > 0 else 'R'}", (0.072 * s, 0.052 * s, 0.078 * s),
            (sgn * 0.155 * s, -0.078 * s, d["pelvis_z"] + 0.045 * s),
            "dark", bone="Pelvis", rot=(0.0, 0.0, sgn * 0.25), bevel=0.008 * s,
        )
        _ground_part_min_z(rig, f"BootToe_{'L' if sgn > 0 else 'R'}", 0.0)
    # Extra bow grip glow ring so the energy recurve reads crisply from overhead camera
    ha_l = d["hand_l"]
    rig.add_torus_part(
        "BowEmitter", 0.055 * s, 0.012 * s,
        ha_l + Vector((0.0, -0.18 * s, 0.0)), "accent", bone="WeaponL",
        rot=(0.0, math.pi * 0.5, 0.0), major_segs=12, minor_segs=5,
    )
    return rig.finalize_and_export(_out("solar_archer"), anim_style="ranged")


def build_frost_sentinel() -> dict:
    """Cryo Guard: Glacier-cyan & pearl-white crystalline ice warrior with jagged ice
    shoulder spikes, crested ice helm, frost circuit runes, and translucent frost kite-shield."""
    rig = HeroRig(
        name="frost_sentinel",
        height=2.10,
        build="armored",
        stance="heavy",
        palette={
            "primary": hex_color("#E4F1F8"),    # pearl-white frost plate
            "secondary": hex_color("#2A96CC"),  # glacier-blue ice trim
            "dark": hex_color("#143145"),       # deep polar navy undersuit
            "accent": hex_color("#4DF3FF"),     # cryo cyan glow
            "metal": hex_color("#BFE9FA"),      # frosted crystal steel
            "cloth": hex_color("#1D5B7A"),
            "glow_strength": 4.8,
        },
    )
    rig.build_base_body(
        armor_style="plated",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="spiked",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="helmet",
        skirt_tassets=True,
        belt_color="secondary",
        boot_color="primary",
        gauntlet_color="secondary",
        head_color="primary",
    )
    # Dark polar visor slit behind glowing cryo eyes for fierce contrast against white helm
    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]
    rig.add_sculpted_box(
        "VisorRecess", (hr * 1.18, 0.055 * s, hr * 0.24),
        (0.0, -hr * 0.85, hz + hr * 0.11),
        "dark", bone="Head", bevel=0.005 * s, curve_y=0.058 * s,
    )
    rig.add_visor_or_eyes(style="slit", color="accent")
    _shift_part(rig, "EyeSlit_L", (0.0, -0.022, 0.0))
    _shift_part(rig, "EyeSlit_R", (0.0, -0.022, 0.0))

    # Jagged crystalline ice helm crown (replaces blocky flat slab)
    for ox, oy, oz, rr, hh, ry in [
        (0.0, -0.01, 1.38, 0.036, 0.24, 0.0),
        (0.45, 0.04, 1.24, 0.028, 0.18, 0.28),
        (-0.45, 0.04, 1.24, 0.028, 0.18, -0.28),
        (0.80, 0.10, 1.04, 0.024, 0.16, 0.56),
        (-0.80, 0.10, 1.04, 0.024, 0.16, -0.56),
    ]:
        rig.add_cone_part(
            f"IceCrown_{ox:.2f}", rr * s, 0.004 * s, hh * s,
            (ox * hr, oy * hr, hz + oz * hr),
            "accent" if ox == 0.0 else "secondary", bone="Head",
            rot=(-0.18, ry, 0.0), segs=5, smooth=False,
        )

    rig.add_chest_emblem(shape="hex", color="accent", frame_color="secondary", scale=1.08)
    rig.add_body_runes(color="accent", style="circuits")

    # Translucent crystalline frost kite-shield on left arm
    frost_glass = make_material(
        "frost_sentinel_ShieldGlass",
        hex_color("#5EEBFF", alpha=0.66),
        metallic=0.18,
        roughness=0.12,
        emission=hex_color("#32E6FF"),
        emission_strength=2.6,
        alpha=0.66,
    )
    frost_core = make_material(
        "frost_sentinel_ShieldCore",
        hex_color("#EBFBFF", alpha=0.88),
        metallic=0.25,
        roughness=0.10,
        emission=hex_color("#94F8FF"),
        emission_strength=4.2,
        alpha=0.88,
    )
    rig.add_energy_shield(side="L", shape="kite", radius=0.46, color=frost_glass, core_color=frost_core)

    # Extra jagged crystalline shoulder shards, dorsal ice crown, and frost nozzle in R hand
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        sh = d[f"shoulder_{side.lower()}"]
        for idx, (ox, oy, oz, rr, hh, ry) in enumerate([
            (0.06, -0.02, 0.16, 0.044, 0.24, 0.34),
            (0.14, 0.03, 0.13, 0.034, 0.22, 0.72),
            (0.02, 0.07, 0.18, 0.032, 0.20, 0.18),
        ]):
            rig.add_cone_part(
                f"IceShard_{side}_{idx}", rr * s, 0.004 * s, hh * s,
                sh + Vector((sgn * ox * s, oy * s, oz * s)),
                "accent" if idx == 0 else "metal", bone=f"Arm{side}",
                rot=(-0.18, sgn * ry, 0.0), segs=5, smooth=False,
            )
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    # Back crystalline ridge fins
    for i, ox in enumerate((-0.14, 0.0, 0.14)):
        rig.add_cone_part(
            f"BackIce_{i}", 0.046 * s, 0.005 * s, (0.30 if i == 1 else 0.22) * s,
            (ox * s, d["chest_back_y"] + 0.08 * s, d["shoulder_z"] + (0.08 if i == 1 else 0.02) * s),
            "accent" if i == 1 else "secondary", bone="Chest",
            rot=(0.48, ox * 1.4, 0.0), segs=5, smooth=False,
        )
    # Proud frost-circuit glow strips across pecs so runes pop over plated armor
    py = d["chest_front_y"] - 0.075 * s
    for sgn in (1.0, -1.0):
        rig.add_sculpted_box(
            f"FrostVein_{'L' if sgn > 0 else 'R'}", (0.018 * s, 0.018 * s, 0.18 * s),
            (sgn * 0.135 * s, py, d["chest_z"] + 0.04 * s),
            "accent", bone="Chest", rot=(0.14, sgn * 0.62, -sgn * 0.18), bevel=0.002 * s,
        )
    # Right-hand cryo gauntlet crystal spike
    rig.add_wrist_cannons(side="R", style="cryo_nozzle", color="secondary", glow_color="accent")
    return rig.finalize_and_export(_out("frost_sentinel"), anim_style="heavy")


def build_pyro_nova() -> dict:
    """Solar Flare: Blazing orange & gold comic flame-flight hero with radiant back solar
    halo, layered fiery pauldrons, glowing amber chest core, and incandescent hand orbs."""
    rig = HeroRig(
        name="pyro_nova",
        height=2.00,
        build="heroic",
        stance="mystic",
        palette={
            "primary": hex_color("#D94A0B"),    # solar magma orange
            "secondary": hex_color("#F2B632"),  # radiant gold armor
            "dark": hex_color("#2B110B"),       # scorched obsidian undersuit
            "accent": hex_color("#FFD026"),     # incandescent amber flare
            "metal": hex_color("#FF8C1A"),      # burnished copper-orange
            "cloth": hex_color("#A82C08"),
            "glow_strength": 5.8,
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
        head_style="helmet",
        skirt_tassets=True,
        belt_color="secondary",
        boot_color="primary",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="glow_eyes", color="accent")
    _shift_part(rig, "Eye_L", (0.0, -0.020, 0.0))
    _shift_part(rig, "Eye_R", (0.0, -0.020, 0.0))
    rig.add_crown_or_horns(style="crown", color="secondary", glow_color="accent", scale=0.96)
    rig.add_chest_emblem(shape="core", color="accent", frame_color="secondary", scale=1.18)
    rig.add_solar_halo(radius=0.46, rays=8, color="accent", core_color="secondary")
    rig.add_aura_orbs(side="both", radius=0.056, count=2, color="accent")

    # Swept solar flame plumes on pauldrons, boots & helmet crown
    d = rig.dims
    s = d["s"]
    flame_mat = make_material(
        "pyro_nova_FlameTip",
        hex_color("#FF6A00"),
        metallic=0.08,
        roughness=0.18,
        emission=hex_color("#FF5500"),
        emission_strength=5.2,
    )
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        sh = d[f"shoulder_{side.lower()}"]
        rig.add_cone_part(
            f"PauldronFlame_{side}", 0.042 * s, 0.005 * s, 0.19 * s,
            sh + Vector((sgn * 0.085 * s, 0.03 * s, 0.135 * s)),
            flame_mat, bone=f"Arm{side}", rot=(0.35, sgn * 0.42, 0.0), segs=6,
        )
        # Boot flame-flight stabilizer jets
        an = d[f"ankle_{side.lower()}"]
        rig.add_cone_part(
            f"BootThruster_{side}", 0.042 * s, 0.016 * s, 0.14 * s,
            an + Vector((sgn * 0.072 * s, 0.055 * s, 0.06 * s)),
            "secondary", bone=f"Shin{side}", rot=(-0.38, sgn * 0.18, 0.0), segs=6,
        )
        rig.add_sphere_part(
            f"BootFlare_{side}", 0.030 * s,
            an + Vector((sgn * 0.078 * s, 0.085 * s, 0.030 * s)),
            "accent", bone=f"Shin{side}", segs=8, rings=6,
        )
        # Forearm heat-coil rings
        el = d[f"elbow_{side.lower()}"]
        ha = d[f"hand_{side.lower()}"]
        rig.add_torus_part(
            f"HeatCoil_{side}", 0.078 * s, 0.012 * s,
            el * 0.35 + ha * 0.65, "accent", bone=f"Forearm{side}",
            rot=(math.pi * 0.35, 0.0, 0.0), major_segs=14, minor_segs=5,
        )
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    # Central chest radiant flare ring
    rig.add_cone_part(
        "HelmFlame", 0.036 * s, 0.005 * s, 0.18 * s,
        (0.0, 0.04 * s, d["head_z"] + d["head_r"] * 1.48),
        flame_mat, bone="Head", rot=(0.38, 0.0, 0.0), segs=6,
    )
    return rig.finalize_and_export(_out("pyro_nova"), anim_style="mystic")


def build_psion_blade() -> dict:
    """Mindblade: Midnight-purple & neon-magenta psychic assassin with flowing cyber-scarf,
    sleek cowl with glowing magenta visor eyes, and twin glowing magenta energy katanas."""
    rig = HeroRig(
        name="psion_blade",
        height=1.88,
        build="nimble",
        stance="agile",
        palette={
            "primary": hex_color("#351A5C"),    # midnight purple
            "secondary": hex_color("#6C35AD"),  # royal violet armor trim
            "dark": hex_color("#140B22"),       # deep shadow stealth undersuit
            "accent": hex_color("#FF2BD6"),     # neon magenta psion energy
            "metal": hex_color("#966AD6"),
            "cloth": hex_color("#C624B3"),      # luminous orchid cyber-scarf
            "glow_strength": 5.6,
        },
    )
    rig.build_base_body(
        armor_style="sleek",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="pauldron",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="cowl",
        belt_color="secondary",
        boot_color="dark",
        gauntlet_color="secondary",
        head_color="dark",
    )
    rig.add_visor_or_eyes(style="slit", color="accent")
    rig.add_chest_emblem(shape="diamond", color="accent", frame_color="secondary", scale=0.95)
    rig.add_scarf(length=0.88, width=0.16, color="cloth", tails=2)
    rig.add_blade_or_claws(side="both", style="psion_blade", length=0.66, color="metal", glow_color="accent")
    rig.add_body_runes(color="accent", style="circuits")

    # Subtle neon-magenta scarf edge accents, forehead psion gem, and forearm energy emitter bands
    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    rig.add_sphere_part(
        "PsionGem", 0.024 * s,
        (0.0, -hr * 0.90, d["head_z"] + hr * 0.42),
        "accent", bone="Head", scale=(0.75, 0.45, 1.35), segs=8, rings=6,
    )
    # Sleek cowl fin tabs
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_poly_plate(
            f"CowlTab_{side}", [(0.0, 0.0), (sgn * 0.075 * s, 0.05 * s), (sgn * 0.03 * s, 0.12 * s)],
            0.014 * s, (sgn * hr * 0.86, 0.02 * s, d["head_z"] + hr * 0.36),
            "accent", bone="Head", rot=(-0.25, 0.0, -sgn * 0.45), bevel=0.002 * s,
        )
        # Dual forearm emitter cuffs linking katanas to gauntlets
        ha = d[f"hand_{side.lower()}"]
        el = d[f"elbow_{side.lower()}"]
        rig.add_torus_part(
            f"PsionCuff_{side}", 0.062 * s, 0.010 * s,
            el * 0.25 + ha * 0.75, "accent", bone=f"Forearm{side}",
            rot=(math.pi * 0.42, 0.0, 0.0), major_segs=14, minor_segs=5,
        )
        # Hip cyber-sheaths angled back
        rig.add_segment_limb(
            f"Sheath_{side}",
            (sgn * 0.175 * s, 0.04 * s, d["pelvis_z"] + 0.02 * s),
            (sgn * 0.235 * s, 0.28 * s, d["pelvis_z"] - 0.16 * s),
            0.018 * s, 0.012 * s, "dark", bone="Pelvis", segs=6, bulge=1.0,
        )
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    return rig.finalize_and_export(_out("psion_blade"), anim_style="agile")


def build_star_knight() -> dict:
    """Star Warden: Sapphire & radiant gold comic cosmic paladin with star-crested halo
    helm, luminous royal cape, glowing star chest emblem, and massive cosmic halberd."""
    rig = HeroRig(
        name="star_knight",
        height=2.20,
        build="armored",
        stance="combat",
        palette={
            "primary": hex_color("#123C8C"),    # deep cosmic sapphire
            "secondary": hex_color("#E2B93B"),  # radiant sovereign gold
            "dark": hex_color("#0E1A36"),       # starless navy undersuit
            "accent": hex_color("#7AEBFF"),     # astral cyan-white starlight
            "metal": hex_color("#F0D06B"),      # gilded alloy
            "cloth": hex_color("#1848A8"),      # luminous royal blue cape
            "glow_strength": 5.2,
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
        head_style="helmet",
        skirt_tassets=True,
        belt_color="secondary",
        boot_color="secondary",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="t_visor", color="accent")
    _shift_part(rig, "VisorBar", (0.0, -0.020, 0.0))
    _shift_part(rig, "VisorStem", (0.0, -0.020, 0.0))
    rig.add_crown_or_horns(style="halo_crown", color="secondary", glow_color="accent", scale=1.08)
    rig.add_chest_emblem(shape="star", color="accent", frame_color="secondary", scale=1.18)
    rig.add_cape(length=1.34, width_top=0.52, width_bot=0.98, color="cloth", accent_trim="secondary", clasp=True)
    rig.add_hammer_or_axe(side="R", style="halberd", length=1.42, color="secondary", head_color="metal", glow_color="accent")

    # Star-knight cosmic embellishments: gold chest star backing, astral hexes
    d = rig.dims
    s = d["s"]
    star_pts = []
    for i in range(10):
        rr = (0.122 if i % 2 == 0 else 0.054) * s
        a = math.pi * 0.5 + i * math.pi / 5.0
        star_pts.append((math.cos(a) * rr, math.sin(a) * rr))
    rig.add_poly_plate(
        "StarFrame", star_pts, 0.022 * s,
        (0.0, d["chest_front_y"] - 0.068 * s, d["chest_z"] + 0.04 * s),
        "secondary", bone="Chest", rot=(0.12, 0.0, 0.0), bevel=0.004 * s,
    )
    rig.add_floating_shards(count=4, radius=0.60, height_offset=0.22, color="accent", shape="hex")
    # Small ornate star-gem finial perched cleanly above the front halo crown
    rig.add_sphere_part(
        "StarCrestGem", 0.036 * s,
        (0.0, -d["head_r"] * 0.86, d["head_z"] + d["head_r"] * 1.46),
        "accent", bone="Head", scale=(0.85, 0.5, 1.35), segs=8, rings=6,
    )
    for side in ("L", "R"):
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    return rig.finalize_and_export(_out("star_knight"), anim_style="heavy")


def build_shadow_reaper() -> dict:
    """Dusk Wraith: Obsidian & neon-emerald phantom villain with hooded spectral cloak,
    tattered robe skirt, glowing emerald eyes under bone-pale mask, and huge emerald scythe."""
    rig = HeroRig(
        name="shadow_reaper",
        height=2.15,
        build="mystic",
        stance="mystic",
        palette={
            "primary": hex_color("#1A1F28"),    # obsidian shroud armor
            "secondary": hex_color("#364250"),  # weathered gunmetal trim
            "dark": hex_color("#0B0E14"),       # void black under-robe
            "accent": hex_color("#00FF88"),     # neon emerald spectral energy
            "metal": hex_color("#4B5968"),
            "cloth": hex_color("#141922"),      # tattered phantom cloak
            "skin": hex_color("#CAC6B8"),       # aged bone-pale mask
            "glow_strength": 5.8,
        },
    )
    rig.build_base_body(
        armor_style="robe",
        chest_plate=True,
        abs_plates=False,
        belt=True,
        shoulder_style="spiked",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="cowl",
        belt_color="secondary",
        boot_color="dark",
        gauntlet_color="secondary",
        head_color="dark",
    )
    rig.add_hood(color="cloth", rim_color="accent")
    _open_hood_front(rig, cut_y_ratio=0.18)

    # Angular bone-pale phantom skull mask + sharp dark sockets + fierce emerald eyes
    d = rig.dims
    s = d["s"]
    hr = d["head_r"]
    hz = d["head_z"]
    bone_mat = make_material("shadow_reaper_BoneMask", hex_color("#CFCBB8"), metallic=0.06, roughness=0.48)
    mask_pts = [
        (0.0, hr * 0.72),
        (hr * 0.46, hr * 0.44),
        (hr * 0.50, -hr * 0.08),
        (hr * 0.28, -hr * 0.34),
        (hr * 0.22, -hr * 0.86),
        (0.0, -hr * 0.98),
        (-hr * 0.22, -hr * 0.86),
        (-hr * 0.28, -hr * 0.34),
        (-hr * 0.50, -hr * 0.08),
        (-hr * 0.46, hr * 0.44),
    ]
    rig.add_poly_plate(
        "BoneMask", mask_pts, 0.052 * s,
        (0.0, -hr * 0.94, hz - hr * 0.02),
        bone_mat, bone="Head", rot=(0.08, 0.0, 0.0), bevel=0.008 * s, smooth=False,
    )
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        rig.add_sculpted_box(
            f"MaskSocket_{side}", (hr * 0.34, 0.036 * s, hr * 0.20),
            (sgn * hr * 0.22, -hr * 1.15, hz + hr * 0.14),
            "dark", bone="Head", rot=(0.08, -sgn * 0.28, sgn * 0.18), bevel=0.003 * s,
        )
        rig.add_sculpted_box(
            f"MaskEye_{side}", (hr * 0.26, 0.032 * s, hr * 0.095),
            (sgn * hr * 0.22, -hr * 1.24, hz + hr * 0.14),
            "accent", bone="Head", rot=(0.08, -sgn * 0.34, sgn * 0.18), bevel=0.002 * s,
        )
    # Sharp vertical grim jaw slits
    for i, ox in enumerate((-0.11, 0.0, 0.11)):
        rig.add_sculpted_box(
            f"MaskLine_{i}", (0.012 * s, 0.024 * s, hr * 0.34),
            (ox * hr, -hr * 1.19, hz - hr * 0.52),
            "dark", bone="Head", bevel=0.002 * s,
        )

    rig.add_cape(length=1.38, width_top=0.50, width_bot=1.06, color="cloth", accent_trim="accent", tattered=True, clasp=True)
    rig.add_robe_skirt(length=0.84, color="cloth", trim_color="accent", tattered=True)
    rig.add_chest_emblem(shape="rune", color="accent", frame_color="secondary", scale=1.05)
    rig.add_hammer_or_axe(side="R", style="scythe", length=1.48, color="secondary", head_color="metal", glow_color="accent")
    rig.add_floating_shards(count=4, radius=0.58, height_offset=0.14, color="accent", shape="crystal")

    # Spectral mantle rib straps across front chest
    for i in range(2):
        rig.add_torus_part(
            f"MantleBand_{i}", (0.165 + i * 0.045) * s, 0.016 * s,
            (0.0, -0.02 * s, d["shoulder_z"] - (0.02 + i * 0.09) * s),
            "secondary" if i == 0 else "accent", bone="Chest",
            rot=(0.24, 0.0, 0.0), major_segs=16, minor_segs=5,
        )
    for side in ("L", "R"):
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    return rig.finalize_and_export(_out("shadow_reaper"), anim_style="mystic")


def build_titan_colossus() -> dict:
    """Siegebreaker: Massive gunmetal & molten-crimson armored siege mech-villain with
    horned juggernaut helm, dual shoulder rail-cannons, wrist cannons, blazing crimson
    reactor core, and heavy glowing circuit veins."""
    rig = HeroRig(
        name="titan_colossus",
        height=2.36,
        build="colossus",
        stance="heavy",
        palette={
            "primary": hex_color("#363E4A"),    # heavy gunmetal plate
            "secondary": hex_color("#5E6A7C"),  # reinforced steel framing
            "dark": hex_color("#181C22"),       # dark mech chassis
            "accent": hex_color("#FF2A1F"),     # molten crimson reactor glow
            "metal": hex_color("#8492A6"),      # bright railgun barrel steel
            "cloth": hex_color("#252B33"),
            "glow_strength": 5.8,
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
        belt_color="secondary",
        boot_color="primary",
        gauntlet_color="primary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="angry_eyes", color="accent")
    rig.add_crown_or_horns(style="spiked_helm", color="secondary", glow_color="accent", scale=1.08)
    rig.add_chest_emblem(shape="core", color="accent", frame_color="secondary", scale=1.22)
    rig.add_wrist_cannons(side="both", style="blaster", color="secondary", glow_color="accent")
    rig.add_body_runes(color="accent", style="cracks")

    # Elevated heavy dual shoulder rail-cannons for unmistakably intimidating siege mech silhouette
    d = rig.dims
    s = d["s"]
    bp = d["bp"]
    py = d["chest_front_y"] - 0.115 * s
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        c_base = Vector((sgn * (d["shoulder_x"] * 0.72), d["chest_back_y"] * 0.88, d["shoulder_z"] + 0.16 * s))
        c_end = c_base + Vector((0.0, -0.46 * s, 0.08 * s))
        rig.add_segment_limb(
            f"RailMount_{side}",
            Vector((sgn * (d["shoulder_x"] * 0.66), d["chest_back_y"] * 0.80, d["shoulder_z"] + 0.04 * s)),
            c_base + Vector((0.0, -0.06 * s, 0.0)),
            0.055 * s, 0.048 * s, "secondary", bone="Chest", segs=6, bulge=1.0,
        )
        rig.add_segment_limb(f"ShoulderCannon_{side}", c_base, c_end, 0.072 * s, 0.056 * s, "metal", bone="Chest", segs=8, bulge=1.04)
        rig.add_sphere_part(f"CannonCore_{side}", 0.048 * s, c_end, "accent", bone="Chest", segs=8, rings=6)

        # Chest diagonal molten conduit veins proud of heavy pec plates
        rig.add_sculpted_box(
            f"MoltenVeinChest_{side}", (0.026 * s, 0.024 * s, 0.22 * s),
            (sgn * 0.18 * s, py, d["chest_z"] + 0.04 * s),
            "accent", bone="Chest", rot=(0.14, sgn * 0.62, -sgn * 0.20), bevel=0.003 * s,
        )
        # Upper-arm heavy armor piston + glowing molten seam
        sh = d[f"shoulder_{side.lower()}"]
        el = d[f"elbow_{side.lower()}"]
        rig.add_sculpted_box(
            f"MoltenVeinArm_{side}", (0.024 * s, 0.026 * s, 0.20 * s),
            (sh + el) * 0.5 + Vector((sgn * bp["arm_r"] * s * 1.12, -0.02 * s, 0.0)),
            "accent", bone=f"Arm{side}", rot=(0.18, sgn * 0.25, 0.0), bevel=0.003 * s,
        )
        # Knee hydraulic guard spike
        kn = d[f"knee_{side.lower()}"]
        rig.add_cone_part(
            f"KneeSpike_{side}", 0.036 * s, 0.008 * s, 0.12 * s,
            kn + Vector((0.0, -bp["shin_r"] * s * 1.28, 0.02 * s)),
            "accent", bone=f"Shin{side}", rot=(-math.pi * 0.48, 0.0, 0.0), segs=6,
        )
        # Dorsal exhaust stacks behind shoulder rail-cannons
        rig.add_segment_limb(
            f"BackStack_{side}",
            (sgn * 0.16 * s, d["chest_back_y"] + 0.10 * s, d["chest_z"] - 0.12 * s),
            (sgn * 0.18 * s, d["chest_back_y"] + 0.16 * s, d["shoulder_z"] + 0.22 * s),
            0.052 * s, 0.044 * s, "dark", bone="Chest", segs=8, bulge=1.0,
        )
        rig.add_sphere_part(
            f"BackStackGlow_{side}", 0.036 * s,
            (sgn * 0.18 * s, d["chest_back_y"] + 0.16 * s, d["shoulder_z"] + 0.22 * s),
            "accent", bone="Chest", segs=8, rings=6,
        )
        _ground_part_min_z(rig, f"BootToe_{side}", 0.0)
    # Armored juggernaut neck cowl collar
    rig.add_torus_part(
        "SiegeCollar", 0.17 * s, 0.034 * s,
        (0.0, 0.0, d["shoulder_z"] + 0.045 * s),
        "secondary", bone="Chest", rot=(0.12, 0.0, 0.0), major_segs=16, minor_segs=6,
    )
    # Dorsal central reactor housing
    rig.add_sculpted_box(
        "BackReactor", (0.20 * s, 0.11 * s, 0.28 * s),
        (0.0, d["chest_back_y"] + 0.07 * s, d["chest_z"] + 0.02 * s),
        "secondary", bone="Chest", bevel=0.018 * s,
    )
    rig.add_sphere_part(
        "BackReactorCore", 0.068 * s,
        (0.0, d["chest_back_y"] + 0.132 * s, d["chest_z"] + 0.02 * s),
        "accent", bone="Chest", segs=10, rings=6,
    )
    return rig.finalize_and_export(_out("titan_colossus"), anim_style="heavy")


BUILDERS = {
    "blink_runner": build_blink_runner,
    "solar_archer": build_solar_archer,
    "frost_sentinel": build_frost_sentinel,
    "pyro_nova": build_pyro_nova,
    "psion_blade": build_psion_blade,
    "star_knight": build_star_knight,
    "shadow_reaper": build_shadow_reaper,
    "titan_colossus": build_titan_colossus,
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
            raise ValueError(f"Unknown Batch C unit: {key}")
        results.append(BUILDERS[key]())

    print("=== BATCH C SUMMARY ===")
    for r in results:
        status = "OK" if r["kb"] < 400.0 else "LARGE"
        print(f"  [{status}] {r['name']}.glb: {r['kb']} KB | {r['tris']} tris | {r['verts']} verts | {r['bones']} bones")


if __name__ == "__main__":
    main()
