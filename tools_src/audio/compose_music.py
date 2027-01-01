"""Original soundtrack for LAST SIGNAL, synthesized from scratch.

Sparse, warm piano over soft pads with a long hall reverb — in the spirit of
calm ambient game scores, but every note here is composed by this script.
Run:  python tools_src/audio/compose_music.py   (needs numpy and soundfile)
Writes assets/music/*.ogg
"""
import os
import numpy as np
import soundfile as sf

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music")


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# --- Instruments ---------------------------------------------------------------

def piano(rng, midi, dur, vel):
    """Additive piano: slightly inharmonic partials, two detuned strings,
    two-stage decay, a soft hammer thump. Returns a mono buffer."""
    f0 = midi_hz(midi)
    ring = dur + 1.8
    n = int(SR * ring)
    t = np.arange(n) / SR
    out = np.zeros(n)
    b = 0.0003 + 0.00002 * max(0, midi - 60)
    bright = 0.55 + 0.45 * vel
    for k in range(1, 11):
        fk = k * f0 * np.sqrt(1 + b * k * k)
        if fk > 9000:
            break
        amp = (1.0 / k ** 1.25) * (bright ** (k - 1))
        decay = 0.45 + 0.38 * k + f0 / 700.0
        for cents in (-0.9, 0.9):
            f = fk * 2 ** (cents / 1200)
            out += amp * 0.5 * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.283)) * np.exp(-t * decay)
    env = (0.4 * np.exp(-t * 6.0) + 0.6) * np.minimum(1.0, t / 0.006)
    # Key release: a quick but soft damper fade after the written duration.
    rel_start = int(SR * dur)
    if rel_start < n:
        env[rel_start:] *= np.exp(-(t[rel_start:] - dur) * 5.0)
    out *= env
    thump = rng.standard_normal(int(SR * 0.03)) * np.exp(-np.arange(int(SR * 0.03)) / SR * 180)
    out[: thump.size] += np.convolve(thump, np.ones(24) / 24, mode="same") * 0.05
    return out * vel


def pad(rng, midis, dur, level):
    """Soft chord pad: rounded harmonics, slow swell, gentle vibrato."""
    n = int(SR * (dur + 2.5))
    t = np.arange(n) / SR
    out = np.zeros(n)
    for m in midis:
        f = midi_hz(m)
        vib = 1 + 0.0015 * np.sin(2 * np.pi * (0.2 + rng.uniform(0, 0.1)) * t)
        for k, a in ((1, 1.0), (2, 0.28), (3, 0.1), (4, 0.04)):
            out += a * np.sin(2 * np.pi * f * k * vib * t + rng.uniform(0, 6.283))
    attack = np.minimum(1.0, t / 1.8)
    release = np.clip((dur + 2.5 - t) / 2.5, 0, 1)
    return out * attack * release * level / max(1, len(midis))


# --- Mixing helpers ----------------------------------------------------------------

def add(buf, x, at, pan=0.0):
    i = int(at * SR)
    if i >= buf.shape[0]:
        return
    j = min(buf.shape[0], i + x.size)
    left = np.cos((pan + 1) * np.pi / 4)
    right = np.sin((pan + 1) * np.pi / 4)
    buf[i:j, 0] += x[: j - i] * left
    buf[i:j, 1] += x[: j - i] * right


def lowpass_fft(x, cutoff):
    spec = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(x.shape[0], 1 / SR)
    spec *= (1.0 / np.sqrt(1 + (f / cutoff) ** 4))[:, None]
    return np.fft.irfft(spec, n=x.shape[0], axis=0)


