"""Sound effects for LAST SIGNAL, synthesized with numpy.
Run:  python tools_src/audio/make_sfx.py   ->  assets/sfx/*.ogg
"""
import os
import numpy as np
from compose_music import SR, piano, reverb, lowpass_fft, write_ogg, THEME, midi_hz

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sfx")
rng = np.random.default_rng(2037)


def t_of(seconds):
    return np.arange(int(SR * seconds)) / SR


def onepole(x, k):
    """Cheap smoothing filter, vectorised via cumulative exponential weights over blocks."""
    y = np.empty_like(x)
    acc = 0.0
    for i in range(0, x.size, 4096):
        seg = x[i:i + 4096]
        out = np.empty_like(seg)
        for j, v in enumerate(seg):
            acc += (v - acc) * k
            out[j] = acc
        y[i:i + 4096] = out
    return y


def save(name, mono, stereo_width=0.0, rev=None, peak=0.8, loop=False):
    x = np.stack([mono, mono], axis=1)
    if stereo_width > 0:
        d = int(SR * 0.011 * stereo_width)
        x[d:, 1] = mono[:-d] if d else mono
    if rev is not None:
        x = reverb(x, seconds=rev[0], wet=rev[1], rng=rng)
        if loop:
            # Wrap the reverb tail back onto the start so the loop is seamless.
            n = mono.size
            tail = x[n:]
            x = x[:n].copy()
            x[: tail.shape[0]] += tail[: n]
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    if not loop:
        fade = min(int(SR * 0.05), x.shape[0] // 4)
        x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    os.makedirs(OUT, exist_ok=True)
    write_ogg(os.path.join(OUT, name + ".ogg"), x)


def seamless(x, fade_s=0.5):
    f = int(SR * fade_s)
    head = x[:f].copy()
    body = x[: x.size - f].copy()
    w = np.linspace(0, 1, f)
    body[:f] = head * w + x[x.size - f:] * (1 - w)
    return body


# --- Ambience one-shots ------------------------------------------------------------------

def foghorn():
    t = t_of(6.5)
    env = np.clip(t / 0.6, 0, 1) * np.clip((4.2 - t) / 1.2, 0, 1) ** 1.5
    tone = np.zeros_like(t)
    for f, a in ((92.5, 1.0), (185, 0.5), (138.6, 0.55), (277, 0.2), (370, 0.1)):
        tone += a * np.sin(2 * np.pi * f * t * (1 + 0.002 * np.sin(2 * np.pi * 0.7 * t)))
    breath = lowpass_fft(rng.standard_normal((t.size, 1)), 400)[:, 0] * 0.15
    save("foghorn", (tone + breath) * env, 0.6, rev=(5.0, 0.6), peak=0.7)


def thunder(i):
    length = 7.0 + i
    t = t_of(length)
    x = rng.standard_normal(t.size)
    x = lowpass_fft(x[:, None], 180 + 60 * i)[:, 0]
    crack = lowpass_fft(rng.standard_normal((int(SR * 0.4), 1)), 2500)[:, 0] * np.exp(-t_of(0.4) * 9)
    env = np.exp(-t * (0.55 - 0.05 * i))
    # Rolling rumble: a few secondary swells.
    for k in range(3 + i):
        c = rng.uniform(0.6, length - 2.0)
        env += 0.6 * np.exp(-((t - c) ** 2) / (2 * rng.uniform(0.2, 0.6) ** 2))
    x *= env * np.clip(t / 0.05, 0, 1)
    x[: crack.size] += crack * (1.2 if i == 0 else 0.6)
    save(f"thunder_{i + 1}", x, 0.8, rev=(3.0, 0.35), peak=0.85)


def creak(i):
    t = t_of(1.4 + 0.3 * i)
    f = 180 + 80 * np.sin(2 * np.pi * (0.6 + 0.2 * i) * t) + 40 * t
    phase = np.cumsum(f) / SR
    # Stick-slip: a buzzy pulse train with jittered amplitude.
    pulse = (np.mod(phase, 1.0) < 0.12).astype(float)
    grain = 0.6 + 0.4 * lowpass_fft(rng.standard_normal((t.size, 1)), 30)[:, 0]
    x = lowpass_fft((pulse * grain)[:, None], 1600)[:, 0]
    x *= np.sin(np.pi * np.clip(t / t[-1], 0, 1)) ** 0.7
    save(f"creak_{i + 1}", x, 0.3, rev=(1.5, 0.35), peak=0.6)


def heartbeat():
    t = t_of(1.1)
    x = np.zeros_like(t)
    for c, a in ((0.0, 1.0), (0.28, 0.7)):
        tt = np.clip(t - c, 0, None)
        x += a * np.sin(2 * np.pi * 48 * tt) * np.exp(-tt * 14) * (t >= c)
    save("heartbeat", x, 0.0, peak=0.75)


def discover():
    """A short piano sting when the player finds something that matters."""
    buf = np.zeros(int(SR * 6))
    for k, (m, d) in enumerate(((69, 0.0), (76, 0.32), (81, 0.64), (84, 1.1))):
        note = piano(rng, m, 2.5, 0.5 - 0.05 * k)
        i = int(SR * d)
        buf[i:i + note.size] += note[: buf.size - i]
    save("discover", buf, 0.5, rev=(4.0, 0.5), peak=0.55)


def echo_hum():
    """ECHO humming the first two phrases of the main theme, an octave down:
    a soft breathy voice with vibrato and little glides between notes."""
    beat = 60.0 / 72
    notes = [n for phrase in THEME[:2] for n in phrase] + [(74, 3)]
    total = sum(b for _, b in notes) * beat + 1.5
    n = int(SR * total)
    t = np.arange(n) / SR
    f = np.zeros(n)
    amp = np.zeros(n)
    pos = 0
    prev = None
    for midi, beats in notes:
        length = int(SR * beats * beat)
        target = midi_hz(midi - 12)
        seg = np.full(length, target)
        if prev is not None:
            glide = min(length, int(SR * 0.07))
            seg[:glide] = np.linspace(prev, target, glide)
        f[pos:pos + length] = seg
        env = np.ones(length)
        a = int(SR * 0.08)
        env[:a] = np.linspace(0.3, 1, a)
        env[-int(SR * 0.12):] *= np.linspace(1, 0.55, int(SR * 0.12))
        amp[pos:pos + length] = env
        pos += length
        prev = target
    f[pos:] = prev
    amp[pos:] = np.linspace(amp[pos - 1], 0, n - pos)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.5, 0, 1)
    phase = 2 * np.pi * np.cumsum(f * vib) / SR
    # "Mmm" vowel: strong fundamental, weak upper harmonics.
    voice = np.sin(phase) + 0.35 * np.sin(2 * phase) + 0.12 * np.sin(3 * phase) + 0.05 * np.sin(4 * phase)
    breath = lowpass_fft(rng.standard_normal((n, 1)), 1400)[:, 0] * 0.08
    x = (voice + breath) * amp
    x = lowpass_fft(x[:, None], 2200)[:, 0]
    save("echo_hum", x, 0.3, rev=(2.5, 0.35), peak=0.7)


