"""Shared Bob 1.3.1 5-archetype stylized hero builder library for Marvel Autobattler.

Strictly implements phone-size hero readability rules:
- 5 genuinely distinct base body archetypes: small_fast, normal, huge, robed, floating
- Head >= 25% of total body height (26%-29%) for crisp 720px phone readability
- Bigger hands/gauntlets & oversized signature gear, shorter legs
- 1 main + 1 secondary + 1 accent color; NO large near-black surfaces (lum >= 0.12)
- Mostly matte materials (metallic <= 0.15, roughness >= 0.52)
- Distinct idle_loop, walk_loop, attack, cast, death animations per archetype
- Faces Godot +Z (Bob -Y), grounded at Y=0 (Bob Z=0) except floating (~0.30 above ground)
"""

from __future__ import annotations

import json
import os
import struct
import subprocess
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

BOB_BIN = "/home/antigravity/.local/bin/bob"
REPO_ROOT = Path("/home/antigravity/marvel_autobattler")
MODELS_DIR = REPO_ROOT / "assets" / "models"
PIPES_DIR = REPO_ROOT / "tools" / "bob_v2" / "pipes"

ARCHETYPES = ("small_fast", "normal", "huge", "robed", "floating")
REQUIRED_CLIPS = ("idle_loop", "walk_loop", "attack", "cast", "death")

Color3 = Tuple[float, float, float]


@dataclass
class HeroConfig:
    """Configuration for a single stylized Bob 1.3.1 hero."""

    hero_id: str
    archetype: str  # small_fast | normal | huge | robed | floating
    main_color: Color3
    secondary_color: Color3
    accent_color: Color3
    skin_color: Optional[Color3] = None
    hair_color: Optional[Color3] = None
    eye_color: Color3 = (0.95, 0.96, 1.0)
    eye_emissive: bool = True
    metallic: float = 0.10
    roughness: float = 0.62
    has_cape: Optional[bool] = None  # Defaults to True for robed, False otherwise
    cape_color: Optional[Color3] = None
    cape_trim_color: Optional[Color3] = None
    high_collar: Optional[bool] = None  # Defaults to True for robed
    scale: float = 1.0
    custom_head: bool = False  # If True, extra_pipe provides the head geometry
    extra_bones: List[Tuple] = field(default_factory=list)
    extra_jiggle: List[str] = field(default_factory=list)
    extra_pipe: str = ""
    # Optional tweaks for base silhouette
    shoulder_pad_scale: float = 1.0
    gauntlet_scale: float = 1.0
    boot_scale: float = 1.0
    cape_width: float = 1.0
    cape_length: float = 1.0


# ---------------------------------------------------------------------------
# Color & Material Enforcement (NO near-black, mostly matte)
# ---------------------------------------------------------------------------

def clamp_safe_color(rgb: Color3, min_lum: float = 0.12) -> Color3:
    """Prevent large near-black surfaces; lift very dark colors to rich slate/navy."""
    r, g, b = (max(0.0, min(1.0, float(c))) for c in rgb)
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    if lum < min_lum:
        lift = min_lum - lum
        r = min(1.0, r + lift * 0.85)
        g = min(1.0, g + lift * 0.92)
        b = min(1.0, b + lift * 1.15)
    return (round(r, 4), round(g, 4), round(b, 4))


def fmt_rgb(rgb: Color3) -> str:
    return f"({rgb[0]:.4f}, {rgb[1]:.4f}, {rgb[2]:.4f})"


def mat_expr(
    name: str,
    color: Color3,
    metallic: float = 0.08,
    roughness: float = 0.64,
    emissive: bool = False,
    allow_dark: bool = False,
) -> str:
    """Return a Bob 1.3.1 mat(...) expression enforcing matte & non-black rules."""
    if emissive:
        c = tuple(max(0.0, min(1.0, float(x))) for x in color)
        return f'mat("neon", color={fmt_rgb(c)})'
    c = color if allow_dark else clamp_safe_color(color, min_lum=0.12)
    m = max(0.0, min(0.15, float(metallic)))
    ro = max(0.52, min(0.95, float(roughness)))
    return f'mat("{name}", color={fmt_rgb(c)}, metallic={m:.3f}, roughness={ro:.3f})'


# ---------------------------------------------------------------------------
# Archetype Proportions & Skeleton Definitions
# Every archetype guarantees head >= 25.5% of total height, big hands, short legs.
# ---------------------------------------------------------------------------

ARCHETYPE_SPECS: Dict[str, dict] = {
    "small_fast": {
        "height": 1.68,
        "hover_z": 0.0,
        "head_z": 1.44,      # spans ~1.20..1.68 -> 0.48m (28.6% of 1.68m!)
        "head_r": (0.215, 0.205, 0.235),
        "eye_z": 1.45,
        "eye_y": -0.195,
        "eye_x": 0.078,
        "joints": {
            "hips": (0.0, 0.0, 0.54),
            "spine": (0.0, -0.02, 0.70),
            "chest": (0.0, -0.03, 0.90),
            "neck": (0.0, -0.02, 1.15),
            "head": (0.0, -0.02, 1.24),
            "shoulder_l": (0.07, -0.02, 1.08),
            "arm_l": (0.23, -0.02, 1.07),
            "forearm_l": (0.40, -0.06, 0.85),
            "hand_l": (0.52, -0.12, 0.68),
            "fingers_l": (0.58, -0.16, 0.62),
            "thigh_l": (0.11, 0.0, 0.52),
            "shin_l": (0.12, -0.03, 0.28),
            "foot_l": (0.12, 0.01, 0.07),
            "toes_l": (0.12, -0.14, 0.03),
        },
        "clips": {"idle_loop": 1.3, "walk_loop": 0.68, "attack": 0.72, "cast": 1.0, "death": 1.1},
    },
    "normal": {
        "height": 1.96,
        "hover_z": 0.0,
        "head_z": 1.69,      # spans ~1.43..1.95 -> 0.52m (26.5% of 1.96m!)
        "head_r": (0.235, 0.225, 0.260),
        "eye_z": 1.70,
        "eye_y": -0.215,
        "eye_x": 0.085,
        "joints": {
            "hips": (0.0, 0.0, 0.62),
            "spine": (0.0, 0.0, 0.82),
            "chest": (0.0, -0.01, 1.06),
            "neck": (0.0, 0.0, 1.36),
            "head": (0.0, 0.0, 1.46),
            "shoulder_l": (0.09, 0.0, 1.28),
            "arm_l": (0.30, 0.0, 1.27),
            "forearm_l": (0.49, -0.03, 1.00),
            "hand_l": (0.64, -0.07, 0.78),
            "fingers_l": (0.70, -0.10, 0.70),
            "thigh_l": (0.145, 0.0, 0.60),
            "shin_l": (0.155, -0.02, 0.33),
            "foot_l": (0.165, 0.01, 0.08),
            "toes_l": (0.165, -0.16, 0.035),
        },
        "clips": {"idle_loop": 1.6, "walk_loop": 0.85, "attack": 0.85, "cast": 1.15, "death": 1.2},
    },
    "huge": {
        "height": 2.36,
        "hover_z": 0.0,
        "head_z": 1.99,      # spans ~1.69..2.30 -> 0.61m (25.8% of 2.36m!)
        "head_r": (0.285, 0.275, 0.305),
        "eye_z": 2.02,
        "eye_y": -0.270,
        "eye_x": 0.105,
        "joints": {
            "hips": (0.0, 0.02, 0.72),
            "spine": (0.0, 0.0, 0.98),
            "chest": (0.0, -0.04, 1.32),
            "neck": (0.0, -0.10, 1.68),
            "head": (0.0, -0.12, 1.78),
            "shoulder_l": (0.16, -0.02, 1.62),
            "arm_l": (0.50, -0.03, 1.56),
            "forearm_l": (0.75, -0.08, 1.14),
            "hand_l": (0.86, -0.14, 0.76),
            "fingers_l": (0.90, -0.18, 0.62),
            "thigh_l": (0.24, 0.01, 0.70),
            "shin_l": (0.255, -0.02, 0.38),
            "foot_l": (0.27, 0.01, 0.10),
            "toes_l": (0.27, -0.22, 0.045),
        },
        "clips": {"idle_loop": 2.0, "walk_loop": 1.05, "attack": 1.05, "cast": 1.25, "death": 1.35},
    },
    "robed": {
        "height": 2.02,
        "hover_z": 0.0,
        "head_z": 1.75,      # spans ~1.48..2.02 -> 0.54m (26.7% of 2.02m!)
        "head_r": (0.235, 0.225, 0.265),
        "eye_z": 1.76,
        "eye_y": -0.215,
        "eye_x": 0.084,
        "joints": {
            "hips": (0.0, 0.0, 0.72),
            "spine": (0.0, 0.0, 0.92),
            "chest": (0.0, -0.01, 1.15),
            "neck": (0.0, 0.0, 1.42),
            "head": (0.0, 0.0, 1.52),
            "shoulder_l": (0.08, 0.0, 1.35),
            "arm_l": (0.29, 0.0, 1.34),
            "forearm_l": (0.50, -0.05, 1.10),
            "hand_l": (0.65, -0.14, 0.96),
            "fingers_l": (0.71, -0.20, 0.92),
            "thigh_l": (0.12, 0.0, 0.68),
            "shin_l": (0.125, -0.01, 0.36),
            "foot_l": (0.13, 0.01, 0.07),
            "toes_l": (0.13, -0.14, 0.03),
        },
        "clips": {"idle_loop": 1.8, "walk_loop": 0.95, "attack": 0.90, "cast": 1.20, "death": 1.25},
    },
    "floating": {
        "height": 2.08,      # top at 2.08, feet hover cleanly at 0.30 -> body 1.78m!
        "hover_z": 0.30,
        "head_z": 1.81,      # spans ~1.55..2.07 -> 0.52m (29.2% of body, 25.0% of total!)
        "head_r": (0.235, 0.225, 0.260),
        "eye_z": 1.82,
        "eye_y": -0.215,
        "eye_x": 0.085,
        "joints": {
            "hips": (0.0, 0.0, 0.86),
            "spine": (0.0, 0.0, 1.04),
            "chest": (0.0, -0.01, 1.24),
            "neck": (0.0, 0.0, 1.50),
            "head": (0.0, 0.0, 1.59),
            "shoulder_l": (0.08, 0.0, 1.43),
            "arm_l": (0.28, 0.0, 1.42),
            "forearm_l": (0.48, -0.04, 1.22),
            "hand_l": (0.64, -0.10, 1.10),
            "fingers_l": (0.71, -0.14, 1.07),
            "thigh_l": (0.12, 0.0, 0.84),
            "shin_l": (0.13, -0.06, 0.58),
            "foot_l": (0.13, 0.04, 0.36),
            "toes_l": (0.13, -0.08, 0.31),
        },
        "clips": {"idle_loop": 1.8, "walk_loop": 0.95, "attack": 0.90, "cast": 1.20, "death": 1.25},
    },
}


