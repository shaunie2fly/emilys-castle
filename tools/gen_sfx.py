"""Generate warm 16-bit procedural SFX (.wav) for Emily's Castle."""

from __future__ import annotations

import argparse
from pathlib import Path
import math
import random
import struct
import wave

SAMPLE_RATE = 44100
SFX_ROOT = Path("audio/sfx")
MUSIC_ROOT = Path("audio/music")

# Unified Cozy C Major / F Lydian tuning table (Hz)
NOTES = {
    "C4": 261.63,
    "D4": 293.66,
    "E4": 329.63,
    "F4": 349.23,
    "G4": 392.00,
    "A4": 440.00,
    "B4": 493.88,
    "C5": 523.25,
    "D5": 587.33,
    "E5": 659.25,
    "F5": 698.46,
    "F#5": 739.99,
    "G5": 783.99,
    "A5": 880.00,
    "B5": 987.77,
    "C6": 1046.50,
    "D6": 1174.66,
    "E6": 1318.51,
    "F#6": 1479.98,
    "G6": 1567.98,
    "B6": 1975.53,
    "C7": 2093.00,
}


# ---------------------------------------------------------------------------
# Reusable DSP Building Blocks
# ---------------------------------------------------------------------------

def make_buf(duration: float) -> list[float]:
    return [0.0] * max(1, int(round(duration * SAMPLE_RATE)))


def mix_into(dst: list[float], src: list[float], offset_sec: float = 0.0, gain: float = 1.0) -> None:
    start = int(round(offset_sec * SAMPLE_RATE))
    for i, s in enumerate(src):
        idx = start + i
        if 0 <= idx < len(dst):
            dst[idx] += s * gain


def adsr(length: int, attack: float = 0.005, decay: float = 0.04, sustain: float = 0.6, release: float = 0.03) -> list[float]:
    """Click-free ADSR envelope with >= 4ms attack/release safety."""
    a_n = max(int(max(0.004, attack) * SAMPLE_RATE), 1)
    r_n = max(int(max(0.004, release) * SAMPLE_RATE), 1)
    if a_n + r_n >= length:
        a_n = max(1, length // 3)
        r_n = max(1, length - a_n)
    d_n = min(int(max(0.0, decay) * SAMPLE_RATE), max(0, length - a_n - r_n))
    out = [0.0] * length
    for i in range(length):
        if i < a_n:
            out[i] = i / a_n
        elif i < a_n + d_n:
            frac = (i - a_n) / max(1, d_n)
            out[i] = 1.0 - (1.0 - sustain) * frac
        elif i < length - r_n:
            out[i] = sustain
        else:
            frac = (length - 1 - i) / max(1, r_n - 1)
            out[i] = sustain * max(0.0, frac)
    return out


def exp_decay_env(length: int, attack: float = 0.004, tau: float = 0.08) -> list[float]:
    a_n = max(int(max(0.004, attack) * SAMPLE_RATE), 1)
    r_n = max(int(0.006 * SAMPLE_RATE), 1)
    out = [0.0] * length
    for i in range(length):
        t = i / SAMPLE_RATE
        att = min(1.0, i / a_n)
        rel = min(1.0, (length - 1 - i) / r_n) if i > length - r_n else 1.0
        out[i] = att * rel * math.exp(-max(0.0, t - attack) / max(0.005, tau))
    return out


def apply_env(buf: list[float], env: list[float]) -> list[float]:
    return [b * e for b, e in zip(buf, env)]


def lowpass(buf: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * max(20.0, cutoff_hz))
    dt = 1.0 / SAMPLE_RATE
    alpha = dt / (rc + dt)
    out = [0.0] * len(buf)
    y = 0.0
    for i, x in enumerate(buf):
        y = y + alpha * (x - y)
        out[i] = y
    return out


def highpass(buf: list[float], cutoff_hz: float) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * max(20.0, cutoff_hz))
    dt = 1.0 / SAMPLE_RATE
    alpha = rc / (rc + dt)
    out = [0.0] * len(buf)
    y = 0.0
    prev_x = 0.0
    for i, x in enumerate(buf):
        y = alpha * (y + x - prev_x)
        prev_x = x
        out[i] = y
    return out


def bandpass(buf: list[float], low_hz: float, high_hz: float) -> list[float]:
    return highpass(lowpass(buf, high_hz), low_hz)


def osc_sine(duration: float, freq_fn, amp: float = 1.0, phase0: float = 0.0) -> list[float]:
    n = max(1, int(round(duration * SAMPLE_RATE)))
    out = [0.0] * n
    ph = phase0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = freq_fn(t) if callable(freq_fn) else float(freq_fn)
        out[i] = math.sin(ph) * amp
        ph += 2.0 * math.pi * f / SAMPLE_RATE
    return out


def osc_triangle(duration: float, freq_fn, amp: float = 1.0) -> list[float]:
    n = max(1, int(round(duration * SAMPLE_RATE)))
    out = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = freq_fn(t) if callable(freq_fn) else float(freq_fn)
        p = (ph % (2.0 * math.pi)) / (2.0 * math.pi)
        out[i] = (4.0 * abs(p - 0.5) - 1.0) * amp
        ph += 2.0 * math.pi * f / SAMPLE_RATE
    return out


def osc_soft_pulse(duration: float, freq_fn, duty: float = 0.35, cutoff_hz: float = 2800.0, amp: float = 1.0) -> list[float]:
    n = max(1, int(round(duration * SAMPLE_RATE)))
    raw = [0.0] * n
    ph = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = freq_fn(t) if callable(freq_fn) else float(freq_fn)
        p = (ph % (2.0 * math.pi)) / (2.0 * math.pi)
        raw[i] = (1.0 if p < duty else -1.0) * amp
        ph += 2.0 * math.pi * f / SAMPLE_RATE
    return lowpass(raw, cutoff_hz)


def fm_bell(freq: float, duration: float, mod_ratio: float = 2.0, index: float = 1.8, amp: float = 1.0) -> list[float]:
    """Crisp 16-bit celesta/crystal chime via decaying FM synthesis."""
    n = max(1, int(round(duration * SAMPLE_RATE)))
    out = [0.0] * n
    mod_f = freq * mod_ratio
    for i in range(n):
        t = i / SAMPLE_RATE
        mod_env = math.exp(-t / max(0.02, duration * 0.32))
        mod = index * mod_env * math.sin(2.0 * math.pi * mod_f * t)
        out[i] = math.sin(2.0 * math.pi * freq * t + mod) * amp
    return apply_env(out, exp_decay_env(n, attack=0.004, tau=max(0.03, duration * 0.36)))


def white_noise(duration: float, seed: int = 42, amp: float = 1.0) -> list[float]:
    rng = random.Random(seed)
    n = max(1, int(round(duration * SAMPLE_RATE)))
    return [rng.uniform(-1.0, 1.0) * amp for _ in range(n)]


def micro_shimmer_delay(buf: list[float], taps: list[tuple[float, float]] | None = None) -> list[float]:
    """Warm crystal echo tail for magical SFX."""
    if taps is None:
        taps = [(0.045, 0.32), (0.095, 0.18), (0.15, 0.09)]
    max_shift = int(max(d for d, _ in taps) * SAMPLE_RATE) + int(0.02 * SAMPLE_RATE)
    out = [0.0] * (len(buf) + max_shift)
    for i, s in enumerate(buf):
        out[i] += s
    for delay_sec, gain in taps:
        shift = int(round(delay_sec * SAMPLE_RATE))
        for i, s in enumerate(buf):
            if i + shift < len(out):
                out[i + shift] += s * gain
    # Smooth final 12ms tail fade
    r_n = int(0.012 * SAMPLE_RATE)
    for i in range(min(r_n, len(out))):
        idx = len(out) - 1 - i
        out[idx] *= i / max(1, r_n)
    return out


