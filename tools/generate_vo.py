#!/usr/bin/env python3
"""Generate voice-over mp3s for every line in scripts/core/voice_lines.gd using ElevenLabs.

Usage (Windows PowerShell):
    $env:ELEVENLABS_API_KEY = "your_key"
    python tools/generate_vo.py
Output: vo_out/<unit>_<cue>_<index>.mp3  -> copy into assets/audio/vo/
Only uses stock voices already in your account; no actor voices are cloned.
"""
import json, os, re, sys, time, urllib.request, urllib.error

KEY = os.environ.get("ELEVENLABS_API_KEY", "").strip()
if not KEY:
    sys.exit("Set ELEVENLABS_API_KEY first.")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "vo_out")
os.makedirs(OUT, exist_ok=True)

# tone hint per unit -> preferred stock voice names (first one found in your account wins)
TONE = {
    "wolverine": ["Clyde", "Adam", "Josh"], "hulk": ["Arnold", "Clyde", "Adam"],
    "thanos": ["Arnold", "Adam", "Clyde"], "thor": ["Brian", "Adam", "Josh"],
    "captain_america": ["Josh", "Brian", "Adam"], "iron_man": ["Charlie", "Liam", "Josh"],
    "spider_man": ["Charlie", "Liam", "Josh"], "doctor_strange": ["George", "Daniel", "Brian"],
    "black_panther": ["Daniel", "George", "Brian"], "loki": ["Daniel", "George", "Liam"],
    "magneto": ["George", "Daniel", "Brian"], "doctor_doom": ["Arnold", "Brian", "Adam"],
    "ultron": ["Callum", "Clyde", "Adam"], "venom": ["Clyde", "Arnold", "Adam"],
    "scarlet_witch": ["Alice", "Matilda", "Rachel"], "storm": ["Alice", "Matilda", "Rachel"],
    "minion_drone": ["Callum", "Charlie", "Liam"],
}

def api(path, data=None):
    req = urllib.request.Request("https://api.elevenlabs.io" + path,
        data=json.dumps(data).encode() if data else None,
        headers={"xi-api-key": KEY, "Content-Type": "application/json"})
    return urllib.request.urlopen(req, timeout=120).read()

voices = json.loads(api("/v1/voices"))["voices"]
by_name = {v["name"].split(" - ")[0].strip(): v["voice_id"] for v in voices}
fallback = [v["voice_id"] for v in voices]
print(f"{len(voices)} voices available")

def voice_for(unit):
    for n in TONE.get(unit, []):
        if n in by_name:
            return by_name[n]
    return fallback[hash(unit) % len(fallback)]

src = open(os.path.join(ROOT, "scripts/core/voice_lines.gd"), encoding="utf-8").read()
body = src[src.index("const LINES"):src.index("static func")]
unit = cue = None
jobs = []
for ln in body.splitlines():
    m = re.match(r'\t"(\w+)": \{', ln)
    if m: unit = m.group(1); continue
    m = re.match(r'\t\t"(\w+)": \[(.*)\],', ln)
    if m and unit:
        for i, t in enumerate(re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(2))):
            jobs.append((unit, m.group(1), i, t))
print(len(jobs), "lines,", sum(len(j[3]) for j in jobs), "characters")

for unit, cue, i, text in jobs:
    path = os.path.join(OUT, f"{unit}_{cue}_{i}.mp3")
    if os.path.exists(path): continue
    try:
        audio = api(f"/v1/text-to-speech/{voice_for(unit)}?output_format=mp3_44100_96",
            {"text": text, "model_id": "eleven_multilingual_v2",
             "voice_settings": {"stability": 0.4, "similarity_boost": 0.8, "style": 0.5}})
        open(path, "wb").write(audio)
        print("ok ", os.path.basename(path), "-", text)
    except urllib.error.HTTPError as e:
        print("ERR", unit, cue, i, e.code, e.read()[:200])
    time.sleep(0.3)
print("Done. Zip the vo_out folder and send it to me (or copy into assets/audio/vo/).")
