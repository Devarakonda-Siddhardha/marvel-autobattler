"""Build & verify Batch D (6 brand-new Marvel Heroes & Villains) using Bob 1.3.1:
1. deadpool       (small_fast) - Crimson/charcoal Merc with white eyes, crossed back katanas + dual hand katanas
2. daredevil      (small_fast) - Crimson armored acrobat, devil horns, dual billy clubs
3. ghost_rider    (normal)     - Custom matte ivory skull + roaring flame crown, spiked biker jacket, hellfire chain
4. silver_surfer  (floating)   - Satin-silver Herald hovering on wide sleek cosmic surfboard + cyan wrist rings
5. green_goblin   (floating)   - Emerald armor, purple pointed hood & satchel, Bat-Glider, orange Pumpkin Bomb
6. juggernaut     (huge)       - Massive crimson-rust colossus with huge smooth domed Cyttorak helmet & gauntlets
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path
from typing import Dict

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
COMBINED_SHEET_OUT = OUT_DIR / "v13_batch_d_sheet.png"
SILHOUETTE_TMP = PIPES_DIR / "_batch_d_silhouettes.png"
COLOR_TMP = PIPES_DIR / "_batch_d_color.png"


# ---------------------------------------------------------------------------
# 1. deadpool (small_fast)
# ---------------------------------------------------------------------------
def make_deadpool() -> HeroConfig:
    crimson = (0.76, 0.14, 0.16)
    charcoal = (0.20, 0.22, 0.27)
    steel = (0.74, 0.78, 0.85)
    leather = (0.36, 0.24, 0.18)

    m_char = mat_expr("dp_char", charcoal, metallic=0.06, roughness=0.68)
    m_steel = mat_expr("dp_steel", steel, metallic=0.14, roughness=0.52)
    m_belt = mat_expr("dp_belt", leather, metallic=0.05, roughness=0.74)
    m_white = mat_expr("dp_eye_w", (0.97, 0.98, 1.0), emissive=True)

    extra = f"""
# Dark oval eye patches framing bright expressive white eyes (head center: 0, -0.02, 1.44)
dp_patch_l = box(0.115, 0.05, 0.11, at=(0.082, -0.195, 1.45), rot=(0, 12, 0)) | bevel(all, 0.02) | bind(p, "head") | {m_char}
dp_patch_r = box(0.115, 0.05, 0.11, at=(-0.082, -0.195, 1.45), rot=(0, -12, 0)) | bevel(all, 0.02) | bind(p, "head") | {m_char}
dp_eye_l = box(0.055, 0.03, 0.032, at=(0.084, -0.222, 1.455), rot=(0, 14, 0)) | bind(p, "head") | {m_white}
dp_eye_r = box(0.055, 0.03, 0.032, at=(-0.084, -0.222, 1.455), rot=(0, -14, 0)) | bind(p, "head") | {m_white}

# Tactical X chest straps & chunky utility belt buckle
dp_harness = join(
  box(0.065, 0.28, 0.42, at=(0, -0.04, 0.90), rot=(0, 34, 0)) | bevel(all, 0.012),
  box(0.065, 0.28, 0.42, at=(0, -0.04, 0.90), rot=(0, -34, 0)) | bevel(all, 0.012),
  box(0.38, 0.26, 0.09, at=(0, -0.01, 0.62)) | bevel(all, 0.016)
) | bind(p, "chest") | {m_belt}
dp_buckle = box(0.11, 0.06, 0.09, at=(0, -0.15, 0.62)) | bevel(all, 0.014) | bind(p, "hips") | {m_steel}

# Iconic crossed twin scabbards + protruding katana hilts behind back!
_dp_scab_a = join(
  box(0.055, 0.038, 0.78, at=(0.0, 0.19, 1.12), rot=(0, 38, 0)) | bevel(all, 0.008),
  box(0.048, 0.048, 0.22, at=(0.29, 0.19, 1.48), rot=(0, 38, 0)) | bevel(all, 0.008)
)
_dp_scab_b = join(
  box(0.055, 0.038, 0.78, at=(0.0, 0.21, 1.12), rot=(0, -38, 0)) | bevel(all, 0.008),
  box(0.048, 0.048, 0.22, at=(-0.29, 0.21, 1.48), rot=(0, -38, 0)) | bevel(all, 0.008)
)
dp_back_gear = join(_dp_scab_a, _dp_scab_b) | bind(p, "chest") | {m_char}