def make_seamless_loop(buf: list[float], xfade_sec: float = 0.08) -> list[float]:
    """Crossfade buffer tail into head so looping has zero discontinuity."""
    xf_n = min(len(buf) // 4, int(round(xfade_sec * SAMPLE_RATE)))
    if xf_n <= 1:
        return buf
    body_len = len(buf) - xf_n
    out = list(buf[:body_len])
    for i in range(xf_n):
        t = i / xf_n
        head_g = math.sin(t * math.pi * 0.5)
        tail_g = math.cos(t * math.pi * 0.5)
        out[i] = out[i] * head_g + buf[body_len + i] * tail_g
    return out


def glide(f0: float, f1: float, dur: float):
    def fn(t: float) -> float:
        u = min(1.0, max(0.0, t / max(0.001, dur)))
        return f0 + (f1 - f0) * u
    return fn


def normalize_dbfs(buf: list[float], target_dbfs: float) -> list[float]:
    peak = max((abs(s) for s in buf), default=0.0)
    if peak < 1e-6:
        return buf
    target_lin = 10.0 ** (target_dbfs / 20.0)
    scale = target_lin / peak
    return [max(-0.99, min(0.99, s * scale)) for s in buf]


def write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = bytearray()
    for s in samples:
        v = int(max(-32767, min(32767, round(s * 32767.0))))
        pcm.extend(struct.pack("<h", v))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(pcm)


# ---------------------------------------------------------------------------
# Player Recipes (audio/sfx/player/)
# ---------------------------------------------------------------------------

def _make_grass_step(seed: int, noise_cut: float, thump_f: float) -> list[float]:
    dur = 0.06
    n = int(dur * SAMPLE_RATE)
    puff = apply_env(lowpass(white_noise(dur, seed=seed, amp=0.9), noise_cut), exp_decay_env(n, 0.004, 0.018))
    thump = apply_env(osc_triangle(dur, glide(thump_f, thump_f * 0.65, dur), amp=0.7), exp_decay_env(n, 0.004, 0.02))
    out = make_buf(dur)
    mix_into(out, puff, 0.0, 0.65)
    mix_into(out, thump, 0.0, 0.55)
    return normalize_dbfs(out, -12.0)


def r_step_1() -> list[float]:
    return _make_grass_step(101, 780.0, 128.0)


def r_step_2() -> list[float]:
    return _make_grass_step(102, 860.0, 118.0)


def r_step_3() -> list[float]:
    return _make_grass_step(103, 690.0, 136.0)


def _make_crawl_step(seed: int, low_f: float, high_f: float) -> list[float]:
    dur = 0.07
    n = int(dur * SAMPLE_RATE)
    rustle = apply_env(bandpass(white_noise(dur, seed=seed), low_f, high_f), adsr(n, 0.008, 0.02, 0.4, 0.025))
    return normalize_dbfs(rustle, -13.5)


def r_crawl_step_1() -> list[float]:
    return _make_crawl_step(111, 820.0, 1380.0)


def r_crawl_step_2() -> list[float]:
    return _make_crawl_step(112, 760.0, 1280.0)


def r_belly_slide() -> list[float]:
    dur = 0.14
    n = int(dur * SAMPLE_RATE)
    swish = apply_env(bandpass(white_noise(dur, seed=120), 500.0, 1080.0), adsr(n, 0.025, 0.04, 0.5, 0.045))
    return normalize_dbfs(swish, -13.0)


def r_jump() -> list[float]:
    dur = 0.16
    n = int(dur * SAMPLE_RATE)
    tri = apply_env(osc_triangle(dur, glide(240.0, 560.0, dur), amp=0.9), exp_decay_env(n, 0.004, 0.07))
    puff = apply_env(bandpass(white_noise(0.05, seed=130), 1200.0, 2600.0), exp_decay_env(int(0.05 * SAMPLE_RATE), 0.004, 0.015))
    out = make_buf(dur)
    mix_into(out, tri, 0.0, 0.9)
    mix_into(out, puff, 0.0, 0.35)
    return normalize_dbfs(out, -6.5)


def r_land() -> list[float]:
    dur = 0.09
    n = int(dur * SAMPLE_RATE)
    thud = apply_env(osc_triangle(dur, glide(150.0, 65.0, dur), amp=0.9), exp_decay_env(n, 0.004, 0.03))
    tap = apply_env(lowpass(white_noise(0.05, seed=140), 720.0), exp_decay_env(int(0.05 * SAMPLE_RATE), 0.004, 0.015))
    out = make_buf(dur)
    mix_into(out, thud, 0.0, 0.85)
    mix_into(out, tap, 0.0, 0.45)
    return normalize_dbfs(out, -7.5)


def r_skid() -> list[float]:
    dur = 0.13
    n = int(dur * SAMPLE_RATE)
    brush = apply_env(bandpass(white_noise(dur, seed=150), 1200.0, 2400.0), exp_decay_env(n, 0.005, 0.05))
    return normalize_dbfs(brush, -8.0)


def r_broom_mount() -> list[float]:
    out = make_buf(0.32)
    whoosh_n = int(0.24 * SAMPLE_RATE)
    whoosh = apply_env(bandpass(white_noise(0.24, seed=160), 700.0, 2400.0), adsr(whoosh_n, 0.03, 0.06, 0.5, 0.08))
    mix_into(out, whoosh, 0.0, 0.45)
    for idx, note in enumerate(["C5", "G5", "C6"]):
        mix_into(out, fm_bell(NOTES[note], 0.16, 2.0, 1.3), idx * 0.055, 0.55)
    return normalize_dbfs(micro_shimmer_delay(out), -5.5)


def r_broom_dismount() -> list[float]:
    out = make_buf(0.26)
    puff = apply_env(lowpass(white_noise(0.18, seed=170), 1300.0), exp_decay_env(int(0.18 * SAMPLE_RATE), 0.01, 0.06))
    mix_into(out, puff, 0.04, 0.4)
    for idx, note in enumerate(["G5", "E5", "C5"]):
        mix_into(out, fm_bell(NOTES[note], 0.14, 2.0, 1.1), idx * 0.05, 0.55)
    return normalize_dbfs(out, -6.5)


def r_broom_hover_loop() -> list[float]:
    # Integer cycles over ~1.20s body (+0.08s wrap crossfade = 1.28s input)
    total_dur = 1.28
    breeze = bandpass(white_noise(total_dur, seed=180), 420.0, 1250.0)
    n = len(breeze)
    out = [0.0] * n
    c4 = NOTES["C4"]
    g4 = NOTES["G4"]
    for i in range(n):
        t = i / SAMPLE_RATE
        lfo = 0.72 + 0.28 * math.sin(2.0 * math.pi * 2.5 * t)
        hum = 0.45 * math.sin(2.0 * math.pi * c4 * t) + 0.30 * math.sin(2.0 * math.pi * g4 * t)
        out[i] = breeze[i] * 0.55 * lfo + hum * 0.45 * lfo
    return normalize_dbfs(make_seamless_loop(out, 0.08), -14.0)


def r_emily_hurt() -> list[float]:
    dur = 0.26
    n = int(dur * SAMPLE_RATE)
    def f(t: float) -> float:
        base = 440.0 + (190.0 - 440.0) * (t / dur)
        return base + 14.0 * math.sin(2.0 * math.pi * 22.0 * t)
    voice = apply_env(osc_soft_pulse(dur, f, 0.38, 1800.0), exp_decay_env(n, 0.005, 0.11))
    return normalize_dbfs(voice, -5.0)


def r_golden_shield_pop() -> list[float]:
    out = make_buf(0.34)
    pop_n = int(0.10 * SAMPLE_RATE)
    pop = apply_env(osc_sine(0.10, glide(320.0, 880.0, 0.10)), exp_decay_env(pop_n, 0.004, 0.03))
    mix_into(out, pop, 0.0, 0.65)
    for note in ["E5", "B5", "E6"]:
        mix_into(out, fm_bell(NOTES[note], 0.28, 2.0, 1.5), 0.02, 0.48)
    return normalize_dbfs(micro_shimmer_delay(out), -5.0)


def r_starlight_dash() -> list[float]:
    dur = 0.22
    out = make_buf(dur)
    whoosh_n = int(0.16 * SAMPLE_RATE)
    whoosh = apply_env(bandpass(white_noise(0.16, seed=190), 900.0, 3200.0), exp_decay_env(whoosh_n, 0.004, 0.06))
    mix_into(out, whoosh, 0.0, 0.65)
    for idx, note in enumerate(["C6", "E6", "G6"]):
        mix_into(out, fm_bell(NOTES[note], 0.11, 2.0, 1.2), idx * 0.035, 0.55)
    return normalize_dbfs(micro_shimmer_delay(out), -6.0)


def r_wall_jump() -> list[float]:
    dur = 0.16
    n = int(dur * SAMPLE_RATE)
    pop = apply_env(osc_triangle(0.06, glide(180.0, 90.0, 0.06), amp=0.8), exp_decay_env(int(0.06 * SAMPLE_RATE), 0.004, 0.02))
    chirp = apply_env(osc_triangle(dur, glide(NOTES["G5"], NOTES["D6"], dur), amp=0.9), exp_decay_env(n, 0.004, 0.065))
    out = make_buf(dur)
    mix_into(out, pop, 0.0, 0.65)
    mix_into(out, chirp, 0.0, 0.90)
    return normalize_dbfs(out, -6.0)


def r_low_slide() -> list[float]:
    dur = 0.24
    n = int(dur * SAMPLE_RATE)
    brush = apply_env(bandpass(white_noise(dur, seed=195), 750.0, 1850.0), adsr(n, 0.01, 0.06, 0.45, 0.08))
    swish = apply_env(osc_triangle(0.14, glide(280.0, 110.0, 0.14), amp=0.55), exp_decay_env(int(0.14 * SAMPLE_RATE), 0.006, 0.05))
    out = make_buf(dur)
    mix_into(out, brush, 0.0, 0.85)
    mix_into(out, swish, 0.0, 0.45)
    return normalize_dbfs(out, -8.0)


def r_flutter_hover() -> list[float]:
    dur = 0.28
    out = make_buf(dur)
    for idx, note in enumerate(["E6", "G6", "B5"]):
        mix_into(out, fm_bell(NOTES[note], 0.14, 2.0, 1.1), idx * 0.055, 0.5)
    air = apply_env(bandpass(white_noise(0.18, seed=198), 1500.0, 3600.0), adsr(int(0.18 * SAMPLE_RATE), 0.02, 0.05, 0.4, 0.06))
    mix_into(out, air, 0.02, 0.25)
    return normalize_dbfs(micro_shimmer_delay(out), -9.0)


# ---------------------------------------------------------------------------
# Combat Recipes (audio/sfx/combat/)
# ---------------------------------------------------------------------------

def r_wand_tap() -> list[float]:
    out = make_buf(0.14)
    flick_n = int(0.05 * SAMPLE_RATE)
    flick = apply_env(bandpass(white_noise(0.05, seed=201), 1600.0, 3800.0), exp_decay_env(flick_n, 0.004, 0.014))
    chirp_n = int(0.08 * SAMPLE_RATE)
    chirp = apply_env(osc_triangle(0.08, glide(784.0, 1318.5, 0.08)), exp_decay_env(chirp_n, 0.004, 0.028))
    mix_into(out, flick, 0.0, 0.35)
    mix_into(out, chirp, 0.0, 0.7)
    mix_into(out, fm_bell(NOTES["E6"], 0.12, 2.0, 1.2), 0.015, 0.45)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.04, 0.22), (0.08, 0.10)]), -6.0)