# --- Loops ----------------------------------------------------------------------------------

def crickets():
    length = 8.0
    t = t_of(length + 0.5)
    x = np.zeros_like(t)
    for c in range(6):
        carrier = rng.uniform(3800, 5200)
        rate = rng.uniform(22, 32)
        chirp_len = rng.uniform(0.12, 0.2)
        period = rng.uniform(0.6, 1.4)
        offset = rng.uniform(0, period)
        gate = (np.mod(t + offset, period) < chirp_len).astype(float)
        am = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * rate * t))
        x += gate * am * np.sin(2 * np.pi * carrier * t) * rng.uniform(0.2, 1.0)
    x = lowpass_fft(x[:, None], 6000)[:, 0]
    save("crickets", seamless(x), 0.7, peak=0.35, loop=True)


def rain():
    length = 10.0
    t = t_of(length + 0.5)
    hiss = lowpass_fft(rng.standard_normal((t.size, 1)), 3500)[:, 0]
    hiss -= lowpass_fft(hiss[:, None], 300)[:, 0]
    drops = np.zeros_like(t)
    for _ in range(900):
        i = rng.integers(0, t.size - 2000)
        d = np.sin(2 * np.pi * rng.uniform(1500, 4000) * t_of(0.02)) * np.exp(-t_of(0.02) * 300)
        drops[i:i + d.size] += d * rng.uniform(0.1, 0.5)
    x = hiss * 0.7 + drops
    save("rain", seamless(x), 0.8, peak=0.5, loop=True)


# --- Footsteps ---------------------------------------------------------------------------------

def step(surface, i):
    t = t_of(0.35)
    n = rng.standard_normal(t.size)
    if surface == "sand":
        x = lowpass_fft(n[:, None], 1200 + 200 * i)[:, 0] * np.exp(-t * 18) * (1 + 0.5 * np.sin(2 * np.pi * 35 * t))
    elif surface == "grass":
        x = (lowpass_fft(n[:, None], 4500)[:, 0] - lowpass_fft(n[:, None], 800)[:, 0]) * np.exp(-t * 14)
        x += lowpass_fft(n[:, None], 300)[:, 0] * np.exp(-t * 30) * 2.0
    elif surface == "wood":
        x = np.sin(2 * np.pi * (110 + 15 * i) * t) * np.exp(-t * 28) * 1.5
        x += lowpass_fft(n[:, None], 2500)[:, 0] * np.exp(-t * 60) * 0.8
    else:  # metal / concrete with a ring
        x = lowpass_fft(n[:, None], 3000)[:, 0] * np.exp(-t * 45)
        for f, a in ((420 + 30 * i, 0.3), (1130 + 50 * i, 0.15), (2210, 0.06)):
            x += a * np.sin(2 * np.pi * f * t) * np.exp(-t * 12)
    x *= np.clip(t / 0.004, 0, 1)
    save(f"step_{surface}_{i + 1}", x, 0.0, rev=(0.8, 0.25) if surface == "metal" else None, peak=0.7)


if __name__ == "__main__":
    foghorn()
    for i in range(3):
        thunder(i)
    for i in range(2):
        creak(i)
    heartbeat()
    discover()
    echo_hum()
    rain()
    # Footsteps are recorded CC0 samples now (assets/sfx/CREDITS.md); step() is kept
    # as a fallback generator.
    print(sorted(os.listdir(OUT)))
