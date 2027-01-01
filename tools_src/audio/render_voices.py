"""Pre-render every spoken line of LAST SIGNAL with Kokoro-82M (Apache-2.0), offline.

Lines come from dump_voice_lines.gd (radio nodes and recordings, run through Godot)
plus the literal AudioManager.speak("...", "...") calls in scripts/. Each line is
written to assets/voice/<md5(text)[:12]>.ogg, the key AudioManager.speak() looks up.

Run with the Kokoro venv (kokoro-onnx, soundfile, numpy):
  tools/kokoro/venv/Scripts/python.exe tools_src/audio/render_voices.py
Model files: KOKORO_DIR (default tools/kokoro/model). Godot: GODOT (default tools/ console exe).
Lines already rendered are skipped; files no longer used are deleted.
"""
import glob
import hashlib
import json
import os
import re
import subprocess

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "voice")
MODEL = os.environ.get("KOKORO_DIR", os.path.join(ROOT, "tools", "kokoro", "model"))
GODOT = os.environ.get("GODOT", os.path.join(ROOT, "tools", "Godot_v4.8-stable_win64_console.exe"))
SR = 24000

# The first call on 88.4 is Mira's voice (LAST SIGNAL II reveals it): a girl whispering
# into a station transmitter, not ECHO.
FIRST_SIGNAL = re.compile(r"can anyone hear me\? please hurry\. i'm still here", re.I)

# (speaker match, voice, speed, treatment); first hit wins, then the profile table.
BY_SPEAKER = [
    ("108", "bf_emma", 0.9, "tape"),
    ("DISTORTED", "bf_emma", 0.9, "far_radio"),
    ("OKAFOR", "bf_emma", 0.92, "radio"),
    ("HALE", "bm_daniel", 0.95, "tape"),
    ("LAB CHANNEL", "bm_lewis", 0.95, "tape"),
    ("SPEAKERS", "af_heart", 0.92, "pa"),
    ("ECHO", "af_heart", 0.92, "soft_radio"),
    ("VOICE", "af_heart", 0.92, "soft_radio"),
]
BY_PROFILE = {
    "ai": ("af_heart", 0.92, "soft_radio"),
    "okafor": ("bf_emma", 0.92, "radio"),
    "scientist": ("bm_daniel", 0.95, "tape"),
    "unknown": ("am_onyx", 0.82, "deep_radio"),
}
SPEAK_RE = re.compile(r'AudioManager\.speak\(("(?:[^"\\]|\\.)*"),\s*"(\w+)"\)')


def cast_for(speaker, profile, text):
    if FIRST_SIGNAL.search(text):
        return "af_bella", 0.9, "far_radio"
    up = speaker.upper()
    for key, voice, speed, fx in BY_SPEAKER:
        if key in up:
            return voice, speed, fx
    return BY_PROFILE.get(profile, BY_PROFILE["ai"])


def key_for(text):
    return hashlib.md5(text.encode("utf-8")).hexdigest()[:12]


def spoken(text):
    text = re.sub(r"\[[^\]]*\]", " ", text)
    return re.sub(r"\s+", " ", text.replace("—", ", ")).strip()


def band(x, lo, hi):
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    mask = np.clip((f - lo * 0.7) / (lo * 0.3 + 1e-9), 0, 1) * np.clip((hi * 1.3 - f) / (hi * 0.3), 0, 1)
    return np.fft.irfft(np.fft.rfft(x) * mask, n)


def hiss(n, level, rng):
    return band(rng.standard_normal(n), 1500, 7000) * level


def room(x, wet, ms=(23, 37, 53, 71), decay=0.5):
    out = x.copy()
    for i, d in enumerate(ms):
        s = int(SR * d / 1000)
        out[s:] += x[:-s] * wet * decay ** i
    return out


