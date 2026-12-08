#!/usr/bin/env python3
"""Generates the placeholder sound effects into assets/audio/ (stdlib only, seeded, deterministic).

Each sound is synthesised, scaled to its target RMS, and the peak is checked against -1 dBFS.
Run from the project root: python3 tools/gen_audio.py [output_dir]
"""
import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 44100
PEAK_LIMIT_DB = -1.0
FADE_S = 0.004


def db(x):
    return 20.0 * math.log10(max(x, 1e-9))


def rms_db(samples):
    return db(math.sqrt(sum(s * s for s in samples) / len(samples)))


def peak_db(samples):
    return db(max(abs(s) for s in samples))


def noise(rng, n):
    return [rng.uniform(-1.0, 1.0) for _ in range(n)]


def one_pole_lowpass(samples, cutoff_hz):
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff_hz / RATE)
    out, y = [], 0.0
    for s in samples:
        y += a * (s - y)
        out.append(y)
    return out


def bandpass(samples, low_hz, high_hz):
    lowpassed = one_pole_lowpass(samples, high_hz)
    floor = one_pole_lowpass(lowpassed, low_hz)
    return [a - b for a, b in zip(lowpassed, floor)]


def envelope_exp(n, decay_s, attack_s=0.0005):
    out = []
    for i in range(n):
        t = i / RATE
        attack = min(1.0, t / attack_s) if attack_s > 0 else 1.0
        out.append(attack * math.exp(-t / decay_s))
    return out


def tone(n, freq, phase=0.0):
    return [math.sin(2.0 * math.pi * freq * i / RATE + phase) for i in range(n)]


def mix(*layers):
    n = max(len(layer) for layer in layers)
    return [sum(layer[i] for layer in layers if i < len(layer)) for i in range(n)]


def times(a, b):
    return [x * y for x, y in zip(a, b)]


def scaled(samples, gain):
    return [s * gain for s in samples]


def fade_edges(samples, seconds=FADE_S):
    n = max(1, int(seconds * RATE))
    out = list(samples)
    for i in range(min(n, len(out))):
        w = i / n
        out[i] *= w
        out[-1 - i] *= w
    return out


def drill():
    rng = random.Random(1)
    n = RATE
    grit = bandpass(noise(rng, n), 1500, 5000)
    whine = mix(tone(n, 820), scaled(tone(n, 1640), 0.35), scaled(tone(n, 410), 0.3))
    wobble = [1.0 + 0.08 * math.sin(2.0 * math.pi * 8.0 * i / RATE) for i in range(n)]
    return fade_edges(mix(times(whine, wobble), scaled(grit, 1.1)))


def rasp():
    rng = random.Random(2)
    n = int(0.8 * RATE)
    base = bandpass(noise(rng, n), 900, 6000)
    strokes = [0.45 + 0.55 * abs(math.sin(math.pi * 3.0 * i / n)) for i in range(n)]
    return fade_edges(times(base, strokes))


def pour():
    rng = random.Random(3)
    n = int(1.2 * RATE)
    out = [0.0] * n
    for _ in range(90):
        start = int(rng.random() ** 0.8 * (n - 2000))
        freq = rng.uniform(2200, 5200) * (1.0 - 0.45 * start / n)
        length = int(rng.uniform(0.006, 0.02) * RATE)
        env = envelope_exp(length, 0.004, 0.0004)
        grain = times(tone(length, freq, rng.random() * 6.28), env)
        amp = rng.uniform(0.3, 1.0) * (0.5 + 0.5 * (1.0 - start / n))
        for i, v in enumerate(grain):
            out[start + i] += v * amp
    return fade_edges(out, 0.01)


def click(freq, decay_s, length_s, seed, grit=0.4):
    rng = random.Random(seed)
    n = int(length_s * RATE)
    env = envelope_exp(n, decay_s, 0.0002)
    body = tone(n, freq)
    texture = bandpass(noise(rng, n), 1200, 7000)
    return fade_edges(times(mix(body, scaled(texture, grit * 2.0)), env), 0.002)