def get_archetype_spec(archetype: str) -> dict:
    if archetype not in ARCHETYPE_SPECS:
        raise ValueError(f"Unknown archetype {archetype!r}. Choose from {ARCHETYPES}")
    return ARCHETYPE_SPECS[archetype]


# ---------------------------------------------------------------------------
# Skeleton & Animation Pipe Generators (Distinct per Archetype)
# ---------------------------------------------------------------------------

def _skeleton_pipe(cfg: HeroConfig) -> str:
    spec = get_archetype_spec(cfg.archetype)
    s = cfg.scale
    H = spec["height"] * s
    has_cape = cfg.has_cape if cfg.has_cape is not None else (cfg.archetype == "robed")

    joint_args = []
    for jname, (x, y, z) in spec["joints"].items():
        joint_args.append(f"  {jname}=({x*s:.4f}, {y*s:.4f}, {z*s:.4f})")

    add_bones = list(cfg.extra_bones)
    if has_cape:
        cz = spec["joints"]["chest"][2] * s
        hz = spec["joints"]["hips"][2] * s
        fz = max(0.12 * s, spec["hover_z"] * s + 0.10 * s)
        add_bones.extend([
            ("cape_top", (0.0, 0.16 * s, cz + 0.16 * s), (0.0, 0.28 * s, hz + 0.10 * s), "chest"),
            ("cape_mid", 0, (0.0, 0.36 * s, (hz + fz) * 0.55), "cape_top"),
            ("cape_tip", 0, (0.0, 0.44 * s, fz), "cape_mid"),
        ])

    add_str = ""
    if add_bones:
        items = []
        for b in add_bones:
            bname, head, tail, parent = b[0], b[1], b[2], b[3]
            h_str = "0" if head == 0 else f"({head[0]:.4f},{head[1]:.4f},{head[2]:.4f})"
            t_str = f"({tail[0]:.4f},{tail[1]:.4f},{tail[2]:.4f})"
            if len(b) >= 5:
                items.append(f'("{bname}",{h_str},{t_str},"{parent}","{b[4]}")')
            else:
                items.append(f'("{bname}",{h_str},{t_str},"{parent}")')
        add_str = ",\n  add=[" + ", ".join(items) + "]"

    return (
        f'rig = skeleton("biped", {H:.4f}, names="humanoid", root=true,\n'
        + ",\n".join(joint_args)
        + add_str
        + "\n)"
    )


