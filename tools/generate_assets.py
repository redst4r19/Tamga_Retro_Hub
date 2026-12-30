#!/usr/bin/env python3
"""100% original procedural retro audio & launcher icon generator for Tanga Retro Hub.

Uses ONLY Python 3 standard library modules:
  wave, struct, math, zlib, random, pathlib
"""

from __future__ import annotations

import math
from pathlib import Path
import random
import struct
import wave
import zlib

SAMPLE_RATE = 22050
TWO_PI = 2.0 * math.pi

# Palette constants (RGBA 0..255)
NAVY_DEEP = (9, 16, 30, 255)        # #09101E
NAVY_MID = (17, 28, 51, 255)        # #111C33
NAVY_HIGH = (28, 46, 82, 255)
TERRACOTTA_DARK = (124, 45, 18, 255)
TERRACOTTA_MID = (180, 83, 9, 255)
AMBER_GOLD = (245, 158, 11, 255)    # #F59E0B
AMBER_GLOW = (251, 191, 36, 255)    # #FBBF24
NEON_CYAN = (34, 211, 238, 255)     # #22D3EE
CYAN_BRIGHT = (165, 243, 252, 255)
JET_WHITE = (241, 245, 249, 255)
JET_SILVER = (148, 163, 184, 255)
JET_SLATE = (51, 65, 85, 255)
TRANSPARENT = (0, 0, 0, 0)


# ============================================================================
# Audio Synthesis Helpers (16-bit Mono 22050 Hz PCM WAV)
# ============================================================================

def _clamp(value: float, lo: float = -1.0, hi: float = 1.0) -> float:
    if value < lo:
        return lo
    if value > hi:
        return hi
    return value


def _pulse_wave(phase: float, duty: float = 0.5) -> float:
    frac = (phase / TWO_PI) % 1.0
    return 1.0 if frac < duty else -1.0


def _triangle_wave(phase: float) -> float:
    frac = (phase / TWO_PI) % 1.0
    return 4.0 * abs(frac - 0.5) - 1.0


