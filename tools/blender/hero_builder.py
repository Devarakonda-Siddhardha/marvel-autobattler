"""Shared Blender 4.0.2 procedural comic-hero builder for Skyforge Tactics.

Generates stylized, heroic-proportioned, rigged, multi-material GLB characters
standing upright on Blender Z=0.0 and facing Blender -Y (which exports to
Godot +Z with export_yup=True).

Public API summary:
    hex_color(hex_str, alpha=1.0) -> tuple[float, float, float, float]
    clear_scene() -> None
    make_material(name, color, metallic=0.15, roughness=0.42,
                  emission=None, emission_strength=0.0, alpha=1.0) -> Material

    HeroRig(
        name: str,
        height: float = 2.0,
        build: str = "heroic",          # nimble | heroic | armored | bulky | mystic | colossus
        palette: dict | None = None,    # primary, secondary, dark, accent, skin, cloth, metal, glow
        stance: str = "combat",         # combat | brawler | mystic | heavy | archer | agile
    )
      .build_base_body(...)
      .add_cape(...) / .add_scarf(...) / .add_hood(...) / .add_high_collar(...)
      .add_robe_skirt(...) / .add_sash(...)
      .add_crown_or_horns(...) / .add_visor_or_eyes(...) / .add_chest_emblem(...)
      .add_shoulder_armor(...) / .add_body_runes(...)
      .add_energy_shield(...) / .add_hammer_or_axe(...) / .add_blade_or_claws(...)
      .add_wrist_cannons(...) / .add_shoulder_cannons(...) / .add_energy_bow_and_quiver(...)
      .add_arcane_rings(...) / .add_floating_shards(...) / .add_solar_halo(...)
      .add_aura_orbs(...) / .add_wings(...) / .add_back_crest(...)
      .finalize_and_export(filepath, anim_style=None) -> dict

Low-level mesh helpers (all accept bone=<str> to bind vertices):
    rig.add_loft(name, rings, mat, bone, segs=12, cap_ends=True, smooth=True)
    rig.add_sculpted_box(name, size, loc, mat, bone, rot=(0,0,0), bevel=0.018, ...)
    rig.add_sphere_part(name, radius, loc, mat, bone, scale=(1,1,1), rot=(0,0,0), segs=12, rings=8)
    rig.add_cone_part(name, r1, r2, depth, loc, mat, bone, rot=(0,0,0), segs=10, scale=(1,1,1))
    rig.add_torus_part(name, major_r, minor_r, loc, mat, bone, rot=(0,0,0), major_segs=18, minor_segs=6)
    rig.add_poly_plate(name, pts_2d, thickness, loc, mat, bone, rot=(0,0,0), bevel=0.008)
    rig.add_ribbon(name, spine_pts, widths, thickness, mat, bone, arch=0.03, taper_edge=True)
    rig.add_segment_limb(name, p0, p1, r0, r1, mat, bone, segs=10, scale_y=1.0, bulge=1.08)
"""

from __future__ import annotations

import math
import os
import sys
from typing import Iterable, Sequence

import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector


# ---------------------------------------------------------------------------
# Color & Scene Utilities
# ---------------------------------------------------------------------------

def _srgb_channel_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_color(hex_str: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    """Convert '#RRGGBB' (or 'RRGGBB') sRGB hex to linear RGBA for Blender 4.0."""
    h = hex_str.strip().lstrip("#")
    if len(h) == 3:
        h = "".join(ch * 2 for ch in h)
    r = _srgb_channel_to_linear(int(h[0:2], 16) / 255.0)
    g = _srgb_channel_to_linear(int(h[2:4], 16) / 255.0)
    b = _srgb_channel_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, float(alpha))


def _ensure_rgba(color) -> tuple[float, float, float, float]:
    if color is None:
        return (0.5, 0.5, 0.5, 1.0)
    if isinstance(color, str):
        return hex_color(color)
    if len(color) == 3:
        return (float(color[0]), float(color[1]), float(color[2]), 1.0)
    return (float(color[0]), float(color[1]), float(color[2]), float(color[3]))