def _animations_pipe(cfg: HeroConfig) -> str:
    arch = cfg.archetype
    spec = get_archetype_spec(arch)
    cd = spec["clips"]
    s = cfg.scale
    has_cape = cfg.has_cape if cfg.has_cape is not None else (arch == "robed")

    lines = [
        f'clips(idle_loop={cd["idle_loop"]}, walk_loop={cd["walk_loop"]}, '
        f'attack={cd["attack"]}, cast={cd["cast"]}, death={cd["death"]}, '
        f'once=["attack", "cast", "death"])'
    ]

    # Per-archetype distinct idle, walk, attack, cast, death poses
    ti = cd["idle_loop"]
    tw = cd["walk_loop"]
    ta = cd["attack"]
    tc = cd["cast"]
    td = cd["death"]

    if arch == "small_fast":
        pose_block = f"""
_w_idle = sin(2*pi*t/{ti})
_w_walk = sin(2*pi*t/{tw})
_c_walk = cos(2*pi*t/{tw})
_atk_p = keys(t, [(0, 0), ({ta*0.25:.3f}, -1), ({ta*0.55:.3f}, 1.35, "spring"), ({ta:.3f}, 0)])
_cast_p = keys(t, [(0, 0), ({tc*0.35:.3f}, 1), ({tc*0.7:.3f}, -0.9, "spring"), ({tc:.3f}, 0)])
_dead_p = keys(t, [(0, 0), ({td*0.55:.3f}, 1, "in"), ({td:.3f}, 1)])

p = (
  pose(rig,
    hips=(12 + 3*_w_idle, 0, 0),
    chest=(8 + 2*_w_idle, 0, 4*_w_idle),
    head=(-12 - 2*_w_idle, 0, -4*_w_idle),
    arm_l=(32 + 6*_w_idle, 14, 0),
    forearm_l=(48 + 5*_w_idle, 0, 0),
    arm_r=(24 - 6*_w_idle, -14, 0),
    forearm_r=(52 - 5*_w_idle, 0, 0),
    thigh_l=(-22 - 4*_w_idle, 0, 0),
    shin_l=(32 + 6*_w_idle, 0, 0),
    thigh_r=(-14 - 4*_w_idle, 0, 0),
    shin_r=(24 + 6*_w_idle, 0, 0),
    move=(0, 0, {-0.045*s:.4f} + {0.028*s:.4f}*_w_idle)
  ) if clip == "idle_loop" else (
  pose(rig,
    hips=(22, 0, 8*_w_walk),
    chest=(10, 0, -10*_w_walk),
    head=(-18, 0, 0),
    arm_l=(42*_w_walk, 12, 0),
    forearm_l=(55, 0, 0),
    arm_r=(-42*_w_walk, -12, 0),
    forearm_r=(55, 0, 0),
    thigh_l=(-45*_w_walk - 12, 0, 0),
    shin_l=(35 + 25*max(0, _c_walk), 0, 0),
    thigh_r=(45*_w_walk - 12, 0, 0),
    shin_r=(35 + 25*max(0, -_c_walk), 0, 0),
    move=(0, 0, {-0.04*s:.4f} + {0.045*s:.4f}*abs(_w_walk))
  ) if clip == "walk_loop" else (
  pose(rig,
    hips=(18 + 14*_atk_p, 0, -24*_atk_p),
    chest=(12*_atk_p, 0, -28*_atk_p),
    head=(-12, 0, 20*_atk_p),
    arm_r=(65*_atk_p + 18, -18, 0),
    forearm_r=(35 - 25*_atk_p, 0, 0),
    arm_l=(-30*_atk_p + 20, 18, 0),
    forearm_l=(55, 0, 0),
    move=(0, {-0.18*s:.4f}*max(0, _atk_p), {-0.03*s:.4f})
  ) if clip == "attack" else (
  pose(rig,
    hips=(10 - 18*_cast_p, 0, 0),
    chest=(-12*_cast_p, 0, 0),
    arm_l=(75*_cast_p + 20, -28*_cast_p, 0),
    arm_r=(75*_cast_p + 20, 28*_cast_p, 0),
    forearm_l=(30, 0, 0),
    forearm_r=(30, 0, 0),
    move=(0, 0, {0.14*s:.4f}*max(0, _cast_p))
  ) if clip == "cast" else
  pose(rig,
    hips=(88*_dead_p, 0, 14*_dead_p),
    arm_l=(40*_dead_p, 25*_dead_p, 0),
    arm_r=(30*_dead_p, -25*_dead_p, 0),
    move=(0, {0.22*s:.4f}*_dead_p, {-0.46*s:.4f}*_dead_p)
  )))))
"""
    elif arch == "normal":
        pose_block = f"""
_w_idle = sin(2*pi*t/{ti})
_w_walk = sin(2*pi*t/{tw})
_c_walk = cos(2*pi*t/{tw})
_atk_p = keys(t, [(0, 0), ({ta*0.28:.3f}, -0.8), ({ta*0.58:.3f}, 1.25, "spring"), ({ta:.3f}, 0)])
_cast_p = keys(t, [(0, 0), ({tc*0.35:.3f}, 1.0), ({tc*0.68:.3f}, -0.8, "spring"), ({tc:.3f}, 0)])
_dead_p = keys(t, [(0, 0), ({td*0.55:.3f}, 1, "in"), ({td:.3f}, 1)])

p = (
  pose(rig,
    hips=(2*_w_idle, 0, 3*_w_idle),
    chest=(-4 + 3*_w_idle, 0, -2*_w_idle),
    head=(2 - 2*_w_idle, 0, 0),
    arm_l=(12 + 4*_w_idle, 14 + 3*_w_idle, 0),
    forearm_l=(24 + 4*_w_idle, 0, 0),
    arm_r=(14 - 4*_w_idle, -14 - 3*_w_idle, 0),
    forearm_r=(28 - 4*_w_idle, 0, 0),
    move=(0, 0, {0.018*s:.4f}*_w_idle)
  ) if clip == "idle_loop" else (
  pose(rig,
    hips=(6, 0, 7*_w_walk),
    chest=(4, 0, -9*_w_walk),
    head=(-4, 0, 2*_w_walk),
    arm_l=(32*_w_walk, 12, 0),
    forearm_l=(28 + 12*max(0, _w_walk), 0, 0),
    arm_r=(-32*_w_walk, -12, 0),
    forearm_r=(28 + 12*max(0, -_w_walk), 0, 0),
    thigh_l=(-34*_w_walk, 0, 0),
    shin_l=(12 + 28*max(0, _c_walk), 0, 0),
    thigh_r=(34*_w_walk, 0, 0),
    shin_r=(12 + 28*max(0, -_c_walk), 0, 0),
    move=(0, 0, {0.032*s:.4f}*abs(_w_walk))
  ) if clip == "walk_loop" else (
  pose(rig,
    hips=(6*_atk_p, 0, -22*_atk_p),
    chest=(10*_atk_p, 0, -24*_atk_p),
    head=(-4*_atk_p, 0, 18*_atk_p),
    arm_r=(74*_atk_p + 12, -16, 0),
    forearm_r=(14 - 10*_atk_p, 0, 0),
    arm_l=(-22*_atk_p + 10, 18, 0),
    forearm_l=(38, 0, 0),
    move=(0, {-0.14*s:.4f}*max(0, _atk_p), 0)
  ) if clip == "attack" else (
  pose(rig,
    chest=(-14*_cast_p, 0, 0),
    head=(-8*_cast_p, 0, 0),
    arm_l=(72*_cast_p + 16, -18*_cast_p, 0),
    arm_r=(72*_cast_p + 16, 18*_cast_p, 0),
    forearm_l=(16, 0, 0),
    forearm_r=(16, 0, 0),
    move=(0, {-0.08*s:.4f}*max(0, -_cast_p), {0.06*s:.4f}*max(0, _cast_p))
  ) if clip == "cast" else
  pose(rig,
    hips=(-86*_dead_p, 0, 0),
    arm_l=(-25*_dead_p, 35*_dead_p, 0),
    arm_r=(-25*_dead_p, -35*_dead_p, 0),
    move=(0, {0.26*s:.4f}*_dead_p, {-0.54*s:.4f}*_dead_p)
  )))))
"""
    elif arch == "huge":
        pose_block = f"""
_w_idle = sin(2*pi*t/{ti})
_w_walk = sin(2*pi*t/{tw})
_c_walk = cos(2*pi*t/{tw})
_smash = keys(t, [(0, 0), ({ta*0.38:.3f}, -1.0, "out"), ({ta*0.62:.3f}, 1.25, "in"), ({ta*0.78:.3f}, 1.0), ({ta:.3f}, 0)])
_roar = keys(t, [(0, 0), ({tc*0.35:.3f}, 1.0, "out"), ({tc*0.72:.3f}, 0.9), ({tc:.3f}, 0)])
_dead_p = keys(t, [(0, 0), ({td*0.58:.3f}, 1, "in"), ({td:.3f}, 1)])

p = (
  pose(rig,
    hips=(8 + 3*_w_idle, 4*_w_idle, 0),
    chest=(12 + 4*_w_idle, 0, 4*_w_idle),
    head=(-14 - 3*_w_idle, 0, -3*_w_idle),
    arm_l=(14 + 5*_w_idle, 18 + 4*_w_idle, 0),
    forearm_l=(26 + 5*_w_idle, 0, 0),
    arm_r=(14 - 5*_w_idle, -18 - 4*_w_idle, 0),
    forearm_r=(26 - 5*_w_idle, 0, 0),
    thigh_l=(-10, 0, 0),
    shin_l=(12, 0, 0),
    thigh_r=(-10, 0, 0),
    shin_r=(12, 0, 0),
    move=(0, 0, {-0.03*s:.4f} + {0.025*s:.4f}*_w_idle)
  ) if clip == "idle_loop" else (
  pose(rig,
    hips=(10, 6*_w_walk, 6*_w_walk),
    chest=(10, -5*_w_walk, -8*_w_walk),
    head=(-12, 0, 0),
    arm_l=(28*_w_walk + 10, 18, 0),
    forearm_l=(28, 0, 0),
    arm_r=(-28*_w_walk + 10, -18, 0),
    forearm_r=(28, 0, 0),
    thigh_l=(-26*_w_walk - 6, 0, 0),
    shin_l=(12 + 22*max(0, _c_walk), 0, 0),
    thigh_r=(26*_w_walk - 6, 0, 0),
    shin_r=(12 + 22*max(0, -_c_walk), 0, 0),
    move=(0, 0, {0.035*s:.4f}*abs(_w_walk))
  ) if clip == "walk_loop" else (
  pose(rig,
    hips=(22*_smash, 0, 0),
    chest=(26*_smash + 8, 0, 0),
    head=(-12*_smash, 0, 0),
    arm_l=(105*max(0, -_smash) + 42*max(0, _smash), 14, 0),
    arm_r=(105*max(0, -_smash) + 42*max(0, _smash), -14, 0),
    forearm_l=(32, 0, 0),
    forearm_r=(32, 0, 0),
    move=(0, {-0.14*s:.4f}*max(0, _smash), {0.10*s:.4f}*max(0, -_smash) - {0.12*s:.4f}*max(0, _smash))
  ) if clip == "attack" else (
  pose(rig,
    chest=(-18*_roar, 0, 0),
    head=(-22*_roar, 0, 0),
    arm_l=(35*_roar, -35*_roar + 16, 0),
    arm_r=(35*_roar, 35*_roar - 16, 0),
    forearm_l=(42*_roar + 20, 0, 0),
    forearm_r=(42*_roar + 20, 0, 0),
    move=(0, 0, {0.05*s:.4f}*_roar)
  ) if clip == "cast" else
  pose(rig,
    hips=(88*_dead_p, 0, 0),
    arm_l=(40*_dead_p, 25*_dead_p, 0),
    arm_r=(40*_dead_p, -25*_dead_p, 0),
    move=(0, {-0.30*s:.4f}*_dead_p, {-0.62*s:.4f}*_dead_p)
  )))))
"""
    elif arch == "robed":
        pose_block = f"""
_w_idle = sin(2*pi*t/{ti})
_c_idle = cos(2*pi*t/{ti})
_w_walk = sin(2*pi*t/{tw})
_atk_p = keys(t, [(0, 0), ({ta*0.30:.3f}, -0.7), ({ta*0.60:.3f}, 1.2, "spring"), ({ta:.3f}, 0)])
_cast_p = keys(t, [(0, 0), ({tc*0.40:.3f}, 1.0, "out"), ({tc*0.72:.3f}, 1.15), ({tc:.3f}, 0)])
_dead_p = keys(t, [(0, 0), ({td*0.55:.3f}, 1, "in"), ({td:.3f}, 1)])

p = (
  pose(rig,
    chest=(-3 + 2*_w_idle, 0, 3*_c_idle),
    head=(2 - 2*_w_idle, 0, -2*_c_idle),
    arm_l=(26 + 6*_w_idle, 10 + 4*_c_idle, 0),
    forearm_l=(36 + 8*_c_idle, 0, 0),
    arm_r=(30 - 6*_w_idle, -10 - 4*_c_idle, 0),
    forearm_r=(38 - 8*_c_idle, 0, 0),
    move=(0, 0, {0.022*s:.4f}*_w_idle)
  ) if clip == "idle_loop" else (
  pose(rig,
    hips=(5, 0, 4*_w_walk),
    chest=(4, 0, -5*_w_walk),
    arm_l=(28 + 10*_w_walk, 12, 0),
    forearm_l=(38, 0, 0),
    arm_r=(28 - 10*_w_walk, -12, 0),
    forearm_r=(38, 0, 0),
    thigh_l=(-18*_w_walk, 0, 0),
    thigh_r=(18*_w_walk, 0, 0),
    move=(0, 0, {0.024*s:.4f}*abs(_w_walk))
  ) if clip == "walk_loop" else (
  pose(rig,
    chest=(10*_atk_p, 0, -16*_atk_p),
    arm_l=(62*_atk_p + 24, 6, 0),
    forearm_l=(18 - 10*_atk_p, 0, 0),
    arm_r=(68*_atk_p + 24, -6, 0),
    forearm_r=(16 - 10*_atk_p, 0, 0),
    move=(0, {-0.10*s:.4f}*max(0, _atk_p), {0.03*s:.4f}*max(0, _atk_p))
  ) if clip == "attack" else (
  pose(rig,
    chest=(-12*_cast_p, 0, 0),
    head=(-8*_cast_p, 0, 0),
    arm_l=(78*_cast_p + 20, -26*_cast_p, 0),
    arm_r=(78*_cast_p + 20, 26*_cast_p, 0),
    forearm_l=(22, 0, 0),
    forearm_r=(22, 0, 0),
    move=(0, 0, {0.12*s:.4f}*_cast_p)
  ) if clip == "cast" else
  pose(rig,
    hips=(-84*_dead_p, 0, 0),
    arm_l=(20*_dead_p, 30*_dead_p, 0),
    arm_r=(20*_dead_p, -30*_dead_p, 0),
    move=(0, {0.22*s:.4f}*_dead_p, {-0.58*s:.4f}*_dead_p)
  )))))
"""
    else:  # floating
        pose_block = f"""
_w_idle = sin(2*pi*t/{ti})
_c_idle = cos(2*pi*t/{ti})
_w_walk = sin(2*pi*t/{tw})
_atk_p = keys(t, [(0, 0), ({ta*0.30:.3f}, -0.75), ({ta*0.60:.3f}, 1.25, "spring"), ({ta:.3f}, 0)])
_cast_p = keys(t, [(0, 0), ({tc*0.40:.3f}, 1.0, "out"), ({tc*0.72:.3f}, 1.15), ({tc:.3f}, 0)])
_dead_p = keys(t, [(0, 0), ({td*0.58:.3f}, 1, "in"), ({td:.3f}, 1)])

p = (
  pose(rig,
    hips=(-6 + 3*_w_idle, 0, 4*_c_idle),
    chest=(-4 + 3*_w_idle, 0, -3*_c_idle),
    head=(6 - 2*_w_idle, 0, 0),
    arm_l=(22 + 8*_w_idle, -14 + 5*_c_idle, 0),
    forearm_l=(28 + 6*_c_idle, 0, 0),
    arm_r=(22 - 8*_w_idle, 14 - 5*_c_idle, 0),
    forearm_r=(28 - 6*_c_idle, 0, 0),
    thigh_l=(-26 + 5*_w_idle, 0, 0),
    shin_l=(44 - 5*_w_idle, 0, 0),
    thigh_r=(-10 - 5*_w_idle, 0, 0),
    shin_r=(22 + 5*_w_idle, 0, 0),
    move=(0, 0, {0.075*s:.4f}*_w_idle)
  ) if clip == "idle_loop" else (
  pose(rig,
    hips=(18, 0, 5*_w_walk),
    chest=(-6, 0, -4*_w_walk),
    head=(-12, 0, 0),
    arm_l=(-14, -18, 0),
    forearm_l=(22, 0, 0),
    arm_r=(-14, 18, 0),
    forearm_r=(22, 0, 0),
    thigh_l=(16, 0, 0),
    shin_l=(28, 0, 0),
    thigh_r=(6, 0, 0),
    shin_r=(18, 0, 0),
    move=(0, 0, {0.05*s:.4f}*_w_walk)
  ) if clip == "walk_loop" else (
  pose(rig,
    chest=(14*_atk_p, 0, 0),
    arm_l=(72*_atk_p + 18, -8, 0),
    arm_r=(72*_atk_p + 18, 8, 0),
    forearm_l=(10, 0, 0),
    forearm_r=(10, 0, 0),
    move=(0, {-0.14*s:.4f}*max(0, _atk_p), {0.08*s:.4f}*max(0, _atk_p))
  ) if clip == "attack" else (
  pose(rig,
    chest=(-16*_cast_p, 0, 0),
    head=(-10*_cast_p, 0, 0),
    arm_l=(82*_cast_p + 18, -32*_cast_p, 0),
    arm_r=(82*_cast_p + 18, 32*_cast_p, 0),
    forearm_l=(14, 0, 0),
    forearm_r=(14, 0, 0),
    move=(0, 0, {0.18*s:.4f}*_cast_p)
  ) if clip == "cast" else
  pose(rig,
    hips=(-88*_dead_p, 0, 0),
    arm_l=(-20*_dead_p, 32*_dead_p, 0),
    arm_r=(-20*_dead_p, -32*_dead_p, 0),
    move=(0, {0.20*s:.4f}*_dead_p, {-0.82*s:.4f}*_dead_p)
  )))))
"""

    jiggle_bones = list(cfg.extra_jiggle)
    if has_cape:
        jiggle_bones.append("cape_top")

    jiggle_line = ""
    if jiggle_bones:
        jb = ", ".join(f'"{b}"' for b in jiggle_bones)
        jiggle_line = f"p = jiggle(p, [{jb}], stiffness=2.4, damping=0.30, bend=28)\n"

    return "\n".join(lines) + "\n" + _skeleton_pipe(cfg) + "\n" + pose_block + jiggle_line