def r_wand_charge_loop() -> list[float]:
    total_dur = 1.08
    n = int(total_dur * SAMPLE_RATE)
    c4 = NOTES["C4"]
    g4 = NOTES["G4"]
    c6 = NOTES["C6"]
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        pulse_lfo = 0.65 + 0.35 * math.sin(2.0 * math.pi * 5.0 * t)
        shimmer_lfo = 0.5 + 0.5 * math.sin(2.0 * math.pi * 8.0 * t)
        low_tri = 0.55 * (2.0 * abs(2.0 * ((c4 * t) % 1.0) - 1.0) - 1.0)
        mid_s = 0.35 * math.sin(2.0 * math.pi * g4 * t)
        high_spark = 0.22 * shimmer_lfo * math.sin(2.0 * math.pi * c6 * t)
        out[i] = (low_tri + mid_s) * pulse_lfo + high_spark
    return normalize_dbfs(make_seamless_loop(out, 0.08), -14.0)


def r_wand_charge_ready() -> list[float]:
    out = make_buf(0.26)
    mix_into(out, fm_bell(NOTES["G5"], 0.16, 2.0, 1.6), 0.0, 0.65)
    mix_into(out, fm_bell(NOTES["C6"], 0.22, 2.0, 1.8), 0.06, 0.8)
    mix_into(out, fm_bell(NOTES["G6"], 0.18, 2.0, 1.0), 0.07, 0.35)
    return normalize_dbfs(micro_shimmer_delay(out), -5.0)


def r_wand_comet_release() -> list[float]:
    out = make_buf(0.42)
    sub_n = int(0.16 * SAMPLE_RATE)
    sub = apply_env(osc_sine(0.16, glide(160.0, 55.0, 0.16)), exp_decay_env(sub_n, 0.004, 0.065))
    whoosh_n = int(0.32 * SAMPLE_RATE)
    whoosh = apply_env(bandpass(white_noise(0.32, seed=210), 650.0, 3200.0), exp_decay_env(whoosh_n, 0.01, 0.11))
    mix_into(out, sub, 0.0, 0.85)
    mix_into(out, whoosh, 0.01, 0.55)
    for i, note in enumerate(["F5", "A5", "C6", "E6"]):
        mix_into(out, fm_bell(NOTES[note], 0.30, 2.0, 1.5), i * 0.02, 0.42)
    return normalize_dbfs(micro_shimmer_delay(out), -3.0)


def r_bolt_impact() -> list[float]:
    out = make_buf(0.14)
    thud_n = int(0.08 * SAMPLE_RATE)
    thud = apply_env(osc_triangle(0.08, glide(240.0, 95.0, 0.08)), exp_decay_env(thud_n, 0.004, 0.025))
    mix_into(out, thud, 0.0, 0.7)
    mix_into(out, fm_bell(NOTES["G5"], 0.11, 2.756, 1.4), 0.0, 0.5)
    return normalize_dbfs(out, -6.0)


def r_sparkle_counter() -> list[float]:
    out = make_buf(0.48)
    mix_into(out, fm_bell(NOTES["C6"], 0.25, 2.0, 2.0), 0.0, 0.75)
    mix_into(out, fm_bell(NOTES["G6"], 0.22, 2.0, 1.5), 0.0, 0.55)
    for i, note in enumerate(["C6", "D6", "E6", "G6"]):
        mix_into(out, fm_bell(NOTES[note], 0.22, 2.0, 1.4), 0.055 + i * 0.048, 0.55)
    return normalize_dbfs(micro_shimmer_delay(out), -3.0)