# Dual held katanas explicitly bound per hand (NO mirror bleed!)
dp_katana_l = join(
  cylinder(0.022, 0.20, segs=10) | rot(78, 0, -10) | move(0.54, -0.16, 0.68),
  box(0.026, 0.06, 0.68, at=(0.60, -0.52, 0.76), rot=(78, 0, -10)) | bevel(all, 0.005)
) | bind(p, "hand_l") | {m_steel}
dp_katana_r = join(
  cylinder(0.022, 0.20, segs=10) | rot(78, 0, 10) | move(-0.54, -0.16, 0.68),
  box(0.026, 0.06, 0.68, at=(-0.60, -0.52, 0.76), rot=(78, 0, 10)) | bevel(all, 0.005)
) | bind(p, "hand_r") | {m_steel}
"""

    return HeroConfig(
        hero_id="deadpool",
        archetype="small_fast",
        main_color=crimson,
        secondary_color=charcoal,
        accent_color=steel,
        eye_color=(0.98, 0.99, 1.0),
        eye_emissive=True,
        metallic=0.06,
        roughness=0.66,
        shoulder_pad_scale=1.05,
        gauntlet_scale=1.1,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 2. daredevil (small_fast)
# ---------------------------------------------------------------------------
def make_daredevil() -> HeroConfig:
    dd_red = (0.72, 0.14, 0.16)
    dd_dark = (0.42, 0.10, 0.14)
    dd_accent = (0.94, 0.30, 0.28)
    skin = (0.86, 0.66, 0.54)

    m_red = mat_expr("dd_red", dd_red, metallic=0.10, roughness=0.58)
    m_dark = mat_expr("dd_dark", dd_dark, metallic=0.08, roughness=0.64)
    m_club = mat_expr("dd_club", (0.92, 0.24, 0.22), metallic=0.12, roughness=0.54)
    m_skin = mat_expr("dd_skin", skin, metallic=0.02, roughness=0.72)

    extra = f"""
# Lower jaw skin patch + bold sculpted devil horns on cowl (head center: 0, -0.02, 1.44)
dd_jaw = box(0.22, 0.12, 0.14, at=(0, -0.18, 1.32)) | bevel(all, 0.035) | bind(p, "head") | {m_skin}
_dd_horn_l = tube([(0.10, -0.10, 1.61), (0.14, -0.12, 1.72), (0.17, -0.10, 1.80)], [0.036, 0.024, 0.008], segs=10)
_dd_horn_r = tube([(-0.10, -0.10, 1.61), (-0.14, -0.12, 1.72), (-0.17, -0.10, 1.80)], [0.036, 0.024, 0.008], segs=10)
dd_horns = join(_dd_horn_l, _dd_horn_r) | bind(p, "head") | smooth(40) | {m_red}

# Raised chest harness & thigh holster strap
dd_chest = join(
  box(0.08, 0.05, 0.14, at=(-0.05, -0.16, 0.96)) | bevel(all, 0.012),
  box(0.08, 0.05, 0.14, at=(0.05, -0.16, 0.96)) | bevel(all, 0.012),
  box(0.36, 0.24, 0.06, at=(0, -0.01, 0.63)) | bevel(all, 0.012)
) | bind(p, "chest") | {m_dark}

# Dual billy clubs explicitly bound per hand + connecting wire loop
dd_club_l = cylinder(0.030, 0.42, segs=12) | rot(82, 0, -14) | move(0.56, -0.26, 0.72) | bind(p, "hand_l") | {m_club}
dd_club_r = cylinder(0.030, 0.42, segs=12) | rot(82, 0, 14) | move(-0.56, -0.26, 0.72) | bind(p, "hand_r") | {m_club}
"""

    return HeroConfig(
        hero_id="daredevil",
        archetype="small_fast",
        main_color=dd_red,
        secondary_color=dd_dark,
        accent_color=dd_accent,
        eye_color=(0.98, 0.26, 0.24),
        eye_emissive=True,
        metallic=0.10,
        roughness=0.58,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 3. ghost_rider (normal, custom_head=True)
# ---------------------------------------------------------------------------
def make_ghost_rider() -> HeroConfig:
    jacket = (0.20, 0.22, 0.26)
    pants = (0.18, 0.20, 0.25)
    ivory = (0.94, 0.91, 0.84)
    flame = (1.00, 0.48, 0.08)
    gold_flame = (1.00, 0.84, 0.20)
    steel = (0.72, 0.76, 0.82)

    m_ivory = mat_expr("gr_skull", ivory, metallic=0.04, roughness=0.60)
    m_socket = mat_expr("gr_socket", (0.14, 0.14, 0.18), metallic=0.04, roughness=0.78)
    m_flame = mat_expr("gr_flame", (1.00, 0.42, 0.05), emissive=True)
    m_gold_f = mat_expr("gr_gflame", (1.00, 0.72, 0.12), emissive=True)
    m_steel = mat_expr("gr_steel", steel, metallic=0.14, roughness=0.52)

    extra = f"""