def bead():
    return click(2600, 0.03, 0.15, 4)


def clatter():
    rng = random.Random(5)
    n = int(0.6 * RATE)
    out = [0.0] * n
    t = 0.0
    gap = 0.035
    while t < 0.5:
        start = int(t * RATE)
        hit = click(rng.uniform(1800, 3600), rng.uniform(0.01, 0.025), 0.12, rng.randint(0, 10**6), 0.8)
        amp = math.exp(-t * 2.2) * rng.uniform(0.7, 1.0)
        for i, v in enumerate(hit):
            if start + i < n:
                out[start + i] += v * amp
        gap *= 1.18
        t += gap * rng.uniform(0.7, 1.3)
    return fade_edges(out, 0.01)


def tick():
    return click(3400, 0.006, 0.04, 6, 0.3)


def stamp():
    rng = random.Random(7)
    n = int(0.3 * RATE)
    env = envelope_exp(n, 0.07, 0.0008)
    sweep = [math.sin(2.0 * math.pi * (95.0 * i / RATE - 80.0 * (i / RATE) ** 2 * 0.5 * 3.0)) for i in range(n)]
    thump = times(sweep, env)
    slap = times(one_pole_lowpass(noise(rng, n), 1800), envelope_exp(n, 0.012, 0.0003))
    return fade_edges(mix(thump, scaled(slap, 0.6)), 0.003)


def caught():
    n = int(0.8 * RATE)
    first = int(0.38 * RATE)
    note_a = times(mix(tone(first, 196), scaled(tone(first, 392), 0.4)), envelope_exp(first, 0.2, 0.004))
    second_n = n - first
    note_b = times(mix(tone(second_n, 147), scaled(tone(second_n, 294), 0.4)), envelope_exp(second_n, 0.3, 0.004))
    return fade_edges(mix(note_a, [0.0] * first + note_b), 0.01)


def till():
    n = int(0.7 * RATE)
    env = envelope_exp(n, 0.22, 0.0008)
    partials = [(1568, 1.0), (2093, 0.8), (3136, 0.55), (4186, 0.3)]
    bell = mix(*[scaled(tone(n, f), a) for f, a in partials])
    ding2 = [0.0] * int(0.09 * RATE) + times(bell, env)[: n - int(0.09 * RATE)]
    return fade_edges(mix(times(bell, env), scaled(ding2, 0.7)), 0.01)


def ui():
    return click(1500, 0.008, 0.05, 8, 0.25)


SOUNDS = {
    "sfx_drill": (drill, -22.0, True),
    "sfx_rasp": (rasp, -24.0, True),
    "sfx_pour": (pour, -24.0, False),
    "sfx_bead": (bead, -20.0, False),
    "sfx_clatter": (clatter, -20.0, False),
    "sfx_tick": (tick, -26.0, False),
    "sfx_stamp": (stamp, -16.0, False),
    "sfx_caught": (caught, -18.0, False),
    "sfx_till": (till, -18.0, False),
    "sfx_ui": (ui, -28.0, False),
}


def render(name):
    make, target_db, _loop = SOUNDS[name]
    raw = make()
    gain = 10.0 ** ((target_db - rms_db(raw)) / 20.0)
    out = scaled(raw, gain)
    peak = peak_db(out)
    if peak > PEAK_LIMIT_DB:
        out = scaled(out, 10.0 ** ((PEAK_LIMIT_DB - peak) / 20.0))
    return out


def write_wav(path, samples):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", max(-32768, min(32767, int(round(s * 32767))))) for s in samples))


def main():
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "assets" / "audio"
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in SOUNDS:
        samples = render(name)
        write_wav(out_dir / f"{name}.wav", samples)
        print(f"{name}: {len(samples) / RATE:.2f} s, rms {rms_db(samples):.1f} dBFS, peak {peak_db(samples):.1f} dBFS")


if __name__ == "__main__":
    main()