def r_guard_block() -> list[float]:
    out = make_buf(0.16)
    mix_into(out, fm_bell(1450.0, 0.14, 1.503, 2.2), 0.0, 0.75)
    mix_into(out, fm_bell(2180.0, 0.11, 1.414, 1.8), 0.005, 0.55)
    return normalize_dbfs(out, -6.0)


def r_guard_break() -> list[float]:
    out = make_buf(0.38)
    crack_n = int(0.14 * SAMPLE_RATE)
    crack = apply_env(osc_triangle(0.14, glide(220.0, 68.0, 0.14)), exp_decay_env(crack_n, 0.004, 0.05))
    shatter = apply_env(highpass(white_noise(0.26, seed=220), 2000.0), exp_decay_env(int(0.26 * SAMPLE_RATE), 0.004, 0.075))
    mix_into(out, crack, 0.0, 0.8)
    mix_into(out, shatter, 0.01, 0.6)
    for idx, note in enumerate(["G5", "B5", "D6"]):
        mix_into(out, fm_bell(NOTES[note], 0.24, 2.756, 1.5), 0.04 + idx * 0.035, 0.5)
    return normalize_dbfs(micro_shimmer_delay(out), -4.5)


def r_monster_telegraph() -> list[float]:
    dur = 0.22
    n = int(dur * SAMPLE_RATE)
    def f(t: float) -> float:
        base = 330.0 + (520.0 - 330.0) * (t / dur)
        return base + 24.0 * math.sin(2.0 * math.pi * 30.0 * t)
    chirp = apply_env(osc_soft_pulse(dur, f, 0.3, 2100.0), adsr(n, 0.01, 0.05, 0.7, 0.05))
    return normalize_dbfs(chirp, -6.0)


def r_monster_hit() -> list[float]:
    dur = 0.15
    n = int(dur * SAMPLE_RATE)
    def f(t: float) -> float:
        u = t / dur
        return 260.0 - 120.0 * math.sin(min(1.0, u * 1.4) * math.pi) + 40.0 * u
    bonk = apply_env(osc_triangle(dur, f), exp_decay_env(n, 0.004, 0.055))
    tap = apply_env(lowpass(white_noise(0.05, seed=230), 1100.0), exp_decay_env(int(0.05 * SAMPLE_RATE), 0.004, 0.015))
    out = make_buf(dur)
    mix_into(out, bonk, 0.0, 0.85)
    mix_into(out, tap, 0.0, 0.4)
    return normalize_dbfs(out, -6.0)


def r_monster_poof() -> list[float]:
    out = make_buf(0.36)
    pop_n = int(0.11 * SAMPLE_RATE)
    pop = apply_env(osc_sine(0.11, glide(220.0, 740.0, 0.11)), exp_decay_env(pop_n, 0.004, 0.04))
    puff = apply_env(bandpass(white_noise(0.22, seed=240), 750.0, 2200.0), exp_decay_env(int(0.22 * SAMPLE_RATE), 0.01, 0.075))
    mix_into(out, pop, 0.0, 0.75)
    mix_into(out, puff, 0.03, 0.45)
    for i, note in enumerate(["E6", "G6", "C6"]):
        mix_into(out, fm_bell(NOTES[note], 0.16, 2.0, 1.1), 0.08 + i * 0.045, 0.4)
    return normalize_dbfs(out, -5.5)


# ---------------------------------------------------------------------------
# World, Stars & Star Cubes Recipes (audio/sfx/world/)
# ---------------------------------------------------------------------------

def r_bush_rustle() -> list[float]:
    out = make_buf(0.18)
    s1 = apply_env(bandpass(white_noise(0.08, seed=301), 1400.0, 3200.0), adsr(int(0.08 * SAMPLE_RATE), 0.008, 0.02, 0.5, 0.03))
    s2 = apply_env(bandpass(white_noise(0.09, seed=302), 1400.0, 3200.0), adsr(int(0.09 * SAMPLE_RATE), 0.008, 0.02, 0.5, 0.035))
    mix_into(out, s1, 0.0, 0.8)
    mix_into(out, s2, 0.07, 0.7)
    return normalize_dbfs(out, -6.5)


def r_fruit_heal() -> list[float]:
    out = make_buf(0.34)
    for idx, off in enumerate([0.0, 0.055]):
        snap = apply_env(bandpass(white_noise(0.04, seed=310 + idx), 1200.0, 3400.0), exp_decay_env(int(0.04 * SAMPLE_RATE), 0.004, 0.012))
        mix_into(out, snap, off, 0.45)
    for i, note in enumerate(["C5", "E5", "G5", "C6"]):
        mix_into(out, fm_bell(NOTES[note], 0.16, 2.0, 1.2), 0.08 + i * 0.05, 0.55)
    return normalize_dbfs(out, -5.5)


def r_star_touch() -> list[float]:
    out = make_buf(0.11)
    mix_into(out, fm_bell(NOTES["E6"], 0.10, 2.0, 1.1), 0.0, 0.8)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.035, 0.25)]), -6.5)


def r_star_hud_land() -> list[float]:
    out = make_buf(0.22)
    mix_into(out, fm_bell(NOTES["C6"], 0.20, 2.0, 1.6), 0.0, 0.8)
    mix_into(out, fm_bell(NOTES["G6"], 0.16, 2.0, 0.9), 0.01, 0.35)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.04, 0.22), (0.085, 0.10)]), -5.0)


def r_cube_crack_1() -> list[float]:
    out = make_buf(0.20)
    mix_into(out, fm_bell(1800.0, 0.16, 2.756, 1.9), 0.0, 0.75)
    mix_into(out, fm_bell(2750.0, 0.13, 2.0, 1.3), 0.01, 0.45)
    crackle = apply_env(highpass(white_noise(0.07, seed=320), 2600.0), exp_decay_env(int(0.07 * SAMPLE_RATE), 0.004, 0.02))
    mix_into(out, crackle, 0.0, 0.4)
    return normalize_dbfs(out, -6.0)


def r_cube_crack_2() -> list[float]:
    out = make_buf(0.26)
    mix_into(out, fm_bell(1920.0, 0.16, 2.756, 2.1), 0.0, 0.7)
    mix_into(out, fm_bell(2890.0, 0.16, 2.756, 2.0), 0.055, 0.75)
    hum_n = int(0.22 * SAMPLE_RATE)
    hum = apply_env(osc_triangle(0.22, glide(NOTES["C5"], NOTES["G5"], 0.22)), adsr(hum_n, 0.02, 0.05, 0.6, 0.06))
    mix_into(out, hum, 0.02, 0.45)
    return normalize_dbfs(out, -5.0)


def r_cube_overcharge() -> list[float]:
    dur = 0.24
    n = int(dur * SAMPLE_RATE)
    sw = apply_env(osc_triangle(dur, glide(NOTES["C5"], NOTES["C6"], dur)), adsr(n, 0.015, 0.04, 0.85, 0.03))
    shimmer = apply_env(osc_sine(dur, glide(NOTES["G5"], NOTES["G6"], dur)), adsr(n, 0.02, 0.04, 0.7, 0.03))
    out = make_buf(dur)
    mix_into(out, sw, 0.0, 0.7)
    mix_into(out, shimmer, 0.0, 0.45)
    return normalize_dbfs(out, -4.5)