def reverb(x, seconds=4.2, wet=0.42, rng=None):
    """Hall reverb: convolution with decaying, darkening stereo noise."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    irs = []
    for ch in range(2):
        noise = rng.standard_normal(n)
        # Darker tail: progressively smooth the noise.
        smooth = np.convolve(noise, np.ones(6) / 6, mode="same")
        mix = np.exp(-t * 1.2)
        ir = (noise * mix + smooth * (1 - mix)) * np.exp(-t * 6.9 / seconds)
        ir[: int(SR * 0.012)] = 0
        irs.append(ir / np.sqrt(np.sum(ir ** 2)))
    size = 1 << int(np.ceil(np.log2(x.shape[0] + n)))
    out = np.zeros((x.shape[0] + n, 2))
    for ch in range(2):
        spec = np.fft.rfft(x[:, ch], size) * np.fft.rfft(irs[ch], size)
        out[:, ch] = np.fft.irfft(spec, size)[: x.shape[0] + n]
    dry = np.zeros_like(out)
    dry[: x.shape[0]] = x
    return dry * (1 - wet * 0.5) + out * wet


def write_ogg(path, buf):
    # libsndfile's Vorbis encoder crashes on very large single writes: stream in blocks.
    data = np.ascontiguousarray(buf.astype(np.float32))
    with sf.SoundFile(path, "w", SR, data.shape[1], format="OGG", subtype="VORBIS") as f:
        for i in range(0, data.shape[0], 8192):
            f.write(data[i:i + 8192])


def finish(buf, rng, name, wet=0.42, cutoff=6500):
    buf = lowpass_fft(buf, cutoff)
    buf = reverb(buf, wet=wet, rng=rng)
    # Trim trailing silence, fade the very end, normalize to -1.5 dBFS peak.
    peak = np.max(np.abs(buf)) + 1e-9
    buf = buf / peak * 0.84
    tail = int(SR * 3.0)
    buf[-tail:] *= np.linspace(1, 0, tail)[:, None]
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".ogg")
    write_ogg(path, buf)
    print(f"{name}: {buf.shape[0] / SR:.0f}s -> {os.path.getsize(path) / 1e6:.1f} MB")


# --- Composition --------------------------------------------------------------------

# The LAST SIGNAL theme: one phrase per chord of the D major progression
# (Dmaj9 - Bm7 - Gmaj7 - A6), as (midi note, beats). Heard on the menu, it returns
# near the end of the game and over the credits.
THEME = [
    [(78, 3), (76, 1), (74, 2), (69, 2)],
    [(71, 3), (73, 1), (74, 2), (78, 2)],
    [(79, 3), (78, 1), (76, 2), (74, 2)],
    [(73, 2), (76, 2), (69, 4)],
]


def compose(name, seed, bpm, key, progression, scale, sections, wet=0.42, register=72, motif=None, cutoff=6500):
    """progression: list of chords as (root offset, intervals). scale: melody degrees.
    sections: list of (kind, repeats) with kind in intro/theme/lift/sparse/outro."""
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    chord_len = bar * 2
    total_chords = sum(r * len(progression) for _, r in sections)
    length = total_chords * chord_len + 10
    buf = np.zeros((int(SR * length), 2))
    t = 2.0
    melody_note = register
    scale_notes = [key + register - 12 + d for d in scale] + [key + register + d for d in scale] + [key + register + 12 + d for d in scale[:3]]
    for kind, repeats in sections:
        for _ in range(repeats):
            for chord_i, (root, ivals) in enumerate(progression):
                base = key + root + 48
                chord = [base + i for i in ivals]
                # Pad under everything except the sparse parts.
                if kind != "sparse":
                    add(buf, pad(rng, [c + 12 for c in chord[:3]], chord_len, 0.16 if kind != "intro" else 0.22), t)
                # Bass note, held.
                if kind not in ("intro",):
                    add(buf, piano(rng, base - 12, chord_len * 0.9, 0.42), t, -0.25)
                # Broken chord, slow and irregular.
                if kind in ("theme", "lift", "outro"):
                    steps = [0, 1.5, 3, 4.5, 6] if kind != "outro" else [0, 3]
                    for s_i, s in enumerate(steps):
                        if rng.random() < (0.85 if kind == "lift" else 0.7):
                            note = chord[(s_i + (1 if kind == "lift" else 0)) % len(chord)] + 12
                            add(buf, piano(rng, note, beat * 2.2, 0.26 + rng.uniform(0, 0.06)), t + s * beat + rng.uniform(0, 0.02), -0.1 + 0.05 * s_i)
                if kind == "intro":
                    add(buf, piano(rng, chord[1] + 12, chord_len * 0.8, 0.22), t + beat * 2, 0.1)
                # The written theme, when this piece carries it.
                if motif and kind in ("theme", "lift", "intro", "outro"):
                    phrase = motif[chord_i % len(motif)]
                    pos = 0.0
                    up = 12 if kind == "lift" and chord_i % 2 == 1 else 0
                    # Keep the raised line below ~C6: higher piano notes sounded shrill and metallic.
                    if max(n for n, _ in phrase) + up > 84:
                        up = 0
                    soft = {"intro": 0.35, "outro": 0.4}.get(kind, 0.62)
                    for note, beats in phrase:
                        add(buf, piano(rng, note + up, beat * beats, soft + rng.uniform(0, 0.05)), t + pos * beat + rng.uniform(0, 0.015), 0.15)
                        if kind == "lift":
                            add(buf, piano(rng, note + up - 12, beat * beats, 0.3), t + pos * beat + 0.012, -0.05)
                        pos += beats
                # Melody: long notes that walk near the last one, lots of rests.
                elif kind in ("theme", "lift", "sparse"):
                    pos = 0.0
                    while pos < 8:
                        if rng.random() < (0.32 if kind == "sparse" else 0.2):
                            pos += rng.choice([1, 2])
                            continue
                        chord_tones = [n for n in scale_notes if (n - base) % 12 in [i % 12 for i in ivals]]
                        pool = chord_tones if pos in (0, 4) and chord_tones else scale_notes
                        near = sorted(pool, key=lambda n: abs(n - melody_note) + rng.uniform(0, 3))
                        melody_note = near[0] if rng.random() < 0.6 else near[min(2, len(near) - 1)]
                        if kind == "lift":
                            melody_note = max(melody_note, key + register + 2)
                        length_beats = rng.choice([1.5, 2, 3, 4], p=[0.2, 0.35, 0.25, 0.2])
                        vel = 0.55 + rng.uniform(0, 0.15) + (0.08 if kind == "lift" else 0)
                        add(buf, piano(rng, melody_note, beat * length_beats, vel), t + pos * beat + rng.uniform(0, 0.03), 0.15)
                        # An octave echo now and then, the way a pianist doubles a line.
                        if kind == "lift" and rng.random() < 0.3:
                            add(buf, piano(rng, melody_note - 12, beat * length_beats, vel * 0.4), t + pos * beat + 0.01, -0.05)
                        pos += length_beats
                if kind == "outro":
                    add(buf, piano(rng, chord[-1] + 24, chord_len, 0.3), t + beat * 5, 0.2)
                t += chord_len
    buf = buf[: int(SR * (t + 6))]
    finish(buf, rng, name, wet=wet, cutoff=cutoff)


MAJOR_PENTA = [0, 2, 4, 7, 9]
MINOR_PENTA = [0, 3, 5, 7, 10]
MAJOR = [0, 2, 4, 5, 7, 9, 11]
AEOLIAN = [0, 2, 3, 5, 7, 8, 10]

if __name__ == "__main__":
    # "Kestrel" — main menu: hopeful, a little lonely. D major.
    KESTREL_CHORDS = [(0, [0, 4, 7, 11, 14]), (9, [0, 3, 7, 10]), (7, [0, 4, 7, 11]), (9, [0, 4, 7, 9])]
    compose("kestrel", 11, 62, 2, KESTREL_CHORDS,
            MAJOR_PENTA, [("intro", 1), ("theme", 1), ("sparse", 1), ("theme", 1), ("lift", 1), ("outro", 1)], motif=THEME)
    # "Kestrel (Reprise)" — the theme again, slower and fuller: the finale and the credits.
    compose("kestrel_reprise", 53, 54, 2, KESTREL_CHORDS,
            MAJOR_PENTA, [("intro", 1), ("theme", 1), ("lift", 2), ("theme", 1), ("outro", 1)], wet=0.5, motif=THEME, cutoff=4800)
    # "Fog" — the island at night: sparse and searching. E minor.
    compose("fog", 23, 56, 4,
            [(0, [0, 3, 7, 10, 14]), (8, [0, 4, 7, 11]), (3, [0, 4, 7, 9]), (10, [0, 4, 7, 14])],
            MINOR_PENTA, [("intro", 1), ("sparse", 2), ("theme", 1), ("sparse", 1), ("outro", 1)], wet=0.5)
    # "Beneath" — the facility: low, patient, uneasy. A minor.
    compose("beneath", 37, 50, 9,
            [(0, [0, 3, 7]), (8, [0, 4, 7, 11]), (5, [0, 3, 7, 10, 14]), (7, [0, 5, 7, 10])],
            AEOLIAN, [("intro", 1), ("sparse", 2), ("theme", 1), ("outro", 1)], wet=0.55, register=64)
    # "Dawn" — endings and credits: warm and open. F major.
    compose("dawn", 41, 66, 5,
            [(0, [0, 4, 7, 11]), (7, [0, 4, 7, 9]), (2, [0, 3, 7, 10]), (10, [0, 4, 7, 11, 14])],
            MAJOR, [("intro", 1), ("theme", 2), ("lift", 2), ("outro", 1)], wet=0.45)