# Custom sculpted Ghost Rider skull (normal head center: 0, 0, 1.69)
_gr_cranium = icosphere(0.245, 3) | scale(0.95, 1.02, 1.04) | move(0, -0.01, 1.72)
_gr_jaw = box(0.28, 0.22, 0.20, at=(0, -0.10, 1.54)) | bevel(all, 0.045, segs=2)
gr_skull = join(_gr_cranium, _gr_jaw) | remesh(0.026) | bind(p, "head") | smooth(40) | {m_ivory}

# Deep skull eye sockets + fiery embers
gr_eyes = join(
  icosphere(0.056, 2) | scale(1.1, 0.65, 0.85) | move(0.085, -0.22, 1.70),
  icosphere(0.056, 2) | scale(1.1, 0.65, 0.85) | move(-0.085, -0.22, 1.70)
) | bind(p, "head") | {m_socket}
gr_embers = join(
  icosphere(0.028, 2) | move(0.085, -0.245, 1.70),
  icosphere(0.028, 2) | move(-0.085, -0.245, 1.70)
) | bind(p, "head") | {m_gold_f}

# Iconic roaring orange-amber flame crown sweeping up behind skull!
_fl_c = tube([(0, 0.02, 1.88), (0, 0.08, 2.08), (0, 0.16, 2.28), (0, 0.22, 2.44)], [0.20, 0.16, 0.10, 0.02], segs=10)
_fl_l = tube([(0.12, 0.03, 1.86), (0.19, 0.12, 2.08), (0.24, 0.20, 2.26)], [0.11, 0.08, 0.02], segs=10)
_fl_r = tube([(-0.12, 0.03, 1.86), (-0.19, 0.12, 2.08), (-0.24, 0.20, 2.26)], [0.11, 0.08, 0.02], segs=10)
_fl_back = tube([(0, 0.18, 1.82), (0, 0.26, 2.02), (0, 0.30, 2.20)], [0.14, 0.10, 0.02], segs=10)
gr_flames = join(_fl_c, _fl_l, _fl_r, _fl_back) | bind(p, "head") | smooth(45) | {m_flame}

# Compact biker shoulder studs & chest chain bandolier (no boxy collar wings!)
gr_studs = join(
  icosphere(0.042, 2) | move(0.32, 0.0, 1.36) | mirror(x),
  icosphere(0.036, 2) | move(0.24, -0.04, 1.38) | mirror(x),
  torus(0.23, 0.026, segs=16) | rot(55, 24, 0) | move(0, -0.02, 1.08)
) | bind(p, "chest") | {m_steel}

# Glowing hellfire chain coil held explicitly in right hand!
gr_chain_r = join(
  torus(0.11, 0.024, segs=16) | rot(75, 0, 15) | move(-0.64, -0.14, 0.78),
  tube([(-0.64, -0.14, 0.78), (-0.68, -0.34, 0.64), (-0.60, -0.52, 0.56)], [0.032, 0.030, 0.028], segs=8)
) | bind(p, "hand_r") | {m_flame}
"""

    return HeroConfig(
        hero_id="ghost_rider",
        archetype="normal",
        main_color=jacket,
        secondary_color=pants,
        accent_color=flame,
        eye_color=gold_flame,
        eye_emissive=True,
        metallic=0.10,
        roughness=0.60,
        custom_head=True,
        shoulder_pad_scale=1.10,
        gauntlet_scale=1.12,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 4. silver_surfer (floating)
# ---------------------------------------------------------------------------
def make_silver_surfer() -> HeroConfig:
    silver = (0.82, 0.87, 0.93)
    chrome_lt = (0.91, 0.95, 0.99)
    cosmic_cyan = (0.28, 0.88, 1.00)

    m_board = mat_expr("ss_board", chrome_lt, metallic=0.15, roughness=0.52)
    m_aura = mat_expr("ss_aura", cosmic_cyan, emissive=True)

    extra = f"""
# Gleaming wide cosmic surfboard directly under hovering feet (floating hover_z = 0.30)
_ss_deck = icosphere(0.32, 3) | scale(0.95, 2.85, 0.14) | move(0, -0.08, 0.25)
_ss_keel = box(0.06, 0.36, 0.16, at=(0, 0.42, 0.16), rot=(-22, 0, 0)) | bevel(all, 0.015)
ss_board = join(_ss_deck, _ss_keel) | bind(p, "hips") | smooth(45) | {m_board}