# ---------------------------------------------------------------------------
# 5 Distinct Base Body Geometry Builders
# ---------------------------------------------------------------------------

def _head_pipe(cfg: HeroConfig) -> str:
    """Default stylized oversized head (>=26% of height) with bold comic jawline & eyes."""
    if cfg.custom_head:
        return ""
    spec = get_archetype_spec(cfg.archetype)
    s = cfg.scale
    hz = spec["head_z"] * s
    rx, ry, rz = (v * s for v in spec["head_r"])
    hy = spec["joints"]["head"][1] * s
    nz = spec["joints"]["neck"][2] * s
    ez = spec["eye_z"] * s
    ey = hy + spec["eye_y"] * s
    ex = spec["eye_x"] * s

    head_color = cfg.skin_color if cfg.skin_color is not None else cfg.main_color
    head_mat = mat_expr("head_mat", head_color, cfg.metallic, cfg.roughness)
    eye_mat = mat_expr("eyes_mat", cfg.eye_color, 0.05, 0.55, emissive=cfg.eye_emissive)
    pupil_mat = mat_expr("pupil_mat", (0.14, 0.17, 0.24), 0.05, 0.55)
    brow_col = cfg.hair_color if cfg.hair_color is not None else (0.18, 0.20, 0.26)
    brow_mat = mat_expr("brow_mat", brow_col, 0.04, 0.72)

    organic_eye_extra = ""
    if not cfg.eye_emissive:
        organic_eye_extra = f"""
_pupil_l = sphere({rx*0.095:.4f}, segs=12, rings=8, at=({ex:.4f}, {ey - ry*0.09:.4f}, {ez:.4f}))
base_pupils = join(_pupil_l, _pupil_l | mirror(x)) | bind(p, "head") | {pupil_mat}
_brow_l = box({rx*0.38:.4f}, {ry*0.14:.4f}, {rz*0.085:.4f}, at=({ex:.4f}, {ey - ry*0.04:.4f}, {ez + rz*0.16:.4f}), rot=(0, 0, -14)) | bevel(all, {rx*0.025:.4f})
base_brows = join(_brow_l, _brow_l | mirror(x)) | bind(p, "head") | {brow_mat}
"""

    return f"""
# --- BIG EXPRESSIVE HEAD (>= 26% of total height) + SEAMLESS NECK ---
_head_neck = cyl({rx*0.42:.4f}, {(hz - nz) + 0.10*s:.4f}, at=(0, {hy*0.6:.4f}, {(hz + nz)*0.5 - 0.03*s:.4f}), segs=16)
_head_cranium = icosphere(1.0, 3) | scale({rx:.4f}, {ry:.4f}, {rz:.4f}) | move(0, {hy:.4f}, {hz:.4f})
_head_jaw = box({rx*1.32:.4f}, {ry*1.22:.4f}, {rz*0.92:.4f}, at=(0, {hy - ry*0.18:.4f}, {hz - rz*0.42:.4f})) | bevel(all, {rx*0.28:.4f}, segs=3)
base_head = join(_head_neck, _head_cranium, _head_jaw) | remesh({0.028*s:.4f}) | bind(p, "head") | smooth(45) | {head_mat}
_eye_l = box({rx*0.30:.4f}, {ry*0.16:.4f}, {rz*0.15:.4f}, at=({ex:.4f}, {ey:.4f}, {ez:.4f}), rot=(0, 0, -8)) | bevel(all, {rx*0.04:.4f})
base_eyes = join(_eye_l, _eye_l | mirror(x)) | bind(p, "head") | {eye_mat}
{organic_eye_extra}
"""