def r_cube_shatter() -> list[float]:
    out = make_buf(0.48)
    boom_n = int(0.22 * SAMPLE_RATE)
    boom = apply_env(osc_sine(0.22, glide(170.0, 52.0, 0.22)), exp_decay_env(boom_n, 0.004, 0.08))
    glass = apply_env(highpass(white_noise(0.34, seed=330), 2200.0), exp_decay_env(int(0.34 * SAMPLE_RATE), 0.004, 0.10))
    mix_into(out, boom, 0.0, 0.85)
    mix_into(out, glass, 0.0, 0.55)
    rng = random.Random(331)
    for i in range(6):
        f = rng.uniform(1650.0, 3400.0)
        mix_into(out, fm_bell(f, 0.16, 2.756, 1.8), 0.02 + i * 0.032, 0.35)
    mix_into(out, fm_bell(NOTES["C6"], 0.30, 2.0, 1.3), 0.01, 0.5)
    return normalize_dbfs(micro_shimmer_delay(out), -3.0)


def r_cube_star_release() -> list[float]:
    out = make_buf(0.52)
    for i, note in enumerate(["F5", "A5", "C6", "E6"]):
        mix_into(out, fm_bell(NOTES[note], 0.40, 2.0, 1.3), i * 0.035, 0.52)
    return normalize_dbfs(micro_shimmer_delay(out), -4.5)


def r_cube_star_fly() -> list[float]:
    dur = 0.60
    n = int(dur * SAMPLE_RATE)
    noise = bandpass(white_noise(dur, seed=340), 900.0, 3000.0)
    whoosh = apply_env(noise, adsr(n, 0.06, 0.15, 0.65, 0.18))
    out = make_buf(dur)
    mix_into(out, whoosh, 0.0, 0.45)
    for i, note in enumerate(["C6", "D6", "E6", "G6"]):
        mix_into(out, fm_bell(NOTES[note], 0.18, 2.0, 1.0), 0.05 + i * 0.08, 0.42)
    return normalize_dbfs(micro_shimmer_delay(out), -5.0)


def r_cube_star_dock() -> list[float]:
    out = make_buf(0.55)
    thump_n = int(0.14 * SAMPLE_RATE)
    thump = apply_env(osc_sine(0.14, glide(145.0, 58.0, 0.14)), exp_decay_env(thump_n, 0.004, 0.055))
    mix_into(out, thump, 0.0, 0.75)
    for i, note in enumerate(["C5", "G5", "D6", "E6"]):
        mix_into(out, fm_bell(NOTES[note], 0.45, 2.0, 1.4), i * 0.012, 0.5)
    return normalize_dbfs(micro_shimmer_delay(out), -3.0)


def r_cube_all_unlocked() -> list[float]:
    out = make_buf(1.15)
    seq = [("C5", 0.0, 0.25), ("E5", 0.09, 0.25), ("G5", 0.18, 0.25), ("B5", 0.27, 0.28), ("C6", 0.36, 0.35), ("E6", 0.45, 0.65)]
    for note, off, dur in seq:
        mix_into(out, fm_bell(NOTES[note], dur + 0.18, 2.0, 1.5), off, 0.52)
    # Warm held chord pad underneath final C6/E6
    for note in ["C5", "G5", "B5", "E6"]:
        mix_into(out, fm_bell(NOTES[note], 0.68, 2.0, 0.9), 0.46, 0.36)
    return normalize_dbfs(micro_shimmer_delay(out), -3.0)


def r_chest_open() -> list[float]:
    out = make_buf(0.46)
    creak_n = int(0.10 * SAMPLE_RATE)
    creak = apply_env(osc_soft_pulse(0.10, glide(190.0, 290.0, 0.10), 0.28, 1200.0), exp_decay_env(creak_n, 0.005, 0.04))
    mix_into(out, creak, 0.0, 0.45)
    for i, note in enumerate(["C5", "E5", "G5", "C6", "E6"]):
        mix_into(out, fm_bell(NOTES[note], 0.22, 2.0, 1.3), 0.07 + i * 0.05, 0.5)
    return normalize_dbfs(micro_shimmer_delay(out), -5.0)


def r_gate_open() -> list[float]:
    dur = 0.75
    n = int(dur * SAMPLE_RATE)
    rumble_noise = apply_env(lowpass(white_noise(dur, seed=350), 340.0), adsr(n, 0.06, 0.2, 0.65, 0.2))
    deep_tri = apply_env(osc_triangle(0.65, glide(92.0, 62.0, 0.65)), adsr(int(0.65 * SAMPLE_RATE), 0.04, 0.2, 0.55, 0.2))
    out = make_buf(dur)
    mix_into(out, rumble_noise, 0.0, 0.65)
    mix_into(out, deep_tri, 0.0, 0.55)
    mix_into(out, fm_bell(NOTES["C5"], 0.35, 2.0, 1.2), 0.38, 0.45)
    mix_into(out, fm_bell(NOTES["G5"], 0.35, 2.0, 1.2), 0.44, 0.45)
    return normalize_dbfs(out, -5.0)


def r_platform_activate() -> list[float]:
    dur = 0.22
    out = make_buf(dur)
    click_n = int(0.032 * SAMPLE_RATE)
    click = apply_env(
        lowpass(white_noise(0.032, seed=361), 1600.0),
        exp_decay_env(click_n, 0.004, 0.010),
    )
    mix_into(out, click, 0.0, 0.35)
    mix_into(out, fm_bell(NOTES["G5"], 0.14, 2.0, 1.15), 0.0, 0.65)
    mix_into(out, fm_bell(NOTES["C6"], 0.17, 2.0, 1.25), 0.055, 0.75)
    return normalize_dbfs(micro_shimmer_delay(out), -7.0)


def r_platform_arrive() -> list[float]:
    dur = 0.10
    n = int(dur * SAMPLE_RATE)
    out = make_buf(dur)
    thump = apply_env(
        osc_sine(dur, glide(155.0, 72.0, dur)),
        exp_decay_env(n, 0.004, 0.032),
    )
    tap_n = int(0.07 * SAMPLE_RATE)
    tap = apply_env(
        osc_triangle(0.07, NOTES["E5"]),
        exp_decay_env(tap_n, 0.004, 0.022),
    )
    mix_into(out, lowpass(thump, 420.0), 0.0, 0.75)
    mix_into(out, tap, 0.0, 0.40)
    return normalize_dbfs(out, -14.0)


# ---------------------------------------------------------------------------
# UI Recipes (audio/sfx/ui/)
# ---------------------------------------------------------------------------

def r_dialogue_blip_tree() -> list[float]:
    dur = 0.05
    n = int(dur * SAMPLE_RATE)
    body = apply_env(osc_sine(dur, 220.0), exp_decay_env(n, 0.004, 0.016))
    knock = apply_env(bandpass(white_noise(0.02, seed=401), 600.0, 1400.0), exp_decay_env(int(0.02 * SAMPLE_RATE), 0.004, 0.006))
    out = make_buf(dur)
    mix_into(out, body, 0.0, 0.85)
    mix_into(out, knock, 0.0, 0.4)
    return normalize_dbfs(out, -9.0)


def r_dialogue_advance() -> list[float]:
    out = make_buf(0.10)
    mix_into(out, fm_bell(NOTES["G5"], 0.06, 2.0, 0.9), 0.0, 0.6)
    mix_into(out, fm_bell(NOTES["C6"], 0.08, 2.0, 1.0), 0.025, 0.7)
    return normalize_dbfs(out, -7.0)


def r_ui_hover() -> list[float]:
    dur = 0.05
    n = int(dur * SAMPLE_RATE)
    blip = apply_env(osc_triangle(dur, NOTES["E6"]), exp_decay_env(n, 0.004, 0.014))
    return normalize_dbfs(blip, -10.0)


def r_ui_confirm() -> list[float]:
    out = make_buf(0.14)
    mix_into(out, fm_bell(NOTES["C6"], 0.09, 2.0, 1.1), 0.0, 0.65)
    mix_into(out, fm_bell(NOTES["G6"], 0.12, 2.0, 1.2), 0.04, 0.75)
    return normalize_dbfs(out, -6.5)