def _write_wav(path: Path, samples: list[float], peak: float = 0.88) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    max_abs = max((abs(s) for s in samples), default=1.0)
    scale = (peak / max_abs) if max_abs > 1e-6 else 1.0

    # Apply tiny 2ms anti-click micro-fade at boundaries
    fade_len = min(44, len(samples) // 8)
    pcm = bytearray()
    total = len(samples)
    for idx, sample in enumerate(samples):
        env = 1.0
        if fade_len > 0:
            if idx < fade_len:
                env = idx / fade_len
            elif idx >= total - fade_len:
                env = (total - 1 - idx) / fade_len
        val = _clamp(sample * scale * env)
        pcm.extend(struct.pack("<h", int(round(val * 32767.0))))

    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


def _synth_fire() -> list[float]:
    """Punchy descending laser/autocannon pulse (~90ms)."""
    duration = 0.090
    count = int(SAMPLE_RATE * duration)
    rng = random.Random(101)
    samples: list[float] = []
    phase = 0.0
    sub_phase = 0.0

    for i in range(count):
        t = i / count
        # Fast exponential frequency drop: 1520 Hz -> 185 Hz
        freq = 185.0 + 1335.0 * ((1.0 - t) ** 2.35)
        phase += TWO_PI * freq / SAMPLE_RATE
        sub_phase += TWO_PI * (freq * 0.5) / SAMPLE_RATE

        pulse = _pulse_wave(phase, duty=0.36)
        tri = _triangle_wave(sub_phase)
        transient = (rng.uniform(-1.0, 1.0) * math.exp(-t * 34.0)) * 0.45
        amp = math.exp(-t * 3.4) * (1.0 - (t ** 3.2))
        samples.append((0.58 * pulse + 0.32 * tri + transient) * amp)
    return samples


def _synth_explosion() -> list[float]:
    """Filtered white-noise + low sub-bass rumble decay (~380ms)."""
    duration = 0.380
    count = int(SAMPLE_RATE * duration)
    rng = random.Random(202)
    samples: list[float] = []
    lp_fast = 0.0
    lp_slow = 0.0
    bass_phase = 0.0

    for i in range(count):
        t = i / count
        raw_noise = rng.uniform(-1.0, 1.0)

        # Sweeping 1-pole low-pass filters: bright blast -> dark canyon rumble
        alpha_fast = 0.06 + 0.62 * ((1.0 - t) ** 2.2)
        lp_fast += alpha_fast * (raw_noise - lp_fast)
        lp_slow += 0.045 * (raw_noise - lp_slow)

        bass_freq = 32.0 + 92.0 * math.exp(-t * 6.5)
        bass_phase += TWO_PI * bass_freq / SAMPLE_RATE
        sub_bass = math.sin(bass_phase) + 0.35 * _triangle_wave(bass_phase * 0.5)

        blast_env = math.exp(-t * 4.8)
        rumble_env = ((1.0 - t) ** 1.45) * math.exp(-t * 1.9)
        mixed = 0.72 * lp_fast * blast_env + 0.65 * lp_slow * rumble_env + 0.52 * sub_bass * rumble_env
        # Gentle soft-clipping punch
        samples.append(math.tanh(mixed * 1.55))
    return samples


def _synth_refuel() -> list[float]:
    """Rising arpeggiated warm synth chime (~180ms)."""
    duration = 0.180
    count = int(SAMPLE_RATE * duration)
    notes = (523.25, 659.25, 783.99, 1046.50)  # C5, E5, G5, C6
    samples: list[float] = []
    phase1 = 0.0
    phase2 = 0.0

    for i in range(count):
        t = i / count
        note_idx = min(len(notes) - 1, int(t * len(notes)))
        local_t = (t * len(notes)) - note_idx
        freq = notes[note_idx]

        phase1 += TWO_PI * freq / SAMPLE_RATE
        phase2 += TWO_PI * (freq * 2.0) / SAMPLE_RATE

        note_env = min(1.0, local_t * 14.0) * math.exp(-local_t * 1.65)
        global_env = 1.0 - 0.25 * (t ** 2)
        wave_val = 0.68 * _triangle_wave(phase1) + 0.22 * math.sin(phase2) + 0.15 * _pulse_wave(phase1, 0.25)
        samples.append(wave_val * note_env * global_env)
    return samples


def _synth_fuel_low() -> list[float]:
    """Urgent twin retro radar beep (~240ms)."""
    duration = 0.240
    count = int(SAMPLE_RATE * duration)
    samples: list[float] = []
    phase = 0.0

    for i in range(count):
        t = i / count
        # Beep 1: 0.00..0.40, silence: 0.40..0.54, Beep 2: 0.54..0.98
        if t < 0.40:
            lt = t / 0.40
            active = True
            freq = 990.0 - 70.0 * lt
        elif 0.54 <= t < 0.98:
            lt = (t - 0.54) / 0.44
            active = True
            freq = 960.0 - 95.0 * lt
        else:
            lt = 0.0
            active = False
            freq = 900.0

        if not active:
            samples.append(0.0)
            continue

        phase += TWO_PI * freq / SAMPLE_RATE
        attack = min(1.0, lt * 16.0)
        release = min(1.0, (1.0 - lt) * 10.0)
        env = attack * release
        tone = 0.55 * _pulse_wave(phase, 0.35) + 0.45 * _triangle_wave(phase)
        samples.append(tone * env)
    return samples


def _synth_checkpoint() -> list[float]:
    """Heroic 4-note retro fanfare chord (~520ms)."""
    duration = 0.520
    count = int(SAMPLE_RATE * duration)
    # C5 -> E5 -> G5 -> C6 (with C5+G5 harmony on the final sustained step)
    steps = (
        (0.00, 0.17, (523.25,)),
        (0.17, 0.34, (659.25,)),
        (0.34, 0.50, (783.99,)),
        (0.50, 1.00, (523.25, 783.99, 1046.50)),
    )
    samples: list[float] = []
    phases = [0.0, 0.0, 0.0]

    for i in range(count):
        t = i / count
        active_freqs: tuple[float, ...] = (523.25,)
        lt = 0.0
        for start, end, freqs in steps:
            if start <= t <= end:
                active_freqs = freqs
                lt = (t - start) / max(1e-6, (end - start))
                break

        vibrato = 1.0 + 0.004 * math.sin(TWO_PI * 6.0 * (i / SAMPLE_RATE))
        val = 0.0
        for idx, freq in enumerate(active_freqs):
            phases[idx] += TWO_PI * (freq * vibrato) / SAMPLE_RATE
            voice = 0.56 * _pulse_wave(phases[idx], 0.30) + 0.44 * _triangle_wave(phases[idx])
            val += voice / math.sqrt(len(active_freqs))

        attack = min(1.0, lt * 22.0)
        decay = math.exp(-lt * (1.8 if len(active_freqs) == 1 else 2.2))
        tail = min(1.0, (1.0 - t) * 14.0)
        samples.append(val * attack * decay * tail)
    return samples


def _synth_game_over() -> list[float]:
    """Classic descending minor synth cadence (~650ms)."""
    duration = 0.650
    count = int(SAMPLE_RATE * duration)
    # G4 -> F4 -> Eb4 -> C4 minor descent
    steps = (
        (0.00, 0.20, 392.00),
        (0.20, 0.40, 349.23),
        (0.40, 0.60, 311.13),
        (0.60, 1.00, 261.63),
    )
    samples: list[float] = []
    p_main = 0.0
    p_detune = 0.0
    p_sub = 0.0

    for i in range(count):
        t = i / count
        base_freq = 261.63
        lt = 0.0
        is_last = False
        for idx, (start, end, freq) in enumerate(steps):
            if start <= t <= end:
                base_freq = freq
                lt = (t - start) / max(1e-6, (end - start))
                is_last = idx == len(steps) - 1
                break

        # Subtle downward pitch sag and vibrato on final note
        sag = (1.0 - 0.025 * lt) if is_last else 1.0
        vib = 1.0 + (0.007 * math.sin(TWO_PI * 5.5 * (i / SAMPLE_RATE)) if is_last else 0.0)
        freq = base_freq * sag * vib

        p_main += TWO_PI * freq / SAMPLE_RATE
        p_detune += TWO_PI * (freq * 1.006) / SAMPLE_RATE
        p_sub += TWO_PI * (freq * 0.5) / SAMPLE_RATE

        osc = (
            0.46 * _pulse_wave(p_main, 0.42)
            + 0.34 * _triangle_wave(p_detune)
            + 0.28 * _triangle_wave(p_sub)
        )
        attack = min(1.0, lt * 18.0)
        decay = math.exp(-lt * (2.4 if is_last else 1.7))
        tail = min(1.0, (1.0 - t) * 12.0)
        samples.append(osc * attack * decay * tail)
    return samples


def _synth_ui_click() -> list[float]:
    """Crisp tactile arcade blip (~45ms)."""
    duration = 0.045
    count = int(SAMPLE_RATE * duration)
    samples: list[float] = []
    phase = 0.0

    for i in range(count):
        t = i / count
        freq = 1080.0 if t < 0.36 else 1620.0
        phase += TWO_PI * freq / SAMPLE_RATE
        env = math.exp(-t * 4.2) * (1.0 - t * 0.65)
        tone = 0.60 * _triangle_wave(phase) + 0.40 * _pulse_wave(phase, 0.5)
        samples.append(tone * env)
    return samples


# ============================================================================
# Pure-Python PNG Encoder & Vector-Pixel Icon Renderer
# ============================================================================

def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def _encode_rgba_png(width: int, height: int, rgba_bytes: bytes) -> bytes:
    expected = width * height * 4
    if len(rgba_bytes) != expected:
        raise ValueError(f"Expected {expected} RGBA bytes, got {len(rgba_bytes)}")

    stride = width * 4
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # Filter type 0 (None)
        row_start = y * stride
        raw.extend(rgba_bytes[row_start : row_start + stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    compressed = zlib.compress(bytes(raw), level=9)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", compressed)
        + _png_chunk(b"IEND", b"")
    )


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 == edge0:
        return 0.0 if x < edge0 else 1.0
    t = _clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _mix_rgb(
    c1: tuple[int, int, int, int],
    c2: tuple[int, int, int, int],
    t: float,
) -> tuple[int, int, int, int]:
    t = _clamp(t, 0.0, 1.0)
    return (
        int(round(_lerp(c1[0], c2[0], t))),
        int(round(_lerp(c1[1], c2[1], t))),
        int(round(_lerp(c1[2], c2[2], t))),
        int(round(_lerp(c1[3], c2[3], t))),
    )


def _alpha_over(
    dst: tuple[int, int, int, int],
    src: tuple[int, int, int, int],
    cov: float = 1.0,
) -> tuple[int, int, int, int]:
    sa = (src[3] / 255.0) * _clamp(cov, 0.0, 1.0)
    if sa <= 0.001:
        return dst
    if sa >= 0.999:
        return (src[0], src[1], src[2], 255)
    da = dst[3] / 255.0
    out_a = sa + da * (1.0 - sa)
    if out_a <= 1e-6:
        return TRANSPARENT
    r = (src[0] * sa + dst[0] * da * (1.0 - sa)) / out_a
    g = (src[1] * sa + dst[1] * da * (1.0 - sa)) / out_a
    b = (src[2] * sa + dst[2] * da * (1.0 - sa)) / out_a
    return (
        int(round(_clamp(r, 0.0, 255.0))),
        int(round(_clamp(g, 0.0, 255.0))),
        int(round(_clamp(b, 0.0, 255.0))),
        int(round(_clamp(out_a * 255.0, 0.0, 255.0))),
    )


def _point_in_poly(x: float, y: float, poly: tuple[tuple[float, float], ...]) -> bool:
    inside = False
    n = len(poly)
    px1, py1 = poly[0]
    for idx in range(1, n + 1):
        px2, py2 = poly[idx % n]
        if (py1 > y) != (py2 > y):
            x_intersect = (px2 - px1) * (y - py1) / (py2 - py1 + 1e-12) + px1
            if x < x_intersect:
                inside = not inside
        px1, py1 = px2, py2
    return inside


def _sd_rounded_box(px: float, py: float, half_w: float, half_h: float, radius: float) -> float:
    qx = abs(px) - half_w + radius
    qy = abs(py) - half_h + radius
    out_d = math.hypot(max(qx, 0.0), max(qy, 0.0))
    in_d = min(max(qx, qy), 0.0)
    return out_d + in_d - radius


def _sd_regular_octagon(px: float, py: float, r: float) -> float:
    ax = abs(px)
    ay = abs(py)
    diag = (ax + ay) * 0.70710678
    return max(ax, ay, diag) - r


# Geometric Delta-Wing Interceptor Polygons in normalized emblem space [-1, 1]
_MAIN_WING_POLY = (
    (0.0, -0.72),
    (0.62, 0.28),
    (0.42, 0.36),
    (0.18, 0.22),
    (0.0, 0.32),
    (-0.18, 0.22),
    (-0.42, 0.36),
    (-0.62, 0.28),
)

_INNER_FUSELAGE_POLY = (
    (0.0, -0.76),
    (0.16, -0.12),
    (0.20, 0.30),
    (0.0, 0.40),
    (-0.20, 0.30),
    (-0.16, -0.12),
)

_WING_STRIPE_LEFT = (
    (-0.20, -0.14),
    (-0.52, 0.24),
    (-0.41, 0.30),
    (-0.17, 0.02),
)

_WING_STRIPE_RIGHT = (
    (0.20, -0.14),
    (0.52, 0.24),
    (0.41, 0.30),
    (0.17, 0.02),
)

_CANOPY_POLY = (
    (0.0, -0.44),
    (0.085, -0.15),
    (0.0, 0.06),
    (-0.085, -0.15),
)


def _sample_canyon_emblem_core(u: float, v: float) -> tuple[int, int, int, int]:
    """Samples the canyon + delta-wing artwork in local coordinates u, v in [-1, 1]."""
    # Sky gradient: deep midnight navy top -> warm amber horizon glow
    horizon_glow = _clamp((v + 0.85) / 1.75, 0.0, 1.0)
    col = _mix_rgb(NAVY_DEEP, NAVY_HIGH, horizon_glow * 0.72)

    # Radial sunset/reactor core glow behind the ascending jet
    sun_dist = math.hypot(u, v - 0.10)
    if sun_dist < 0.78:
        sun_t = (1.0 - sun_dist / 0.78) ** 2.0
        col = _alpha_over(col, (245, 158, 11, 115), sun_t)

    # Crisp retro sun disc / horizon scanlines
    sun_disc_d = math.hypot(u, v - 0.06)
    if sun_disc_d < 0.36 and v < 0.26:
        # Horizontal retro synth scan cuts on lower half of sun
        band = int((v + 0.35) * 26.0)
        if v < -0.02 or (band % 2 == 0):
            col = _alpha_over(col, AMBER_GLOW, 0.32 * (1.0 - sun_disc_d / 0.36))

    # Glowing cyan canyon river channel down the center bottom
    if v > -0.10:
        river_half_w = 0.11 + 0.21 * ((v + 0.10) / 1.10)
        au = abs(u)
        if au < river_half_w + 0.06:
            glow_cov = 1.0 - _smoothstep(river_half_w * 0.7, river_half_w + 0.06, au)
            col = _alpha_over(col, (34, 211, 238, 150), glow_cov * _smoothstep(-0.10, 0.20, v))
            if au < river_half_w * 0.45:
                col = _alpha_over(col, CYAN_BRIGHT, 0.35 * _smoothstep(0.0, 0.5, v))

    # Stepped glowing terracotta & amber canyon walls on left and right
    au = abs(u)
    # Outer cliff ridge
    ridge_outer_x = 0.30 + 0.22 * (1.0 - _clamp((v + 0.75) / 1.65, 0.0, 1.0)) + 0.05 * math.sin(v * 7.5)
    # Inner lower terrace
    ridge_inner_x = 0.46 + 0.24 * (1.0 - _clamp((v + 0.45) / 1.45, 0.0, 1.0)) + 0.04 * math.cos(v * 9.0)

    if v > -0.68 and au > ridge_outer_x:
        cliff_cov = _smoothstep(ridge_outer_x, ridge_outer_x + 0.025, au)
        cliff_col = _mix_rgb(TERRACOTTA_MID, TERRACOTTA_DARK, _clamp((au - ridge_outer_x) * 2.2, 0.0, 1.0))
        col = _alpha_over(col, cliff_col, cliff_cov)
        # Bright glowing amber rim edge along canyon silhouette
        rim = 1.0 - _smoothstep(0.0, 0.045, abs(au - ridge_outer_x))
        if rim > 0.0:
            col = _alpha_over(col, AMBER_GOLD, rim * 0.92)

    if v > -0.35 and au > ridge_inner_x:
        inner_cov = _smoothstep(ridge_inner_x, ridge_inner_x + 0.025, au)
        col = _alpha_over(col, (69, 26, 11, 255), inner_cov)
        rim2 = 1.0 - _smoothstep(0.0, 0.038, abs(au - ridge_inner_x))
        if rim2 > 0.0:
            col = _alpha_over(col, AMBER_GLOW, rim2 * 0.65)

    # Twin cyan plasma thruster plumes beneath the delta-wing jet
    for engine_x in (-0.13, 0.13):
        if 0.28 <= v <= 0.88:
            t_plume = (v - 0.28) / 0.60
            plume_w = 0.085 * (1.0 - 0.72 * t_plume)
            dx = abs(u - engine_x)
            if dx < plume_w * 2.2:
                outer = (1.0 - _smoothstep(0.0, plume_w * 2.2, dx)) * (1.0 - t_plume)
                col = _alpha_over(col, NEON_CYAN, outer * 0.88)
            if dx < plume_w * 0.85:
                inner = (1.0 - _smoothstep(0.0, plume_w * 0.85, dx)) * (1.0 - t_plume * 0.85)
                col = _alpha_over(col, (240, 253, 255, 255), inner * 0.95)

    # Forward cyan plasma laser bolts above jet nose
    for bolt_x in (-0.19, 0.19):
        if -0.92 <= v <= -0.62:
            dx = abs(u - bolt_x)
            if dx < 0.045:
                col = _alpha_over(col, NEON_CYAN, (1.0 - dx / 0.045) * 0.85)
            if dx < 0.018:
                col = _alpha_over(col, (255, 255, 255, 255), 0.92)

    # Delta-Wing Jet Drop Shadow for crisp contrast
    if _point_in_poly(u, v - 0.045, _MAIN_WING_POLY):
        col = _alpha_over(col, (4, 8, 18, 190), 0.75)

    # Main Swept Delta Wings
    if _point_in_poly(u, v, _MAIN_WING_POLY):
        # Subtle metallic left/right lighting gradient
        wing_shade = _mix_rgb(JET_WHITE, JET_SILVER, _clamp(0.35 + u * 0.55, 0.0, 1.0))
        col = _alpha_over(col, wing_shade, 1.0)

    # Amber Tactical Wing Stripes
    if _point_in_poly(u, v, _WING_STRIPE_LEFT) or _point_in_poly(u, v, _WING_STRIPE_RIGHT):
        col = _alpha_over(col, AMBER_GOLD, 1.0)

    # Central Armored Spine / Fuselage
    if _point_in_poly(u, v, _INNER_FUSELAGE_POLY):
        fuselage_col = JET_WHITE if u < 0.0 else _mix_rgb(JET_WHITE, JET_SILVER, 0.35)
        col = _alpha_over(col, fuselage_col, 1.0)
        if abs(u) < 0.025 and -0.68 < v < 0.28:
            col = _alpha_over(col, JET_SLATE, 0.45)

    # Glowing Neon Cyan Cockpit Canopy
    if _point_in_poly(u, v, _CANOPY_POLY):
        canopy_col = _mix_rgb(CYAN_BRIGHT, NEON_CYAN, _clamp((v + 0.44) / 0.50, 0.0, 1.0))
        col = _alpha_over(col, canopy_col, 1.0)
        if u < -0.01 and -0.36 < v < -0.18:
            col = _alpha_over(col, (255, 255, 255, 255), 0.75)

    return col


def _render_master_icon(size: int, mode: str) -> list[tuple[int, int, int, int]]:
    """Renders a master RGBA buffer for 'square', 'round', 'foreground', or 'splash'."""
    pixels: list[tuple[int, int, int, int]] = [TRANSPARENT] * (size * size)
    inv = 2.0 / size
    aa = 2.5 / size

    for py in range(size):
        ny = (py + 0.5) * inv - 1.0
        row_offset = py * size
        for px in range(size):
            nx = (px + 0.5) * inv - 1.0

            if mode == "square":
                # Full-bleed rounded-square legacy icon
                d = _sd_rounded_box(nx, ny, 0.94, 0.94, 0.22)
                if d > aa:
                    pixels[row_offset + px] = TRANSPARENT
                    continue
                mask_cov = 1.0 - _smoothstep(-aa, aa, d)
                scene = _sample_canyon_emblem_core(nx / 0.88, ny / 0.88)
                # Crisp amber/cyan inner bezel
                border_t = 1.0 - _smoothstep(0.0, 0.055, abs(d + 0.045))
                if border_t > 0.0:
                    rim_col = _mix_rgb(AMBER_GOLD, NEON_CYAN, _clamp((ny + 1.0) * 0.5, 0.0, 1.0))
                    scene = _alpha_over(scene, rim_col, border_t * 0.90)
                pixels[row_offset + px] = (scene[0], scene[1], scene[2], int(round(255 * mask_cov)))

            elif mode == "round":
                # Circular legacy icon
                r = math.hypot(nx, ny)
                d = r - 0.94
                if d > aa:
                    pixels[row_offset + px] = TRANSPARENT
                    continue
                mask_cov = 1.0 - _smoothstep(-aa, aa, d)
                scene = _sample_canyon_emblem_core(nx / 0.86, ny / 0.86)
                ring_t = 1.0 - _smoothstep(0.0, 0.055, abs(r - 0.895))
                if ring_t > 0.0:
                    rim_col = _mix_rgb(AMBER_GOLD, NEON_CYAN, _clamp((ny + 1.0) * 0.5, 0.0, 1.0))
                    scene = _alpha_over(scene, rim_col, ring_t * 0.95)
                pixels[row_offset + px] = (scene[0], scene[1], scene[2], int(round(255 * mask_cov)))

            elif mode == "foreground":
                # Android adaptive icon foreground: safe zone is central 66/108 (~0.611 diameter -> radius 0.56 in [-1,1])
                safe_scale = 0.55
                d = _sd_regular_octagon(nx, ny, safe_scale)
                if d > aa + 0.04:
                    pixels[row_offset + px] = TRANSPARENT
                    continue
                if d > 0.0:
                    # Subtle outer glow inside safe margin
                    glow_cov = 1.0 - _smoothstep(0.0, 0.04, d)
                    pixels[row_offset + px] = (34, 211, 238, int(round(95 * glow_cov)))
                    continue
                mask_cov = 1.0 - _smoothstep(-aa, aa, d)
                scene = _sample_canyon_emblem_core(nx / safe_scale, ny / safe_scale)
                bezel_t = 1.0 - _smoothstep(0.0, 0.032, abs(d + 0.022))
                if bezel_t > 0.0:
                    rim_col = _mix_rgb(AMBER_GOLD, NEON_CYAN, _clamp((ny / safe_scale + 1.0) * 0.5, 0.0, 1.0))
                    scene = _alpha_over(scene, rim_col, bezel_t * 0.95)
                pixels[row_offset + px] = (scene[0], scene[1], scene[2], int(round(255 * mask_cov)))

            elif mode == "splash":
                # Octagonal arcade crest centered for launch splash screen
                crest_r = 0.80
                d = _sd_regular_octagon(nx, ny, crest_r)
                if d > aa + 0.06:
                    pixels[row_offset + px] = TRANSPARENT
                    continue
                if d > 0.0:
                    glow_cov = 1.0 - _smoothstep(0.0, 0.06, d)
                    pixels[row_offset + px] = (245, 158, 11, int(round(110 * glow_cov)))
                    continue
                mask_cov = 1.0 - _smoothstep(-aa, aa, d)
                scene = _sample_canyon_emblem_core(nx / crest_r, ny / crest_r)
                bezel_t = 1.0 - _smoothstep(0.0, 0.042, abs(d + 0.030))
                if bezel_t > 0.0:
                    rim_col = _mix_rgb(AMBER_GLOW, NEON_CYAN, _clamp((ny / crest_r + 1.0) * 0.5, 0.0, 1.0))
                    scene = _alpha_over(scene, rim_col, bezel_t * 0.96)
                pixels[row_offset + px] = (scene[0], scene[1], scene[2], int(round(255 * mask_cov)))

    return pixels


def _downsample_rgba(
    src: list[tuple[int, int, int, int]],
    src_size: int,
    dst_size: int,
) -> bytes:
    """Area-averaging box downsample with premultiplied alpha for crisp edges."""
    if dst_size == src_size:
        out = bytearray(dst_size * dst_size * 4)
        idx = 0
        for r, g, b, a in src:
            out[idx] = r
            out[idx + 1] = g
            out[idx + 2] = b
            out[idx + 3] = a
            idx += 4
        return bytes(out)

    scale = src_size / dst_size
    out = bytearray(dst_size * dst_size * 4)
    out_idx = 0

    for dy in range(dst_size):
        sy0 = dy * scale
        sy1 = (dy + 1) * scale
        iy0 = int(math.floor(sy0))
        iy1 = min(src_size - 1, int(math.ceil(sy1)) - 1)

        for dx in range(dst_size):
            sx0 = dx * scale
            sx1 = (dx + 1) * scale
            ix0 = int(math.floor(sx0))
            ix1 = min(src_size - 1, int(math.ceil(sx1)) - 1)

            sum_pr = 0.0
            sum_pg = 0.0
            sum_pb = 0.0
            sum_a = 0.0
            sum_w = 0.0

            for iy in range(iy0, iy1 + 1):
                wy = min(iy + 1.0, sy1) - max(float(iy), sy0)
                if wy <= 0.0:
                    continue
                row = iy * src_size
                for ix in range(ix0, ix1 + 1):
                    wx = min(ix + 1.0, sx1) - max(float(ix), sx0)
                    if wx <= 0.0:
                        continue
                    w = wx * wy
                    r, g, b, a = src[row + ix]
                    af = a / 255.0
                    sum_pr += r * af * w
                    sum_pg += g * af * w
                    sum_pb += b * af * w
                    sum_a += af * w
                    sum_w += w

            if sum_w <= 1e-9 or sum_a <= 1e-6:
                out[out_idx : out_idx + 4] = b"\x00\x00\x00\x00"
            else:
                avg_a = _clamp(sum_a / sum_w, 0.0, 1.0)
                inv_a = 1.0 / sum_a
                out[out_idx] = int(round(_clamp(sum_pr * inv_a, 0.0, 255.0)))
                out[out_idx + 1] = int(round(_clamp(sum_pg * inv_a, 0.0, 255.0)))
                out[out_idx + 2] = int(round(_clamp(sum_pb * inv_a, 0.0, 255.0)))
                out[out_idx + 3] = int(round(avg_a * 255.0))
            out_idx += 4

    return bytes(out)


def generate_audio_assets(repo_root: Path) -> list[Path]:
    audio_dir = repo_root / "assets" / "audio"
    audio_specs = (
        ("fire.wav", _synth_fire),
        ("explosion.wav", _synth_explosion),
        ("refuel.wav", _synth_refuel),
        ("fuel_low.wav", _synth_fuel_low),
        ("checkpoint.wav", _synth_checkpoint),
        ("game_over.wav", _synth_game_over),
        ("ui_click.wav", _synth_ui_click),
    )

    generated: list[Path] = []
    for filename, builder in audio_specs:
        target = audio_dir / filename
        _write_wav(target, builder())
        generated.append(target)
    return generated


def generate_icon_assets(repo_root: Path) -> list[Path]:
    icons_root = repo_root / "launcher_icons"
    icons_root.mkdir(parents=True, exist_ok=True)

    legacy_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    foreground_sizes = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }

    master_square = _render_master_icon(384, "square")
    master_round = _render_master_icon(384, "round")
    master_fg = _render_master_icon(432, "foreground")
    master_splash = _render_master_icon(512, "splash")

    generated: list[Path] = []

    for folder, size in legacy_sizes.items():
        mipmap_dir = icons_root / folder
        mipmap_dir.mkdir(parents=True, exist_ok=True)

        sq_path = mipmap_dir / "ic_launcher.png"
        sq_rgba = _downsample_rgba(master_square, 384, size)
        sq_path.write_bytes(_encode_rgba_png(size, size, sq_rgba))
        generated.append(sq_path)

        rd_path = mipmap_dir / "ic_launcher_round.png"
        rd_rgba = _downsample_rgba(master_round, 384, size)
        rd_path.write_bytes(_encode_rgba_png(size, size, rd_rgba))
        generated.append(rd_path)

    for folder, size in foreground_sizes.items():
        mipmap_dir = icons_root / folder
        mipmap_dir.mkdir(parents=True, exist_ok=True)

        fg_path = mipmap_dir / "ic_launcher_foreground.png"
        fg_rgba = _downsample_rgba(master_fg, 432, size)
        fg_path.write_bytes(_encode_rgba_png(size, size, fg_rgba))
        generated.append(fg_path)

    splash_path = icons_root / "splash_emblem.png"
    splash_rgba = _downsample_rgba(master_splash, 512, 256)
    splash_path.write_bytes(_encode_rgba_png(256, 256, splash_rgba))
    generated.append(splash_path)

    return generated


def _verify_assets(wav_files: list[Path], png_files: list[Path]) -> None:
    if len(wav_files) != 7:
        raise RuntimeError(f"Expected 7 WAV files, got {len(wav_files)}")
    if len(png_files) != 16:
        raise RuntimeError(f"Expected 16 PNG files, got {len(png_files)}")

    for wav_path in wav_files:
        raw = wav_path.read_bytes()
        if len(raw) <= 44 or raw[:4] != b"RIFF" or raw[8:12] != b"WAVE":
            raise RuntimeError(f"Invalid WAV header or empty file: {wav_path}")
        with wave.open(str(wav_path), "rb") as wf:
            if wf.getnchannels() != 1 or wf.getsampwidth() != 2 or wf.getframerate() != SAMPLE_RATE:
                raise RuntimeError(f"Unexpected WAV format in {wav_path}")
            if wf.getnframes() <= 0:
                raise RuntimeError(f"Zero frames in {wav_path}")

    for png_path in png_files:
        raw = png_path.read_bytes()
        if len(raw) <= 64 or raw[:8] != b"\x89PNG\r\n\x1a\n":
            raise RuntimeError(f"Invalid PNG signature or empty file: {png_path}")
        w, h = struct.unpack(">II", raw[16:24])
        if w <= 0 or h <= 0:
            raise RuntimeError(f"Invalid PNG dimensions in {png_path}: {w}x{h}")


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    wav_files = generate_audio_assets(repo_root)
    png_files = generate_icon_assets(repo_root)
    _verify_assets(wav_files, png_files)

    print(f"Generated & verified {len(wav_files)} WAV files:")
    for p in wav_files:
        print(f"  - {p.relative_to(repo_root)} ({p.stat().st_size} bytes)")

    print(f"Generated & verified {len(png_files)} PNG files:")
    for p in png_files:
        w, h = struct.unpack(">II", p.read_bytes()[16:24])
        print(f"  - {p.relative_to(repo_root)} ({w}x{h}, {p.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