def treat(x, fx, rng):
    if fx == "soft_radio":
        x = room(band(x, 140, 7800), 0.12) + hiss(len(x), 0.002, rng)
    elif fx == "radio":
        x = room(band(x, 220, 5200), 0.1) + hiss(len(x), 0.004, rng)
    elif fx == "far_radio":
        x = band(x, 320, 3600)
        x = np.tanh(x * 1.6) / 1.6 + hiss(len(x), 0.012, rng)
    elif fx == "deep_radio":
        x = np.interp(np.arange(0, len(x) - 1, 0.88), np.arange(len(x)), x)
        x = room(band(x, 120, 3000), 0.35, (61, 97, 149, 211), 0.6) + hiss(len(x), 0.01, rng)
    elif fx == "tape":
        x = band(x, 250, 5000)
        wow = 1 + 0.002 * np.sin(np.arange(len(x)) / SR * 2 * np.pi * 0.9)
        x = np.interp(np.cumsum(wow) - 1, np.arange(len(x)), x)
        x = np.tanh(x * 1.3) / 1.3 + hiss(len(x), 0.006, rng)
    elif fx == "pa":
        x = room(band(x, 400, 3400), 0.4, (83, 131, 197, 263), 0.6)
    return x


def normalize(x):
    x = x * (0.1 / (np.sqrt(np.mean(x ** 2)) + 1e-9))
    peak = np.max(np.abs(x))
    if peak > 0.89:
        x = x * (0.89 / peak)
    fade = int(SR * 0.01)
    x[:fade] *= np.linspace(0, 1, fade)
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


def collect():
    out = subprocess.run([GODOT, "--headless", "--path", ROOT, "--script", "res://tools_src/audio/dump_voice_lines.gd"],
                         capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
    dumped = json.loads(next(l for l in out.splitlines() if l.startswith("VOICE_JSON "))[11:])
    lines = {}
    for d in dumped:
        if spoken(d["text"]):
            lines.setdefault(key_for(d["text"]), (d["speaker"], d["profile"], d["text"]))
    for path in glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True):
        src = open(path, encoding="utf-8").read()
        for m in SPEAK_RE.finditer(src):
            text = json.loads(m.group(1))
            lines.setdefault(key_for(text), ("", m.group(2), text))
    # The ending's reply is built from two variants (scripts/ending/ending.gd).
    for second in ("He thinks he knows the truth.", "He still doesn't know the truth."):
        text = "The first phase is complete. " + second
        lines.setdefault(key_for(text), ("REPLY — 108.0", "okafor", text))
    return lines


def write_ogg(path, x):
    data = x.astype(np.float32)
    # libsndfile's Vorbis encoder can crash on large single writes: stream in blocks.
    with sf.SoundFile(path, "w", SR, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(data), 8192):
            f.write(data[i:i + 8192])


def main():
    os.makedirs(OUT, exist_ok=True)
    lines = collect()
    kokoro = Kokoro(os.path.join(MODEL, "kokoro-v1.0.onnx"), os.path.join(MODEL, "voices-v1.0.bin"))
    made = 0
    for key, (speaker, profile, text) in sorted(lines.items()):
        path = os.path.join(OUT, key + ".ogg")
        if os.path.exists(path):
            continue
        voice, speed, fx = cast_for(speaker, profile, text)
        audio, sr = kokoro.create(spoken(text), voice=voice, speed=speed, lang="en-gb" if voice[0] == "b" else "en-us")
        assert sr == SR, sr
        rng = np.random.default_rng(int(key, 16) % (2 ** 32))
        write_ogg(path, normalize(treat(np.asarray(audio, dtype=np.float64), fx, rng)))
        made += 1
        print(f"{key} {voice:10s} {fx:10s} {speaker or profile}: {text[:60]}")
    for path in glob.glob(os.path.join(OUT, "*.ogg")):
        if os.path.basename(path)[:-4] not in lines:
            os.remove(path)
            if os.path.exists(path + ".import"):
                os.remove(path + ".import")
    print(f"{len(lines)} lines, {made} rendered now")


if __name__ == "__main__":
    main()