def r_double_jump() -> list[float]:
    n = int(0.18 * SAMPLE_RATE)
    sweep = apply_env(
        osc_triangle(0.18, glide(360.0, 784.0, 0.14)),
        adsr(n, 0.005, 0.04, 0.45, 0.06),
    )
    out = make_buf(0.18)
    mix_into(out, sweep, 0.0, 0.72)
    mix_into(out, fm_bell(NOTES["C6"], 0.14, 2.0, 1.3), 0.03, 0.48)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.04, 0.20)]), -5.5)


def r_powerup_pickup() -> list[float]:
    out = make_buf(0.38)
    arp = [("C5", 0.00), ("E5", 0.055), ("G5", 0.11), ("C6", 0.165)]
    for note, start_t in arp:
        mix_into(out, fm_bell(NOTES[note], 0.18, 2.0, 1.5), start_t, 0.72)
        bed_n = int(0.12 * SAMPLE_RATE)
        bed = apply_env(osc_triangle(0.12, NOTES[note] * 0.5), exp_decay_env(bed_n, 0.005, 0.06))
        mix_into(out, bed, start_t, 0.24)
    return normalize_dbfs(micro_shimmer_delay(out), -4.5)


def r_bubble_bounce() -> list[float]:
    out = make_buf(0.20)
    n1 = int(0.08 * SAMPLE_RATE)
    rise = apply_env(osc_sine(0.08, glide(260.0, 580.0, 0.08)), adsr(n1, 0.004, 0.03, 0.7, 0.02))
    n2 = int(0.12 * SAMPLE_RATE)
    settle = apply_env(osc_triangle(0.12, glide(580.0, 390.0, 0.12)), exp_decay_env(n2, 0.004, 0.055))
    pop_n = int(0.03 * SAMPLE_RATE)
    pop = apply_env(bandpass(white_noise(0.03, seed=612), 1400.0, 3200.0), exp_decay_env(pop_n, 0.002, 0.010))
    mix_into(out, rise, 0.0, 0.78)
    mix_into(out, settle, 0.06, 0.55)
    mix_into(out, pop, 0.02, 0.35)
    mix_into(out, fm_bell(NOTES["G5"], 0.12, 2.0, 1.1), 0.04, 0.32)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.035, 0.22)]), -5.5)


def r_powerup_expiring() -> list[float]:
    out = make_buf(0.10)
    n = int(0.05 * SAMPLE_RATE)
    tap = apply_env(osc_triangle(0.05, NOTES["A5"] * 0.5), exp_decay_env(n, 0.004, 0.018))
    mix_into(out, fm_bell(NOTES["A5"], 0.085, 2.0, 1.0), 0.0, 0.65)
    mix_into(out, tap, 0.0, 0.35)
    return normalize_dbfs(out, -9.5)


def r_ui_pause() -> list[float]:
    out = make_buf(0.16)
    mix_into(out, fm_bell(NOTES["G5"], 0.10, 2.0, 1.1), 0.0, 0.65)
    mix_into(out, fm_bell(NOTES["E5"], 0.13, 2.0, 1.1), 0.05, 0.7)
    return normalize_dbfs(out, -7.0)


# ---------------------------------------------------------------------------
# Enemy Recipes (audio/sfx/enemies/)
# ---------------------------------------------------------------------------

def r_honey_shoot() -> list[float]:
    dur = 0.18
    n = int(dur * SAMPLE_RATE)
    out = make_buf(dur)
    bloop = apply_env(
        osc_sine(dur, glide(240.0, 620.0, dur)),
        adsr(n, 0.006, 0.04, 0.55, 0.04),
    )
    squish = apply_env(
        bandpass(white_noise(0.08, seed=701), 650.0, 1800.0),
        exp_decay_env(int(0.08 * SAMPLE_RATE), 0.004, 0.024),
    )
    mix_into(out, bloop, 0.0, 0.85)
    mix_into(out, squish, 0.0, 0.35)
    return normalize_dbfs(out, -6.0)


def r_honey_stick() -> list[float]:
    dur = 0.16
    n = int(dur * SAMPLE_RATE)
    out = make_buf(dur)
    splat = apply_env(
        bandpass(white_noise(dur, seed=702), 520.0, 1550.0),
        exp_decay_env(n, 0.004, 0.045),
    )
    goo = apply_env(
        osc_triangle(0.11, glide(290.0, 115.0, 0.11)),
        exp_decay_env(int(0.11 * SAMPLE_RATE), 0.004, 0.036),
    )
    mix_into(out, splat, 0.0, 0.75)
    mix_into(out, goo, 0.0, 0.70)
    return normalize_dbfs(out, -6.5)


def r_bee_pollen_shoot() -> list[float]:
    dur = 0.14
    n = int(dur * SAMPLE_RATE)
    out = make_buf(dur)
    def buzz_f(t: float) -> float:
        return 760.0 - 280.0 * (t / dur) + 45.0 * math.sin(2.0 * math.pi * 48.0 * t)
    pip = apply_env(
        osc_soft_pulse(dur, buzz_f, 0.32, 2400.0),
        exp_decay_env(n, 0.004, 0.045),
    )
    zip_noise = apply_env(
        bandpass(white_noise(0.06, seed=703), 1800.0, 3800.0),
        exp_decay_env(int(0.06 * SAMPLE_RATE), 0.004, 0.018),
    )
    mix_into(out, pip, 0.0, 0.80)
    mix_into(out, zip_noise, 0.0, 0.35)
    return normalize_dbfs(out, -6.5)


def r_squadron_clear() -> list[float]:
    # 0.38s ascending C6 -> E6 -> G6 -> C7 Wonder Boy-style celebratory chime
    out = make_buf(0.30)
    notes = [("C6", 0.00, 0.12), ("E6", 0.065, 0.12), ("G6", 0.13, 0.14), ("C7", 0.195, 0.16)]
    for note, off, ndur in notes:
        mix_into(out, fm_bell(NOTES[note], ndur, 2.0, 1.45), off, 0.65)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.04, 0.28), (0.08, 0.14)]), -4.0)


def r_water_leap() -> list[float]:
    dur = 0.22
    out = make_buf(dur)
    n1 = int(0.14 * SAMPLE_RATE)
    bloop = apply_env(
        osc_sine(0.14, glide(280.0, 740.0, 0.14)),
        adsr(n1, 0.005, 0.04, 0.55, 0.04),
    )
    splash = apply_env(
        bandpass(white_noise(dur, seed=710), 900.0, 3200.0),
        exp_decay_env(int(dur * SAMPLE_RATE), 0.006, 0.065),
    )
    mix_into(out, bloop, 0.0, 0.80)
    mix_into(out, splash, 0.01, 0.55)
    return normalize_dbfs(out, -6.0)


def r_water_splash_in() -> list[float]:
    dur = 0.20
    out = make_buf(dur)
    n1 = int(0.12 * SAMPLE_RATE)
    plop = apply_env(
        osc_sine(0.12, glide(520.0, 180.0, 0.12)),
        exp_decay_env(n1, 0.004, 0.045),
    )
    froth = apply_env(
        bandpass(white_noise(dur, seed=711), 700.0, 2600.0),
        exp_decay_env(int(dur * SAMPLE_RATE), 0.006, 0.06),
    )
    mix_into(out, plop, 0.0, 0.82)
    mix_into(out, froth, 0.02, 0.58)
    return normalize_dbfs(out, -6.5)