def _cape_pipe(cfg: HeroConfig) -> str:
    """Sweeping comic cape/cloak + optional dramatic high mystic collar."""
    arch = cfg.archetype
    has_cape = cfg.has_cape if cfg.has_cape is not None else (arch == "robed")
    if not has_cape:
        return ""
    spec = get_archetype_spec(arch)
    s = cfg.scale
    cw = cfg.cape_width * s
    cl = cfg.cape_length * s
    cz = spec["joints"]["chest"][2] * s
    hz = spec["joints"]["hips"][2] * s
    fz = max(0.10 * s, spec["hover_z"] * s + 0.08 * s)
    top_z = cz + 0.24 * s
    mid_z = (top_z + hz) * 0.52
    bot_z = max(fz, top_z - (top_z - fz) * cfg.cape_length)

    cape_col = cfg.cape_color if cfg.cape_color is not None else cfg.secondary_color
    trim_col = cfg.cape_trim_color if cfg.cape_trim_color is not None else cfg.accent_color
    cape_mat = mat_expr("cape_mat", cape_col, 0.05, 0.72)
    trim_mat = mat_expr("cape_trim_mat", trim_col, 0.12, 0.56)

    high_collar = cfg.high_collar if cfg.high_collar is not None else (arch == "robed")
    collar_block = ""
    if high_collar:
        col_z0 = cz + 0.20 * s
        col_z1 = spec["head_z"] * s + spec["head_r"][2] * s * 0.92
        collar_block = f"""
# Dramatic high sculpted mystic collar framing the head
_collar_raw = loft([
  ({col_z0:.4f}, [({0.26*cw:.4f}, {0.02*s:.4f}), ({0.22*cw:.4f}, {0.16*s:.4f}), (0, {0.22*s:.4f}), ({-0.22*cw:.4f}, {0.16*s:.4f}), ({-0.26*cw:.4f}, {0.02*s:.4f}), ({-0.21*cw:.4f}, {0.05*s:.4f}), (0, {0.15*s:.4f}), ({0.21*cw:.4f}, {0.05*s:.4f})]),
  ({(col_z0+col_z1)*0.52:.4f}, [({0.34*cw:.4f}, {-0.02*s:.4f}), ({0.30*cw:.4f}, {0.22*s:.4f}), (0, {0.30*s:.4f}), ({-0.30*cw:.4f}, {0.22*s:.4f}), ({-0.34*cw:.4f}, {-0.02*s:.4f}), ({-0.27*cw:.4f}, {0.02*s:.4f}), (0, {0.23*s:.4f}), ({0.27*cw:.4f}, {0.02*s:.4f})]),
  ({col_z1:.4f}, [({0.36*cw:.4f}, {-0.05*s:.4f}), ({0.32*cw:.4f}, {0.25*s:.4f}), (0, {0.34*s:.4f}), ({-0.32*cw:.4f}, {0.25*s:.4f}), ({-0.36*cw:.4f}, {-0.05*s:.4f}), ({-0.29*cw:.4f}, {-0.01*s:.4f}), (0, {0.27*s:.4f}), ({0.29*cw:.4f}, {-0.01*s:.4f})])
], segs=24)
cape_collar = _collar_raw | bind(p, "chest") | smooth(40) | {cape_mat}
_collar_rim = tube([({-0.34*cw:.4f}, {-0.04*s:.4f}, {col_z1:.4f}), ({-0.30*cw:.4f}, {0.23*s:.4f}, {col_z1:.4f}), (0, {0.32*s:.4f}, {col_z1+0.02*s:.4f}), ({0.30*cw:.4f}, {0.23*s:.4f}, {col_z1:.4f}), ({0.34*cw:.4f}, {-0.04*s:.4f}, {col_z1:.4f})], {0.028*s:.4f}, segs=12)
cape_collar_trim = _collar_rim | bind(p, "chest") | smooth(40) | {trim_mat}
"""

    return f"""
# --- SWEEPING CAPE / CLOAK ---
_cape_raw = loft([
  ({bot_z:.4f}, [({0.58*cw:.4f}, {0.42*s:.4f}), ({0.30*cw:.4f}, {0.50*s:.4f}), (0, {0.54*s:.4f}), ({-0.30*cw:.4f}, {0.50*s:.4f}), ({-0.58*cw:.4f}, {0.42*s:.4f}), ({-0.52*cw:.4f}, {0.36*s:.4f}), (0, {0.47*s:.4f}), ({0.52*cw:.4f}, {0.36*s:.4f})]),
  ({mid_z:.4f}, [({0.46*cw:.4f}, {0.26*s:.4f}), ({0.24*cw:.4f}, {0.34*s:.4f}), (0, {0.37*s:.4f}), ({-0.24*cw:.4f}, {0.34*s:.4f}), ({-0.46*cw:.4f}, {0.26*s:.4f}), ({-0.40*cw:.4f}, {0.20*s:.4f}), (0, {0.30*s:.4f}), ({0.40*cw:.4f}, {0.20*s:.4f})]),
  ({top_z:.4f}, [({0.33*cw:.4f}, {0.06*s:.4f}), ({0.20*cw:.4f}, {0.18*s:.4f}), (0, {0.22*s:.4f}), ({-0.20*cw:.4f}, {0.18*s:.4f}), ({-0.33*cw:.4f}, {0.06*s:.4f}), ({-0.26*cw:.4f}, {0.03*s:.4f}), (0, {0.15*s:.4f}), ({0.26*cw:.4f}, {0.03*s:.4f})])
], segs=24)
base_cape = _cape_raw | bind(p, ["chest", "cape_top", "cape_mid", "cape_tip"]) | smooth(45) | {cape_mat}
{collar_block}
"""