# Cyan Power Cosmic energy rings around wrists & surfboard edge!
ss_ring_l = torus(0.115, 0.022, segs=18) | rot(80, 0, 0) | move(0.60, -0.08, 1.12) | bind(p, "forearm_l") | {m_aura}
ss_ring_r = torus(0.115, 0.022, segs=18) | rot(80, 0, 0) | move(-0.60, -0.08, 1.12) | bind(p, "forearm_r") | {m_aura}
ss_board_glow = torus(0.28, 0.020, segs=22) | scale(1.0, 2.4, 0.35) | move(0, -0.08, 0.24) | bind(p, "hips") | {m_aura}
"""

    return HeroConfig(
        hero_id="silver_surfer",
        archetype="floating",
        main_color=silver,
        secondary_color=chrome_lt,
        accent_color=cosmic_cyan,
        eye_color=(0.95, 0.99, 1.0),
        eye_emissive=True,
        metallic=0.15,
        roughness=0.52,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 5. green_goblin (floating)
# ---------------------------------------------------------------------------
def make_green_goblin() -> HeroConfig:
    emerald = (0.20, 0.62, 0.26)
    purple = (0.50, 0.18, 0.66)
    amber = (1.00, 0.56, 0.10)
    gunmetal = (0.34, 0.38, 0.44)

    m_purple = mat_expr("gg_purple", purple, metallic=0.06, roughness=0.68)
    m_glider = mat_expr("gg_glider", gunmetal, metallic=0.14, roughness=0.54)
    m_pumpkin = mat_expr("gg_pump", amber, emissive=True)

    extra = f"""
# Iconic pointed purple Goblin hood sweeping back from head (floating head center: 0, 0, 1.81)
_gg_hood = join(
  icosphere(0.255, 3) | scale(1.04, 1.10, 0.92) | move(0, 0.04, 1.90),
  tube([(0, 0.10, 1.96), (0, 0.30, 2.04), (0, 0.52, 1.94), (0, 0.66, 1.82)], [0.18, 0.14, 0.08, 0.02], segs=10)
) | remesh(0.028)
gg_hood = _gg_hood | bind(p, "head") | smooth(45) | {m_purple}

# Cross-body purple trick-bag satchel
gg_satchel = join(
  torus(0.25, 0.032, segs=16) | rot(50, -25, 0) | move(0, -0.01, 1.18),
  box(0.18, 0.18, 0.22, at=(0.24, 0.02, 0.88)) | bevel(all, 0.03)
) | bind(p, "chest") | {m_purple}

# Iconic winged Bat-Glider hovering under feet with twin glowing amber jets!
_gg_wing_l = box(0.76, 0.38, 0.07, at=(0.48, -0.02, 0.24), rot=(0, -10, -18)) | bevel(all, 0.018)
_gg_wing_r = box(0.76, 0.38, 0.07, at=(-0.48, -0.02, 0.24), rot=(0, 10, 18)) | bevel(all, 0.018)
_gg_core = box(0.46, 0.58, 0.12, at=(0, -0.04, 0.24)) | bevel(all, 0.025)
gg_glider = join(_gg_wing_l, _gg_wing_r, _gg_core) | bind(p, "hips") | smooth(35) | {m_glider}
gg_jets = join(
  icosphere(0.08, 2) | move(0.32, 0.22, 0.22),
  icosphere(0.08, 2) | move(-0.32, 0.22, 0.22)
) | bind(p, "hips") | {m_pumpkin}

# Glowing orange Pumpkin Bomb held explicitly in right hand!
gg_bomb_r = icosphere(0.135, 2) | move(-0.68, -0.18, 1.14) | bind(p, "hand_r") | {m_pumpkin}
"""

    return HeroConfig(
        hero_id="green_goblin",
        archetype="floating",
        main_color=emerald,
        secondary_color=purple,
        accent_color=amber,
        eye_color=(1.00, 0.88, 0.24),
        eye_emissive=True,
        metallic=0.10,
        roughness=0.58,
        extra_pipe=extra,
    )


# ---------------------------------------------------------------------------
# 6. juggernaut (huge)
# ---------------------------------------------------------------------------
def make_juggernaut() -> HeroConfig:
    crimson_rust = (0.58, 0.22, 0.16)
    tan_skin = (0.82, 0.62, 0.48)
    steel_band = (0.72, 0.76, 0.82)

    m_helm = mat_expr("jg_helm", crimson_rust, metallic=0.14, roughness=0.56)
    m_steel = mat_expr("jg_steel", steel_band, metallic=0.15, roughness=0.52)
    m_face = mat_expr("jg_face", tan_skin, metallic=0.02, roughness=0.72)

    extra = f"""