def r_stinky_sleep() -> list[float]:
    dur = 0.32
    out = make_buf(dur)
    seq = [("G5", 0.00, 0.11), ("E5", 0.085, 0.11), ("C5", 0.17, 0.14)]
    for note, off, ndur in seq:
        f0 = NOTES[note]
        n = int(ndur * SAMPLE_RATE)
        wobble_fn = lambda t, bf=f0: bf + 7.5 * math.sin(2.0 * math.pi * 14.0 * t)
        tone = apply_env(osc_triangle(ndur, wobble_fn, amp=0.85), adsr(n, 0.008, 0.03, 0.65, 0.04))
        mix_into(out, tone, off, 0.72)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.045, 0.22)]), -6.0)


def r_rose_shot() -> list[float]:
    out = make_buf(0.18)
    whoosh_n = int(0.12 * SAMPLE_RATE)
    whoosh = apply_env(
        bandpass(white_noise(0.12, seed=712), 1400.0, 3800.0),
        exp_decay_env(whoosh_n, 0.004, 0.038),
    )
    mix_into(out, whoosh, 0.0, 0.45)
    mix_into(out, fm_bell(NOTES["A5"], 0.10, 2.0, 1.3), 0.0, 0.68)
    mix_into(out, fm_bell(NOTES["E6"], 0.14, 2.0, 1.4), 0.04, 0.72)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.035, 0.22)]), -5.5)


# ---------------------------------------------------------------------------
# Winter / Christmas Recipes
# ---------------------------------------------------------------------------

def r_gift_bounce() -> list[float]:
    out = make_buf(0.24)
    boing = apply_env(
        osc_triangle(0.16, glide(190.0, 620.0, 0.16)),
        exp_decay_env(int(0.16 * SAMPLE_RATE), 0.004, 0.07),
    )
    mix_into(out, boing, 0.0, 0.85)
    for idx, note in enumerate(["G5", "C6", "E6"]):
        mix_into(out, fm_bell(NOTES[note], 0.13, 2.0, 1.4), 0.02 + idx * 0.035, 0.48)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.04, 0.22)]), -5.0)


def r_xmas_chime() -> list[float]:
    out = make_buf(0.36)
    seq = [("C6", 0.00), ("E6", 0.055), ("G6", 0.11), ("B6", 0.165), ("C7", 0.22)]
    for note, off in seq:
        mix_into(out, fm_bell(NOTES[note], 0.18, 2.0, 1.5), off, 0.62)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.045, 0.26), (0.09, 0.13)]), -4.0)


def r_ice_skid() -> list[float]:
    dur = 0.16
    n = int(dur * SAMPLE_RATE)
    scrape = apply_env(
        bandpass(white_noise(dur, seed=720), 2200.0, 5200.0),
        exp_decay_env(n, 0.005, 0.055),
    )
    return normalize_dbfs(scrape, -9.5)


def r_snowball_throw() -> list[float]:
    dur = 0.14
    n = int(dur * SAMPLE_RATE)
    out = make_buf(dur)
    whoosh = apply_env(
        bandpass(white_noise(dur, seed=721), 1000.0, 2800.0),
        exp_decay_env(n, 0.005, 0.045),
    )
    pop = apply_env(
        osc_sine(0.08, glide(280.0, 540.0, 0.08)),
        exp_decay_env(int(0.08 * SAMPLE_RATE), 0.004, 0.025),
    )
    mix_into(out, whoosh, 0.0, 0.72)
    mix_into(out, pop, 0.0, 0.55)
    return normalize_dbfs(out, -6.5)


def r_ornament_pop() -> list[float]:
    out = make_buf(0.22)
    pop = apply_env(
        osc_sine(0.08, glide(460.0, 960.0, 0.08)),
        exp_decay_env(int(0.08 * SAMPLE_RATE), 0.004, 0.025),
    )
    mix_into(out, pop, 0.0, 0.55)
    mix_into(out, fm_bell(NOTES["E6"], 0.14, 2.756, 1.8), 0.01, 0.65)
    mix_into(out, fm_bell(NOTES["B6"], 0.16, 2.0, 1.3), 0.04, 0.50)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.04, 0.20)]), -5.5)


def r_penguin_slide() -> list[float]:
    dur = 0.20
    n = int(dur * SAMPLE_RATE)
    out = make_buf(dur)
    whoosh = apply_env(
        bandpass(white_noise(dur, seed=730), 1600.0, 4200.0),
        exp_decay_env(n, 0.008, 0.08),
    )
    chirp = apply_env(
        osc_sine(0.11, glide(420.0, 760.0, 0.11)),
        exp_decay_env(int(0.11 * SAMPLE_RATE), 0.005, 0.04),
    )
    mix_into(out, whoosh, 0.0, 0.65)
    mix_into(out, chirp, 0.0, 0.48)
    return normalize_dbfs(out, -6.5)


def r_seal_bark() -> list[float]:
    out = make_buf(0.22)
    for off, f0, f1 in [(0.0, 360.0, 560.0), (0.095, 420.0, 620.0)]:
        dur = 0.085
        bark = apply_env(
            osc_soft_pulse(dur, glide(f0, f1, dur), 0.35, 1900.0),
            adsr(int(dur * SAMPLE_RATE), 0.006, 0.02, 0.6, 0.025),
        )
        mix_into(out, bark, off, 0.72)
    return normalize_dbfs(out, -6.0)


def r_grinch_laugh() -> list[float]:
    out = make_buf(0.38)
    notes = [("D5", 0.00), ("C5", 0.095), ("B4", 0.19), ("G4", 0.285)] if "B4" in NOTES else [("G5", 0.00), ("E5", 0.095), ("D5", 0.19), ("C5", 0.285)]
    for note, off in notes:
        f0 = NOTES[note]
        dur = 0.08
        ha = apply_env(
            osc_soft_pulse(dur, lambda t, bf=f0: bf * (1.0 - 0.16 * (t / dur)), 0.3, 1800.0),
            adsr(int(dur * SAMPLE_RATE), 0.005, 0.02, 0.55, 0.02),
        )
        mix_into(out, ha, off, 0.78)
    return normalize_dbfs(out, -5.5)


def r_grinch_defeat() -> list[float]:
    out = make_buf(0.62)
    slide = apply_env(
        osc_triangle(0.34, glide(520.0, 140.0, 0.34)),
        exp_decay_env(int(0.34 * SAMPLE_RATE), 0.01, 0.16),
    )
    mix_into(out, slide, 0.0, 0.75)
    for i, note in enumerate(["C5", "E5", "G5", "C6", "E6", "G6", "C7"]):
        mix_into(out, fm_bell(NOTES[note], 0.20, 2.0, 1.5), 0.14 + i * 0.055, 0.55)
    return normalize_dbfs(micro_shimmer_delay(out, [(0.045, 0.24), (0.09, 0.12)]), -4.0)


def r_icicle_crack() -> list[float]:
    out = make_buf(0.14)
    ping = fm_bell(2480.0, 0.10, 2.756, 1.9)
    crackle = apply_env(
        highpass(white_noise(0.06, seed=734), 2600.0),
        exp_decay_env(int(0.06 * SAMPLE_RATE), 0.003, 0.018),
    )
    mix_into(out, ping, 0.0, 0.72)
    mix_into(out, crackle, 0.0, 0.52)
    return normalize_dbfs(out, -6.5)