def _body_pipe(cfg: HeroConfig) -> str:
    """Generate distinct base body geometry for each of the 5 archetypes."""
    arch = cfg.archetype
    s = cfg.scale
    sp = cfg.shoulder_pad_scale * s
    gs = cfg.gauntlet_scale * s
    bs = cfg.boot_scale * s

    main_mat = mat_expr("main_mat", cfg.main_color, cfg.metallic, cfg.roughness)
    sec_mat = mat_expr("sec_mat", cfg.secondary_color, cfg.metallic, cfg.roughness)
    acc_mat = mat_expr("acc_mat", cfg.accent_color, min(0.15, cfg.metallic + 0.04), max(0.52, cfg.roughness - 0.05))
    limb_skin = cfg.skin_color if cfg.skin_color is not None else cfg.main_color
    limb_mat = mat_expr("limb_mat", limb_skin, cfg.metallic, cfg.roughness)

    if arch == "small_fast":
        return f"""
# --- ARCHETYPE: SMALL_FAST (compact agile dasher, oversized gauntlets & boots) ---
_torso = join(
  loft([
    ({0.52*s:.4f}, [({0.14*s:.4f},{0.08*s:.4f}), (0,{0.11*s:.4f}), ({-0.14*s:.4f},{0.08*s:.4f}), ({-0.14*s:.4f},{-0.09*s:.4f}), (0,{-0.12*s:.4f}), ({0.14*s:.4f},{-0.09*s:.4f})]),
    ({0.78*s:.4f}, [({0.13*s:.4f},{0.07*s:.4f}), (0,{0.10*s:.4f}), ({-0.13*s:.4f},{0.07*s:.4f}), ({-0.13*s:.4f},{-0.10*s:.4f}), (0,{-0.13*s:.4f}), ({0.13*s:.4f},{-0.10*s:.4f})]),
    ({1.08*s:.4f}, [({0.21*s:.4f},{0.09*s:.4f}), (0,{0.12*s:.4f}), ({-0.21*s:.4f},{0.09*s:.4f}), ({-0.21*s:.4f},{-0.12*s:.4f}), (0,{-0.15*s:.4f}), ({0.21*s:.4f},{-0.12*s:.4f})]),
    ({1.19*s:.4f}, [({0.09*s:.4f},{0.05*s:.4f}), (0,{0.07*s:.4f}), ({-0.09*s:.4f},{0.05*s:.4f}), ({-0.09*s:.4f},{-0.07*s:.4f}), (0,{-0.08*s:.4f}), ({0.09*s:.4f},{-0.07*s:.4f})])
  ], segs=20),
  tube([({0.11*s:.4f}, 0, {0.52*s:.4f}), ({0.12*s:.4f}, {-0.03*s:.4f}, {0.28*s:.4f})], [{0.088*s:.4f}, {0.070*s:.4f}], segs=14) | mirror(x),
  tube([({0.23*s:.4f}, {-0.02*s:.4f}, {1.07*s:.4f}), ({0.40*s:.4f}, {-0.06*s:.4f}, {0.85*s:.4f})], [{0.068*s:.4f}, {0.058*s:.4f}], segs=14) | mirror(x)
) | remesh({0.026*s:.4f})
body_main = _torso | bind(p) | smooth(45) | {main_mat}

# Oversized speedster gauntlets & chunky boots
_gaunt_l = join(
  tube([({0.39*s:.4f}, {-0.06*s:.4f}, {0.86*s:.4f}), ({0.52*s:.4f}, {-0.12*s:.4f}, {0.68*s:.4f})], [{0.072*gs:.4f}, {0.098*gs:.4f}], segs=16),
  icosphere({0.115*gs:.4f}, 2, at=({0.55*s:.4f}, {-0.14*s:.4f}, {0.64*s:.4f}))
)
_boot_l = join(
  tube([({0.12*s:.4f}, {-0.03*s:.4f}, {0.30*s:.4f}), ({0.12*s:.4f}, {0.01*s:.4f}, {0.07*s:.4f})], [{0.082*bs:.4f}, {0.088*bs:.4f}], segs=16),
  box({0.155*bs:.4f}, {0.27*bs:.4f}, {0.115*bs:.4f}, at=({0.12*s:.4f}, {-0.07*s:.4f}, {0.058*bs:.4f})) | bevel(all, {0.035*bs:.4f}, segs=2)
)
body_secondary = join(_gaunt_l, _gaunt_l | mirror(x), _boot_l, _boot_l | mirror(x)) | remesh({0.024*s:.4f}) | bind(p) | smooth(45) | {sec_mat}

# Sleek belt + swept shoulder fins
_belt = box({0.32*s:.4f}, {0.25*s:.4f}, {0.08*s:.4f}, at=(0, {-0.01*s:.4f}, {0.62*s:.4f})) | bevel(all, {0.025*s:.4f})
_pad_l = box({0.14*sp:.4f}, {0.16*sp:.4f}, {0.10*sp:.4f}, at=({0.25*s:.4f}, {-0.01*s:.4f}, {1.12*s:.4f}), rot=(0, -18, 0)) | bevel(all, {0.032*sp:.4f})
body_accent = join(_belt, _pad_l, _pad_l | mirror(x)) | bind(p) | smooth(40) | {acc_mat}
"""

    if arch == "normal":
        return f"""
# --- ARCHETYPE: NORMAL (heroic broad-shouldered V-taper, big gauntlets, short sturdy legs) ---
_torso = join(
  loft([
    ({0.60*s:.4f}, [({0.17*s:.4f},{0.11*s:.4f}), (0,{0.14*s:.4f}), ({-0.17*s:.4f},{0.11*s:.4f}), ({-0.17*s:.4f},{-0.11*s:.4f}), (0,{-0.14*s:.4f}), ({0.17*s:.4f},{-0.11*s:.4f})]),
    ({0.90*s:.4f}, [({0.18*s:.4f},{0.11*s:.4f}), (0,{0.14*s:.4f}), ({-0.18*s:.4f},{0.11*s:.4f}), ({-0.18*s:.4f},{-0.12*s:.4f}), (0,{-0.16*s:.4f}), ({0.18*s:.4f},{-0.12*s:.4f})]),
    ({1.26*s:.4f}, [({0.29*s:.4f},{0.13*s:.4f}), (0,{0.17*s:.4f}), ({-0.29*s:.4f},{0.13*s:.4f}), ({-0.29*s:.4f},{-0.15*s:.4f}), (0,{-0.20*s:.4f}), ({0.29*s:.4f},{-0.15*s:.4f})]),
    ({1.44*s:.4f}, [({0.11*s:.4f},{0.07*s:.4f}), (0,{0.09*s:.4f}), ({-0.11*s:.4f},{0.07*s:.4f}), ({-0.11*s:.4f},{-0.08*s:.4f}), (0,{-0.10*s:.4f}), ({0.11*s:.4f},{-0.08*s:.4f})])
  ], segs=24),
  box({0.46*s:.4f}, {0.28*s:.4f}, {0.28*s:.4f}, at=(0, {-0.04*s:.4f}, {1.14*s:.4f})) | bevel(all, {0.065*s:.4f}, segs=2),
  tube([({0.145*s:.4f}, 0, {0.60*s:.4f}), ({0.155*s:.4f}, {-0.02*s:.4f}, {0.33*s:.4f})], [{0.110*s:.4f}, {0.088*s:.4f}], segs=16) | mirror(x),
  tube([({0.30*s:.4f}, 0, {1.27*s:.4f}), ({0.49*s:.4f}, {-0.03*s:.4f}, {1.00*s:.4f})], [{0.092*s:.4f}, {0.078*s:.4f}], segs=16) | mirror(x)
) | remesh({0.032*s:.4f})
body_main = _torso | bind(p) | smooth(45) | {main_mat}

# Chunky oversized gauntlets, shoulder pauldrons & boots
_gaunt_l = join(
  tube([({0.48*s:.4f}, {-0.03*s:.4f}, {1.02*s:.4f}), ({0.64*s:.4f}, {-0.07*s:.4f}, {0.78*s:.4f})], [{0.092*gs:.4f}, {0.122*gs:.4f}], segs=16),
  box({0.19*gs:.4f}, {0.21*gs:.4f}, {0.20*gs:.4f}, at=({0.67*s:.4f}, {-0.08*s:.4f}, {0.73*s:.4f})) | bevel(all, {0.055*gs:.4f}, segs=2)
)
_pauldron_l = icosphere({0.155*sp:.4f}, 2) | scale(1.15, 1.0, 0.88) | move({0.33*s:.4f}, 0, {1.30*s:.4f})
_boot_l = join(
  tube([({0.155*s:.4f}, {-0.02*s:.4f}, {0.35*s:.4f}), ({0.165*s:.4f}, {0.01*s:.4f}, {0.08*s:.4f})], [{0.100*bs:.4f}, {0.108*bs:.4f}], segs=16),
  box({0.185*bs:.4f}, {0.32*bs:.4f}, {0.14*bs:.4f}, at=({0.165*s:.4f}, {-0.08*s:.4f}, {0.07*bs:.4f})) | bevel(all, {0.042*bs:.4f}, segs=2)
)
body_secondary = join(_gaunt_l, _gaunt_l | mirror(x), _pauldron_l, _pauldron_l | mirror(x), _boot_l, _boot_l | mirror(x)) | remesh({0.030*s:.4f}) | bind(p) | smooth(45) | {sec_mat}

# Heroic belt + chest emblem frame
_belt = box({0.40*s:.4f}, {0.30*s:.4f}, {0.10*s:.4f}, at=(0, {-0.01*s:.4f}, {0.72*s:.4f})) | bevel(all, {0.03*s:.4f})
_buckle = box({0.13*s:.4f}, {0.08*s:.4f}, {0.12*s:.4f}, at=(0, {-0.15*s:.4f}, {0.72*s:.4f})) | bevel(all, {0.02*s:.4f})
body_accent = join(_belt, _buckle) | bind(p, "hips") | smooth(40) | {acc_mat}
"""

    if arch == "huge":
        return f"""
# --- ARCHETYPE: HUGE (massive gorilla-shouldered colossus, giant boulder fists, thick pillar legs) ---
_torso_upper = join(
  loft([
    ({0.78*s:.4f}, [({0.28*s:.4f},{0.18*s:.4f}), (0,{0.22*s:.4f}), ({-0.28*s:.4f},{0.18*s:.4f}), ({-0.28*s:.4f},{-0.18*s:.4f}), (0,{-0.22*s:.4f}), ({0.28*s:.4f},{-0.18*s:.4f})]),
    ({1.16*s:.4f}, [({0.38*s:.4f},{0.22*s:.4f}), (0,{0.28*s:.4f}), ({-0.38*s:.4f},{0.22*s:.4f}), ({-0.38*s:.4f},{-0.24*s:.4f}), (0,{-0.30*s:.4f}), ({0.38*s:.4f},{-0.24*s:.4f})]),
    ({1.56*s:.4f}, [({0.52*s:.4f},{0.26*s:.4f}), (0,{0.33*s:.4f}), ({-0.52*s:.4f},{0.26*s:.4f}), ({-0.52*s:.4f},{-0.26*s:.4f}), (0,{-0.34*s:.4f}), ({0.52*s:.4f},{-0.26*s:.4f})]),
    ({1.78*s:.4f}, [({0.32*s:.4f},{0.18*s:.4f}), (0,{0.24*s:.4f}), ({-0.32*s:.4f},{0.18*s:.4f}), ({-0.32*s:.4f},{-0.16*s:.4f}), (0,{-0.20*s:.4f}), ({0.32*s:.4f},{-0.16*s:.4f})])
  ], segs=24),
  # Huge hunched trapezius & boulder shoulders
  icosphere({0.28*sp:.4f}, 2) | scale(1.20, 1.05, 0.95) | move({0.46*s:.4f}, {-0.02*s:.4f}, {1.58*s:.4f}) | mirror(x),
  icosphere({0.30*s:.4f}, 2) | scale(1.35, 0.95, 0.85) | move(0, {0.06*s:.4f}, {1.68*s:.4f}),
  # Massive gorilla arms & giant boulder fists
  tube([({0.50*s:.4f}, {-0.03*s:.4f}, {1.56*s:.4f}), ({0.75*s:.4f}, {-0.08*s:.4f}, {1.14*s:.4f}), ({0.86*s:.4f}, {-0.14*s:.4f}, {0.78*s:.4f})], [{0.19*s:.4f}, {0.175*s:.4f}, {0.205*gs:.4f}], segs=16) | mirror(x),
  box({0.34*gs:.4f}, {0.36*gs:.4f}, {0.34*gs:.4f}, at=({0.88*s:.4f}, {-0.16*s:.4f}, {0.68*s:.4f})) | bevel(all, {0.09*gs:.4f}, segs=2) | mirror(x),
  # Lower pillar legs & huge stomping feet
  tube([({0.255*s:.4f}, {-0.02*s:.4f}, {0.42*s:.4f}), ({0.27*s:.4f}, {0.01*s:.4f}, {0.10*s:.4f})], [{0.165*bs:.4f}, {0.175*bs:.4f}], segs=16) | mirror(x),
  box({0.30*bs:.4f}, {0.46*bs:.4f}, {0.19*bs:.4f}, at=({0.27*s:.4f}, {-0.10*s:.4f}, {0.095*bs:.4f})) | bevel(all, {0.055*bs:.4f}, segs=2) | mirror(x)
) | remesh({0.042*s:.4f})
body_main = _torso_upper | bind(p) | smooth(45) | {main_mat}

# Shorts / heavy armored lower waist & upper thighs (secondary color!)
_shorts = join(
  box({0.68*s:.4f}, {0.48*s:.4f}, {0.32*s:.4f}, at=(0, {0.01*s:.4f}, {0.74*s:.4f})) | bevel(all, {0.075*s:.4f}, segs=2),
  tube([({0.24*s:.4f}, {0.01*s:.4f}, {0.72*s:.4f}), ({0.255*s:.4f}, {-0.02*s:.4f}, {0.38*s:.4f})], [{0.205*s:.4f}, {0.185*s:.4f}], segs=16) | mirror(x)
) | remesh({0.036*s:.4f})
body_secondary = _shorts | bind(p) | smooth(45) | {sec_mat}

# Bold waistband / belt accent
_belt = box({0.70*s:.4f}, {0.50*s:.4f}, {0.10*s:.4f}, at=(0, {0.01*s:.4f}, {0.88*s:.4f})) | bevel(all, {0.03*s:.4f})
body_accent = _belt | bind(p, "hips") | smooth(40) | {acc_mat}
"""

    if arch == "robed":
        return f"""
# --- ARCHETYPE: ROBED (flared sweeping mystic robe skirt, cinched waist, regal sleeves) ---
_robe_skirt_and_torso = join(
  loft([
    ({0.02*s:.4f}, [({0.46*s:.4f},{0.28*s:.4f}), (0,{0.40*s:.4f}), ({-0.46*s:.4f},{0.28*s:.4f}), ({-0.46*s:.4f},{-0.26*s:.4f}), (0,{-0.36*s:.4f}), ({0.46*s:.4f},{-0.26*s:.4f})]),
    ({0.38*s:.4f}, [({0.33*s:.4f},{0.20*s:.4f}), (0,{0.28*s:.4f}), ({-0.33*s:.4f},{0.20*s:.4f}), ({-0.33*s:.4f},{-0.18*s:.4f}), (0,{-0.24*s:.4f}), ({0.33*s:.4f},{-0.18*s:.4f})]),
    ({0.78*s:.4f}, [({0.20*s:.4f},{0.12*s:.4f}), (0,{0.16*s:.4f}), ({-0.20*s:.4f},{0.12*s:.4f}), ({-0.20*s:.4f},{-0.12*s:.4f}), (0,{-0.15*s:.4f}), ({0.20*s:.4f},{-0.12*s:.4f})]),
    ({1.08*s:.4f}, [({0.23*s:.4f},{0.13*s:.4f}), (0,{0.17*s:.4f}), ({-0.23*s:.4f},{0.13*s:.4f}), ({-0.23*s:.4f},{-0.14*s:.4f}), (0,{-0.18*s:.4f}), ({0.23*s:.4f},{-0.14*s:.4f})]),
    ({1.35*s:.4f}, [({0.29*s:.4f},{0.13*s:.4f}), (0,{0.16*s:.4f}), ({-0.29*s:.4f},{0.13*s:.4f}), ({-0.29*s:.4f},{-0.14*s:.4f}), (0,{-0.17*s:.4f}), ({0.29*s:.4f},{-0.14*s:.4f})]),
    ({1.50*s:.4f}, [({0.11*s:.4f},{0.07*s:.4f}), (0,{0.09*s:.4f}), ({-0.11*s:.4f},{0.07*s:.4f}), ({-0.11*s:.4f},{-0.07*s:.4f}), (0,{-0.09*s:.4f}), ({0.11*s:.4f},{-0.07*s:.4f})])
  ], segs=28),
  # Wide mystic flared sleeves
  tube([({0.29*s:.4f}, 0, {1.34*s:.4f}), ({0.50*s:.4f}, {-0.05*s:.4f}, {1.10*s:.4f}), ({0.62*s:.4f}, {-0.12*s:.4f}, {0.98*s:.4f})], [{0.105*s:.4f}, {0.115*s:.4f}, {0.135*gs:.4f}], segs=16) | mirror(x)
) | remesh({0.032*s:.4f})
body_main = _robe_skirt_and_torso | bind(p) | smooth(45) | {main_mat}

# Raised rune-casting oversized hands
_hand_l = icosphere({0.108*gs:.4f}, 2) | scale(1.05, 1.15, 0.95) | move({0.67*s:.4f}, {-0.17*s:.4f}, {0.94*s:.4f})
body_hands = join(_hand_l, _hand_l | mirror(x)) | bind(p, ["hand_l", "hand_r"]) | smooth(45) | {limb_mat}

# Mystic sash & front tabard panel (accent color)
_sash = box({0.45*s:.4f}, {0.34*s:.4f}, {0.12*s:.4f}, at=(0, {-0.01*s:.4f}, {0.82*s:.4f})) | bevel(all, {0.03*s:.4f})
_tabard = box({0.22*s:.4f}, {0.06*s:.4f}, {0.72*s:.4f}, at=(0, {-0.22*s:.4f}, {0.42*s:.4f}), rot=(14, 0, 0)) | bevel(all, {0.02*s:.4f})
body_accent = join(_sash, _tabard) | bind(p, ["hips", "spine"]) | smooth(40) | {acc_mat}
"""

    else:  # floating
        return f"""
# --- ARCHETYPE: FLOATING (levitating ~0.30m off ground, tucked legs, dramatic outstretched mantle) ---
_torso = join(
  loft([
    ({0.84*s:.4f}, [({0.16*s:.4f},{0.10*s:.4f}), (0,{0.13*s:.4f}), ({-0.16*s:.4f},{0.10*s:.4f}), ({-0.16*s:.4f},{-0.10*s:.4f}), (0,{-0.13*s:.4f}), ({0.16*s:.4f},{-0.10*s:.4f})]),
    ({1.12*s:.4f}, [({0.18*s:.4f},{0.10*s:.4f}), (0,{0.14*s:.4f}), ({-0.18*s:.4f},{0.10*s:.4f}), ({-0.18*s:.4f},{-0.11*s:.4f}), (0,{-0.15*s:.4f}), ({0.18*s:.4f},{-0.11*s:.4f})]),
    ({1.42*s:.4f}, [({0.28*s:.4f},{0.12*s:.4f}), (0,{0.16*s:.4f}), ({-0.28*s:.4f},{0.12*s:.4f}), ({-0.28*s:.4f},{-0.13*s:.4f}), (0,{-0.17*s:.4f}), ({0.28*s:.4f},{-0.13*s:.4f})]),
    ({1.53*s:.4f}, [({0.10*s:.4f},{0.06*s:.4f}), (0,{0.08*s:.4f}), ({-0.10*s:.4f},{0.06*s:.4f}), ({-0.10*s:.4f},{-0.07*s:.4f}), (0,{-0.09*s:.4f}), ({0.10*s:.4f},{-0.07*s:.4f})])
  ], segs=24),
  # Floating tucked/tapered legs (cleanly above Z=0.30!)
  tube([({0.12*s:.4f}, 0, {0.84*s:.4f}), ({0.13*s:.4f}, {-0.06*s:.4f}, {0.58*s:.4f}), ({0.13*s:.4f}, {0.04*s:.4f}, {0.36*s:.4f})], [{0.105*s:.4f}, {0.085*s:.4f}, {0.070*s:.4f}], segs=16) | mirror(x),
  # Outstretched levitating arms
  tube([({0.28*s:.4f}, 0, {1.42*s:.4f}), ({0.48*s:.4f}, {-0.04*s:.4f}, {1.22*s:.4f}), ({0.64*s:.4f}, {-0.10*s:.4f}, {1.10*s:.4f})], [{0.088*s:.4f}, {0.075*s:.4f}, {0.082*s:.4f}], segs=16) | mirror(x)
) | remesh({0.026*s:.4f})
body_main = _torso | bind(p) | smooth(45) | {main_mat}

# Oversized telekinetic gauntlets, pointed floating boots, & shoulder wing mantle
_gaunt_l = icosphere({0.115*gs:.4f}, 2) | scale(1.1, 1.15, 0.95) | move({0.67*s:.4f}, {-0.12*s:.4f}, {1.08*s:.4f})
_boot_l = box({0.15*bs:.4f}, {0.22*bs:.4f}, {0.11*bs:.4f}, at=({0.13*s:.4f}, {-0.02*s:.4f}, {0.34*s:.4f}), rot=(24, 0, 0)) | bevel(all, {0.038*bs:.4f}, segs=2)
_mantle_l = box({0.24*sp:.4f}, {0.18*sp:.4f}, {0.09*sp:.4f}, at=({0.34*s:.4f}, {0.02*s:.4f}, {1.47*s:.4f}), rot=(0, -24, 0)) | bevel(all, {0.03*sp:.4f})
body_secondary = join(_gaunt_l, _gaunt_l | mirror(x), _boot_l, _boot_l | mirror(x), _mantle_l, _mantle_l | mirror(x)) | remesh({0.024*s:.4f}) | bind(p) | smooth(45) | {sec_mat}

# Waist energy sash + floating skirt tails
_sash = box({0.38*s:.4f}, {0.28*s:.4f}, {0.10*s:.4f}, at=(0, 0, {0.92*s:.4f})) | bevel(all, {0.03*s:.4f})
_tail = box({0.20*s:.4f}, {0.05*s:.4f}, {0.42*s:.4f}, at=(0, {-0.16*s:.4f}, {0.66*s:.4f}), rot=(18, 0, 0)) | bevel(all, {0.018*s:.4f})
body_accent = join(_sash, _tail) | bind(p, "hips") | smooth(40) | {acc_mat}
"""


