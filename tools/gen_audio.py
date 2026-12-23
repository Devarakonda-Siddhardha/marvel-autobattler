#!/usr/bin/env python3
"""Procedural 16-bit PCM WAV synthesizer for Marvel Autobattler (zero dependencies)."""

import array
import math
import os
import random
import wave

OUT_DIR = "/home/antigravity/marvel_autobattler/assets/audio"
SR = 22050  # 22.05 kHz mono 16-bit PCM: crisp, lightweight for Android APK


def write_wav(filename: str, samples: list[float], gain: float = 0.88):
    """Normalize safely and write 16-bit mono PCM WAV."""
    os.makedirs(OUT_DIR, exist_ok=True)
    peak = max((abs(s) for s in samples), default=1.0)
    scale = (32767.0 * gain / peak) if peak > 1.0 else (32767.0 * gain)
    pcm = array.array("h", (max(-32768, min(32767, int(s * scale))) for s in samples))
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    kb = os.path.getsize(path) / 1024.0
    print(f"Generated {path} ({len(samples)/SR:.2f}s, {kb:.1f} KB)")


def midi_to_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def osc_sine(phase: float) -> float:
    return math.sin(2.0 * math.pi * phase)


def osc_tri(phase: float) -> float:
    p = phase % 1.0
    return 4.0 * abs(p - 0.5) - 1.0


def osc_saw(phase: float) -> float:
    return 2.0 * (phase % 1.0) - 1.0


def osc_square(phase: float, duty: float = 0.5) -> float:
    return 1.0 if (phase % 1.0) < duty else -1.0


def env_ad(t: float, attack: float, decay: float) -> float:
    if t < 0.0:
        return 0.0
    if t < attack:
        return t / max(attack, 1e-6)
    return math.exp(-(t - attack) / max(decay, 1e-6))


def lowpass(samples: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * max(cutoff_hz, 20.0))
    dt = 1.0 / SR
    alpha = dt / (rc + dt)
    out = [0.0] * len(samples)
    y = 0.0
    for i, x in enumerate(samples):
        y += alpha * (x - y)
        out[i] = y
    return out