def clear_scene() -> None:
    """Remove all objects, data blocks, and actions for a clean export."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 24
    scene.frame_start = 1
    scene.frame_end = 24


def make_material(
    name: str,
    color,
    metallic: float = 0.15,
    roughness: float = 0.42,
    emission=None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
) -> bpy.types.Material:
    """Create a Blender 4.0 Principled BSDF material safely."""
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nodes.new(type="ShaderNodeBsdfPrincipled")

    rgba = _ensure_rgba(color)
    if alpha < 1.0:
        rgba = (rgba[0], rgba[1], rgba[2], float(alpha))

    if "Base Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = rgba
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = float(metallic)
    if "Roughness" in bsdf.inputs:
        bsdf.inputs["Roughness"].default_value = float(roughness)
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = float(alpha)

    if emission is not None and emission_strength > 0.0:
        em_rgba = _ensure_rgba(emission)
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = em_rgba
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = float(emission_strength)

    if alpha < 0.999:
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else "OPAQUE"

    mat.diffuse_color = rgba
    return mat


def _set_smooth(mesh: bpy.types.Mesh, smooth: bool = True) -> None:
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()


def _basis_from_dir(direction: Vector) -> Matrix:
    """Build a 3x3 rotation matrix whose local +Z aligns with `direction`."""
    z_axis = direction.normalized()
    ref = Vector((0.0, -1.0, 0.0))
    if abs(z_axis.dot(ref)) > 0.95:
        ref = Vector((1.0, 0.0, 0.0))
    x_axis = ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    return Matrix((
        (x_axis.x, y_axis.x, z_axis.x),
        (x_axis.y, y_axis.y, z_axis.y),
        (x_axis.z, y_axis.z, z_axis.z),
    ))


def _ensure_vec(v) -> Vector:
    return v if isinstance(v, Vector) else Vector((float(v[0]), float(v[1]), float(v[2])))


# ---------------------------------------------------------------------------
# Build Profiles & Stances
# ---------------------------------------------------------------------------

BUILD_PRESETS = {
    "nimble": {
        "shoulder_w": 0.235,
        "chest_w": 0.21,
        "chest_d": 0.132,
        "waist_w": 0.125,
        "waist_d": 0.092,
        "hip_w": 0.152,
        "hip_d": 0.106,
        "arm_r": 0.062,
        "forearm_r": 0.052,
        "fist_r": 0.058,
        "thigh_r": 0.090,
        "shin_r": 0.066,
        "head_r": 0.118,
        "neck_r": 0.056,
        "neck_h": 0.078,
        "torso_scale": 1.0,
    },
    "heroic": {
        "shoulder_w": 0.285,
        "chest_w": 0.245,
        "chest_d": 0.152,
        "waist_w": 0.138,
        "waist_d": 0.105,
        "hip_w": 0.168,
        "hip_d": 0.118,
        "arm_r": 0.076,
        "forearm_r": 0.064,
        "fist_r": 0.072,
        "thigh_r": 0.104,
        "shin_r": 0.078,
        "head_r": 0.122,
        "neck_r": 0.066,
        "neck_h": 0.078,
        "torso_scale": 1.0,
    },
    "mystic": {
        "shoulder_w": 0.255,
        "chest_w": 0.22,
        "chest_d": 0.140,
        "waist_w": 0.130,
        "waist_d": 0.098,
        "hip_w": 0.162,
        "hip_d": 0.114,
        "arm_r": 0.065,
        "forearm_r": 0.054,
        "fist_r": 0.062,
        "thigh_r": 0.094,
        "shin_r": 0.070,
        "head_r": 0.120,
        "neck_r": 0.060,
        "neck_h": 0.082,
        "torso_scale": 1.0,
    },
    "armored": {
        "shoulder_w": 0.315,
        "chest_w": 0.268,
        "chest_d": 0.172,
        "waist_w": 0.152,
        "waist_d": 0.118,
        "hip_w": 0.180,
        "hip_d": 0.126,
        "arm_r": 0.084,
        "forearm_r": 0.074,
        "fist_r": 0.080,
        "thigh_r": 0.114,
        "shin_r": 0.086,
        "head_r": 0.126,
        "neck_r": 0.072,
        "neck_h": 0.068,
        "torso_scale": 1.02,
    },
    "bulky": {
        "shoulder_w": 0.385,
        "chest_w": 0.33,
        "chest_d": 0.22,
        "waist_w": 0.205,
        "waist_d": 0.158,
        "hip_w": 0.225,
        "hip_d": 0.16,
        "arm_r": 0.122,
        "forearm_r": 0.110,
        "fist_r": 0.122,
        "thigh_r": 0.148,
        "shin_r": 0.110,
        "head_r": 0.138,
        "neck_r": 0.105,
        "neck_h": 0.058,
        "torso_scale": 1.06,
    },
    "colossus": {
        "shoulder_w": 0.415,
        "chest_w": 0.36,
        "chest_d": 0.235,
        "waist_w": 0.218,
        "waist_d": 0.168,
        "hip_w": 0.24,
        "hip_d": 0.172,
        "arm_r": 0.128,
        "forearm_r": 0.116,
        "fist_r": 0.130,
        "thigh_r": 0.156,
        "shin_r": 0.118,
        "head_r": 0.142,
        "neck_r": 0.112,
        "neck_h": 0.055,
        "torso_scale": 1.08,
    },
}

# Offsets in local character space (Blender +X=Left, -X=Right, -Y=Forward, +Z=Up)
STANCE_PRESETS = {
    "combat": {
        "foot_x": 0.205, "foot_y_l": -0.06, "foot_y_r": 0.06,
        "knee_fwd_l": -0.075, "knee_fwd_r": -0.03,
        "elbow_out_l": 0.125, "elbow_fwd_l": 0.04, "elbow_drop_l": 0.31,
        "elbow_out_r": 0.135, "elbow_fwd_r": 0.06, "elbow_drop_r": 0.32,
        "hand_out_l": 0.01, "hand_fwd_l": -0.23, "hand_drop_l": 0.14,
        "hand_out_r": 0.02, "hand_fwd_r": -0.21, "hand_drop_r": 0.16,
        "torso_lean_x": 0.05,
    },
    "brawler": {
        "foot_x": 0.225, "foot_y_l": -0.08, "foot_y_r": 0.08,
        "knee_fwd_l": -0.095, "knee_fwd_r": -0.04,
        "elbow_out_l": 0.15, "elbow_fwd_l": -0.01, "elbow_drop_l": 0.26,
        "elbow_out_r": 0.15, "elbow_fwd_r": 0.00, "elbow_drop_r": 0.27,
        "hand_out_l": -0.01, "hand_fwd_l": -0.28, "hand_drop_l": 0.08,
        "hand_out_r": -0.01, "hand_fwd_r": -0.26, "hand_drop_r": 0.10,
        "torso_lean_x": 0.08,
    },
    "agile": {
        "foot_x": 0.215, "foot_y_l": -0.11, "foot_y_r": 0.09,
        "knee_fwd_l": -0.11, "knee_fwd_r": -0.05,
        "elbow_out_l": 0.135, "elbow_fwd_l": 0.03, "elbow_drop_l": 0.27,
        "elbow_out_r": 0.155, "elbow_fwd_r": 0.08, "elbow_drop_r": 0.29,
        "hand_out_l": 0.02, "hand_fwd_l": -0.26, "hand_drop_l": 0.12,
        "hand_out_r": 0.05, "hand_fwd_r": -0.21, "hand_drop_r": 0.16,
        "torso_lean_x": 0.10,
    },
    "mystic": {
        "foot_x": 0.185, "foot_y_l": -0.03, "foot_y_r": 0.04,
        "knee_fwd_l": -0.05, "knee_fwd_r": -0.02,
        "elbow_out_l": 0.13, "elbow_fwd_l": 0.02, "elbow_drop_l": 0.27,
        "elbow_out_r": 0.13, "elbow_fwd_r": 0.02, "elbow_drop_r": 0.27,
        "hand_out_l": 0.05, "hand_fwd_l": -0.26, "hand_drop_l": 0.07,
        "hand_out_r": 0.05, "hand_fwd_r": -0.26, "hand_drop_r": 0.07,
        "torso_lean_x": 0.02,
    },
    "heavy": {
        "foot_x": 0.24, "foot_y_l": -0.04, "foot_y_r": 0.05,
        "knee_fwd_l": -0.075, "knee_fwd_r": -0.04,
        "elbow_out_l": 0.17, "elbow_fwd_l": 0.05, "elbow_drop_l": 0.34,
        "elbow_out_r": 0.17, "elbow_fwd_r": 0.03, "elbow_drop_r": 0.35,
        "hand_out_l": 0.05, "hand_fwd_l": -0.20, "hand_drop_l": 0.20,
        "hand_out_r": 0.04, "hand_fwd_r": -0.24, "hand_drop_r": 0.18,
        "torso_lean_x": 0.07,
    },
    "archer": {
        "foot_x": 0.195, "foot_y_l": -0.07, "foot_y_r": 0.07,
        "knee_fwd_l": -0.06, "knee_fwd_r": -0.03,
        "elbow_out_l": 0.06, "elbow_fwd_l": -0.15, "elbow_drop_l": 0.17,
        "elbow_out_r": 0.16, "elbow_fwd_r": 0.09, "elbow_drop_r": 0.21,
        "hand_out_l": -0.02, "hand_fwd_l": -0.29, "hand_drop_l": 0.04,
        "hand_out_r": 0.04, "hand_fwd_r": -0.17, "hand_drop_r": 0.07,
        "torso_lean_x": 0.03,
    },
}


# ---------------------------------------------------------------------------
# HeroRig Class
# ---------------------------------------------------------------------------

class HeroRig:
    """Composable comic-hero mesh + armature + animation builder."""

    def __init__(
        self,
        name: str,
        height: float = 2.0,
        build: str = "heroic",
        palette: dict | None = None,
        stance: str = "combat",
    ) -> None:
        clear_scene()
        self.name = name
        self.height = float(height)
        self.build_name = build if build in BUILD_PRESETS else "heroic"
        self.stance_name = stance if stance in STANCE_PRESETS else "combat"
        self.parts: list[tuple[bpy.types.Object, str]] = []
        self._part_counter = 0
        self.has_cape = False
        self.has_weapon_r = False
        self.has_weapon_l = False

        # Palette setup with crisp PBR defaults
        pal = palette or {}
        primary = _ensure_rgba(pal.get("primary", hex_color("#2E5CB8")))
        secondary = _ensure_rgba(pal.get("secondary", hex_color("#D4AF37")))
        dark = _ensure_rgba(pal.get("dark", hex_color("#1C222D")))
        accent = _ensure_rgba(pal.get("accent", hex_color("#00E5FF")))
        metal = _ensure_rgba(pal.get("metal", hex_color("#B8C4D4")))
        cloth = _ensure_rgba(pal.get("cloth", primary))
        skin = pal.get("skin", None)
        glow_strength = float(pal.get("glow_strength", 4.5))

        self.mats = {
            "primary": make_material(f"{name}_Primary", primary, metallic=0.35, roughness=0.34),
            "secondary": make_material(f"{name}_Secondary", secondary, metallic=0.68, roughness=0.28),
            "dark": make_material(f"{name}_Dark", dark, metallic=0.22, roughness=0.52),
            "accent": make_material(
                f"{name}_Accent", accent, metallic=0.1, roughness=0.2,
                emission=accent, emission_strength=glow_strength,
            ),
            "metal": make_material(f"{name}_Metal", metal, metallic=0.88, roughness=0.24),
            "cloth": make_material(f"{name}_Cloth", cloth, metallic=0.04, roughness=0.72),
            "skin": make_material(
                f"{name}_Skin", _ensure_rgba(skin) if skin is not None else dark,
                metallic=0.06, roughness=0.58,
            ),
        }

        self._compute_landmarks()

    def _compute_landmarks(self) -> None:
        h = self.height
        s = h / 2.0  # proportion scale relative to standard 2.0 unit hero
        bp = BUILD_PRESETS[self.build_name]
        st = STANCE_PRESETS[self.stance_name]

        # Vertical landmarks (feet flat on Z=0.0, top of skull at Z=h)
        head_r = bp["head_r"] * s
        head_h_half = head_r * 1.16
        head_z = h - head_h_half
        neck_h = bp["neck_h"] * s
        neck_z = head_z - head_h_half * 0.72
        shoulder_z = neck_z - neck_h * 0.35
        chest_z = shoulder_z - 0.135 * s
        spine_z = h * 0.595
        pelvis_z = h * 0.520
        hip_z = h * 0.478
        knee_z = h * 0.258
        ankle_z = 0.088 * s

        shoulder_x = bp["shoulder_w"] * s
        hip_x = (bp["hip_w"] * 0.62) * s
        foot_x = st["foot_x"] * s
        if self.build_name in ("bulky", "colossus"):
            foot_x *= 1.18

        # Joint coordinates (Blender: +X = Left, -X = Right, -Y = Forward)
        shoulder_l = Vector((shoulder_x, 0.0, shoulder_z))
        shoulder_r = Vector((-shoulder_x, 0.0, shoulder_z))

        elbow_l = shoulder_l + Vector((st["elbow_out_l"] * s, st["elbow_fwd_l"] * s, -st["elbow_drop_l"] * s))
        elbow_r = shoulder_r + Vector((-st["elbow_out_r"] * s, st["elbow_fwd_r"] * s, -st["elbow_drop_r"] * s))

        hand_l = elbow_l + Vector((st["hand_out_l"] * s, st["hand_fwd_l"] * s, -st["hand_drop_l"] * s))
        hand_r = elbow_r + Vector((-st["hand_out_r"] * s, st["hand_fwd_r"] * s, -st["hand_drop_r"] * s))

        hip_l = Vector((hip_x, 0.0, hip_z))
        hip_r = Vector((-hip_x, 0.0, hip_z))

        knee_x = hip_x * 0.55 + foot_x * 0.45
        knee_l = Vector((knee_x, st["knee_fwd_l"] * s, knee_z))
        knee_r = Vector((-knee_x, st["knee_fwd_r"] * s, knee_z))

        ankle_l = Vector((foot_x, st["foot_y_l"] * s, ankle_z))
        ankle_r = Vector((-foot_x, st["foot_y_r"] * s, ankle_z))

        self.dims = {
            "s": s,
            "h": h,
            "bp": bp,
            "st": st,
            "pelvis_z": pelvis_z,
            "spine_z": spine_z,
            "chest_z": chest_z,
            "shoulder_z": shoulder_z,
            "shoulder_x": shoulder_x,
            "neck_z": neck_z,
            "head_z": head_z,
            "head_r": head_r,
            "hip_z": hip_z,
            "knee_z": knee_z,
            "ankle_z": ankle_z,
            "foot_x": foot_x,
            "shoulder_l": shoulder_l,
            "shoulder_r": shoulder_r,
            "elbow_l": elbow_l,
            "elbow_r": elbow_r,
            "hand_l": hand_l,
            "hand_r": hand_r,
            "hip_l": hip_l,
            "hip_r": hip_r,
            "knee_l": knee_l,
            "knee_r": knee_r,
            "ankle_l": ankle_l,
            "ankle_r": ankle_r,
            "chest_front_y": -bp["chest_d"] * s * 0.92,
            "chest_back_y": bp["chest_d"] * s * 0.86,
        }

    # -----------------------------------------------------------------------
    # Material helper
    # -----------------------------------------------------------------------

    def mat(self, key_or_mat) -> bpy.types.Material:
        if isinstance(key_or_mat, bpy.types.Material):
            return key_or_mat
        if isinstance(key_or_mat, str) and key_or_mat in self.mats:
            return self.mats[key_or_mat]
        if key_or_mat is None:
            return self.mats["primary"]
        self._part_counter += 1
        return make_material(f"{self.name}_Custom_{self._part_counter}", key_or_mat)

    def _register(
        self,
        obj: bpy.types.Object,
        bone: str,
        mat: bpy.types.Material,
        smooth: bool = True,
        bevel_width: float = 0.0,
        bevel_segs: int = 1,
    ) -> bpy.types.Object:
        if len(obj.data.materials) == 0:
            obj.data.materials.append(mat)
        else:
            obj.data.materials[0] = mat

        if bevel_width > 0.0:
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = float(bevel_width)
            mod.segments = int(bevel_segs)
            mod.limit_method = "ANGLE"
            mod.angle_limit = math.radians(32.0)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=mod.name)

        _set_smooth(obj.data, smooth)
        if bone == "Cape":
            self.has_cape = True
        elif bone == "WeaponR":
            self.has_weapon_r = True
        elif bone == "WeaponL":
            self.has_weapon_l = True

        self.parts.append((obj, bone))
        return obj

    def _new_obj_from_bm(self, bm: bmesh.types.BMesh, name: str) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(name)
        bm.normal_update()
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj

    # -----------------------------------------------------------------------
    # Low-Level Sculpted Primitives
    # -----------------------------------------------------------------------

    def add_loft(
        self,
        name: str,
        rings: Sequence[dict],
        mat,
        bone: str = "Chest",
        segs: int = 12,
        cap_ends: bool = True,
        smooth: bool = True,
    ) -> bpy.types.Object:
        """Loft sculpted elliptical cross-sections.

        Each ring dict supports:
          c: (x, y, z) center
          rx: X half-width
          ry: Y half-depth
          front_flat: 0..0.45 flattens -Y side (heroic chest plate / visor)
          back_flat: 0..0.45 flattens +Y side
          pinch_front: 0..0.4 narrows front corners
          rot: (rx, ry, rz) optional Euler rotation
        """
        bm = bmesh.new()
        ring_verts = []
        for r in rings:
            c = _ensure_vec(r["c"])
            rx = float(r.get("rx", 0.1))
            ry = float(r.get("ry", rx))
            front_flat = float(r.get("front_flat", 0.0))
            back_flat = float(r.get("back_flat", 0.0))
            pinch_front = float(r.get("pinch_front", 0.0))
            rot_m = Euler(r.get("rot", (0.0, 0.0, 0.0))).to_matrix()
            verts = []
            for i in range(segs):
                a = 2.0 * math.pi * i / segs
                px = math.cos(a) * rx
                py = math.sin(a) * ry
                if py < 0.0:
                    # Front (-Y) shaping
                    py *= (1.0 - front_flat * (abs(math.sin(a)) ** 1.4))
                    px *= (1.0 - pinch_front * abs(math.sin(a)))
                else:
                    py *= (1.0 - back_flat * (abs(math.sin(a)) ** 1.4))
                pt = c + (rot_m @ Vector((px, py, 0.0)))
                verts.append(bm.verts.new(pt))
            ring_verts.append(verts)

        for r_idx in range(len(ring_verts) - 1):
            a_ring = ring_verts[r_idx]
            b_ring = ring_verts[r_idx + 1]
            for i in range(segs):
                j = (i + 1) % segs
                bm.faces.new((a_ring[i], a_ring[j], b_ring[j], b_ring[i]))

        if cap_ends and len(ring_verts) >= 2:
            bm.faces.new(list(reversed(ring_verts[0])))
            bm.faces.new(ring_verts[-1])

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=smooth)

    def add_segment_limb(
        self,
        name: str,
        p0,
        p1,
        r0: float,
        r1: float,
        mat,
        bone: str,
        segs: int = 10,
        scale_y: float = 1.0,
        bulge: float = 1.12,
        bulge_t: float = 0.42,
        cap_ends: bool = True,
    ) -> bpy.types.Object:
        """Build a muscular/armored tapered limb segment between p0 and p1."""
        v0 = _ensure_vec(p0)
        v1 = _ensure_vec(p1)
        delta = v1 - v0
        length = delta.length
        if length < 1e-4:
            return self.add_sphere_part(name, max(r0, 0.02), v0, mat, bone)
        basis = _basis_from_dir(delta)
        bm = bmesh.new()
        steps = [
            (0.0, r0 * 0.92),
            (bulge_t * 0.65, r0 * bulge),
            (bulge_t + (1.0 - bulge_t) * 0.45, (r0 * 0.52 + r1 * 0.48) * (1.0 + (bulge - 1.0) * 0.55)),
            (1.0, r1 * 0.94),
        ]
        ring_verts = []
        for t, rad in steps:
            center = v0 + delta * t
            verts = []
            for i in range(segs):
                a = 2.0 * math.pi * i / segs
                local = Vector((math.cos(a) * rad, math.sin(a) * rad * scale_y, 0.0))
                verts.append(bm.verts.new(center + basis @ local))
            ring_verts.append(verts)

        for r_idx in range(len(ring_verts) - 1):
            a_ring = ring_verts[r_idx]
            b_ring = ring_verts[r_idx + 1]
            for i in range(segs):
                j = (i + 1) % segs
                bm.faces.new((a_ring[i], a_ring[j], b_ring[j], b_ring[i]))
        if cap_ends:
            bm.faces.new(list(reversed(ring_verts[0])))
            bm.faces.new(ring_verts[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=True)

    def add_sculpted_box(
        self,
        name: str,
        size: Sequence[float],
        loc,
        mat,
        bone: str = "Chest",
        rot: Sequence[float] = (0.0, 0.0, 0.0),
        bevel: float = 0.014,
        bevel_segs: int = 1,
        taper_top: float = 1.0,
        taper_bottom: float = 1.0,
        curve_y: float = 0.0,
        smooth: bool = True,
    ) -> bpy.types.Object:
        sx, sy, sz = float(size[0]), float(size[1]), float(size[2])
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            z_norm = v.co.z
            taper = taper_top if z_norm > 0 else taper_bottom
            v.co.x *= sx * taper
            v.co.y *= sy * (0.5 + 0.5 * taper)
            v.co.z *= sz
            if abs(curve_y) > 1e-5:
                v.co.y += curve_y * ((v.co.x / max(sx * 0.5, 1e-4)) ** 2)
        rot_m = Euler(rot).to_matrix().to_4x4()
        loc_m = Matrix.Translation(_ensure_vec(loc))
        bmesh.ops.transform(bm, matrix=loc_m @ rot_m, verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=smooth,
                              bevel_width=bevel, bevel_segs=bevel_segs)

    def add_sphere_part(
        self,
        name: str,
        radius: float,
        loc,
        mat,
        bone: str = "Chest",
        scale: Sequence[float] = (1.0, 1.0, 1.0),
        rot: Sequence[float] = (0.0, 0.0, 0.0),
        segs: int = 12,
        rings: int = 8,
        smooth: bool = True,
    ) -> bpy.types.Object:
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=float(radius))
        sc_m = Matrix.Diagonal((float(scale[0]), float(scale[1]), float(scale[2]), 1.0))
        rot_m = Euler(rot).to_matrix().to_4x4()
        loc_m = Matrix.Translation(_ensure_vec(loc))
        bmesh.ops.transform(bm, matrix=loc_m @ rot_m @ sc_m, verts=bm.verts)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=smooth)

    def add_cone_part(
        self,
        name: str,
        r1: float,
        r2: float,
        depth: float,
        loc,
        mat,
        bone: str = "Head",
        rot: Sequence[float] = (0.0, 0.0, 0.0),
        segs: int = 10,
        scale: Sequence[float] = (1.0, 1.0, 1.0),
        smooth: bool = True,
    ) -> bpy.types.Object:
        bm = bmesh.new()
        bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=segs,
            radius1=float(r1), radius2=float(r2), depth=float(depth),
        )
        sc_m = Matrix.Diagonal((float(scale[0]), float(scale[1]), float(scale[2]), 1.0))
        rot_m = Euler(rot).to_matrix().to_4x4()
        loc_m = Matrix.Translation(_ensure_vec(loc))
        bmesh.ops.transform(bm, matrix=loc_m @ rot_m @ sc_m, verts=bm.verts)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=smooth)

    def add_torus_part(
        self,
        name: str,
        major_r: float,
        minor_r: float,
        loc,
        mat,
        bone: str = "Chest",
        rot: Sequence[float] = (0.0, 0.0, 0.0),
        major_segs: int = 18,
        minor_segs: int = 6,
    ) -> bpy.types.Object:
        bm = bmesh.new()
        ring_verts = []
        for i in range(major_segs):
            a = 2.0 * math.pi * i / major_segs
            ca, sa = math.cos(a), math.sin(a)
            ring = []
            for j in range(minor_segs):
                b = 2.0 * math.pi * j / minor_segs
                rr = major_r + minor_r * math.cos(b)
                x = rr * ca
                y = rr * sa
                z = minor_r * math.sin(b)
                ring.append(bm.verts.new((x, y, z)))
            ring_verts.append(ring)
        for i in range(major_segs):
            ni = (i + 1) % major_segs
            for j in range(minor_segs):
                nj = (j + 1) % minor_segs
                bm.faces.new((ring_verts[i][j], ring_verts[ni][j], ring_verts[ni][nj], ring_verts[i][nj]))
        rot_m = Euler(rot).to_matrix().to_4x4()
        loc_m = Matrix.Translation(_ensure_vec(loc))
        bmesh.ops.transform(bm, matrix=loc_m @ rot_m, verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=True)

    def add_poly_plate(
        self,
        name: str,
        pts_2d: Sequence[tuple[float, float]],
        thickness: float,
        loc,
        mat,
        bone: str = "Chest",
        rot: Sequence[float] = (0.0, 0.0, 0.0),
        bevel: float = 0.005,
        smooth: bool = False,
    ) -> bpy.types.Object:
        """Extrude a 2D polygon in the XZ plane along Y thickness."""
        bm = bmesh.new()
        half = float(thickness) * 0.5
        front = [bm.verts.new((float(x), -half, float(z))) for x, z in pts_2d]
        back = [bm.verts.new((float(x), half, float(z))) for x, z in pts_2d]
        bm.faces.new(front)
        bm.faces.new(list(reversed(back)))
        n = len(pts_2d)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((front[i], back[i], back[j], front[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        rot_m = Euler(rot).to_matrix().to_4x4()
        loc_m = Matrix.Translation(_ensure_vec(loc))
        bmesh.ops.transform(bm, matrix=loc_m @ rot_m, verts=bm.verts)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=smooth,
                              bevel_width=bevel, bevel_segs=1)

    def add_ribbon(
        self,
        name: str,
        spine_pts: Sequence[Sequence[float]],
        widths: Sequence[float],
        thickness: float,
        mat,
        bone: str = "Cape",
        arch: float = 0.04,
        tattered_bottom: bool = False,
        cols: int = 4,
    ) -> bpy.types.Object:
        """Build a solid two-sided sweeping cloth/cape/scarf ribbon."""
        bm = bmesh.new()
        n_rows = len(spine_pts)
        front_grid = []
        back_grid = []
        half_t = float(thickness) * 0.5
        for r_idx, sp in enumerate(spine_pts):
            p = _ensure_vec(sp)
            w = float(widths[r_idx])
            f_row = []
            b_row = []
            for c_idx in range(cols + 1):
                u = (c_idx / cols) * 2.0 - 1.0  # -1..1
                z_off = 0.0
                if tattered_bottom and r_idx == n_rows - 1:
                    z_off = (0.06 if c_idx % 2 == 1 else -0.04) * (1.0 - abs(u) * 0.2)
                y_curve = arch * (1.0 - u * u) - (0.03 * math.sin(u * math.pi) if r_idx > 1 else 0.0)
                pt = Vector((p.x + u * w * 0.5, p.y + y_curve, p.z + z_off))
                f_row.append(bm.verts.new(pt + Vector((0.0, -half_t, 0.0))))
                b_row.append(bm.verts.new(pt + Vector((0.0, half_t, 0.0))))
            front_grid.append(f_row)
            back_grid.append(b_row)

        for r in range(n_rows - 1):
            for c in range(cols):
                bm.faces.new((front_grid[r][c], front_grid[r][c + 1], front_grid[r + 1][c + 1], front_grid[r + 1][c]))
                bm.faces.new((back_grid[r][c + 1], back_grid[r][c], back_grid[r + 1][c], back_grid[r + 1][c + 1]))
        # Stitch edges
        for c in range(cols):
            bm.faces.new((front_grid[0][c], back_grid[0][c], back_grid[0][c + 1], front_grid[0][c + 1]))
            bm.faces.new((front_grid[-1][c + 1], back_grid[-1][c + 1], back_grid[-1][c], front_grid[-1][c]))
        for r in range(n_rows - 1):
            bm.faces.new((back_grid[r][0], front_grid[r][0], front_grid[r + 1][0], back_grid[r + 1][0]))
            bm.faces.new((front_grid[r][-1], back_grid[r][-1], back_grid[r + 1][-1], front_grid[r + 1][-1]))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = self._new_obj_from_bm(bm, f"{self.name}_{name}")
        return self._register(obj, bone, self.mat(mat), smooth=True)

    # -----------------------------------------------------------------------
    # Core Stylized Anatomy Builder
    # -----------------------------------------------------------------------

    def build_base_body(
        self,
        armor_style: str = "plated",   # plated | sleek | robe | muscular | stone | coat
        chest_plate: bool = True,
        abs_plates: bool = True,
        belt: bool = True,
        shoulder_style: str = "pauldron",
        boot_style: str = "armored",
        gauntlet_style: str = "armored",
        head_style: str = "helmet",    # helmet | cowl | bare | mask | stone
        bare_arms: bool = False,
        skirt_tassets: bool = False,
        belt_color=None,
        boot_color=None,
        gauntlet_color=None,
        head_color=None,
    ) -> "HeroRig":
        """Build complete stylized comic-hero torso, head, arms, gauntlets, legs, and boots."""
        d = self.dims
        s = d["s"]
        bp = d["bp"]
        body_mat = "skin" if armor_style in ("muscular", "stone") else "primary"
        suit_mat = "dark" if armor_style in ("plated", "armored", "coat") else body_mat

        # --- Pelvis / Hips + Armored Briefs ---
        pelvis_rings = [
            {"c": (0.0, 0.0, d["hip_z"] - 0.04 * s), "rx": bp["hip_w"] * s * 0.90, "ry": bp["hip_d"] * s * 0.90, "front_flat": 0.14},
            {"c": (0.0, 0.0, d["pelvis_z"] - 0.01 * s), "rx": bp["hip_w"] * s * 1.06, "ry": bp["hip_d"] * s * 1.04, "front_flat": 0.18},
            {"c": (0.0, 0.0, d["spine_z"] - 0.01 * s), "rx": bp["waist_w"] * s * 1.0, "ry": bp["waist_d"] * s * 0.98, "front_flat": 0.18},
        ]
        self.add_loft("Pelvis", pelvis_rings, "primary" if armor_style == "plated" else (suit_mat if armor_style != "stone" else "dark"), bone="Pelvis", segs=12)
        if armor_style in ("plated", "sleek", "coat"):
            self.add_sculpted_box(
                "PelvisFront", (bp["hip_w"] * s * 0.68, bp["hip_d"] * s * 0.72, 0.16 * s),
                (0.0, -bp["hip_d"] * s * 0.65, d["hip_z"] + 0.02 * s),
                "secondary" if armor_style == "plated" else "dark", bone="Pelvis",
                rot=(0.14, 0.0, 0.0), bevel=0.016 * s, taper_top=1.18, taper_bottom=0.52,
            )

        # --- Spine / Midriff (tight V-taper) ---
        spine_rings = [
            {"c": (0.0, 0.0, d["spine_z"] - 0.02 * s), "rx": bp["waist_w"] * s * 0.98, "ry": bp["waist_d"] * s * 0.96, "front_flat": 0.22},
            {"c": (0.0, -0.012 * s, d["chest_z"] - 0.06 * s), "rx": (bp["waist_w"] * 0.35 + bp["chest_w"] * 0.65) * s, "ry": (bp["waist_d"] * 0.35 + bp["chest_d"] * 0.65) * s, "front_flat": 0.28},
        ]
        self.add_loft("Spine", spine_rings, "dark" if armor_style == "plated" else body_mat, bone="Spine", segs=12)

        # --- Heroic V-Tapered Upper Torso / Chest ---
        chest_rings = [
            {"c": (0.0, -0.012 * s, d["chest_z"] - 0.10 * s), "rx": bp["chest_w"] * s * 0.86, "ry": bp["chest_d"] * s * 0.92, "front_flat": 0.28},
            {"c": (0.0, -0.020 * s, d["chest_z"] + 0.02 * s), "rx": bp["chest_w"] * s * 1.18, "ry": bp["chest_d"] * s * 1.14, "front_flat": 0.34, "back_flat": 0.16},
            {"c": (0.0, 0.0, d["shoulder_z"] + 0.01 * s), "rx": bp["shoulder_w"] * s * 0.98, "ry": bp["chest_d"] * s * 0.84, "front_flat": 0.20},
            {"c": (0.0, 0.01 * s, d["neck_z"] + 0.01 * s), "rx": bp["neck_r"] * s * 1.48, "ry": bp["neck_r"] * s * 1.32},
        ]
        self.add_loft("Chest", chest_rings, body_mat, bone="Chest", segs=14)

        if chest_plate and armor_style in ("plated", "robe", "coat", "sleek"):
            plate_mat = "primary" if armor_style == "plated" else "secondary" if armor_style == "robe" else "primary"
            pw = bp["chest_w"] * s * 1.52
            ph = 0.25 * s * bp["torso_scale"]
            pd = 0.075 * s
            py = -bp["chest_d"] * s * 0.90
            # Left/Right sculpted angled pectoral armor facets
            for sgn in (1.0, -1.0):
                self.add_sculpted_box(
                    f"PecPlate_{'L' if sgn > 0 else 'R'}",
                    (pw * 0.48, pd, ph * 0.82),
                    (sgn * pw * 0.22, py - 0.008 * s, d["chest_z"] + 0.03 * s),
                    plate_mat, bone="Chest",
                    rot=(0.14, -sgn * 0.14, -sgn * 0.22),
                    bevel=0.016 * s, bevel_segs=1, taper_top=1.08, taper_bottom=0.76,
                )
            # Central sternum collar yoke in secondary trim
            self.add_sculpted_box(
                "UpperTrim", (pw * 0.78, pd * 0.85, 0.055 * s),
                (0.0, py + 0.015 * s, d["shoulder_z"] - 0.012 * s),
                "secondary", bone="Chest", rot=(0.24, 0.0, 0.0),
                bevel=0.01 * s, taper_top=0.92, taper_bottom=1.10, curve_y=0.045 * s,
            )

        if abs_plates:
            aw = bp["waist_w"] * s * 1.12
            for i in range(3):
                zz = d["pelvis_z"] + (0.115 + i * 0.086) * s
                ww = aw * (0.78 + i * 0.16)
                yy = -bp["waist_d"] * s * (0.95 + i * 0.08)
                ab_mat = "primary" if armor_style == "plated" else body_mat
                self.add_sculpted_box(
                    f"AbPlate_{i}", (ww, 0.048 * s, 0.068 * s),
                    (0.0, yy, zz), ab_mat,
                    bone="Spine", bevel=0.008 * s, taper_top=1.08, taper_bottom=0.88, curve_y=0.025 * s,
                )
                # Subtle side oblique trim on plated armor
                if armor_style == "plated":
                    for sgn in (-1.0, 1.0):
                        self.add_sculpted_box(
                            f"Rib_{i}_{'L' if sgn > 0 else 'R'}", (0.044 * s, 0.068 * s, 0.056 * s),
                            (sgn * (ww * 0.56 + 0.018 * s), yy + 0.044 * s, zz),
                            "secondary", bone="Spine", rot=(0.0, sgn * 0.22, -sgn * 0.35), bevel=0.005 * s,
                        )

        if belt:
            bmat = belt_color if belt_color is not None else "secondary"
            self.add_loft(
                "Belt",
                [
                    {"c": (0.0, 0.0, d["pelvis_z"] + 0.010 * s), "rx": bp["waist_w"] * s * 1.15, "ry": bp["waist_d"] * s * 1.12, "front_flat": 0.18},
                    {"c": (0.0, 0.0, d["pelvis_z"] + 0.072 * s), "rx": bp["waist_w"] * s * 1.12, "ry": bp["waist_d"] * s * 1.10, "front_flat": 0.18},
                ],
                bmat, bone="Pelvis", segs=12,
            )
            self.add_sculpted_box(
                "BeltBuckle", (0.088 * s, 0.044 * s, 0.076 * s),
                (0.0, -bp["waist_d"] * s * 1.08, d["pelvis_z"] + 0.042 * s),
                "accent" if armor_style == "plated" else "metal", bone="Pelvis",
                bevel=0.01 * s, taper_bottom=0.78,
            )

        if skirt_tassets:
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_sculpted_box(
                    f"Tasset_{side}", (0.125 * s, 0.042 * s, 0.155 * s),
                    (sgn * bp["hip_w"] * s * 0.94, -bp["hip_d"] * s * 0.35, d["pelvis_z"] - 0.04 * s),
                    "secondary" if armor_style == "plated" else "primary", bone="Pelvis",
                    rot=(0.06, -sgn * 0.24, sgn * 0.35), bevel=0.01 * s, taper_bottom=0.72,
                )

        # --- Neck & Sculpted Head ---
        self.add_segment_limb(
            "Neck", (0.0, 0.0, d["shoulder_z"] + 0.01 * s), (0.0, -0.01 * s, d["head_z"] - d["head_r"] * 0.50),
            bp["neck_r"] * s * 1.12, bp["neck_r"] * s * 0.96,
            "skin" if head_style in ("bare", "stone") else "dark", bone="Head", segs=10,
        )
        hmat = head_color if head_color is not None else (
            "skin" if head_style in ("bare", "stone") else "primary"
        )
        hr = d["head_r"]
        head_rings = [
            {"c": (0.0, -0.018 * s, d["head_z"] - hr * 0.98), "rx": hr * 0.52, "ry": hr * 0.66, "front_flat": 0.16, "pinch_front": 0.24},
            {"c": (0.0, -0.016 * s, d["head_z"] - hr * 0.36), "rx": hr * 0.88, "ry": hr * 0.98, "front_flat": 0.24, "pinch_front": 0.12},
            {"c": (0.0, -0.006 * s, d["head_z"] + hr * 0.28), "rx": hr * 0.98, "ry": hr * 1.06, "front_flat": 0.20},
            {"c": (0.0, 0.005 * s, d["head_z"] + hr * 0.84), "rx": hr * 0.84, "ry": hr * 0.90},
            {"c": (0.0, 0.006 * s, d["head_z"] + hr * 1.15), "rx": hr * 0.44, "ry": hr * 0.48},
        ]
        self.add_loft("Head", head_rings, hmat, bone="Head", segs=14)

        if head_style == "helmet":
            # Full contoured angular faceplate mask (no floating jaw gap!)
            fp_rings = [
                {"c": (0.0, -hr * 0.40, d["head_z"] - hr * 0.88), "rx": hr * 0.48, "ry": hr * 0.52, "front_flat": 0.20, "pinch_front": 0.24},
                {"c": (0.0, -hr * 0.44, d["head_z"] - hr * 0.26), "rx": hr * 0.72, "ry": hr * 0.62, "front_flat": 0.26, "pinch_front": 0.14},
                {"c": (0.0, -hr * 0.42, d["head_z"] + hr * 0.30), "rx": hr * 0.76, "ry": hr * 0.62, "front_flat": 0.28, "pinch_front": 0.10},
            ]
            self.add_loft("Faceplate", fp_rings, "secondary", bone="Head", segs=12)
            # Aggressive central helmet crest & brow visor hood
            self.add_sculpted_box(
                "HelmBrow", (hr * 1.56, hr * 0.78, hr * 0.24),
                (0.0, -hr * 0.62, d["head_z"] + hr * 0.36),
                "primary", bone="Head", rot=(-0.18, 0.0, 0.0), bevel=0.008 * s, curve_y=0.075 * s,
            )
            self.add_sculpted_box(
                "HelmSpine", (hr * 0.24, hr * 1.55, hr * 0.22),
                (0.0, 0.02 * s, d["head_z"] + hr * 0.98),
                "secondary", bone="Head", rot=(-0.08, 0.0, 0.0), bevel=0.008 * s,
            )
            # Sleek cheek-jaw armor vent trim
            for sgn in (-1.0, 1.0):
                self.add_sculpted_box(
                    f"JawGuard_{'L' if sgn > 0 else 'R'}", (hr * 0.34, hr * 0.54, hr * 0.44),
                    (sgn * hr * 0.56, -hr * 0.46, d["head_z"] - hr * 0.44),
                    "primary", bone="Head", rot=(0.15, sgn * 0.22, -sgn * 0.35), bevel=0.006 * s,
                )
        elif head_style == "stone":
            # Heavy brow ridge for hulking stone colossi
            self.add_sculpted_box(
                "StoneBrow", (hr * 1.52, hr * 0.65, hr * 0.34),
                (0.0, -hr * 0.74, d["head_z"] + hr * 0.28),
                hmat, bone="Head", rot=(-0.14, 0.0, 0.0), bevel=0.018 * s, curve_y=0.05 * s,
            )
            self.add_sculpted_box(
                "StoneJaw", (hr * 1.24, hr * 0.58, hr * 0.54),
                (0.0, -hr * 0.64, d["head_z"] - hr * 0.55),
                hmat, bone="Head", bevel=0.02 * s, taper_bottom=0.88,
            )

        # --- Shoulders ---
        if shoulder_style:
            self.add_shoulder_armor(style=shoulder_style)

        # --- Articulated Arms + Gauntlets + Clenched Fists ---
        arm_mat = "skin" if bare_arms else suit_mat
        gaunt_mat = gauntlet_color if gauntlet_color is not None else ("secondary" if armor_style == "plated" else "dark")
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            sh = d[f"shoulder_{side.lower()}"]
            el = d[f"elbow_{side.lower()}"]
            ha = d[f"hand_{side.lower()}"]
            # Deltoid cap
            self.add_sphere_part(
                f"Deltoid_{side}", bp["arm_r"] * s * 1.12, sh,
                arm_mat if bare_arms else "primary", bone=f"Arm{side}", segs=10, rings=7,
            )
            # Bicep / upper arm
            self.add_segment_limb(
                f"UpperArm_{side}", sh, el,
                bp["arm_r"] * s * 1.05, bp["arm_r"] * s * 0.86,
                arm_mat, bone=f"Arm{side}", segs=10, bulge=1.18,
            )
            # Elbow guard
            self.add_sphere_part(
                f"Elbow_{side}", bp["forearm_r"] * s * 0.92, el,
                "dark" if bare_arms else "secondary", bone=f"Forearm{side}", segs=8, rings=6,
            )
            # Forearm / gauntlet
            fore_dir = (ha - el).normalized()
            mid_fore = el + (ha - el) * 0.34
            self.add_segment_limb(
                f"Forearm_{side}", el, mid_fore if gauntlet_style != "none" else ha,
                bp["forearm_r"] * s * 1.02, bp["forearm_r"] * s * 0.94,
                arm_mat, bone=f"Forearm{side}", segs=10, bulge=1.1,
            )
            if gauntlet_style != "none":
                self.add_segment_limb(
                    f"Gauntlet_{side}", mid_fore, ha - fore_dir * (0.04 * s),
                    bp["forearm_r"] * s * 1.12, bp["forearm_r"] * s * 1.04,
                    gaunt_mat, bone=f"Forearm{side}", segs=10, bulge=1.08,
                )
            # Sculpted clenched fist
            fist_r = bp["fist_r"] * s
            self.add_sculpted_box(
                f"Fist_{side}", (fist_r * 1.48, fist_r * 1.85, fist_r * 1.62),
                ha, gaunt_mat if armor_style == "plated" else arm_mat,
                bone=f"Forearm{side}", rot=(0.15, sgn * 0.12, 0.0),
                bevel=fist_r * 0.32, bevel_segs=1,
            )

        # --- Articulated Legs + Knee Guards + Armored Boots ---
        bmat = boot_color if boot_color is not None else ("secondary" if armor_style == "plated" else "dark")
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            hi = d[f"hip_{side.lower()}"]
            kn = d[f"knee_{side.lower()}"]
            an = d[f"ankle_{side.lower()}"]
            # Thigh
            self.add_segment_limb(
                f"Thigh_{side}", hi, kn,
                bp["thigh_r"] * s * 1.12, bp["thigh_r"] * s * 0.84,
                body_mat if armor_style in ("sleek", "stone") else suit_mat,
                bone=f"Leg{side}", segs=10, scale_y=1.08, bulge=1.16,
            )
            # Knee guard
            if boot_style != "none":
                self.add_sculpted_box(
                    f"Knee_{side}", (bp["shin_r"] * s * 1.55, 0.068 * s, 0.095 * s),
                    kn + Vector((0.0, -bp["shin_r"] * s * 0.92, 0.01 * s)),
                    bmat if armor_style == "plated" else "secondary",
                    bone=f"Shin{side}", bevel=0.014 * s, taper_top=0.88, taper_bottom=0.78,
                )
            # Shin / calf (full knee->ankle when boot_style == 'none')
            mid_shin = kn + (an - kn) * 0.28
            self.add_segment_limb(
                f"UpperShin_{side}", kn, an if boot_style == "none" else mid_shin,
                bp["shin_r"] * s * 1.08, bp["shin_r"] * s * (0.94 if boot_style == "none" else 1.08),
                body_mat if boot_style == "none" else suit_mat, bone=f"Shin{side}", segs=10,
                bulge=1.14 if boot_style == "none" else 1.05, bulge_t=0.35,
            )
            if boot_style != "none":
                self.add_segment_limb(
                    f"BootCalf_{side}", mid_shin, an,
                    bp["shin_r"] * s * 1.18, bp["shin_r"] * s * 0.96,
                    bmat, bone=f"Shin{side}", segs=10, bulge=1.12, bulge_t=0.35,
                )
            # Armored foot planted flat at Z=0.0!
            foot_h = 0.092 * s
            foot_w = bp["shin_r"] * s * 1.85
            foot_l = 0.255 * s
            foot_loc = Vector((an.x, an.y - 0.055 * s, foot_h * 0.5))
            self.add_sculpted_box(
                f"BootFoot_{side}", (foot_w, foot_l, foot_h),
                foot_loc, bmat, bone=f"Shin{side}",
                rot=(0.0, 0.0, -sgn * 0.14), bevel=0.016 * s, bevel_segs=1,
                taper_top=0.82, taper_bottom=1.04,
            )
            # Boot toe cap
            toe_loc = Vector((an.x + sgn * 0.016 * s, an.y - foot_l * 0.55, foot_h * 0.42))
            self.add_sphere_part(
                f"BootToe_{side}", foot_w * 0.46, toe_loc,
                "primary" if armor_style == "plated" else bmat, bone=f"Shin{side}",
                scale=(1.0, 1.18, 0.72), segs=10, rings=6,
            )

        return self

    # -----------------------------------------------------------------------
    # Composable Accessories
    # -----------------------------------------------------------------------

    def add_shoulder_armor(
        self,
        style: str = "pauldron",  # pauldron | winged | rocky | spiked | layered | vented
        color=None,
        trim_color=None,
        glow_color=None,
        scale: float = 1.0,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"] * float(scale)
        bp = d["bp"]
        c_main = color if color is not None else "primary"
        c_trim = trim_color if trim_color is not None else "secondary"
        c_glow = glow_color if glow_color is not None else "accent"

        for side, sgn in (("L", 1.0), ("R", -1.0)):
            sh = d[f"shoulder_{side.lower()}"]
            if style == "pauldron":
                self.add_sphere_part(
                    f"Pauldron_{side}", bp["arm_r"] * 1.65 * s,
                    sh + Vector((sgn * 0.03 * s, 0.0, 0.038 * s)),
                    c_main, bone=f"Arm{side}", scale=(1.15, 1.12, 0.88),
                    rot=(0.0, sgn * 0.35, 0.0), segs=12, rings=7,
                )
                self.add_torus_part(
                    f"PauldronRim_{side}", bp["arm_r"] * 1.5 * s, 0.014 * s,
                    sh + Vector((sgn * 0.036 * s, 0.0, 0.012 * s)),
                    c_trim, bone=f"Arm{side}", rot=(0.0, sgn * 0.55, 0.0),
                    major_segs=14, minor_segs=5,
                )
            elif style == "layered":
                for idx in range(2):
                    self.add_sphere_part(
                        f"PauldronL{idx}_{side}", bp["arm_r"] * (1.72 - idx * 0.28) * s,
                        sh + Vector((sgn * (0.04 + idx * 0.045) * s, 0.0, (0.055 - idx * 0.058) * s)),
                        c_main if idx == 0 else c_trim, bone=f"Arm{side}",
                        scale=(1.18, 1.15, 0.72), rot=(0.0, sgn * 0.48, 0.0),
                        segs=12, rings=6,
                    )
            elif style == "winged":
                self.add_sphere_part(
                    f"Pauldron_{side}", bp["arm_r"] * 1.55 * s,
                    sh + Vector((sgn * 0.025 * s, 0.0, 0.035 * s)),
                    c_main, bone=f"Arm{side}", scale=(1.12, 1.08, 0.82), segs=10, rings=6,
                )
                wing_pts = [(0.0, 0.0), (sgn * 0.16 * s, 0.04 * s), (sgn * 0.22 * s, 0.16 * s),
                            (sgn * 0.10 * s, 0.13 * s), (0.0, 0.09 * s)]
                self.add_poly_plate(
                    f"PauldronWing_{side}", wing_pts, 0.024 * s,
                    sh + Vector((sgn * 0.07 * s, 0.02 * s, 0.045 * s)),
                    c_trim, bone=f"Arm{side}", rot=(0.0, 0.0, sgn * 0.28),
                )
            elif style == "vented":
                self.add_sculpted_box(
                    f"PauldronVent_{side}", (0.165 * s, 0.175 * s, 0.11 * s),
                    sh + Vector((sgn * 0.04 * s, 0.0, 0.048 * s)),
                    c_main, bone=f"Arm{side}", rot=(0.0, sgn * 0.36, 0.0),
                    bevel=0.022 * s, taper_top=0.82,
                )
                self.add_sculpted_box(
                    f"PauldronGlow_{side}", (0.055 * s, 0.048 * s, 0.032 * s),
                    sh + Vector((sgn * 0.06 * s, 0.075 * s, 0.088 * s)),
                    c_glow, bone=f"Arm{side}", rot=(-0.25, sgn * 0.3, 0.0), bevel=0.005 * s,
                )
            elif style == "rocky":
                for idx, (ox, oy, oz, scx, scz) in enumerate([
                    (0.03, 0.0, 0.05, 1.35, 0.95),
                    (0.08, 0.04, 0.11, 0.85, 1.15),
                    (0.02, -0.05, 0.09, 0.80, 0.95),
                ]):
                    self.add_sphere_part(
                        f"RockRidge_{side}_{idx}", bp["arm_r"] * 0.95 * s,
                        sh + Vector((sgn * ox * s, oy * s, oz * s)),
                        c_main if idx != 1 else c_trim, bone=f"Arm{side}",
                        scale=(scx, 0.95, scz), rot=(0.2 * idx, sgn * 0.3, 0.4),
                        segs=7, rings=5, smooth=False,
                    )
            elif style == "spiked":
                self.add_sphere_part(
                    f"Pauldron_{side}", bp["arm_r"] * 1.55 * s,
                    sh + Vector((sgn * 0.03 * s, 0.0, 0.04 * s)),
                    c_main, bone=f"Arm{side}", scale=(1.15, 1.1, 0.85), segs=10, rings=6,
                )
                for idx in range(2):
                    self.add_cone_part(
                        f"Spike_{side}_{idx}", 0.032 * s, 0.005 * s, 0.16 * s,
                        sh + Vector((sgn * (0.09 + idx * 0.045) * s, -0.01 * s, (0.11 - idx * 0.02) * s)),
                        c_trim, bone=f"Arm{side}", rot=(0.0, sgn * (0.55 + idx * 0.38), 0.0), segs=6,
                    )
        return self

    def add_cape(
        self,
        length: float = 1.15,
        width_top: float = 0.44,
        width_bot: float = 0.86,
        color=None,
        accent_trim=None,
        tattered: bool = False,
        clasp: bool = True,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        y0 = d["chest_back_y"] + 0.02 * s
        z0 = d["shoulder_z"] + 0.02 * s
        l = float(length) * s
        spine_pts = [
            (0.0, y0, z0),
            (0.0, y0 + 0.09 * s, z0 - l * 0.25),
            (0.0, y0 + 0.17 * s, z0 - l * 0.56),
            (0.0, y0 + 0.26 * s, z0 - l * 0.82),
            (0.0, y0 + 0.34 * s, max(0.05, z0 - l)),
        ]
        widths = [
            width_top * s,
            (width_top * 0.72 + width_bot * 0.28) * s,
            (width_top * 0.42 + width_bot * 0.58) * s,
            (width_top * 0.16 + width_bot * 0.84) * s,
            width_bot * s,
        ]
        c_cape = color if color is not None else "cloth"
        self.add_ribbon("Cape", spine_pts, widths, 0.024 * s, c_cape, bone="Cape", arch=0.045 * s, tattered_bottom=tattered)
        if clasp:
            for sgn in (1.0, -1.0):
                self.add_sphere_part(
                    f"CapeClasp_{'L' if sgn > 0 else 'R'}", 0.036 * s,
                    (sgn * width_top * 0.44 * s, d["chest_front_y"] * 0.72, d["shoulder_z"] + 0.005 * s),
                    accent_trim if accent_trim is not None else "secondary", bone="Chest", segs=8, rings=6,
                )
        if accent_trim is not None:
            trim_pts = [
                (0.0, y0 + 0.02 * s, z0 - l * 0.90),
                (0.0, y0 + 0.33 * s, max(0.05, z0 - l)),
            ]
            # Subtle bottom border bar across cape
            self.add_ribbon(
                "CapeTrim",
                [spine_pts[-2], spine_pts[-1]],
                [widths[-2] * 1.01, widths[-1] * 1.01],
                0.029 * s, accent_trim, bone="Cape", arch=0.046 * s, tattered_bottom=tattered,
            )
        return self

    def add_scarf(self, length: float = 0.72, width: float = 0.14, color=None, tails: int = 2) -> "HeroRig":
        d = self.dims
        s = d["s"]
        c = color if color is not None else "accent"
        self.add_torus_part(
            "ScarfNeck", d["bp"]["neck_r"] * s * 1.55, 0.038 * s,
            (0.0, 0.0, d["neck_z"] - 0.015 * s), c, bone="Chest",
            rot=(0.15, 0.0, 0.0), major_segs=16, minor_segs=6,
        )
        for i in range(tails):
            sgn = -1.0 if i == 0 else 1.0
            off_x = sgn * (0.06 * s if tails > 1 else 0.0)
            l = length * s * (1.0 if i == 0 else 0.82)
            pts = [
                (off_x, d["chest_back_y"] + 0.02 * s, d["neck_z"] - 0.02 * s),
                (off_x + sgn * 0.12 * s, d["chest_back_y"] + 0.18 * s, d["neck_z"] - l * 0.38),
                (off_x + sgn * 0.24 * s, d["chest_back_y"] + 0.36 * s, d["neck_z"] - l * 0.78),
                (off_x + sgn * 0.30 * s, d["chest_back_y"] + 0.44 * s, d["neck_z"] - l),
            ]
            self.add_ribbon(f"ScarfTail_{i}", pts, [width * s, width * 0.85 * s, width * 1.05 * s, width * 0.65 * s],
                            0.016 * s, c, bone="Cape", arch=0.02 * s, cols=2)
        return self

    def add_hood(self, color=None, rim_color=None) -> "HeroRig":
        d = self.dims
        s = d["s"]
        hr = d["head_r"]
        c = color if color is not None else "cloth"
        # Draped cowl shell framing the head slightly behind the visor
        self.add_sphere_part(
            "Hood", hr * 1.24, (0.0, hr * 0.20, d["head_z"] + hr * 0.08),
            c, bone="Head", scale=(1.08, 1.18, 1.16), segs=12, rings=8,
        )
        self.add_cone_part(
            "HoodTip", hr * 0.76, 0.02 * s, hr * 1.15,
            (0.0, hr * 1.05, d["head_z"] + hr * 0.34),
            c, bone="Head", rot=(1.22, 0.0, 0.0), segs=8,
        )
        if rim_color is not None:
            self.add_torus_part(
                "HoodRim", hr * 1.08, 0.016 * s,
                (0.0, -hr * 0.45, d["head_z"] + hr * 0.06),
                rim_color, bone="Head", rot=(math.pi * 0.46, 0.0, 0.0),
                major_segs=16, minor_segs=5,
            )
        return self

    def add_high_collar(self, color=None, trim_color=None, height: float = 0.22, flair: float = 0.14) -> "HeroRig":
        d = self.dims
        s = d["s"]
        c = color if color is not None else "cloth"
        tc = trim_color if trim_color is not None else "secondary"
        z0 = d["shoulder_z"] + 0.01 * s
        h = height * s
        pts = [
            (-0.20 * s, z0),
            (-0.20 * s - flair * 0.55 * s, z0 + h * 0.72),
            (-0.14 * s - flair * 0.4 * s, z0 + h),
            (0.0, z0 + h * 1.12),
            (0.14 * s + flair * 0.4 * s, z0 + h),
            (0.20 * s + flair * 0.55 * s, z0 + h * 0.72),
            (0.20 * s, z0),
        ]
        self.add_poly_plate(
            "HighCollar", pts, 0.028 * s,
            (0.0, d["chest_back_y"] * 0.76, 0.0), c, bone="Chest",
            rot=(-0.18, 0.0, 0.0), bevel=0.008 * s, smooth=True,
        )
        self.add_torus_part(
            "CollarTrim", 0.145 * s, 0.016 * s,
            (0.0, 0.0, z0 + 0.015 * s), tc, bone="Chest",
            rot=(0.14, 0.0, 0.0), major_segs=16, minor_segs=5,
        )
        return self

    def add_robe_skirt(self, length: float = 0.74, color=None, trim_color=None, tattered: bool = False) -> "HeroRig":
        d = self.dims
        s = d["s"]
        bp = d["bp"]
        c = color if color is not None else "cloth"
        z0 = d["pelvis_z"] + 0.03 * s
        l = length * s
        # Back panel (full)
        self.add_ribbon(
            "RobeBack",
            [(0.0, bp["hip_d"] * s * 0.92, z0), (0.0, bp["hip_d"] * s * 1.25, z0 - l * 0.5), (0.0, bp["hip_d"] * s * 1.55, max(0.08, z0 - l))],
            [bp["hip_w"] * s * 1.9, bp["hip_w"] * s * 2.55, bp["hip_w"] * s * 3.1],
            0.022 * s, c, bone="Pelvis", arch=0.05 * s, tattered_bottom=tattered,
        )
        # Side/front split coat flaps
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            p_top = Vector((sgn * 0.11 * s, -bp["hip_d"] * s * 0.92, z0))
            p_mid = Vector((sgn * 0.18 * s, -bp["hip_d"] * s * 1.04, z0 - l * 0.52))
            p_bot = Vector((sgn * 0.25 * s, -bp["hip_d"] * s * 1.12, max(0.09, z0 - l * 0.94)))
            self.add_ribbon(
                f"RobeFlap_{side}", [p_top, p_mid, p_bot],
                [0.16 * s, 0.19 * s, 0.23 * s],
                0.018 * s, c, bone="Pelvis", arch=-0.025 * s, tattered_bottom=tattered, cols=2,
            )
            if trim_color is not None:
                hem_top = p_bot.lerp(p_mid, 0.18)
                self.add_ribbon(
                    f"RobeTrim_{side}", [hem_top, p_bot],
                    [0.228 * s, 0.238 * s], 0.023 * s, trim_color, bone="Pelvis", arch=-0.026 * s, cols=2,
                )
        return self

    def add_sash(self, color=None, trim_color=None, tattered: bool = True, length: float = 0.56) -> "HeroRig":
        d = self.dims
        s = d["s"]
        bp = d["bp"]
        c = color if color is not None else "cloth"
        z0 = d["pelvis_z"] + 0.03 * s
        # Thick waist wrap
        self.add_loft(
            "WarSash",
            [
                {"c": (0.0, 0.0, z0 - 0.10 * s), "rx": bp["hip_w"] * s * 1.14, "ry": bp["hip_d"] * s * 1.12, "front_flat": 0.12},
                {"c": (0.0, 0.0, z0 + 0.08 * s), "rx": bp["waist_w"] * s * 1.14, "ry": bp["waist_d"] * s * 1.12, "front_flat": 0.12},
            ],
            c, bone="Pelvis", segs=12,
        )
        # Front dangling sash cloth
        l = length * s
        self.add_ribbon(
            "SashFront",
            [(0.0, -bp["hip_d"] * s * 1.05, z0), (0.0, -bp["hip_d"] * s * 1.25, z0 - l * 0.5), (0.02 * s, -bp["hip_d"] * s * 1.32, max(0.08, z0 - l))],
            [0.22 * s, 0.26 * s, 0.30 * s], 0.022 * s, c, bone="Pelvis", arch=-0.03 * s, tattered_bottom=tattered, cols=3,
        )
        if trim_color is not None:
            self.add_torus_part(
                "SashTrim", bp["waist_w"] * s * 1.12, 0.018 * s,
                (0.0, 0.0, z0 + 0.04 * s), trim_color, bone="Pelvis", major_segs=14, minor_segs=5,
            )
        return self

    def add_crown_or_horns(
        self,
        style: str = "horns",  # crown | horns | winged_helm | crest | ear_fins | cat_ears | halo_crown | spiked_helm
        color=None,
        glow_color=None,
        scale: float = 1.0,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"] * float(scale)
        hr = d["head_r"]
        hz = d["head_z"]
        c = color if color is not None else "secondary"
        cg = glow_color if glow_color is not None else "accent"

        if style == "crown":
            pts = [
                (-hr * 0.92, 0.0), (-hr * 1.06, hr * 0.78), (-hr * 0.55, hr * 0.42),
                (-hr * 0.38, hr * 0.96), (0.0, hr * 1.25), (hr * 0.38, hr * 0.96),
                (hr * 0.55, hr * 0.42), (hr * 1.06, hr * 0.78), (hr * 0.92, 0.0),
            ]
            self.add_poly_plate(
                "CrownCrest", pts, 0.022 * s, (0.0, -hr * 0.78, hz + hr * 0.34),
                c, bone="Head", rot=(-0.18, 0.0, 0.0), bevel=0.005 * s,
            )
            self.add_sphere_part(
                "CrownGem", 0.028 * s, (0.0, -hr * 0.88, hz + hr * 0.72),
                cg, bone="Head", scale=(0.8, 0.5, 1.3), segs=8, rings=6,
            )
        elif style == "horns":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_cone_part(
                    f"Horn_{side}", 0.036 * s, 0.006 * s, 0.24 * s,
                    (sgn * hr * 0.82, -hr * 0.12, hz + hr * 0.98),
                    c, bone="Head", rot=(-0.38, sgn * 0.42, 0.0), segs=8,
                )
        elif style == "winged_helm":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                wpts = [
                    (0.0, 0.0), (sgn * 0.12 * s, 0.06 * s), (sgn * 0.20 * s, 0.20 * s),
                    (sgn * 0.09 * s, 0.16 * s), (0.0, 0.10 * s),
                ]
                self.add_poly_plate(
                    f"HelmWing_{side}", wpts, 0.018 * s,
                    (sgn * hr * 0.94, 0.02 * s, hz + hr * 0.25),
                    c, bone="Head", rot=(0.0, 0.0, -sgn * 0.55), bevel=0.004 * s,
                )
        elif style == "crest":
            cpts = [(0.0, -0.02 * s), (0.14 * s, 0.04 * s), (0.20 * s, 0.16 * s),
                    (0.04 * s, 0.22 * s), (-0.12 * s, 0.14 * s)]
            self.add_poly_plate(
                "HelmCrest", cpts, 0.026 * s,
                (0.0, 0.0, hz + hr * 0.82), c, bone="Head",
                rot=(0.0, 0.0, math.pi * 0.5), bevel=0.005 * s,
            )
        elif style == "ear_fins":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                fpts = [(0.0, -0.02 * s), (sgn * 0.045 * s, 0.02 * s), (sgn * 0.14 * s, 0.19 * s),
                        (sgn * 0.03 * s, 0.11 * s)]
                self.add_poly_plate(
                    f"EarFin_{side}", fpts, 0.018 * s,
                    (sgn * hr * 0.88, -hr * 0.02, hz + hr * 0.24),
                    c, bone="Head", rot=(-0.62, sgn * 0.20, -sgn * 0.92), bevel=0.004 * s,
                )
        elif style == "cat_ears":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_cone_part(
                    f"CatEar_{side}", 0.046 * s, 0.007 * s, 0.125 * s,
                    (sgn * hr * 0.62, -hr * 0.06, hz + hr * 1.02),
                    c, bone="Head", rot=(-0.24, sgn * 0.28, 0.0), segs=4, scale=(0.8, 0.6, 1.0),
                )
        elif style == "halo_crown":
            self.add_torus_part(
                "HaloCrown", hr * 1.15, 0.016 * s, (0.0, 0.0, hz + hr * 1.05),
                c, bone="Head", rot=(0.22, 0.0, 0.0), major_segs=18, minor_segs=5,
            )
            for i in range(5):
                a = math.pi * 0.15 + i * math.pi * 0.175
                self.add_cone_part(
                    f"CrownSpike_{i}", 0.022 * s, 0.004 * s, 0.12 * s,
                    (math.cos(a) * hr * 0.92, -math.sin(a) * hr * 0.92 * 0.2 - hr * 0.6, hz + hr * 1.18),
                    cg, bone="Head", rot=(-0.2, 0.0, 0.0), segs=6,
                )
        elif style == "spiked_helm":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_cone_part(
                    f"HelmHorn_{side}", 0.045 * s, 0.008 * s, 0.34 * s,
                    (sgn * hr * 0.85, -hr * 0.08, hz + hr * 1.12),
                    c, bone="Head", rot=(-0.28, sgn * 0.36, 0.0), segs=8,
                )
                self.add_torus_part(
                    f"HornBand_{side}", 0.036 * s, 0.01 * s,
                    (sgn * hr * 0.98, -hr * 0.16, hz + hr * 1.24),
                    cg, bone="Head", rot=(-0.28, sgn * 0.36, 0.0), major_segs=10, minor_segs=4,
                )
        return self

    def add_visor_or_eyes(
        self,
        style: str = "slit",  # slit | goggles | glow_eyes | mono_visor | t_visor | angry_eyes
        color=None,
        frame_color=None,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        hr = d["head_r"]
        hz = d["head_z"]
        c = color if color is not None else "accent"
        fc = frame_color if frame_color is not None else "metal"

        if style == "slit":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_sculpted_box(
                    f"EyeSlit_{side}", (hr * 0.38, 0.045 * s, hr * 0.10),
                    (sgn * hr * 0.28, -hr * 0.88, hz + hr * 0.11),
                    c, bone="Head", rot=(0.06, -sgn * 0.24, sgn * 0.28), bevel=0.002 * s,
                )
        elif style == "goggles":
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_sphere_part(
                    f"GoggleFrame_{side}", hr * 0.36,
                    (sgn * hr * 0.34, -hr * 0.84, hz + hr * 0.12),
                    fc, bone="Head", scale=(1.15, 0.42, 0.82),
                    rot=(0.0, -sgn * 0.28, sgn * 0.22), segs=10, rings=6,
                )
                self.add_sphere_part(
                    f"GoggleLens_{side}", hr * 0.28,
                    (sgn * hr * 0.34, -hr * 0.90, hz + hr * 0.12),
                    c, bone="Head", scale=(1.1, 0.38, 0.78),
                    rot=(0.0, -sgn * 0.28, sgn * 0.22), segs=10, rings=6,
                )
        elif style == "glow_eyes" or style == "angry_eyes":
            tilt = 0.28 if style == "angry_eyes" else 0.14
            for side, sgn in (("L", 1.0), ("R", -1.0)):
                self.add_sphere_part(
                    f"Eye_{side}", hr * 0.16,
                    (sgn * hr * 0.30, -hr * 0.90, hz + hr * 0.10),
                    c, bone="Head", scale=(1.35, 0.42, 0.62),
                    rot=(0.0, -sgn * tilt, sgn * 0.22), segs=8, rings=6,
                )
        elif style == "mono_visor":
            self.add_sculpted_box(
                "MonoVisor", (hr * 1.16, 0.06 * s, hr * 0.20),
                (0.0, -hr * 0.88, hz + hr * 0.12),
                c, bone="Head", bevel=0.006 * s, curve_y=0.06 * s,
            )
        elif style == "t_visor":
            self.add_sculpted_box(
                "VisorBar", (hr * 1.12, 0.055 * s, hr * 0.14),
                (0.0, -hr * 0.88, hz + hr * 0.14),
                c, bone="Head", bevel=0.005 * s, curve_y=0.055 * s,
            )
            self.add_sculpted_box(
                "VisorStem", (hr * 0.15, 0.05 * s, hr * 0.50),
                (0.0, -hr * 0.91, hz - hr * 0.08),
                c, bone="Head", bevel=0.004 * s,
            )
        return self

    def add_chest_emblem(
        self,
        shape: str = "triangle",  # triangle | diamond | hex | circle | star | chevron | rune | core
        color=None,
        frame_color=None,
        scale: float = 1.0,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"] * float(scale)
        c = color if color is not None else "accent"
        fc = frame_color if frame_color is not None else "secondary"
        loc = (0.0, d["chest_front_y"] - 0.068 * s, d["chest_z"] + 0.04 * s)

        if shape == "triangle":
            pts = [(-0.075 * s, 0.045 * s), (0.075 * s, 0.045 * s), (0.0, -0.075 * s)]
            self.add_poly_plate("EmblemFrame", [(x * 1.25, z * 1.25) for x, z in pts], 0.022 * s,
                                (loc[0], loc[1] + 0.008 * s, loc[2]), fc, bone="Chest", rot=(0.12, 0.0, 0.0))
            self.add_poly_plate("EmblemCore", pts, 0.026 * s, loc, c, bone="Chest", rot=(0.12, 0.0, 0.0))
        elif shape == "hex":
            pts = [(math.cos(a) * 0.072 * s, math.sin(a) * 0.072 * s) for a in [i * math.pi / 3.0 for i in range(6)]]
            self.add_poly_plate("EmblemFrame", [(x * 1.22, z * 1.22) for x, z in pts], 0.02 * s,
                                (loc[0], loc[1] + 0.008 * s, loc[2]), fc, bone="Chest", rot=(0.12, 0.0, 0.0))
            self.add_poly_plate("EmblemCore", pts, 0.024 * s, loc, c, bone="Chest", rot=(0.12, 0.0, 0.0))
        elif shape == "diamond":
            pts = [(0.0, 0.095 * s), (0.068 * s, 0.0), (0.0, -0.095 * s), (-0.068 * s, 0.0)]
            self.add_poly_plate("EmblemCore", pts, 0.028 * s, loc, c, bone="Chest", rot=(0.12, 0.0, 0.0))
        elif shape in ("circle", "core"):
            self.add_torus_part("EmblemRing", 0.062 * s, 0.014 * s,
                                (loc[0], loc[1] + 0.005 * s, loc[2]), fc, bone="Chest",
                                rot=(math.pi * 0.5 + 0.12, 0.0, 0.0), major_segs=14, minor_segs=5)
            self.add_sphere_part("EmblemCore", 0.052 * s, loc, c, bone="Chest",
                                 scale=(1.0, 0.45, 1.0), segs=10, rings=6)
        elif shape == "star":
            pts = []
            for i in range(10):
                rr = (0.088 if i % 2 == 0 else 0.036) * s
                a = math.pi * 0.5 + i * math.pi / 5.0
                pts.append((math.cos(a) * rr, math.sin(a) * rr))
            self.add_poly_plate("EmblemStar", pts, 0.026 * s, loc, c, bone="Chest", rot=(0.12, 0.0, 0.0))
        elif shape in ("chevron", "rune"):
            pts = [(-0.09 * s, 0.045 * s), (0.0, -0.02 * s), (0.09 * s, 0.045 * s),
                   (0.09 * s, 0.0), (0.0, -0.072 * s), (-0.09 * s, 0.0)]
            self.add_poly_plate("EmblemChevron", pts, 0.026 * s, loc, c, bone="Chest", rot=(0.12, 0.0, 0.0))
        return self

    def add_body_runes(self, color=None, style: str = "circuits") -> "HeroRig":
        """Add glowing circuit lines, kinetic veins, or rune slashes on torso & limbs."""
        d = self.dims
        s = d["s"]
        bp = d["bp"]
        c = color if color is not None else "accent"
        py = d["chest_front_y"] - 0.036 * s
        for sgn in (1.0, -1.0):
            # Chest V-lines
            self.add_sculpted_box(
                f"RuneChest_{'L' if sgn > 0 else 'R'}", (0.022 * s, 0.022 * s, 0.22 * s),
                (sgn * 0.085 * s, py, d["chest_z"] + 0.02 * s), c, bone="Chest",
                rot=(0.12, sgn * 0.52, 0.0), bevel=0.003 * s,
            )
            # Thigh stripe
            hi = d[f"hip_{'l' if sgn > 0 else 'r'}"]
            kn = d[f"knee_{'l' if sgn > 0 else 'r'}"]
            mid = (hi + kn) * 0.5 + Vector((sgn * bp["thigh_r"] * s * 0.85, -bp["thigh_r"] * s * 0.45, 0.0))
            self.add_sculpted_box(
                f"RuneLeg_{'L' if sgn > 0 else 'R'}", (0.02 * s, 0.024 * s, 0.20 * s),
                mid, c, bone=f"Leg{'L' if sgn > 0 else 'R'}",
                rot=(0.08, sgn * 0.08, 0.0), bevel=0.003 * s,
            )
            if style == "cracks":
                sh = d[f"shoulder_{'l' if sgn > 0 else 'r'}"]
                el = d[f"elbow_{'l' if sgn > 0 else 'r'}"]
                self.add_sculpted_box(
                    f"RuneArm_{'L' if sgn > 0 else 'R'}", (0.022 * s, 0.022 * s, 0.16 * s),
                    (sh + el) * 0.5 + Vector((sgn * bp["arm_r"] * s * 0.72, -bp["arm_r"] * s * 0.45, 0.0)),
                    c, bone=f"Arm{'L' if sgn > 0 else 'R'}", rot=(0.2, sgn * 0.2, 0.0), bevel=0.003 * s,
                )
        return self

    def add_energy_shield(
        self,
        side: str = "L",
        shape: str = "hex",  # hex | round | kite | buckler
        radius: float = 0.36,
        color=None,
        core_color=None,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        r = float(radius) * s
        c = color if color is not None else "accent"
        cc = core_color if core_color is not None else "secondary"
        sgn = 1.0 if side == "L" else -1.0
        ha = d[f"hand_{side.lower()}"]
        el = d[f"elbow_{side.lower()}"]
        pos = el * 0.32 + ha * 0.68 + Vector((sgn * 0.085 * s, -0.08 * s, 0.02 * s))
        bone = f"Weapon{side}"

        if shape == "hex":
            pts = [(math.cos(a) * r, math.sin(a) * r) for a in [i * math.pi / 3.0 + math.pi / 6.0 for i in range(6)]]
            self.add_poly_plate(f"ShieldRim_{side}", [(x * 1.05, z * 1.05) for x, z in pts], 0.026 * s,
                                pos, cc, bone=bone, rot=(0.08, -sgn * 0.25, -sgn * 0.62), bevel=0.007 * s)
            self.add_poly_plate(f"ShieldFace_{side}", [(x * 0.84, z * 0.84) for x, z in pts], 0.032 * s,
                                pos + Vector((sgn * 0.012 * s, -0.012 * s, 0.0)), c, bone=bone,
                                rot=(0.08, -sgn * 0.25, -sgn * 0.62), bevel=0.005 * s)
        elif shape == "kite":
            pts = [(-r * 0.72, r * 0.88), (0.0, r * 1.05), (r * 0.72, r * 0.88),
                   (r * 0.62, -r * 0.12), (0.0, -r * 1.08), (-r * 0.62, -r * 0.12)]
            self.add_poly_plate(f"ShieldKite_{side}", pts, 0.03 * s, pos, c, bone=bone,
                                rot=(0.08, -sgn * 0.2, -sgn * 0.55), bevel=0.008 * s)
            self.add_poly_plate(f"ShieldCore_{side}", [(x * 0.58, z * 0.58) for x, z in pts], 0.036 * s,
                                pos + Vector((sgn * 0.012 * s, -0.014 * s, 0.0)), cc, bone=bone,
                                rot=(0.08, -sgn * 0.2, -sgn * 0.55), bevel=0.004 * s)
        else:
            self.add_torus_part(f"ShieldRing_{side}", r * 0.88, 0.034 * s, pos, cc, bone=bone,
                                rot=(math.pi * 0.5, 0.0, -sgn * 0.58), major_segs=18, minor_segs=6)
            self.add_sphere_part(f"ShieldDisc_{side}", r * 0.82, pos, c, bone=bone,
                                 scale=(1.0, 0.14, 1.0), rot=(0.0, 0.0, -sgn * 0.58), segs=16, rings=6)
        return self

    def add_hammer_or_axe(
        self,
        side: str = "R",
        style: str = "hammer_axe",  # hammer_axe | warhammer | halberd | scythe | staff | mace
        length: float = 1.05,
        color=None,
        head_color=None,
        glow_color=None,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        l = float(length) * s
        ha = d[f"hand_{side.lower()}"]
        bone = f"Weapon{side}"
        c_shaft = color if color is not None else "dark"
        c_head = head_color if head_color is not None else "metal"
        c_glow = glow_color if glow_color is not None else "accent"
        # Tilt forward/up heroically
        tilt_x = -0.35 if style != "staff" else -0.15
        tilt_y = -0.18 if side == "R" else 0.18
        rot_m = Euler((tilt_x, tilt_y, 0.0)).to_matrix()
        axis = rot_m @ Vector((0.0, 0.0, 1.0))

        base_pt = ha - axis * (l * 0.24)
        top_pt = ha + axis * (l * 0.76)
        self.add_segment_limb(f"Shaft_{side}", base_pt, top_pt, 0.028 * s, 0.03 * s, c_shaft, bone=bone, segs=8, bulge=1.0)
        self.add_sphere_part(f"Pommel_{side}", 0.044 * s, base_pt, c_head, bone=bone, segs=8, rings=6)

        if style == "hammer_axe":
            # Heavy Nordic hammer block + forward crescent axe blade
            self.add_sculpted_box(
                f"HammerHead_{side}", (0.14 * s, 0.34 * s, 0.19 * s),
                top_pt - axis * (0.04 * s), c_head, bone=bone,
                rot=(tilt_x, tilt_y, 0.0), bevel=0.016 * s,
            )
            blade_pts = [(0.0, -0.12 * s), (0.22 * s, -0.22 * s), (0.28 * s, 0.0),
                         (0.22 * s, 0.22 * s), (0.0, 0.12 * s)]
            self.add_poly_plate(
                f"AxeBlade_{side}", blade_pts, 0.032 * s,
                top_pt - axis * (0.04 * s) + (rot_m @ Vector((0.0, -0.14 * s, 0.0))),
                c_glow, bone=bone, rot=(tilt_x, tilt_y, math.pi * 0.5), bevel=0.005 * s,
            )
        elif style == "warhammer":
            self.add_sculpted_box(
                f"HammerBlock_{side}", (0.19 * s, 0.36 * s, 0.22 * s),
                top_pt, c_head, bone=bone, rot=(tilt_x, tilt_y, 0.0), bevel=0.02 * s,
            )
            self.add_sculpted_box(
                f"HammerRune_{side}", (0.205 * s, 0.14 * s, 0.08 * s),
                top_pt, c_glow, bone=bone, rot=(tilt_x, tilt_y, 0.0), bevel=0.006 * s,
            )
        elif style == "halberd":
            pts = [(0.0, -0.18 * s), (0.24 * s, -0.24 * s), (0.30 * s, 0.02 * s),
                   (0.22 * s, 0.26 * s), (0.0, 0.16 * s)]
            self.add_poly_plate(
                f"HalberdBlade_{side}", pts, 0.026 * s,
                top_pt - axis * (0.08 * s) + (rot_m @ Vector((0.0, -0.06 * s, 0.0))),
                c_head, bone=bone, rot=(tilt_x, tilt_y, math.pi * 0.5), bevel=0.004 * s,
            )
            self.add_cone_part(
                f"HalberdSpear_{side}", 0.045 * s, 0.006 * s, 0.36 * s,
                top_pt + axis * (0.14 * s), c_glow, bone=bone, rot=(tilt_x, tilt_y, 0.0), segs=6,
            )
        elif style == "scythe":
            spts = [
                (0.0, 0.05 * s), (0.26 * s, 0.10 * s), (0.58 * s, -0.04 * s),
                (0.76 * s, -0.28 * s), (0.54 * s, -0.12 * s), (0.22 * s, -0.04 * s), (0.0, -0.06 * s),
            ]
            self.add_poly_plate(
                f"ScytheBlade_{side}", spts, 0.026 * s,
                top_pt - axis * (0.02 * s), c_glow, bone=bone,
                rot=(tilt_x, tilt_y, math.pi * 0.5), bevel=0.004 * s,
            )
            self.add_sphere_part(f"ScytheSocket_{side}", 0.068 * s, top_pt, c_head, bone=bone, segs=8, rings=6)
        elif style == "staff":
            self.add_torus_part(f"StaffRing_{side}", 0.13 * s, 0.022 * s,
                                top_pt + axis * (0.12 * s), c_head, bone=bone,
                                rot=(math.pi * 0.5 + tilt_x, tilt_y, 0.0), major_segs=14, minor_segs=5)
            self.add_sphere_part(f"StaffOrb_{side}", 0.075 * s,
                                 top_pt + axis * (0.12 * s), c_glow, bone=bone, segs=10, rings=7)
        elif style == "mace":
            self.add_sphere_part(f"MaceHead_{side}", 0.125 * s, top_pt, c_head, bone=bone, segs=10, rings=7)
            for i in range(6):
                a = i * math.pi / 3.0
                off = rot_m @ Vector((math.cos(a) * 0.14 * s, math.sin(a) * 0.14 * s, 0.0))
                self.add_cone_part(f"MaceSpike_{side}_{i}", 0.032 * s, 0.006 * s, 0.10 * s,
                                   top_pt + off, c_glow, bone=bone, rot=(math.pi * 0.5, 0.0, a - math.pi * 0.5), segs=5)
        return self

    def add_blade_or_claws(
        self,
        side: str = "both",  # L | R | both
        style: str = "claws",  # claws | energy_claws | katana | psion_blade | greatsword
        length: float = 0.36,
        color=None,
        glow_color=None,
        count: int = 3,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        l = float(length) * s
        sides = ["L", "R"] if side == "both" else [side]
        c = color if color is not None else "metal"
        cg = glow_color if glow_color is not None else "accent"

        for sd in sides:
            ha = d[f"hand_{sd.lower()}"]
            el = d[f"elbow_{sd.lower()}"]
            fwd = (ha - el).normalized()
            bone = f"Weapon{sd}"
            if style in ("claws", "energy_claws"):
                cl_mat = cg if style == "energy_claws" else c
                basis = _basis_from_dir(fwd)
                for i in range(count):
                    spread = (i - (count - 1) * 0.5) * 0.036 * s
                    start = ha + basis @ Vector((spread, -0.025 * s, 0.04 * s))
                    tip = start + fwd * l + Vector((0.0, -0.05 * s, -0.02 * s))
                    self.add_segment_limb(
                        f"Claw_{sd}_{i}", start, tip, 0.020 * s, 0.005 * s,
                        cl_mat, bone=bone, segs=5, scale_y=0.52, bulge=1.0,
                    )
            elif style in ("katana", "greatsword", "psion_blade"):
                w_mat = cg if style == "psion_blade" else c
                blade_dir = (fwd + Vector((0.0, -0.45, 0.55))).normalized()
                width = 0.034 * s if style == "katana" else 0.068 * s if style == "greatsword" else 0.048 * s
                # Hilt
                self.add_segment_limb(f"Hilt_{sd}", ha - blade_dir * (0.12 * s), ha + blade_dir * (0.08 * s),
                                      0.022 * s, 0.024 * s, "dark", bone=bone, segs=8, bulge=1.0)
                # Guard
                self.add_sculpted_box(f"Guard_{sd}", (width * 2.2, 0.042 * s, 0.026 * s),
                                      ha + blade_dir * (0.09 * s), "secondary", bone=bone,
                                      rot=_basis_from_dir(blade_dir).to_euler(), bevel=0.004 * s)
                # Blade
                self.add_segment_limb(f"Blade_{sd}", ha + blade_dir * (0.10 * s),
                                      ha + blade_dir * (0.10 * s + l), width, 0.008 * s,
                                      w_mat, bone=bone, segs=4, scale_y=0.28, bulge=1.02)
        return self

    def add_wrist_cannons(
        self,
        side: str = "both",
        style: str = "blaster",  # blaster | web_launcher | cryo_nozzle
        color=None,
        glow_color=None,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        sides = ["L", "R"] if side == "both" else [side]
        c = color if color is not None else "secondary"
        cg = glow_color if glow_color is not None else "accent"
        for sd in sides:
            ha = d[f"hand_{sd.lower()}"]
            el = d[f"elbow_{sd.lower()}"]
            fwd = (ha - el).normalized()
            pos = el * 0.3 + ha * 0.7 + Vector((0.0, 0.0, 0.055 * s))
            rot = _basis_from_dir(fwd).to_euler()
            r = 0.042 * s if style == "web_launcher" else 0.052 * s
            self.add_segment_limb(f"WristPod_{sd}", pos - fwd * (0.06 * s), pos + fwd * (0.10 * s),
                                  r, r * 0.85, c, bone=f"Forearm{sd}", segs=8, bulge=1.0)
            self.add_sphere_part(f"WristGlow_{sd}", r * 0.62, pos + fwd * (0.11 * s),
                                 cg, bone=f"Forearm{sd}", segs=8, rings=6)
        return self

    def add_shoulder_cannons(
        self,
        side: str = "both",
        style: str = "thruster",  # thruster | cannon | missile_pod
        color=None,
        glow_color=None,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        sides = ["L", "R"] if side == "both" else [side]
        c = color if color is not None else "secondary"
        cg = glow_color if glow_color is not None else "accent"
        for sd in sides:
            sgn = 1.0 if sd == "L" else -1.0
            base = Vector((sgn * (d["shoulder_x"] * 0.72), d["chest_back_y"] * 0.92, d["shoulder_z"] + 0.06 * s))
            if style == "cannon":
                barrel_end = base + Vector((0.0, -0.34 * s, 0.07 * s))
                self.add_segment_limb(f"ShoulderCannon_{sd}", base, barrel_end,
                                      0.066 * s, 0.052 * s, c, bone="Chest", segs=8, bulge=1.04)
                self.add_sphere_part(f"CannonCore_{sd}", 0.046 * s, barrel_end, cg, bone="Chest", segs=8, rings=6)
            elif style == "missile_pod":
                self.add_sculpted_box(f"Pod_{sd}", (0.13 * s, 0.17 * s, 0.13 * s),
                                      base + Vector((sgn * 0.04 * s, -0.02 * s, 0.05 * s)),
                                      c, bone="Chest", bevel=0.014 * s)
                for ox in (-0.03 * s, 0.03 * s):
                    self.add_sphere_part(f"PodGlow_{sd}_{ox:.2f}", 0.022 * s,
                                         base + Vector((sgn * 0.04 * s + ox, -0.105 * s, 0.05 * s)),
                                         cg, bone="Chest", segs=6, rings=5)
            else:
                # Sleek swept-back thruster pods tucked behind upper shoulder blades
                self.add_sculpted_box(f"Vent_{sd}", (0.11 * s, 0.14 * s, 0.18 * s),
                                      base + Vector((sgn * 0.04 * s, 0.08 * s, 0.01 * s)),
                                      c, bone="Chest", rot=(-0.48, -sgn * 0.28, -sgn * 0.18), bevel=0.014 * s,
                                      taper_top=0.80, taper_bottom=1.12)
                self.add_sphere_part(f"VentGlow_{sd}", 0.038 * s,
                                     base + Vector((sgn * 0.055 * s, 0.15 * s, -0.045 * s)),
                                     cg, bone="Chest", segs=8, rings=6)
        return self

    def add_energy_bow_and_quiver(
        self,
        side: str = "L",
        bow_color=None,
        glow_color=None,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        c_bow = bow_color if bow_color is not None else "metal"
        c_glow = glow_color if glow_color is not None else "accent"
        ha = d[f"hand_{side.lower()}"]
        bone = f"Weapon{side}"
        # Recurve bow arc vertically around hand
        pts = [
            Vector((0.0, 0.09 * s, -0.62 * s)),
            Vector((0.0, -0.08 * s, -0.36 * s)),
            Vector((0.0, -0.12 * s, 0.0)),
            Vector((0.0, -0.08 * s, 0.36 * s)),
            Vector((0.0, 0.09 * s, 0.62 * s)),
        ]
        for i in range(len(pts) - 1):
            p0 = ha + pts[i] + Vector((0.0, -0.06 * s, 0.0))
            p1 = ha + pts[i + 1] + Vector((0.0, -0.06 * s, 0.0))
            self.add_segment_limb(f"BowSeg_{i}", p0, p1, 0.022 * s, 0.018 * s,
                                  c_bow if i in (1, 2) else c_glow, bone=bone, segs=6, bulge=1.0)
        # Glowing energy string + nocked arrow
        self.add_segment_limb("BowString", ha + pts[0] + Vector((0.0, -0.06 * s, 0.0)),
                              ha + pts[-1] + Vector((0.0, -0.06 * s, 0.0)),
                              0.006 * s, 0.006 * s, c_glow, bone=bone, segs=4, bulge=1.0)
        self.add_segment_limb("Arrow", ha + Vector((0.0, 0.14 * s, 0.0)),
                              ha + Vector((0.0, -0.48 * s, 0.0)),
                              0.012 * s, 0.006 * s, c_glow, bone=bone, segs=5, bulge=1.0)
        # Back quiver
        q0 = Vector((-0.09 * s, d["chest_back_y"] + 0.08 * s, d["chest_z"] - 0.16 * s))
        q1 = Vector((0.12 * s, d["chest_back_y"] + 0.09 * s, d["shoulder_z"] + 0.18 * s))
        self.add_segment_limb("Quiver", q0, q1, 0.055 * s, 0.068 * s, "dark", bone="Chest", segs=8, bulge=1.0)
        for i in range(3):
            off = Vector(((i - 1) * 0.025 * s, 0.0, 0.04 * s))
            self.add_cone_part(f"QuiverFletch_{i}", 0.016 * s, 0.004 * s, 0.12 * s,
                               q1 + off, c_glow, bone="Chest", rot=(0.0, 0.45, 0.0), segs=5)
        return self

    def add_arcane_rings(
        self,
        location: str = "wrists",  # wrists | back | both | halo
        count: int = 2,
        radius: float = 0.19,
        color=None,
        shards: bool = False,
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        r = float(radius) * s
        c = color if color is not None else "accent"
        if location in ("wrists", "both"):
            for sd in ("L", "R"):
                ha = d[f"hand_{sd.lower()}"]
                self.add_torus_part(f"ArcaneWrist_{sd}", r * 0.85, 0.014 * s,
                                    ha + Vector((0.0, -0.06 * s, 0.0)), c, bone=f"Forearm{sd}",
                                    rot=(math.pi * 0.5, 0.25, 0.0), major_segs=14, minor_segs=4)
        if location in ("back", "both", "halo"):
            center = Vector((0.0, d["chest_back_y"] + 0.14 * s, d["chest_z"] + 0.18 * s))
            if location == "halo":
                center = Vector((0.0, 0.12 * s, d["head_z"] + 0.08 * s))
            for i in range(count):
                rr = r * (1.6 + i * 0.45)
                self.add_torus_part(f"ArcaneBack_{i}", rr, 0.016 * s, center, c, bone="Chest",
                                    rot=(math.pi * 0.5, 0.0, i * 0.4), major_segs=16, minor_segs=4)
                if shards:
                    for k in range(4):
                        a = k * math.pi * 0.5 + i * 0.6
                        pt = center + Vector((math.cos(a) * rr, 0.0, math.sin(a) * rr))
                        self.add_cone_part(f"RingShard_{i}_{k}", 0.032 * s, 0.006 * s, 0.11 * s,
                                           pt, c, bone="Chest", rot=(0.0, -a, 0.0), segs=4)
        return self

    def add_floating_shards(
        self,
        count: int = 6,
        radius: float = 0.58,
        height_offset: float = 0.0,
        color=None,
        shape: str = "crystal",  # crystal | sphere | hex
    ) -> "HeroRig":
        d = self.dims
        s = d["s"]
        c = color if color is not None else "accent"
        base_z = d["chest_z"] + 0.08 * s + height_offset * s
        for i in range(count):
            a = i * 2.0 * math.pi / count
            pt = Vector((math.cos(a) * radius * s, math.sin(a) * radius * 0.65 * s + 0.08 * s,
                         base_z + math.sin(a * 2.0) * 0.16 * s))
            if shape == "sphere":
                self.add_sphere_part(f"Orb_{i}", 0.052 * s, pt, c, bone="Chest", segs=8, rings=6)
            elif shape == "hex":
                pts = [(math.cos(t) * 0.058 * s, math.sin(t) * 0.058 * s) for t in [k * math.pi / 3.0 for k in range(6)]]
                self.add_poly_plate(f"HexShard_{i}", pts, 0.022 * s, pt, c, bone="Chest",
                                    rot=(0.3, a, 0.4), bevel=0.003 * s)
            else:
                self.add_cone_part(f"Shard_{i}", 0.044 * s, 0.006 * s, 0.18 * s,
                                   pt, c, bone="Chest", rot=(0.2, 0.3, a), segs=5)
        return self

    def add_aura_orbs(self, side: str = "both", radius: float = 0.075, count: int = 2, color=None) -> "HeroRig":
        d = self.dims
        s = d["s"]
        c = color if color is not None else "accent"
        sides = ["L", "R"] if side == "both" else [side]
        for sd in sides:
            ha = d[f"hand_{sd.lower()}"]
            for i in range(count):
                a = i * math.pi + 0.4
                off = Vector((math.cos(a) * 0.11 * s, -0.09 * s, math.sin(a) * 0.11 * s + 0.06 * s))
                self.add_sphere_part(f"HandOrb_{sd}_{i}", radius * s, ha + off, c,
                                     bone=f"Forearm{sd}", segs=8, rings=6)
        return self

    def add_solar_halo(self, radius: float = 0.46, rays: int = 8, color=None, core_color=None) -> "HeroRig":
        d = self.dims
        s = d["s"]
        r = radius * s
        c = color if color is not None else "accent"
        cc = core_color if core_color is not None else "secondary"
        center = Vector((0.0, d["chest_back_y"] + 0.18 * s, d["head_z"] + 0.02 * s))
        self.add_torus_part("SolarRing", r, 0.022 * s, center, cc, bone="Chest",
                            rot=(math.pi * 0.5, 0.0, 0.0), major_segs=20, minor_segs=5)
        for i in range(rays):
            a = i * 2.0 * math.pi / rays
            pt = center + Vector((math.cos(a) * (r + 0.10 * s), 0.0, math.sin(a) * (r + 0.10 * s)))
            self.add_cone_part(f"SolarRay_{i}", 0.036 * s, 0.005 * s, 0.22 * s,
                               pt, c, bone="Chest", rot=(0.0, math.pi * 0.5 - a, 0.0), segs=4)
        return self

    def add_wings(self, span: float = 1.35, color=None, glow_color=None) -> "HeroRig":
        d = self.dims
        s = d["s"]
        half = span * 0.5 * s
        c = color if color is not None else "metal"
        cg = glow_color if glow_color is not None else "accent"
        base_y = d["chest_back_y"] + 0.09 * s
        base_z = d["shoulder_z"] - 0.04 * s
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            pts = [(0.0, 0.0), (sgn * half * 0.45, 0.28 * s), (sgn * half, 0.42 * s),
                   (sgn * half * 0.85, -0.05 * s), (sgn * half * 0.42, -0.22 * s), (0.0, -0.14 * s)]
            self.add_poly_plate(f"Wing_{side}", pts, 0.026 * s,
                                (sgn * 0.08 * s, base_y, base_z), c, bone="Chest",
                                rot=(0.0, 0.0, -sgn * 0.24), bevel=0.005 * s)
            self.add_poly_plate(f"WingTrim_{side}",
                                [(sgn * 0.1 * s, 0.05 * s), (sgn * half * 0.82, 0.28 * s), (sgn * half * 0.65, 0.02 * s)],
                                0.032 * s, (sgn * 0.08 * s, base_y + 0.01 * s, base_z), cg, bone="Chest",
                                rot=(0.0, 0.0, -sgn * 0.24), bevel=0.004 * s)
        return self

    # -----------------------------------------------------------------------
    # Rigging, Skinning, 5 NLA Actions & GLB Export
    # -----------------------------------------------------------------------

    def _build_armature(self) -> tuple[bpy.types.Object, bpy.types.Object]:
        """Join all sculpted parts into one clean multi-material mesh bound to Armature."""
        d = self.dims
        s = d["s"]

        arm_data = bpy.data.armatures.new(f"{self.name}_ArmatureData")
        arm_obj = bpy.data.objects.new(f"{self.name}_Rig", arm_data)
        bpy.context.collection.objects.link(arm_obj)
        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.mode_set(mode="EDIT")
        eb = arm_data.edit_bones

        def make_bone(bname: str, head, tail, parent: str | None = None, roll_z: tuple[float, float, float] | None = None):
            b = eb.new(bname)
            b.head = _ensure_vec(head)
            t = _ensure_vec(tail)
            if (t - b.head).length < 0.02:
                t = b.head + Vector((0.0, 0.0, 0.08))
            b.tail = t
            if parent and parent in eb:
                b.parent = eb[parent]
                b.use_connect = False
            if roll_z is not None:
                b.align_roll(Vector(roll_z))
            return b

        # Upright bones: align local +Z to world -Y (forward) so local +X = world +X (left).
        # Downward limb bones: align local +Z to world +Y (back) so local +X = world +X (left).
        fwd_z = (0.0, -1.0, 0.0)
        back_z = (0.0, 1.0, 0.0)

        make_bone("Root", (0.0, 0.0, 0.0), (0.0, 0.0, d["pelvis_z"] * 0.5), roll_z=fwd_z)
        make_bone("Pelvis", (0.0, 0.0, d["pelvis_z"]), (0.0, 0.0, d["spine_z"]), "Root", roll_z=fwd_z)
        make_bone("Spine", (0.0, 0.0, d["spine_z"]), (0.0, 0.0, d["chest_z"]), "Pelvis", roll_z=fwd_z)
        make_bone("Chest", (0.0, 0.0, d["chest_z"]), (0.0, 0.0, d["shoulder_z"] + 0.04 * s), "Spine", roll_z=fwd_z)
        make_bone("Head", (0.0, 0.0, d["neck_z"]), (0.0, 0.0, d["h"]), "Chest", roll_z=fwd_z)

        make_bone("ArmL", d["shoulder_l"], d["elbow_l"], "Chest", roll_z=back_z)
        make_bone("ForearmL", d["elbow_l"], d["hand_l"], "ArmL", roll_z=back_z)
        make_bone("ArmR", d["shoulder_r"], d["elbow_r"], "Chest", roll_z=back_z)
        make_bone("ForearmR", d["elbow_r"], d["hand_r"], "ArmR", roll_z=back_z)

        make_bone("LegL", d["hip_l"], d["knee_l"], "Pelvis", roll_z=back_z)
        make_bone("ShinL", d["knee_l"], d["ankle_l"], "LegL", roll_z=back_z)
        make_bone("LegR", d["hip_r"], d["knee_r"], "Pelvis", roll_z=back_z)
        make_bone("ShinR", d["knee_r"], d["ankle_r"], "LegR", roll_z=back_z)

        if self.has_cape:
            make_bone("Cape", (0.0, d["chest_back_y"] + 0.03 * s, d["shoulder_z"]),
                      (0.0, d["chest_back_y"] + 0.22 * s, d["pelvis_z"]), "Chest", roll_z=back_z)
        if self.has_weapon_r:
            make_bone("WeaponR", d["hand_r"], d["hand_r"] + Vector((0.0, -0.18 * s, 0.22 * s)), "ForearmR", roll_z=fwd_z)
        if self.has_weapon_l:
            make_bone("WeaponL", d["hand_l"], d["hand_l"] + Vector((0.0, -0.18 * s, 0.22 * s)), "ForearmL", roll_z=fwd_z)

        bpy.ops.object.mode_set(mode="OBJECT")

        # Assign rigid bone vertex groups BEFORE joining into one multi-material mesh
        objs_to_join = []
        valid_bones = set(arm_data.bones.keys())
        for obj, bone_name in self.parts:
            if bone_name not in valid_bones:
                bone_name = "Chest"
            vg = obj.vertex_groups.new(name=bone_name)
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
        mesh_obj.name = f"{self.name}_Mesh"

        # Clean parent & armature modifier
        mesh_obj.parent = arm_obj
        mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        return arm_obj, mesh_obj

    def _create_action(self, arm_obj: bpy.types.Object, action_name: str, end_frame: int, keyframes: dict) -> bpy.types.Action:
        """Create a quaternion/loc keyframed Action and push it to an NLA track.

        keyframes maps bone_name -> list of (frame, euler_xyz_deg, loc_xyz_optional)
        """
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
                pbone.rotation_euler = (
                    math.radians(rot_deg[0]),
                    math.radians(rot_deg[1]),
                    math.radians(rot_deg[2]),
                )
                pbone.keyframe_insert(data_path="rotation_euler", frame=frame)
                if loc is not None:
                    pbone.location = loc
                    pbone.keyframe_insert(data_path="location", frame=frame)

        # Ensure smooth interpolation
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

    def add_default_animations(self, arm_obj: bpy.types.Object, anim_style: str = "standard") -> list[str]:
        """Author 5 distinct combat Actions pushed as NLA tracks:
        idle_loop (24f), walk_loop (20f), attack (16f), cast (20f), death (18f).
        """
        s = self.dims["s"]
        heavy = anim_style in ("heavy", "brawler", "bulky", "colossus")
        agile = anim_style in ("agile", "nimble")
        mystic = anim_style in ("mystic",)
        ranged = anim_style in ("ranged", "archer")

        amp = 0.72 if heavy else 1.2 if agile else 1.0
        bob = 0.025 * s * (0.8 if heavy else 1.15 if agile else 1.0)

        # 1. idle_loop (24f @ 24fps) — cyclic breathing, heroic poise, subtle bob
        idle_keys = {
            "Pelvis": [(1, (0, 0, 0), (0, 0, 0)), (13, (0, 0, 2), (0, 0, -bob)), (24, (0, 0, 0), (0, 0, 0))],
            "Spine": [(1, (2, 0, 0)), (13, (5, 0, -2)), (24, (2, 0, 0))],
            "Chest": [(1, (0, 0, 0)), (13, (-3, 0, 2)), (24, (0, 0, 0))],
            "Head": [(1, (-1, 0, 0)), (13, (3, 0, -2)), (24, (-1, 0, 0))],
            "ArmL": [(1, (2, 0, 0)), (13, (8 * amp, 0, 4)), (24, (2, 0, 0))],
            "ForearmL": [(1, (0, 0, 0)), (13, (-6, 0, 0)), (24, (0, 0, 0))],
            "ArmR": [(1, (2, 0, 0)), (13, (-5 * amp, 0, -4)), (24, (2, 0, 0))],
            "ForearmR": [(1, (0, 0, 0)), (13, (-8, 0, 0)), (24, (0, 0, 0))],
            "Cape": [(1, (4, 0, 0)), (13, (12, 0, 4)), (24, (4, 0, 0))],
            "WeaponR": [(1, (0, 0, 0)), (13, (5, 0, 0)), (24, (0, 0, 0))],
        }
        self._create_action(arm_obj, "idle_loop", 24, idle_keys)

        # 2. walk_loop (20f @ 24fps) — energetic comic stride
        sw = 28 * amp
        arm_sw = 26 * amp
        walk_keys = {
            "Pelvis": [
                (1, (4, 0, 6), (0, 0, 0.03 * s)),
                (6, (6, 0, 0), (0, 0, -0.02 * s)),
                (11, (4, 0, -6), (0, 0, 0.03 * s)),
                (16, (6, 0, 0), (0, 0, -0.02 * s)),
                (20, (4, 0, 6), (0, 0, 0.03 * s)),
            ],
            "Spine": [(1, (6, 0, -7)), (11, (6, 0, 7)), (20, (6, 0, -7))],
            "Chest": [(1, (4, 0, -6)), (11, (4, 0, 6)), (20, (4, 0, -6))],
            "Head": [(1, (-6, 0, 5)), (11, (-6, 0, -5)), (20, (-6, 0, 5))],
            "LegL": [(1, (-sw, 0, 0)), (6, (0, 0, 0)), (11, (sw * 0.85, 0, 0)), (16, (-sw * 0.35, 0, 0)), (20, (-sw, 0, 0))],
            "ShinL": [(1, (10, 0, 0)), (6, (26, 0, 0)), (11, (14, 0, 0)), (16, (34, 0, 0)), (20, (10, 0, 0))],
            "LegR": [(1, (sw * 0.85, 0, 0)), (6, (-sw * 0.35, 0, 0)), (11, (-sw, 0, 0)), (16, (0, 0, 0)), (20, (sw * 0.85, 0, 0))],
            "ShinR": [(1, (14, 0, 0)), (6, (34, 0, 0)), (11, (10, 0, 0)), (16, (26, 0, 0)), (20, (14, 0, 0))],
            "ArmL": [(1, (arm_sw, 0, 0)), (11, (-arm_sw, 0, 0)), (20, (arm_sw, 0, 0))],
            "ForearmL": [(1, (-10, 0, 0)), (11, (-24, 0, 0)), (20, (-10, 0, 0))],
            "ArmR": [(1, (-arm_sw, 0, 0)), (11, (arm_sw, 0, 0)), (20, (-arm_sw, 0, 0))],
            "ForearmR": [(1, (-24, 0, 0)), (11, (-10, 0, 0)), (20, (-24, 0, 0))],
            "Cape": [(1, (18, 0, 0)), (6, (26, 0, 5)), (11, (18, 0, 0)), (16, (26, 0, -5)), (20, (18, 0, 0))],
        }
        self._create_action(arm_obj, "walk_loop", 20, walk_keys)

        # 3. attack (16f @ 24fps) — wind-up, twist, strike thrust, recover
        if ranged:
            atk_keys = {
                "Pelvis": [(1, (0, 0, 0)), (5, (-6, 0, -18)), (9, (8, 0, 12)), (16, (0, 0, 0))],
                "Chest": [(1, (0, 0, 0)), (5, (-12, 0, -22)), (9, (10, 0, 16)), (16, (0, 0, 0))],
                "ArmL": [(1, (0, 0, 0)), (5, (-45, 0, 10)), (9, (-58, 0, 0)), (16, (0, 0, 0))],
                "ArmR": [(1, (0, 0, 0)), (5, (-28, 0, -24)), (9, (-54, 0, 8)), (16, (0, 0, 0))],
                "ForearmR": [(1, (0, 0, 0)), (5, (-48, 0, 0)), (9, (6, 0, 0)), (16, (0, 0, 0))],
                "Cape": [(1, (6, 0, 0)), (5, (-10, 0, 0)), (9, (34, 0, 0)), (16, (6, 0, 0))],
            }
        else:
            atk_keys = {
                "Pelvis": [(1, (0, 0, 0), (0, 0, 0)), (5, (-6, 0, -26), (0, 0.05 * s, 0)), (9, (14, 0, 28), (0, -0.09 * s, -0.02 * s)), (16, (0, 0, 0), (0, 0, 0))],
                "Spine": [(1, (0, 0, 0)), (5, (-10, 0, -24)), (9, (18, 0, 26)), (16, (0, 0, 0))],
                "Chest": [(1, (0, 0, 0)), (5, (-14, 0, -26)), (9, (16, 0, 22)), (16, (0, 0, 0))],
                "Head": [(1, (0, 0, 0)), (5, (10, 0, 22)), (9, (-14, 0, -20)), (16, (0, 0, 0))],
                "ArmR": [(1, (0, 0, 0)), (5, (52, 0, -40)), (9, (-72, 0, 28)), (16, (0, 0, 0))],
                "ForearmR": [(1, (0, 0, 0)), (5, (-48, 0, 0)), (9, (10, 0, 0)), (16, (0, 0, 0))],
                "ArmL": [(1, (0, 0, 0)), (5, (-28, 0, 12)), (9, (32, 0, -18)), (16, (0, 0, 0))],
                "WeaponR": [(1, (0, 0, 0)), (5, (28, 0, 0)), (9, (-46, 0, 0)), (16, (0, 0, 0))],
                "LegL": [(1, (0, 0, 0)), (5, (10, 0, 0)), (9, (-24, 0, 0)), (16, (0, 0, 0))],
                "LegR": [(1, (0, 0, 0)), (5, (-12, 0, 0)), (9, (22, 0, 0)), (16, (0, 0, 0))],
                "Cape": [(1, (6, 0, 0)), (5, (-14, 0, -12)), (9, (40, 0, 16)), (16, (6, 0, 0))],
            }
        self._create_action(arm_obj, "attack", 16, atk_keys)

        # 4. cast (20f @ 24fps) — heroic power surge / arms raised
        cast_arm = -108 if mystic else -92
        cast_keys = {
            "Pelvis": [(1, (0, 0, 0), (0, 0, 0)), (7, (-6, 0, 0), (0, 0, -0.05 * s)), (12, (6, 0, 0), (0, 0, 0.08 * s)), (20, (0, 0, 0), (0, 0, 0))],
            "Spine": [(1, (0, 0, 0)), (7, (12, 0, 0)), (12, (-18, 0, 0)), (20, (0, 0, 0))],
            "Chest": [(1, (0, 0, 0)), (7, (14, 0, 0)), (12, (-22, 0, 0)), (20, (0, 0, 0))],
            "Head": [(1, (0, 0, 0)), (7, (8, 0, 0)), (12, (-20, 0, 0)), (20, (0, 0, 0))],
            "ArmL": [(1, (0, 0, 0)), (7, (-32, 0, -18)), (12, (cast_arm, 0, 26)), (20, (0, 0, 0))],
            "ForearmL": [(1, (0, 0, 0)), (7, (-38, 0, 0)), (12, (-14, 0, 0)), (20, (0, 0, 0))],
            "ArmR": [(1, (0, 0, 0)), (7, (-32, 0, 18)), (12, (cast_arm, 0, -26)), (20, (0, 0, 0))],
            "ForearmR": [(1, (0, 0, 0)), (7, (-38, 0, 0)), (12, (-14, 0, 0)), (20, (0, 0, 0))],
            "WeaponR": [(1, (0, 0, 0)), (12, (-28, 0, 0)), (20, (0, 0, 0))],
            "Cape": [(1, (6, 0, 0)), (7, (10, 0, 0)), (12, (48, 0, 0)), (20, (6, 0, 0))],
        }
        self._create_action(arm_obj, "cast", 20, cast_keys)

        # 5. death (18f @ 24fps) — dramatic stagger back and collapse
        death_keys = {
            "Pelvis": [(1, (0, 0, 0), (0, 0, 0)), (6, (-22, 0, 8), (0, 0.14 * s, -0.06 * s)), (12, (-58, 0, 12), (0, 0.34 * s, -0.34 * s)), (18, (-84, 0, 8), (0, 0.44 * s, -0.62 * s))],
            "Spine": [(1, (0, 0, 0)), (6, (-16, 0, -6)), (18, (-8, 0, 0))],
            "Chest": [(1, (0, 0, 0)), (6, (-18, 0, -6)), (18, (-6, 0, 0))],
            "Head": [(1, (0, 0, 0)), (6, (-28, 0, 10)), (18, (-18, 0, 18))],
            "ArmL": [(1, (0, 0, 0)), (6, (-52, 0, 28)), (18, (-24, 0, 48))],
            "ArmR": [(1, (0, 0, 0)), (6, (-44, 0, -28)), (18, (-18, 0, -52))],
            "LegL": [(1, (0, 0, 0)), (6, (18, 0, 0)), (18, (8, 0, 12))],
            "LegR": [(1, (0, 0, 0)), (6, (24, 0, 0)), (18, (14, 0, -14))],
            "ShinL": [(1, (0, 0, 0)), (6, (28, 0, 0)), (18, (14, 0, 0))],
            "ShinR": [(1, (0, 0, 0)), (6, (20, 0, 0)), (18, (8, 0, 0))],
            "Cape": [(1, (4, 0, 0)), (6, (-26, 0, 0)), (18, (-10, 0, 0))],
        }
        self._create_action(arm_obj, "death", 18, death_keys)
        return ["idle_loop", "walk_loop", "attack", "cast", "death"]

    def finalize_and_export(self, filepath: str, anim_style: str | None = None) -> dict:
        """Assemble armature + mesh, bake 5 NLA tracks, and export GLB."""
        style = anim_style if anim_style is not None else self.build_name
        arm_obj, mesh_obj = self._build_armature()
        action_names = self.add_default_animations(arm_obj, anim_style=style)

        # Compute mesh stats before export
        depsgraph = bpy.context.evaluated_depsgraph_get()
        eval_mesh = mesh_obj.evaluated_get(depsgraph).to_mesh()
        eval_mesh.calc_loop_triangles()
        tris = len(eval_mesh.loop_triangles)
        verts = len(eval_mesh.vertices)
        mesh_obj.evaluated_get(depsgraph).to_mesh_clear()
        bone_count = len(arm_obj.data.bones)

        # Ensure output directory exists
        out_path = os.path.abspath(filepath)
        os.makedirs(os.path.dirname(out_path), exist_ok=True)

        # Reset pose to rest before export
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

        size_bytes = os.path.getsize(out_path)
        info = {
            "name": self.name,
            "filepath": out_path,
            "bytes": size_bytes,
            "kb": round(size_bytes / 1024.0, 1),
            "tris": tris,
            "verts": verts,
            "bones": bone_count,
            "actions": action_names,
        }
        print(f"[hero_builder] Exported {info['name']}: {info['kb']} KB | {tris} tris | {verts} verts | {bone_count} bones | actions={action_names}")
        return info