# ---------------------------------------------------------------------------
# Full Pipe Script Assembly & Compilation
# ---------------------------------------------------------------------------

def generate_pipe(cfg: HeroConfig) -> str:
    """Assemble the complete Bob 1.3.1 .pipe script for a hero."""
    if cfg.archetype not in ARCHETYPES:
        raise ValueError(f"Invalid archetype: {cfg.archetype}")

    sections = [
        f"# Hero: {cfg.hero_id} | Archetype: {cfg.archetype} | Bob 1.3.1",
        _animations_pipe(cfg),
        _body_pipe(cfg),
        _head_pipe(cfg),
        _cape_pipe(cfg),
    ]
    if cfg.extra_pipe.strip():
        sections.append("# --- HERO SIGNATURE DETAILS ---\n" + cfg.extra_pipe.strip() + "\n")
    return "\n".join(s for s in sections if s)


def inspect_glb(glb_path: Path) -> dict:
    """Parse GLB JSON chunk to verify animations, meshes, skins, and byte size."""
    raw = glb_path.read_bytes()
    if len(raw) < 20 or raw[:4] != b"glTF":
        raise RuntimeError(f"Invalid GLB header in {glb_path}")
    chunk_len, _ = struct.unpack("<II", raw[12:20])
    data = json.loads(raw[20 : 20 + chunk_len])
    anims = [a.get("name", "") for a in data.get("animations", [])]
    return {
        "path": str(glb_path),
        "bytes": len(raw),
        "animations": anims,
        "meshes": len(data.get("meshes", [])),
        "nodes": len(data.get("nodes", [])),
        "skins": len(data.get("skins", [])),
    }


