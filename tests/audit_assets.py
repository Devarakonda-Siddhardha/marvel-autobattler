#!/usr/bin/env python3
"""Asset integrity audit for Marvel Autobattler."""

import json
import os
import struct
import sys
import wave
from pathlib import Path

ROOT = Path("/home/antigravity/marvel_autobattler")

HERO_IDS = [
    "iron_man", "captain_america", "thor", "hulk", "spider_man",
    "doctor_strange", "scarlet_witch", "wolverine", "black_panther", "storm",
]
VILLAIN_IDS = [
    "thanos", "loki", "magneto", "doctor_doom", "ultron", "venom",
]
MINION_IDS = ["minion_drone"]
ALL_UNIT_IDS = HERO_IDS + VILLAIN_IDS + MINION_IDS
ARENA_MODELS = ["arena_tile", "arena_pedestal"]

UI_IMAGES = [
    "assets/ui/title_bg.png",
    "assets/ui/app_icon.png",
]

REQUIRED_WAVS = [
    "bgm_prep.wav",
    "bgm_combat.wav",
    "ui_click.wav",
    "shop_buy.wav",
    "shop_reroll.wav",
    "unit_sell.wav",
    "unit_place.wav",
    "unit_merge.wav",
    "level_up.wav",
    "round_start.wav",
    "victory.wav",
    "defeat.wav",
    "hit_melee.wav",
    "hit_energy.wav",
    "ability_beam.wav",
    "ability_thunder.wav",
    "ability_slam.wav",
    "ability_mystic.wav",
    "ability_snap.wav",
    "unit_ko.wav",
]


def check_glb(path: Path) -> tuple[bool, str]:
    if not path.exists():
        return False, "MISSING"
    size = path.stat().st_size
    if size < 20:
        return False, f"TOO SMALL ({size} bytes)"
    with open(path, "rb") as f:
        header = f.read(12)
        magic, version, length = struct.unpack("<4sII", header)
        if magic != b"glTF":
            return False, f"INVALID MAGIC ({magic!r})"
        if version != 2:
            return False, f"UNEXPECTED VERSION ({version})"
        if length != size:
            return False, f"LENGTH MISMATCH (header={length}, file={size})"
        chunk_header = f.read(8)
        if len(chunk_header) < 8:
            return False, "TRUNCATED JSON CHUNK"
        chunk_len, chunk_type = struct.unpack("<I4s", chunk_header)
        if chunk_type != b"JSON":
            return False, f"FIRST CHUNK NOT JSON ({chunk_type!r})"
        json_bytes = f.read(chunk_len)
        try:
            gltf = json.loads(json_bytes.decode("utf-8"))
        except Exception as e:
            return False, f"INVALID JSON ({e})"
        meshes = len(gltf.get("meshes", []))
        nodes = len(gltf.get("nodes", []))
        mats = len(gltf.get("materials", []))
        anims = len(gltf.get("animations", []))
        if meshes == 0:
            return False, "NO MESHES IN GLB"
        return True, f"OK ({size}B, meshes={meshes}, nodes={nodes}, mats={mats}, anims={anims})"


def check_png(path: Path) -> tuple[bool, str]:
    if not path.exists():
        return False, "MISSING"
    size = path.stat().st_size
    if size < 24:
        return False, f"TOO SMALL ({size} bytes)"
    with open(path, "rb") as f:
        sig = f.read(8)
        if sig != b"\x89PNG\r\n\x1a\n":
            return False, f"INVALID PNG SIGNATURE ({sig!r})"
        ihdr_len = struct.unpack(">I", f.read(4))[0]
        ihdr_type = f.read(4)
        if ihdr_type != b"IHDR":
            return False, f"MISSING IHDR ({ihdr_type!r})"
        width, height = struct.unpack(">II", f.read(8))
        if width <= 0 or height <= 0:
            return False, f"INVALID DIMENSIONS ({width}x{height})"
        return True, f"OK ({size}B, {width}x{height})"


def check_wav(path: Path) -> tuple[bool, str]:
    if not path.exists():
        return False, "MISSING"
    size = path.stat().st_size
    if size < 44:
        return False, f"TOO SMALL ({size} bytes)"
    try:
        with wave.open(str(path), "rb") as wf:
            ch = wf.getnchannels()
            sw = wf.getsampwidth()
            fr = wf.getframerate()
            nf = wf.getnframes()
            if nf == 0:
                return False, "ZERO FRAMES"
            dur = nf / float(fr) if fr else 0.0
            return True, f"OK ({size}B, {ch}ch, {sw*8}bit, {fr}Hz, {dur:.2f}s)"
    except Exception as e:
        return False, f"INVALID WAV ({e})"


def main() -> int:
    section = sys.argv[1] if len(sys.argv) > 1 else "all"
    failures = []

    if section in ("all", "models", "heroes"):
        print("=== HERO & ARENA MODELS ===")
        for mid in HERO_IDS + ARENA_MODELS:
            p = ROOT / "assets/models" / f"{mid}.glb"
            ok, msg = check_glb(p)
            print(f"  [{'PASS' if ok else 'FAIL'}] {p.relative_to(ROOT)}: {msg}")
            if not ok:
                failures.append((str(p.relative_to(ROOT)), msg))

    if section in ("all", "models", "villains"):
        print("=== VILLAIN & MINION MODELS ===")
        for mid in VILLAIN_IDS + MINION_IDS:
            p = ROOT / "assets/models" / f"{mid}.glb"
            ok, msg = check_glb(p)
            print(f"  [{'PASS' if ok else 'FAIL'}] {p.relative_to(ROOT)}: {msg}")
            if not ok:
                failures.append((str(p.relative_to(ROOT)), msg))

    if section in ("all", "art", "portraits"):
        print("=== PORTRAITS & UI ART ===")
        for uid in ALL_UNIT_IDS:
            p = ROOT / "assets/portraits" / f"{uid}.png"
            ok, msg = check_png(p)
            print(f"  [{'PASS' if ok else 'FAIL'}] {p.relative_to(ROOT)}: {msg}")
            if not ok:
                failures.append((str(p.relative_to(ROOT)), msg))
        for rel in UI_IMAGES:
            p = ROOT / rel
            ok, msg = check_png(p)
            print(f"  [{'PASS' if ok else 'FAIL'}] {rel}: {msg}")
            if not ok:
                failures.append((rel, msg))

    if section in ("all", "art", "audio"):
        print("=== AUDIO WAVS ===")
        for wname in REQUIRED_WAVS:
            p = ROOT / "assets/audio" / wname
            ok, msg = check_wav(p)
            print(f"  [{'PASS' if ok else 'FAIL'}] {p.relative_to(ROOT)}: {msg}")
            if not ok:
                failures.append((str(p.relative_to(ROOT)), msg))

    print(f"\nSUMMARY: {len(failures)} failures")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
