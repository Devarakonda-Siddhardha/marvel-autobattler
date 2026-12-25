"""Batch A sculpted comic-hero models for Skyforge Tactics (Blender 4.0.2).

Builds 9 original heroes into assets/models/:
  1. iron_man.glb        - Volt Knight
  2. captain_america.glb - Bulwark
  3. thor.glb            - Stormcaller Aska
  4. hulk.glb            - Brute Mossback
  5. spider_man.glb      - Weave
  6. doctor_strange.glb  - Warden Ilex
  7. scarlet_witch.glb   - Ember Seer
  8. wolverine.glb       - Claw Rook
  9. black_panther.glb   - Nightpaw

Usage:
  blender --background --python tools/blender/build_batch_a.py
  blender --background --python tools/blender/build_batch_a.py -- --only iron_man
"""

from __future__ import annotations

import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from hero_builder import HeroRig, hex_color  # noqa: E402

PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models")


def _out(unit_id: str) -> str:
    return os.path.join(OUT_DIR, f"{unit_id}.glb")


def build_iron_man() -> dict:
    """Volt Knight: Crimson & burnished brass power armor, glowing cyan triangular chest core,
    sleek horned visor helmet, shoulder thrust vents, wrist cannons."""
    rig = HeroRig(
        name="iron_man",
        height=2.02,
        build="armored",
        stance="combat",
        palette={
            "primary": hex_color("#A91D24"),    # deep crimson armor
            "secondary": hex_color("#C9963A"),  # burnished brass
            "dark": hex_color("#202630"),       # slate undersuit joints
            "accent": hex_color("#00E5FF"),     # cyan arc core
            "metal": hex_color("#D5B263"),
            "glow_strength": 5.5,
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
    )
    rig.add_visor_or_eyes(style="slit", color="accent")
    rig.add_crown_or_horns(style="ear_fins", color="secondary", scale=0.88)
    rig.add_chest_emblem(shape="triangle", color="accent", frame_color="secondary", scale=1.18)
    rig.add_shoulder_cannons(side="both", style="thruster", color="secondary", glow_color="accent")
    rig.add_wrist_cannons(side="both", style="blaster", color="secondary", glow_color="accent")
    # Glowing dorsal spine vents + knee jets
    d = rig.dims
    s = d["s"]
    rig.add_sculpted_box("BackReactor", (0.14 * s, 0.08 * s, 0.22 * s),
                         (0.0, d["chest_back_y"] + 0.04 * s, d["chest_z"] + 0.04 * s),
                         "secondary", bone="Chest", bevel=0.014 * s)
    rig.add_sphere_part("BackReactorGlow", 0.048 * s,
                        (0.0, d["chest_back_y"] + 0.085 * s, d["chest_z"] + 0.04 * s),
                        "accent", bone="Chest", segs=8, rings=6)
    return rig.finalize_and_export(_out("iron_man"), anim_style="standard")


def build_captain_america() -> dict:
    """Bulwark: Royal cobalt & brushed silver tactical armor, glowing hexagonal energy buckler
    on left arm, crested tactical helm, winged shoulder guards."""
    rig = HeroRig(
        name="captain_america",
        height=2.0,
        build="heroic",
        stance="combat",
        palette={
            "primary": hex_color("#1D4EA8"),    # royal cobalt
            "secondary": hex_color("#CBD5E1"),  # brushed silver
            "dark": hex_color("#1B2436"),       # dark tactical harness
            "accent": hex_color("#4FC3F7"),     # energy buckler cyan
            "metal": hex_color("#DCE3EC"),
            "cloth": hex_color("#1E3A6E"),
            "skin": hex_color("#D8AE90"),
            "glow_strength": 4.2,
        },
    )
    rig.build_base_body(
        armor_style="plated",
        chest_plate=True,
        abs_plates=True,
        belt=True,
        shoulder_style="winged",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="helmet",
        skirt_tassets=True,
        belt_color="dark",
        boot_color="secondary",
        gauntlet_color="secondary",
    )
    rig.add_visor_or_eyes(style="t_visor", color="accent")
    rig.add_crown_or_horns(style="crest", color="secondary", scale=1.0)
    rig.add_chest_emblem(shape="hex", color="accent", frame_color="secondary", scale=1.08)
    rig.add_energy_shield(side="L", shape="hex", radius=0.40, color="accent", core_color="secondary")
    # Small tactical waist pouches
    d = rig.dims
    s = d["s"]
    for sgn in (-1.0, 1.0):
        rig.add_sculpted_box(f"Pouch_{'L' if sgn > 0 else 'R'}", (0.075 * s, 0.055 * s, 0.08 * s),
                             (sgn * 0.145 * s, -0.095 * s, d["pelvis_z"] + 0.055 * s),
                             "dark", bone="Pelvis", bevel=0.01 * s)
    return rig.finalize_and_export(_out("captain_america"), anim_style="standard")


def build_thor() -> dict:
    """Stormcaller Aska: Silver-plated Nordic battle armor, flowing azure cloak, winged silver helm,
    massive glowing sky-blue rune hammer-axe in right hand."""
    rig = HeroRig(
        name="thor",
        height=2.14,
        build="armored",
        stance="heavy",
        palette={
            "primary": hex_color("#9BA8B8"),    # silver-plated Nordic armor
            "secondary": hex_color("#D5B46A"),  # antique gold trim
            "dark": hex_color("#243042"),       # deep slate mail
            "accent": hex_color("#64D8FF"),     # sky-blue storm rune
            "metal": hex_color("#DCE6F2"),
            "cloth": hex_color("#1565C0"),      # azure cloak
            "skin": hex_color("#E2B89A"),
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
        boot_color="dark",
        gauntlet_color="secondary",
    )
    rig.add_visor_or_eyes(style="glow_eyes", color="accent")
    rig.add_crown_or_horns(style="winged_helm", color="metal", scale=1.18)
    rig.add_chest_emblem(shape="chevron", color="accent", frame_color="secondary", scale=1.12)
    rig.add_cape(length=1.28, width_top=0.52, width_bot=0.96, color="cloth", accent_trim="secondary", clasp=True)
    rig.add_hammer_or_axe(side="R", style="hammer_axe", length=1.26, color="dark", head_color="metal", glow_color="accent")
    rig.add_floating_shards(count=4, radius=0.56, height_offset=0.14, color="accent", shape="crystal")
    return rig.finalize_and_export(_out("thor"), anim_style="heavy")


def build_hulk() -> dict:
    """Brute Mossback: Hulking moss-green stone-skinned colossus (2.3 tall) with rocky shoulder ridges,
    glowing emerald runes, tattered violet war-sash, massive clenched fists."""
    rig = HeroRig(
        name="hulk",
        height=2.30,
        build="colossus",
        stance="brawler",
        palette={
            "primary": hex_color("#4B6B43"),    # moss-green stone
            "secondary": hex_color("#687A5C"),  # lichen ridge stone
            "dark": hex_color("#2F382D"),       # crevice shadow
            "accent": hex_color("#00FF94"),     # emerald runes
            "metal": hex_color("#5E6F57"),
            "cloth": hex_color("#5A2D82"),      # tattered violet war-sash
            "skin": hex_color("#4F7444"),       # stone-moss flesh
            "glow_strength": 4.8,
        },
    )
    rig.build_base_body(
        armor_style="stone",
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
    )
    rig.add_visor_or_eyes(style="angry_eyes", color="accent")
    rig.add_body_runes(color="accent", style="cracks")
    rig.add_sash(color="cloth", trim_color="accent", tattered=True, length=0.62)
    # Extra rocky dorsal spikes
    d = rig.dims
    s = d["s"]
    for i, ox in enumerate((-0.14, 0.0, 0.14)):
        rig.add_cone_part(
            f"BackRidge_{i}", 0.075 * s, 0.015 * s, 0.24 * s,
            (ox * s, d["chest_back_y"] + 0.07 * s, d["shoulder_z"] + (0.04 if i == 1 else -0.02) * s),
            "secondary", bone="Chest", rot=(0.45, 0.0, 0.0), segs=6,
        )
    return rig.finalize_and_export(_out("hulk"), anim_style="heavy")


def build_spider_man() -> dict:
    """Weave: Agile crimson & midnight-indigo acrobat suit (1.85 tall) with silver glowing goggles,
    dual silver thread-launchers on wrists, sleek athletic cowl & scarf (NO Marvel web grid!)."""
    rig = HeroRig(
        name="spider_man",
        height=1.85,
        build="nimble",
        stance="agile",
        palette={
            "primary": hex_color("#C62828"),    # agile crimson
            "secondary": hex_color("#C8D4E6"),  # brushed silver goggles/launchers
            "dark": hex_color("#1B285C"),       # midnight indigo suit
            "accent": hex_color("#B8F2FF"),     # pale silver-cyan goggle glow
            "metal": hex_color("#D8E2EE"),
            "cloth": hex_color("#B71C1C"),      # athletic scarf
            "glow_strength": 3.8,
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
        head_style="cowl",
        belt_color="dark",
        boot_color="primary",
        gauntlet_color="primary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="goggles", color="accent", frame_color="secondary")
    rig.add_chest_emblem(shape="diamond", color="secondary", frame_color="dark", scale=0.95)
    rig.add_wrist_cannons(side="both", style="web_launcher", color="secondary", glow_color="accent")
    rig.add_scarf(length=0.72, width=0.14, color="cloth", tails=2)
    return rig.finalize_and_export(_out("spider_man"), anim_style="agile")


def build_doctor_strange() -> dict:
    """Warden Ilex: Deep teal & gold mystic coat, tall collared mantle,
    glowing amber runic halo rings orbiting wrists/back."""
    rig = HeroRig(
        name="doctor_strange",
        height=2.02,
        build="mystic",
        stance="mystic",
        palette={
            "primary": hex_color("#0F5E66"),    # deep teal mystic coat
            "secondary": hex_color("#D4A13B"),  # antique gold trim
            "dark": hex_color("#132A30"),       # slate-teal boots/undersuit
            "accent": hex_color("#FFAB00"),     # glowing amber runes
            "metal": hex_color("#E2BC5F"),
            "cloth": hex_color("#144954"),
            "skin": hex_color("#DFB496"),
            "glow_strength": 5.0,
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
        head_color="dark",
    )
    rig.add_visor_or_eyes(style="glow_eyes", color="accent")
    rig.add_crown_or_horns(style="halo_crown", color="secondary", glow_color="accent", scale=0.96)
    rig.add_high_collar(color="cloth", trim_color="secondary", height=0.25, flair=0.16)
    rig.add_robe_skirt(length=0.78, color="primary", trim_color="secondary", tattered=False)
    rig.add_cape(length=1.18, width_top=0.46, width_bot=0.82, color="cloth", accent_trim="secondary", clasp=True)
    rig.add_chest_emblem(shape="circle", color="accent", frame_color="secondary", scale=1.08)
    rig.add_arcane_rings(location="both", count=2, radius=0.18, color="accent", shards=True)
    return rig.finalize_and_export(_out("doctor_strange"), anim_style="mystic")


def build_scarlet_witch() -> dict:
    """Ember Seer: Rose-crimson battle robes, sleek sweeping dark cloak,
    glowing crimson crown crest, floating hex spheres around hands."""
    rig = HeroRig(
        name="scarlet_witch",
        height=1.92,
        build="mystic",
        stance="mystic",
        palette={
            "primary": hex_color("#B3264D"),    # rose-crimson robes
            "secondary": hex_color("#3D1528"),  # wine-plum trim
            "dark": hex_color("#1C1320"),       # sweeping dark cloak
            "accent": hex_color("#FF3366"),     # bright crimson hex glow
            "metal": hex_color("#D87093"),
            "cloth": hex_color("#241122"),
            "skin": hex_color("#E6BDA6"),
            "glow_strength": 5.4,
        },
    )
    rig.build_base_body(
        armor_style="robe",
        chest_plate=True,
        abs_plates=False,
        belt=True,
        shoulder_style="pauldron",
        boot_style="armored",
        gauntlet_style="armored",
        head_style="cowl",
        belt_color="secondary",
        boot_color="dark",
        gauntlet_color="primary",
        head_color="dark",
    )
    rig.add_visor_or_eyes(style="glow_eyes", color="accent")
    rig.add_crown_or_horns(style="crown", color="accent", glow_color="accent", scale=1.05)
    rig.add_robe_skirt(length=0.80, color="primary", trim_color="accent", tattered=True)
    rig.add_cape(length=1.22, width_top=0.44, width_bot=0.92, color="dark", accent_trim="primary", tattered=True, clasp=True)
    rig.add_chest_emblem(shape="diamond", color="accent", frame_color="secondary", scale=1.0)
    rig.add_aura_orbs(side="both", radius=0.072, count=2, color="accent")
    rig.add_floating_shards(count=5, radius=0.56, height_offset=0.10, color="accent", shape="hex")
    return rig.finalize_and_export(_out("scarlet_witch"), anim_style="mystic")


def build_wolverine() -> dict:
    """Claw Rook: Amber-gold & slate-blue rugged brawler vest (1.85 tall),
    dark scarred cowl with swept ear-fins, twin triple plasma-steel claw gauntlets."""
    rig = HeroRig(
        name="wolverine",
        height=1.85,
        build="bulky",
        stance="brawler",
        palette={
            "primary": hex_color("#D89B1E"),    # amber-gold vest
            "secondary": hex_color("#2F486A"),  # slate-blue tactical trim
            "dark": hex_color("#202B3B"),       # dark slate pants & cowl
            "accent": hex_color("#80ECFF"),     # plasma-steel claw sheen
            "metal": hex_color("#DCE6F0"),      # forged steel
            "skin": hex_color("#D4A582"),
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
        head_style="cowl",
        bare_arms=True,
        belt_color="dark",
        boot_color="secondary",
        gauntlet_color="secondary",
        head_color="dark",
    )
    rig.add_visor_or_eyes(style="angry_eyes", color="accent")
    rig.add_crown_or_horns(style="ear_fins", color="dark", scale=1.32)
    rig.add_chest_emblem(shape="chevron", color="secondary", frame_color="dark", scale=1.18)
    rig.add_blade_or_claws(side="both", style="claws", length=0.44, color="metal", glow_color="accent", count=3)
    return rig.finalize_and_export(_out("wolverine"), anim_style="brawler")


def build_black_panther() -> dict:
    """Nightpaw: Matte obsidian panther-helm stealth armor with glowing violet kinetic circuit lines
    & energy claws."""
    rig = HeroRig(
        name="black_panther",
        height=1.96,
        build="nimble",
        stance="agile",
        palette={
            "primary": hex_color("#232736"),    # crisp charcoal-obsidian plates
            "secondary": hex_color("#3D4459"),  # gunmetal trim
            "dark": hex_color("#11131B"),       # shadow undersuit
            "accent": hex_color("#C25BFF"),     # violet kinetic circuits
            "metal": hex_color("#5C647D"),
            "glow_strength": 5.4,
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
        head_style="cowl",
        belt_color="secondary",
        boot_color="dark",
        gauntlet_color="secondary",
        head_color="primary",
    )
    rig.add_visor_or_eyes(style="slit", color="accent")
    rig.add_crown_or_horns(style="cat_ears", color="primary", scale=1.1)
    rig.add_body_runes(color="accent", style="circuits")
    # Silver-violet kinetic tooth collar
    d = rig.dims
    s = d["s"]
    for i in range(5):
        ang = -0.8 + i * 0.4
        rig.add_cone_part(
            f"Tooth_{i}", 0.018 * s, 0.004 * s, 0.055 * s,
            (math.sin(ang) * 0.145 * s, -math.cos(ang) * 0.145 * s, d["shoulder_z"] + 0.03 * s),
            "accent" if i == 2 else "metal", bone="Chest",
            rot=(math.pi * 0.85, 0.0, ang), segs=5,
        )
    rig.add_blade_or_claws(side="both", style="energy_claws", length=0.34, color="metal", glow_color="accent", count=3)
    return rig.finalize_and_export(_out("black_panther"), anim_style="agile")


BUILDERS = {
    "iron_man": build_iron_man,
    "captain_america": build_captain_america,
    "thor": build_thor,
    "hulk": build_hulk,
    "spider_man": build_spider_man,
    "doctor_strange": build_doctor_strange,
    "scarlet_witch": build_scarlet_witch,
    "wolverine": build_wolverine,
    "black_panther": build_black_panther,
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
            raise ValueError(f"Unknown Batch A unit: {key}")
        results.append(BUILDERS[key]())

    print("=== BATCH A SUMMARY ===")
    for r in results:
        status = "OK" if r["kb"] < 400.0 else "LARGE"
        print(f"  [{status}] {r['name']}.glb: {r['kb']} KB | {r['tris']} tris | {r['verts']} verts | {r['bones']} bones")


if __name__ == "__main__":
    main()