def make_seamless_loop(samples: list[float], xfade_sec: float = 0.12) -> list[float]:
    n = len(samples)
    xf = min(int(xfade_sec * SR), n // 8)
    for i in range(xf):
        t = i / xf
        # Smoothly blend tail into head so loop boundary is click-free
        samples[i] = samples[i] * t + samples[n - xf + i] * (1.0 - t)
    return samples[: n - xf]


# ---------------------------------------------------------------------------
# Background Music Loops (~16s seamless)
# ---------------------------------------------------------------------------

def gen_bgm_prep():
    """Heroic tactical synth pulse (~16s seamless loop at 120 BPM, 8 bars)."""
    bpm = 120.0
    beat = 60.0 / bpm  # 0.5s
    total_beats = 32   # 16.0s
    xfade_sec = 0.15
    dur = total_beats * beat + xfade_sec
    n = int(dur * SR)
    buf = [0.0] * n

    # Heroic D minor -> Bb -> C -> A7 / Dm progression (2 bars each)
    chords = [
        (50, [62, 65, 69]),  # Dm
        (46, [58, 62, 65]),  # Bb
        (48, [60, 64, 67]),  # C
        (50, [62, 65, 69]),  # Dm
    ]
    arp_pattern = [0, 1, 2, 1, 0, 2, 1, 2]
    rng = random.Random(42)

    for i in range(n):
        t = i / SR
        beat_pos = (t / beat) % total_beats
        bar = int(beat_pos // 4)
        chord_idx = (bar // 2) % len(chords)
        bass_midi, triad = chords[chord_idx]

        # Warm pulsing bass on eighth notes
        eighth_pos = (beat_pos * 2.0) % 1.0
        bass_env = env_ad(eighth_pos * (beat * 0.5), 0.008, 0.14)
        bf = midi_to_hz(bass_midi - 12)
        bass = (0.65 * osc_sine(bf * t) + 0.35 * osc_tri(bf * t)) * bass_env * 0.42

        # Soft tactical pad chord
        pad = 0.0
        for m in triad:
            f = midi_to_hz(m)
            pad += osc_sine(f * t) * 0.11 + osc_tri(f * 1.002 * t) * 0.05

        # Crisp arpeggiator on 16th/8th pulse
        step = int(beat_pos * 2.0) % len(arp_pattern)
        note_m = triad[arp_pattern[step]] + 12
        arp_env = env_ad(eighth_pos * (beat * 0.5), 0.005, 0.09)
        af = midi_to_hz(note_m)
        arp = (0.7 * osc_tri(af * t) + 0.3 * osc_sine(af * 2.0 * t)) * arp_env * 0.18

        # Subtle electronic tick/hi-hat on offbeats
        tick = 0.0
        if eighth_pos < 0.08:
            tick = (rng.random() * 2.0 - 1.0) * math.exp(-eighth_pos * 45.0) * 0.06

        buf[i] = bass + pad + arp + tick

    buf = lowpass(buf, 3400.0)
    buf = make_seamless_loop(buf, xfade_sec)
    write_wav("bgm_prep.wav", buf, gain=0.72)


def gen_bgm_combat():
    """Energetic superhero orchestral-synth battle loop (~16s seamless at 128 BPM)."""
    bpm = 128.0
    beat = 60.0 / bpm
    total_beats = 32  # 15.0s
    xfade_sec = 0.15
    dur = total_beats * beat + xfade_sec
    n = int(dur * SR)
    buf = [0.0] * n

    # Driving heroic progression: Dm -> C -> Bb -> A
    chords = [
        (50, [62, 65, 69]),
        (48, [60, 64, 67]),
        (46, [58, 62, 65]),
        (45, [57, 61, 64]),
    ]
    # Heroic brass-like melody (MIDI notes per half-beat, 0 = rest)
    melody = [
        74, 0, 74, 77, 81, 0, 79, 77,
        76, 0, 76, 79, 77, 0, 74, 72,
        70, 0, 70, 74, 77, 0, 76, 74,
        73, 0, 76, 0, 81, 0, 79, 76,
    ]
    rng = random.Random(99)

    for i in range(n):
        t = i / SR
        beat_pos = (t / beat) % total_beats
        bar = int(beat_pos // 4)
        chord_idx = (bar // 2) % len(chords)
        bass_midi, triad = chords[chord_idx]

        # Driving 16th-note synth bass
        sixteenth = (beat_pos * 4.0) % 1.0
        b_env = env_ad(sixteenth * (beat * 0.25), 0.004, 0.075)
        bf = midi_to_hz(bass_midi - 12)
        bass = (0.55 * osc_saw(bf * t) + 0.45 * osc_sine(bf * t)) * b_env * 0.34

        # Punchy kick on every beat (4-on-the-floor heroic drive)
        b_frac = beat_pos % 1.0
        kick_t = b_frac * beat
        kick = 0.0
        if kick_t < 0.14:
            kf = 140.0 * math.exp(-kick_t * 28.0) + 46.0
            kick = osc_sine(kf * kick_t) * math.exp(-kick_t * 20.0) * 0.45

        # Crisp snare on beats 2 and 4
        snare = 0.0
        if int(beat_pos) % 2 == 1 and kick_t < 0.12:
            snare = (rng.random() * 2.0 - 1.0) * math.exp(-kick_t * 28.0) * 0.22

        # Heroic brassy lead melody
        m_idx = int(beat_pos * 2.0) % len(melody)
        m_note = melody[m_idx]
        lead = 0.0
        if m_note > 0:
            m_local = ((beat_pos * 2.0) % 1.0) * (beat * 0.5)
            mf = midi_to_hz(m_note)
            m_env = env_ad(m_local, 0.012, 0.18)
            lead = (0.5 * osc_saw(mf * t) + 0.3 * osc_saw(mf * 1.004 * t) + 0.2 * osc_square(mf * 0.5 * t)) * m_env * 0.22

        # Power chord backing
        pad = 0.0
        for m in triad:
            f = midi_to_hz(m)
            pad += osc_saw(f * t) * 0.055

        buf[i] = bass + kick + snare + lead + pad

    buf = lowpass(buf, 4400.0)
    buf = make_seamless_loop(buf, xfade_sec)
    write_wav("bgm_combat.wav", buf, gain=0.76)


# ---------------------------------------------------------------------------
# UI & Economy SFX
# ---------------------------------------------------------------------------

def gen_ui_click():
    dur = 0.08
    n = int(dur * SR)
    buf = []
    for i in range(n):
        t = i / SR
        f = 1200.0 + 700.0 * math.exp(-t * 60.0)
        s = (0.7 * osc_sine(f * t) + 0.3 * osc_tri(f * 1.5 * t)) * env_ad(t, 0.002, 0.018)
        buf.append(s)
    write_wav("ui_click.wav", buf, gain=0.80)


def gen_shop_buy():
    dur = 0.26
    n = int(dur * SR)
    buf = []
    for i in range(n):
        t = i / SR
        s = 0.0
        if t < 0.12:
            s += osc_tri(midi_to_hz(76) * t) * env_ad(t, 0.004, 0.04) * 0.7
        if t >= 0.06:
            t2 = t - 0.06
            s += (osc_sine(midi_to_hz(83) * t2) + 0.4 * osc_sine(midi_to_hz(95) * t2)) * env_ad(t2, 0.004, 0.09) * 0.8
        buf.append(s)
    write_wav("shop_buy.wav", buf, gain=0.82)


def gen_shop_reroll():
    dur = 0.24
    n = int(dur * SR)
    rng = random.Random(7)
    notes = [67, 71, 74, 79]
    buf = []
    for i in range(n):
        t = i / SR
        idx = min(len(notes) - 1, int(t / 0.048))
        lt = t - idx * 0.048
        f = midi_to_hz(notes[idx])
        s = osc_tri(f * t) * env_ad(lt, 0.003, 0.035) * 0.7
        s += (rng.random() * 2.0 - 1.0) * env_ad(t, 0.01, 0.05) * 0.15
        buf.append(s)
    write_wav("shop_reroll.wav", buf, gain=0.78)


def gen_unit_sell():
    dur = 0.25
    n = int(dur * SR)
    buf = []
    for i in range(n):
        t = i / SR
        s = osc_sine(midi_to_hz(84) * t) * env_ad(t, 0.003, 0.05) * 0.65
        if t > 0.055:
            t2 = t - 0.055
            s += osc_sine(midi_to_hz(79) * t2) * env_ad(t2, 0.003, 0.08) * 0.7
        buf.append(s)
    write_wav("unit_sell.wav", buf, gain=0.80)


def gen_unit_place():
    dur = 0.18
    n = int(dur * SR)
    buf = []
    for i in range(n):
        t = i / SR
        f_thud = 180.0 * math.exp(-t * 32.0) + 65.0
        thud = osc_sine(f_thud * t) * env_ad(t, 0.003, 0.04) * 0.85
        ping = osc_sine(880.0 * t) * env_ad(t, 0.005, 0.05) * 0.25
        buf.append(thud + ping)
    write_wav("unit_place.wav", buf, gain=0.84)


def gen_unit_merge():
    """Triumphant superhero chime + harmonic shimmer for 2-star/3-star merge."""
    dur = 0.85
    n = int(dur * SR)
    notes = [(0.0, 62), (0.08, 66), (0.16, 69), (0.24, 74), (0.32, 78), (0.32, 81)]
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        s = 0.0
        for onset, m in notes:
            if t >= onset:
                lt = t - onset
                f = midi_to_hz(m)
                s += (0.65 * osc_sine(f * lt) + 0.35 * osc_tri(f * 2.0 * lt)) * env_ad(lt, 0.008, 0.28) * 0.35
        buf[i] = s
    write_wav("unit_merge.wav", buf, gain=0.88)


def gen_level_up():
    dur = 0.75
    n = int(dur * SR)
    notes = [(0.0, 60), (0.09, 64), (0.18, 67), (0.27, 72)]
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        s = 0.0
        for onset, m in notes:
            if t >= onset:
                lt = t - onset
                f = midi_to_hz(m)
                s += (0.5 * osc_saw(f * lt) + 0.5 * osc_sine(f * lt)) * env_ad(lt, 0.01, 0.25) * 0.35
        buf[i] = s
    buf = lowpass(buf, 3800.0)
    write_wav("level_up.wav", buf, gain=0.85)


def gen_round_start():
    """Heroic brass impact horn."""
    dur = 0.85
    n = int(dur * SR)
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        f1 = midi_to_hz(50)  # D3
        f2 = midi_to_hz(57)  # A3
        f3 = midi_to_hz(62)  # D4
        env = env_ad(t, 0.04, 0.35)
        horn = (0.45 * osc_saw(f1 * t) + 0.35 * osc_saw(f2 * t) + 0.3 * osc_saw(f3 * t)) * env
        boom = osc_sine((110.0 * math.exp(-t * 16.0) + 45.0) * t) * env_ad(t, 0.004, 0.14) * 0.7
        buf[i] = horn * 0.55 + boom * 0.45
    buf = lowpass(buf, 2200.0)
    write_wav("round_start.wav", buf, gain=0.88)


def gen_victory():
    """Triumphant superhero 4-note fanfare."""
    dur = 1.45
    n = int(dur * SR)
    seq = [(0.0, 62, 0.16), (0.17, 62, 0.12), (0.30, 69, 0.20), (0.52, 74, 0.75)]
    chord = [62, 66, 69, 74]
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        s = 0.0
        for onset, m, dec in seq:
            if t >= onset:
                lt = t - onset
                f = midi_to_hz(m)
                s += (0.5 * osc_saw(f * lt) + 0.5 * osc_tri(f * lt)) * env_ad(lt, 0.015, dec) * 0.4
        if t >= 0.52:
            lt = t - 0.52
            for m in chord:
                f = midi_to_hz(m)
                s += osc_sine(f * lt) * env_ad(lt, 0.03, 0.65) * 0.18
        buf[i] = s
    buf = lowpass(buf, 3600.0)
    write_wav("victory.wav", buf, gain=0.88)


def gen_defeat():
    """Dramatic descending minor cadence."""
    dur = 1.35
    n = int(dur * SR)
    seq = [(0.0, 62, 0.25), (0.28, 60, 0.25), (0.56, 58, 0.30), (0.86, 57, 0.45)]
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        s = 0.0
        for onset, m, dec in seq:
            if t >= onset:
                lt = t - onset
                f = midi_to_hz(m)
                s += (0.55 * osc_saw(f * lt) + 0.45 * osc_sine(f * 0.5 * lt)) * env_ad(lt, 0.02, dec) * 0.38
        buf[i] = s
    buf = lowpass(buf, 1800.0)
    write_wav("defeat.wav", buf, gain=0.85)


# ---------------------------------------------------------------------------
# Combat & Ability SFX
# ---------------------------------------------------------------------------

def gen_hit_melee():
    dur = 0.16
    n = int(dur * SR)
    rng = random.Random(11)
    buf = []
    for i in range(n):
        t = i / SR
        f = 175.0 * math.exp(-t * 35.0) + 52.0
        thud = osc_sine(f * t) * env_ad(t, 0.002, 0.035) * 0.85
        crack = (rng.random() * 2.0 - 1.0) * env_ad(t, 0.001, 0.018) * 0.55
        buf.append(thud + crack)
    buf = lowpass(buf, 3200.0)
    write_wav("hit_melee.wav", buf, gain=0.86)


def gen_hit_energy():
    dur = 0.20
    n = int(dur * SR)
    buf = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 1500.0 * math.exp(-t * 14.0) + 220.0
        phase += f / SR
        s = (0.6 * osc_saw(phase) + 0.4 * osc_sine(phase * 1.5)) * env_ad(t, 0.003, 0.055)
        buf.append(s)
    buf = lowpass(buf, 4200.0)
    write_wav("hit_energy.wav", buf, gain=0.82)


def gen_ability_beam():
    """High-energy repulsor / doom beam roar."""
    dur = 0.65
    n = int(dur * SR)
    rng = random.Random(21)
    buf = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 320.0 + 950.0 * math.exp(-t * 4.5) + 45.0 * math.sin(2.0 * math.pi * 24.0 * t)
        phase += f / SR
        env = env_ad(t, 0.025, 0.24)
        beam = (0.55 * osc_saw(phase) + 0.35 * osc_square(phase * 0.5)) * env
        sizzle = (rng.random() * 2.0 - 1.0) * env * 0.22
        buf.append(beam + sizzle)
    buf = lowpass(buf, 4600.0)
    write_wav("ability_beam.wav", buf, gain=0.85)


def gen_ability_thunder():
    """Electric lightning crack + deep thunder rumble."""
    dur = 0.85
    n = int(dur * SR)
    rng = random.Random(31)
    buf = []
    for i in range(n):
        t = i / SR
        crack = (rng.random() * 2.0 - 1.0) * env_ad(t, 0.002, 0.06) * 0.9
        zap = osc_saw((1800.0 * math.exp(-t * 18.0) + 180.0) * t) * env_ad(t, 0.003, 0.09) * 0.4
        rumble = (rng.random() * 2.0 - 1.0) * env_ad(max(0.0, t - 0.05), 0.04, 0.32) * 0.7
        sub = osc_sine(55.0 * t) * env_ad(t, 0.02, 0.28) * 0.45
        buf.append(crack + zap + rumble + sub)
    buf = lowpass(buf, 2600.0)
    write_wav("ability_thunder.wav", buf, gain=0.88)


def gen_ability_slam():
    """Seismic Hulk/Thanos shockwave slam."""
    dur = 0.60
    n = int(dur * SR)
    rng = random.Random(41)
    buf = []
    for i in range(n):
        t = i / SR
        f = 150.0 * math.exp(-t * 14.0) + 38.0
        boom = osc_sine(f * t) * env_ad(t, 0.003, 0.18) * 0.95
        crunch = (rng.random() * 2.0 - 1.0) * env_ad(t, 0.002, 0.11) * 0.55
        buf.append(boom + crunch)
    buf = lowpass(buf, 1600.0)
    write_wav("ability_slam.wav", buf, gain=0.90)


def gen_ability_mystic():
    """Shimmering arcane crystal sweep."""
    dur = 0.65
    n = int(dur * SR)
    buf = []
    freqs = [523.25, 659.25, 783.99, 1046.5, 1318.5]
    for i in range(n):
        t = i / SR
        vib = 1.0 + 0.025 * math.sin(2.0 * math.pi * 8.0 * t)
        s = 0.0
        for idx, base_f in enumerate(freqs):
            f = base_f * vib * (1.0 + 0.18 * t)
            s += osc_sine(f * t) * env_ad(t, 0.03 + idx * 0.02, 0.22) * 0.24
        buf.append(s)
    write_wav("ability_mystic.wav", buf, gain=0.84)


def gen_ability_snap():
    """Crisp cosmic finger snap + deep bass drop + crystalline shatter."""
    dur = 0.95
    n = int(dur * SR)
    rng = random.Random(51)
    buf = []
    for i in range(n):
        t = i / SR
        # Sharp finger-snap transient at t=0
        snap = (rng.random() * 2.0 - 1.0) * env_ad(t, 0.001, 0.012) * 1.0
        snap += osc_sine(2400.0 * t) * env_ad(t, 0.001, 0.015) * 0.6
        # Massive cosmic bass drop at t=0.04
        drop = 0.0
        if t >= 0.04:
            lt = t - 0.04
            f = 180.0 * math.exp(-lt * 6.5) + 34.0
            drop = osc_sine(f * lt) * env_ad(lt, 0.01, 0.35) * 0.95
            shimmer = (osc_sine(1760.0 * lt) + osc_sine(2637.0 * lt)) * env_ad(lt, 0.02, 0.26) * 0.25
            drop += shimmer
        buf.append(snap + drop)
    write_wav("ability_snap.wav", buf, gain=0.90)


def gen_unit_ko():
    """Power-down descending synth sweep + heavy thump."""
    dur = 0.42
    n = int(dur * SR)
    buf = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 420.0 * math.exp(-t * 6.5) + 55.0
        phase += f / SR
        s = (0.65 * osc_saw(phase) + 0.35 * osc_sine(phase * 0.5)) * env_ad(t, 0.005, 0.14)
        buf.append(s)
    buf = lowpass(buf, 1900.0)
    write_wav("unit_ko.wav", buf, gain=0.84)


def main():
    gen_bgm_prep()
    gen_bgm_combat()
    gen_ui_click()
    gen_shop_buy()
    gen_shop_reroll()
    gen_unit_sell()
    gen_unit_place()
    gen_unit_merge()
    gen_level_up()
    gen_round_start()
    gen_victory()
    gen_defeat()
    gen_hit_melee()
    gen_hit_energy()
    gen_ability_beam()
    gen_ability_thunder()
    gen_ability_slam()
    gen_ability_mystic()
    gen_ability_snap()
    gen_unit_ko()
    print("All 20 procedural audio WAVs generated successfully.")


if __name__ == "__main__":
    main()