# HUGE unmistakable smooth domed Cyttorak helmet (huge head center: 0, -0.12, 1.99)
_jg_dome = icosphere(0.42, 3) | scale(1.10, 1.06, 1.04) | move(0, -0.10, 2.04)
_jg_skirt = cylinder(0.46, 0.24, segs=22) | scale(1.06, 1.00, 1.0) | move(0, -0.10, 1.76)
jg_helmet = join(_jg_dome, _jg_skirt) | remesh(0.032) | bind(p, "head") | smooth(45) | {m_helm}

# Recessed lower jaw slit + steel helmet rim band & flush crest rib
jg_face_patch = box(0.32, 0.12, 0.18, at=(0, -0.45, 1.92)) | bevel(all, 0.03) | bind(p, "head") | {m_face}
jg_bands = join(
  torus(0.43, 0.032, segs=24) | scale(1.05, 1.02, 0.75) | move(0, -0.10, 1.82),
  box(0.075, 0.34, 0.08, at=(0, -0.10, 2.43)) | bevel(all, 0.02)
) | bind(p, "head") | {m_steel}

# Colossal bolted Cyttorak shoulder straps & wrist bands
jg_armor_bands = join(
  box(0.18, 0.68, 0.18, at=(0.30, -0.05, 1.56), rot=(0, -18, 0)) | bevel(all, 0.03) | mirror(x),
  box(0.92, 0.56, 0.14, at=(0, -0.04, 0.84)) | bevel(all, 0.03)
) | bind(p, "chest") | {m_steel}
"""

    return HeroConfig(
        hero_id="juggernaut",
        archetype="huge",
        main_color=crimson_rust,
        secondary_color=(0.44, 0.18, 0.14),
        accent_color=steel_band,
        eye_color=(0.98, 0.94, 0.86),
        eye_emissive=False,
        metallic=0.12,
        roughness=0.58,
        scale=1.02,
        shoulder_pad_scale=1.22,
        gauntlet_scale=1.25,
        extra_pipe=extra,
    )


def get_all_configs():
    return [
        make_deadpool(),
        make_daredevil(),
        make_ghost_rider(),
        make_silver_surfer(),
        make_green_goblin(),
        make_juggernaut(),
    ]


def validate_glb_strict(glb_path: Path) -> Dict:
    raw = glb_path.read_bytes()
    if len(raw) < 20 or raw[:4] != b"glTF":
        raise RuntimeError(f"Invalid GLB header: {glb_path}")
    chunk_len, _ = struct.unpack("<II", raw[12:20])
    data = json.loads(raw[20 : 20 + chunk_len])

    anims = [a.get("name", "") for a in data.get("animations", [])]
    missing = [c for c in REQUIRED_CLIPS if c not in anims]
    if missing:
        raise RuntimeError(f"{glb_path.name} missing required animations: {missing} (got {anims})")

    return {
        "name": glb_path.name,
        "bytes": len(raw),
        "meshes": len(data.get("meshes", [])),
        "materials": len(data.get("materials", [])),
        "animations": anims,
    }


def compose_combined_sheet(sil_png: Path, col_png: Path, out_png: Path) -> None:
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
        "Batch D (6 New Marvel Heroes & Villains) - Top: 80px Silhouettes | Bottom: Full-Color Previews",
        fill=(25, 28, 36),
    )
    canvas.paste(sil, ((target_w - sil.width) // 2, header_h))
    canvas.paste(col, ((target_w - col.width) // 2, header_h + sil.height + gap))
    out_png.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_png)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*")
    parser.add_argument("--no-sheet", action="store_true")
    args = parser.parse_args()

    all_configs = get_all_configs()
    configs = [c for c in all_configs if not args.only or c.hero_id in set(args.only)]

    print(f"Building {len(configs)} Batch D heroes with Bob 1.3.1...")
    for cfg in configs:
        build_hero(cfg)
        v = validate_glb_strict(MODELS_DIR / f"{cfg.hero_id}.glb")
        print(f"  [VERIFIED] {v['name']:20s} {v['bytes']:>9,} B | clips={v['animations']}")

    if not args.no_sheet:
        print("\nRendering 80px Silhouette Test + Color Preview...")
        render_silhouette_sheet(
            configs,
            out_png=SILHOUETTE_TMP,
            silhouette_height_px=80,
            color_preview_png=COLOR_TMP,
        )
        compose_combined_sheet(SILHOUETTE_TMP, COLOR_TMP, COMBINED_SHEET_OUT)
        print(f"Combined sheet saved: {COMBINED_SHEET_OUT}")


if __name__ == "__main__":
    main()