RECIPES = {
    # Player
    "step_1": ("player/step_1.wav", r_step_1),
    "step_2": ("player/step_2.wav", r_step_2),
    "step_3": ("player/step_3.wav", r_step_3),
    "crawl_step_1": ("player/crawl_step_1.wav", r_crawl_step_1),
    "crawl_step_2": ("player/crawl_step_2.wav", r_crawl_step_2),
    "belly_slide": ("player/belly_slide.wav", r_belly_slide),
    "jump": ("player/jump.wav", r_jump),
    "land": ("player/land.wav", r_land),
    "skid": ("player/skid.wav", r_skid),
    "broom_mount": ("player/broom_mount.wav", r_broom_mount),
    "broom_dismount": ("player/broom_dismount.wav", r_broom_dismount),
    "broom_hover_loop": ("player/broom_hover_loop.wav", r_broom_hover_loop),
    "emily_hurt": ("player/emily_hurt.wav", r_emily_hurt),
    "golden_shield_pop": ("player/golden_shield_pop.wav", r_golden_shield_pop),
    "starlight_dash": ("player/starlight_dash.wav", r_starlight_dash),
    "wall_jump": ("player/wall_jump.wav", r_wall_jump),
    "low_slide": ("player/low_slide.wav", r_low_slide),
    "flutter_hover": ("player/flutter_hover.wav", r_flutter_hover),
    "double_jump": ("player/double_jump.wav", r_double_jump),
    # Items & Power-Ups
    "powerup_pickup": ("items/powerup_pickup.wav", r_powerup_pickup),
    "bubble_bounce": ("items/bubble_bounce.wav", r_bubble_bounce),
    "powerup_expiring": ("items/powerup_expiring.wav", r_powerup_expiring),
    # Combat
    "wand_tap": ("combat/wand_tap.wav", r_wand_tap),
    "wand_charge_loop": ("combat/wand_charge_loop.wav", r_wand_charge_loop),
    "wand_charge_ready": ("combat/wand_charge_ready.wav", r_wand_charge_ready),
    "wand_comet_release": ("combat/wand_comet_release.wav", r_wand_comet_release),
    "bolt_impact": ("combat/bolt_impact.wav", r_bolt_impact),
    "sparkle_counter": ("combat/sparkle_counter.wav", r_sparkle_counter),
    "guard_block": ("combat/guard_block.wav", r_guard_block),
    "guard_break": ("combat/guard_break.wav", r_guard_break),
    "monster_telegraph": ("combat/monster_telegraph.wav", r_monster_telegraph),
    "monster_hit": ("combat/monster_hit.wav", r_monster_hit),
    "monster_poof": ("combat/monster_poof.wav", r_monster_poof),
    # World
    "bush_rustle": ("world/bush_rustle.wav", r_bush_rustle),
    "fruit_heal": ("world/fruit_heal.wav", r_fruit_heal),
    "star_touch": ("world/star_touch.wav", r_star_touch),
    "star_hud_land": ("world/star_hud_land.wav", r_star_hud_land),
    "cube_crack_1": ("world/cube_crack_1.wav", r_cube_crack_1),
    "cube_crack_2": ("world/cube_crack_2.wav", r_cube_crack_2),
    "cube_overcharge": ("world/cube_overcharge.wav", r_cube_overcharge),
    "cube_shatter": ("world/cube_shatter.wav", r_cube_shatter),
    "cube_star_release": ("world/cube_star_release.wav", r_cube_star_release),
    "cube_star_fly": ("world/cube_star_fly.wav", r_cube_star_fly),
    "cube_star_dock": ("world/cube_star_dock.wav", r_cube_star_dock),
    "cube_all_unlocked": ("world/cube_all_unlocked.wav", r_cube_all_unlocked),
    "chest_open": ("world/chest_open.wav", r_chest_open),
    "gate_open": ("world/gate_open.wav", r_gate_open),
    "platform_activate": ("world/platform_activate.wav", r_platform_activate),
    "platform_arrive": ("world/platform_arrive.wav", r_platform_arrive),
    # UI
    "dialogue_blip_tree": ("ui/dialogue_blip_tree.wav", r_dialogue_blip_tree),
    "dialogue_advance": ("ui/dialogue_advance.wav", r_dialogue_advance),
    "ui_hover": ("ui/ui_hover.wav", r_ui_hover),
    "ui_confirm": ("ui/ui_confirm.wav", r_ui_confirm),
    "ui_pause": ("ui/ui_pause.wav", r_ui_pause),
    # Enemies
    "honey_shoot": ("enemies/honey_shoot.wav", r_honey_shoot),
    "honey_stick": ("enemies/honey_stick.wav", r_honey_stick),
    "bee_pollen_shoot": ("enemies/bee_pollen_shoot.wav", r_bee_pollen_shoot),
    "squadron_clear": ("enemies/squadron_clear.wav", r_squadron_clear),
    "water_leap": ("enemies/water_leap.wav", r_water_leap),
    "water_splash_in": ("enemies/water_splash_in.wav", r_water_splash_in),
    "stinky_sleep": ("enemies/stinky_sleep.wav", r_stinky_sleep),
    "rose_shot": ("enemies/rose_shot.wav", r_rose_shot),
    "snowball_throw": ("enemies/snowball_throw.wav", r_snowball_throw),
    "ornament_pop": ("enemies/ornament_pop.wav", r_ornament_pop),
    "ice_skid": ("player/ice_skid.wav", r_ice_skid),
    "gift_bounce": ("world/gift_bounce.wav", r_gift_bounce),
    "xmas_chime": ("world/xmas_chime.wav", r_xmas_chime),
    "icicle_crack": ("world/icicle_crack.wav", r_icicle_crack),
    "penguin_slide": ("enemies/penguin_slide.wav", r_penguin_slide),
    "seal_bark": ("enemies/seal_bark.wav", r_seal_bark),
    "grinch_laugh": ("enemies/grinch_laugh.wav", r_grinch_laugh),
    "grinch_defeat": ("enemies/grinch_defeat.wav", r_grinch_defeat),
}


def generate_music_sketches(force: bool) -> None:
    """Optional placeholder 8-bar cozy chiptune sketch (only when --music-sketches passed)."""
    melody = ["C5", "E5", "G5", "C6", "A5", "G5", "E5", "D5"]
    out = make_buf(3.2)
    for idx, note in enumerate(melody):
        mix_into(out, fm_bell(NOTES[note], 0.35, 2.0, 1.0), idx * 0.4, 0.45)
    sketch = normalize_dbfs(make_seamless_loop(out, 0.05), -10.0)
    target = MUSIC_ROOT / "whispering_woods.wav"
    if force or (not target.exists() and not (MUSIC_ROOT / "whispering_woods.ogg").exists()):
        write_wav(target, sketch)
        print(f"Generated sketch: {target}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Emily's Castle procedural 16-bit SFX.")
    parser.add_argument("--only", help="Generate only a single SFX ID.", default="")
    parser.add_argument("--force", action="store_true", help="Overwrite existing .wav files.")
    parser.add_argument("--music-sketches", action="store_true", help="Also generate optional music sketches.")
    args = parser.parse_args()

    targets = [args.only] if args.only else list(RECIPES.keys())
    generated = 0
    skipped = 0
    for sfx_id in targets:
        if sfx_id not in RECIPES:
            raise SystemExit(f"Unknown SFX ID: {sfx_id}")
        rel_path, fn = RECIPES[sfx_id]
        wav_path = SFX_ROOT / rel_path
        ogg_path = wav_path.with_suffix(".ogg")
        if not args.force and (wav_path.exists() or ogg_path.exists()):
            skipped += 1
            continue
        samples = fn()
        write_wav(wav_path, samples)
        generated += 1
        print(f"Generated {wav_path} ({len(samples) / SAMPLE_RATE:.2f}s)")

    if args.music_sketches:
        generate_music_sketches(args.force)

    print(f"Done: {generated} generated, {skipped} skipped (total recipes: {len(RECIPES)})")


if __name__ == "__main__":
    main()