def build_hero(
    cfg: HeroConfig,
    out_glb: Optional[Path] = None,
    verbose: bool = True,
) -> dict:
    """Write .pipe, compile with Bob 1.3.1 to .glb, and verify all 5 clips."""
    PIPES_DIR.mkdir(parents=True, exist_ok=True)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)

    pipe_path = PIPES_DIR / f"{cfg.hero_id}.pipe"
    glb_path = Path(out_glb) if out_glb is not None else (MODELS_DIR / f"{cfg.hero_id}.glb")

    pipe_src = generate_pipe(cfg)
    pipe_path.write_text(pipe_src, encoding="utf-8")

    cmd = [BOB_BIN, "eval", "--out", str(glb_path), str(pipe_path)]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(
            f"Bob failed for {cfg.hero_id} (rc={proc.returncode}):\n"
            f"STDOUT:\n{proc.stdout}\nSTDERR:\n{proc.stderr}"
        )

    info = inspect_glb(glb_path)
    missing = [c for c in REQUIRED_CLIPS if c not in info["animations"]]
    if missing:
        raise RuntimeError(f"{cfg.hero_id}.glb missing clips: {missing} (got {info['animations']})")

    if verbose:
        print(
            f"[OK] {cfg.hero_id:16s} ({cfg.archetype:10s}) -> {glb_path.name} "
            f"({info['bytes']:,} bytes, meshes={info['meshes']}, clips={info['animations']})"
        )
    return info


# ---------------------------------------------------------------------------
# 80px Black Shape Silhouette Test + Optional Color Preview
# ---------------------------------------------------------------------------

def render_hero_png(cfg: HeroConfig, out_png: Path, size: Tuple[int, int] = (480, 480)) -> None:
    """Render a hero in its idle pose (t=0) with transparent background via Bob 1.3.1 --fast."""
    PIPES_DIR.mkdir(parents=True, exist_ok=True)
    spec = get_archetype_spec(cfg.archetype)
    H = spec["height"] * cfg.scale
    mid_z = H * 0.50

    pipe_src = generate_pipe(cfg)
    # Strip clips(...) so Bob renders frame 0 (idle pose) cleanly with our camera
    lines = []
    for ln in pipe_src.splitlines():
        if ln.strip().startswith("clips("):
            lines.append('clip = "idle_loop"')
        else:
            lines.append(ln)
    lines.extend([
        f"render(size=({size[0]}, {size[1]}), fast=true, transparent=true)",
        f"camera(({1.35*H:.3f}, {-2.65*H:.3f}, {mid_z + 0.35*H:.3f}), (0, 0, {mid_z:.3f}), fov=32)",
        'world(top=(0.75, 0.85, 0.98), horizon=(0.95, 0.94, 0.92), strength=1.1)',
        'sun(dir=(0.5, 0.9, -1.0), strength=2.4)',
    ])
    render_pipe = PIPES_DIR / f"_render_{cfg.hero_id}.pipe"
    render_pipe.write_text("\n".join(lines) + "\n", encoding="utf-8")

    proc = subprocess.run(
        [BOB_BIN, "eval", "-q", "--fast", "--render", str(out_png), str(render_pipe)],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"Bob render failed for {cfg.hero_id}:\n{proc.stdout}\n{proc.stderr}")


def render_silhouette_sheet(
    configs: Sequence[HeroConfig],
    out_png: Path,
    silhouette_height_px: int = 80,
    color_preview_png: Optional[Path] = None,
) -> Path:
    """Run the 80px Black Shape Silhouette Test: side-by-side solid black at 80px tall, labeled."""
    from PIL import Image, ImageDraw

    out_png = Path(out_png)
    out_png.parent.mkdir(parents=True, exist_ok=True)

    rendered: List[Tuple[HeroConfig, Image.Image]] = []
    for cfg in configs:
        tmp_png = PIPES_DIR / f"_shot_{cfg.hero_id}.png"
        render_hero_png(cfg, tmp_png, size=(512, 512))
        img = Image.open(tmp_png).convert("RGBA")
        bbox = img.getbbox()
        if bbox is None:
            raise RuntimeError(f"Empty render for {cfg.hero_id}")
        rendered.append((cfg, img.crop(bbox)))

    # Build the 80px solid-black silhouette strip (side by side, labeled)
    pad_x = 36
    top_pad = 24
    label_h = 30
    cell_w = 130
    total_w = pad_x + len(rendered) * cell_w + pad_x
    total_h = top_pad + silhouette_height_px + label_h + 14

    sheet = Image.new("RGB", (total_w, total_h), (245, 245, 248))
    draw = ImageDraw.Draw(sheet)
    draw.text((12, 5), f"80px Black Shape Silhouette Test ({len(rendered)} heroes)", fill=(40, 40, 48))

    for idx, (cfg, crop) in enumerate(rendered):
        cw, ch = crop.size
        scale = silhouette_height_px / float(ch)
        nw = max(1, int(round(cw * scale)))
        nh = silhouette_height_px
        resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
        alpha = resized.split()[3]
        # Crisp solid black silhouette from alpha channel
        black = Image.new("RGB", (nw, nh), (0, 0, 0))
        mask = alpha.point(lambda a: 255 if a > 24 else 0)

        cx = pad_x + idx * cell_w + (cell_w - nw) // 2
        cy = top_pad
        sheet.paste(black, (cx, cy), mask)
        label = f"{cfg.hero_id}\n({cfg.archetype})"
        draw.text((pad_x + idx * cell_w + 6, top_pad + silhouette_height_px + 4), label, fill=(25, 25, 30))

    sheet.save(out_png)

    if color_preview_png is not None:
        color_preview_png = Path(color_preview_png)
        color_preview_png.parent.mkdir(parents=True, exist_ok=True)
        prev_h = 320
        prev_cell_w = 320
        prev = Image.new("RGB", (len(rendered) * prev_cell_w + 40, prev_h + 64), (232, 236, 244))
        pdraw = ImageDraw.Draw(prev)
        for idx, (cfg, crop) in enumerate(rendered):
            cw, ch = crop.size
            scale = min((prev_cell_w - 24) / float(cw), prev_h / float(ch))
            nw, nh = int(round(cw * scale)), int(round(ch * scale))
            resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
            px = 20 + idx * prev_cell_w + (prev_cell_w - nw) // 2
            py = 16 + (prev_h - nh)
            prev.paste(resized, (px, py), resized)
            pdraw.text((20 + idx * prev_cell_w + 24, prev_h + 24), f"{cfg.hero_id} [{cfg.archetype}]", fill=(20, 20, 28))
        prev.save(color_preview_png)

    return out_png
