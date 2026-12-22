"""Generates 1930s vintage-horror procedural WAV SFX and ambience for friendslop1."""
import math
import os
import random
import struct
import wave

SAMPLE_RATE = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "audio", "sfx")
AMB_DIR = os.path.join(ROOT, "audio", "ambience")


def write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(v * 32767)))
        wf.writeframes(bytes(frames))


def gen_scrub() -> list[float]:
    n = int(SAMPLE_RATE * 0.14)
    rng = random.Random(101)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / n
        env = math.sin(math.pi * t)
        white = rng.uniform(-1.0, 1.0)
        hp = white - prev * 0.65
        prev = white
        bubble = 0.25 * math.sin(2.0 * math.pi * (420.0 + 280.0 * t) * (i / SAMPLE_RATE))
        out.append((hp * 0.35 + bubble) * env * 0.65)
    return out


def gen_clean_ding() -> list[float]:
    n = int(SAMPLE_RATE * 0.35)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 9.0)
        s = (
            0.55 * math.sin(2.0 * math.pi * 1046.5 * t)
            + 0.30 * math.sin(2.0 * math.pi * 1568.0 * t)
            + 0.15 * math.sin(2.0 * math.pi * 2093.0 * t)
        )
        out.append(s * env * 0.6)
    return out


def gen_bell() -> list[float]:
    n = int(SAMPLE_RATE * 0.65)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 4.5)
        s = (
            0.5 * math.sin(2.0 * math.pi * 880.0 * t)
            + 0.35 * math.sin(2.0 * math.pi * 1790.0 * t)
            + 0.25 * math.sin(2.0 * math.pi * 2650.0 * t)
        )
        out.append(s * env * 0.7)
    return out


def gen_shutter_slam() -> list[float]:
    n = int(SAMPLE_RATE * 0.32)
    rng = random.Random(202)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 14.0)
        thud = math.sin(2.0 * math.pi * (110.0 * math.exp(-t * 8.0)) * t)
        rattle = rng.uniform(-1.0, 1.0) * math.exp(-t * 22.0) * 0.55
        out.append((thud * 0.75 + rattle) * env * 0.85)
    return out


def gen_parry_clang() -> list[float]:
    n = int(SAMPLE_RATE * 0.30)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 11.0)
        s = (
            0.45 * math.sin(2.0 * math.pi * 620.0 * t)
            + 0.40 * math.sin(2.0 * math.pi * 1340.0 * t)
            + 0.25 * math.sin(2.0 * math.pi * 2170.0 * t)
        )
        out.append(s * env * 0.8)
    return out


def gen_bite_crunch() -> list[float]:
    n = int(SAMPLE_RATE * 0.26)
    rng = random.Random(303)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 13.0)
        growl = math.sin(2.0 * math.pi * 92.0 * t) * 0.65
        snap = rng.uniform(-1.0, 1.0) * 0.55
        out.append((growl + snap) * env * 0.85)
    return out


def gen_genie_whoosh() -> list[float]:
    n = int(SAMPLE_RATE * 0.75)
    rng = random.Random(404)
    out = []
    for i in range(n):
        u = i / n
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * u)
        freq = 280.0 + 520.0 * u + 40.0 * math.sin(2.0 * math.pi * 7.0 * t)
        shimmer = 0.45 * math.sin(2.0 * math.pi * freq * t) + 0.25 * math.sin(2.0 * math.pi * (freq * 1.5) * t)
        puff = rng.uniform(-1.0, 1.0) * 0.18
        out.append((shimmer + puff) * env * 0.65)
    return out


def gen_ui_click() -> list[float]:
    n = int(SAMPLE_RATE * 0.06)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 55.0)
        out.append(math.sin(2.0 * math.pi * 740.0 * t) * env * 0.55)
    return out


def gen_jumpscare() -> list[float]:
    n = int(SAMPLE_RATE * 1.15)
    rng = random.Random(666)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t * 45.0) * math.exp(-max(0.0, t - 0.35) * 3.2)
        dissonance = (
            0.35 * math.sin(2.0 * math.pi * (185.0 + 35.0 * math.sin(24.0 * t)) * t)
            + 0.35 * math.sin(2.0 * math.pi * (261.6 * 1.06) * t)
            + 0.30 * math.sin(2.0 * math.pi * (510.0 + 90.0 * math.sin(40.0 * t)) * t)
        )
        shriek = rng.uniform(-1.0, 1.0) * 0.45
        raw = (dissonance + shriek) * env
        clipped = math.tanh(raw * 2.2) * 0.92
        out.append(clipped)
    return out


def gen_ambience(stage: int) -> list[float]:
    dur = 2.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(700 + stage)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        lp = lp * 0.92 + noise * 0.08
        hum = 0.18 * math.sin(2.0 * math.pi * (55.0 + stage * 9.0) * t)
        beat = 0.0
        if stage >= 2:
            rate = 1.6 if stage == 2 else 2.8
            phase = (t * rate) % 1.0
            if phase < 0.14:
                beat = 0.42 * math.sin(math.pi * phase / 0.14) * math.sin(2.0 * math.pi * 62.0 * t)
        eerie = 0.0
        if stage >= 1:
            eerie = (0.08 * stage) * math.sin(2.0 * math.pi * (311.0 + 14.0 * math.sin(2.5 * t)) * t)
        fade = 1.0
        if i < 400:
            fade = i / 400.0
        elif i > n - 400:
            fade = (n - i) / 400.0
        out.append((lp * (0.25 + 0.1 * stage) + hum + beat + eerie) * 0.55 * fade)
    return out


# --- 3-wall shift cues -----------------------------------------------------------------------
# Every cue is mono; AudioManager pans it to its wall at runtime.


def _n(seconds: float) -> int:
    return int(SAMPLE_RATE * seconds)


def _tone(freq: float, t: float) -> float:
    return math.sin(2.0 * math.pi * freq * t)


def _fade(i: int, n: int, edge: int = 220) -> float:
    return min(1.0, i / edge, (n - i) / edge)


def _hits(seconds: float, times: list[tuple[float, float]], voice) -> list[float]:
    """Mixes short percussive hits: times holds (start, volume), voice(t, index) one hit."""
    n = _n(seconds)
    out = [0.0] * n
    for index, (start, volume) in enumerate(times):
        first = _n(start)
        for i in range(first, n):
            t = (i - first) / SAMPLE_RATE
            if t > 0.6:
                break
            out[i] += voice(t, index) * volume
    return [math.tanh(s) * _fade(i, n) for i, s in enumerate(out)]


def gen_vent_scratch() -> list[float]:
    rng = random.Random(1101)

    def claw(t: float, index: int) -> float:
        env = math.exp(-t * 16.0) * min(1.0, t * 90.0)
        grit = rng.uniform(-1.0, 1.0) * (0.55 + 0.45 * _tone(38.0 + index * 6.0, t))
        ring = 0.35 * _tone(1230.0 - index * 70.0, t) + 0.2 * _tone(2310.0, t)
        return (grit * 0.8 + ring) * env

    return _hits(1.0, [(0.0, 0.7), (0.16, 0.8), (0.31, 0.9), (0.62, 0.75), (0.74, 0.6)], claw)


def gen_vent_flee() -> list[float]:
    def tap(t: float, index: int) -> float:
        return (_tone(310.0 - index * 14.0, t) + 0.5 * _tone(890.0, t)) * math.exp(-t * 38.0)

    times = [(0.055 * k + 0.0016 * k * k, 0.9 * math.exp(-k * 0.2)) for k in range(11)]
    return _hits(0.95, times, tap)


def gen_door_breath() -> list[float]:
    n = _n(1.9)
    rng = random.Random(1102)
    out = []
    lp = 0.0
    lp2 = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / 1.9
        inhale = math.sin(math.pi * u / 0.42) if u < 0.42 else 0.0
        exhale = math.sin(math.pi * (u - 0.48) / 0.52) if u > 0.48 else 0.0
        mix = 0.10 if u < 0.45 else 0.05
        lp += (rng.uniform(-1.0, 1.0) - lp) * mix
        lp2 += (lp - lp2) * 0.35
        growl = _tone(64.0 + 5.0 * _tone(5.0, t), t) * exhale * 0.28
        out.append(math.tanh((lp2 * 4.2 * (inhale * 0.7 + exhale) + growl) * 1.3) * _fade(i, n) * 0.9)
    return out


def gen_footsteps_fade() -> list[float]:
    def step(t: float, index: int) -> float:
        return _tone(95.0 * math.exp(-t * 6.0) + 30.0, t) * math.exp(-t * 17.0)

    return _hits(1.7, [(0.0, 1.0), (0.38, 0.75), (0.77, 0.5), (1.17, 0.28)], step)


def _creak(seconds: float, low: float, high: float, seed: int) -> list[float]:
    n = _n(seconds)
    rng = random.Random(seed)
    out = []
    phase = 0.0
    wobble = 0.0
    for i in range(n):
        u = i / n
        wobble += (rng.uniform(-1.0, 1.0) - wobble) * 0.004
        freq = low + (high - low) * math.sin(math.pi * u * 0.8) + wobble * 260.0
        phase = (phase + freq / SAMPLE_RATE) % 1.0
        stick = (1.0 - phase) ** 6 - 0.14
        out.append(math.tanh(stick * 1.8) * math.sin(math.pi * u) ** 0.6 * 0.55 * _fade(i, n))
    return out


def gen_door_creak() -> list[float]:
    return _creak(1.0, 60.0, 190.0, 1103)


def gen_metal_creak() -> list[float]:
    return _creak(0.9, 190.0, 520.0, 1104)


def gen_electric_spark() -> list[float]:
    n = _n(0.55)
    rng = random.Random(1105)
    out = []
    crackle = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        if rng.random() < 0.016 * math.exp(-t * 3.0):
            crackle = rng.uniform(0.6, 1.0)
        crackle *= 0.985
        buzz = 0.3 if _tone(100.0, t) > 0.2 else -0.3
        out.append((rng.uniform(-1.0, 1.0) * crackle + buzz * math.exp(-t * 7.0)) * 0.8 * _fade(i, n, 60))
    return out


def gen_light_switch() -> list[float]:
    def click(t: float, index: int) -> float:
        return (_tone(1900.0 - index * 700.0, t) + 0.6 * _tone(320.0, t)) * math.exp(-t * 130.0)

    return _hits(0.16, [(0.0, 0.6), (0.045, 0.95)], click)


def _hiss(seconds: float, seed: int, shape, tail_loop: bool = False) -> list[float]:
    n = _n(seconds)
    rng = random.Random(seed)
    extra = _n(0.12) if tail_loop else 0
    raw = []
    prev = 0.0
    for _i in range(n + extra):
        white = rng.uniform(-1.0, 1.0)
        raw.append((white - prev * 0.82) * 0.42)
        prev = white
    for i in range(extra):
        # Cross-fade the tail into the head so the loop has no click.
        k = i / extra
        raw[i] = raw[i] * k + raw[n + i] * (1.0 - k)
    return [raw[i] * shape(i / n) for i in range(n)]


def gen_pipe_hiss() -> list[float]:
    return _hiss(0.95, 1106, lambda u: math.sin(math.pi * u) ** 0.5 * (0.75 + 0.25 * math.sin(u * 60.0)) * 0.8)


def gen_steam_vent() -> list[float]:
    return _hiss(1.2, 1107, lambda _u: 0.75, tail_loop=True)


def gen_pipe_rattle() -> list[float]:
    rng = random.Random(1108)

    def clank(t: float, index: int) -> float:
        body = 0.6 * _tone(470.0 + index % 3 * 85.0, t) + 0.4 * _tone(1290.0, t) + 0.25 * _tone(2050.0, t)
        return (body + rng.uniform(-0.4, 0.4)) * math.exp(-t * 26.0)

    return _hits(0.95, [(0.09 * k, 0.55 + 0.35 * ((k * 5) % 3) / 2.0) for k in range(9)], clank)


def gen_heater_hum() -> list[float]:
    n = _n(2.0)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Whole cycles only, so the two-second loop is seamless.
        beat = 0.85 + 0.15 * _tone(1.0, t)
        out.append((0.4 * _tone(60.0, t) + 0.25 * _tone(120.0, t) + 0.12 * _tone(240.0, t) + 0.05 * _tone(601.0, t)) * beat * 0.7)
    return out


def gen_sill_rattle() -> list[float]:
    rng = random.Random(1109)

    def knock(t: float, index: int) -> float:
        return (_tone(230.0 + index * 11.0, t) * 0.8 + rng.uniform(-0.6, 0.6)) * math.exp(-t * 55.0)

    return _hits(0.6, [(0.0, 0.7), (0.07, 0.5), (0.13, 0.65), (0.3, 0.55), (0.36, 0.4)], knock)


def gen_tell_bell_watcher() -> list[float]:
    """A bell heard backwards: the thing outside is mocking the service bell."""
    n = _n(1.3)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-(1.3 - t) * 3.4)
        s = 0.5 * _tone(660.0, t) + 0.35 * _tone(1342.0, t) + 0.2 * _tone(1987.0, t)
        out.append(s * env * 0.62 * _fade(i, n, 120))
    return out


def gen_tell_melody_fiend() -> list[float]:
    n = _n(1.9)
    notes = [196.0, 233.1, 220.0, 174.6]
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        slot = min(3, int(t / 0.47))
        local = t - slot * 0.47
        env = min(1.0, local * 14.0) * min(1.0, max(0.0, 0.5 - local) * 9.0)
        f = notes[slot] * (1.0 + 0.012 * _tone(5.5, t))
        s = 0.6 * _tone(f, t) + 0.28 * _tone(f * 2.0, t) + 0.1 * _tone(f * 3.0, t)
        out.append(s * env * 0.6 * _fade(i, n))
    return out


def gen_tell_grease_gremlin() -> list[float]:
    rng = random.Random(1110)

    def blob(t: float, index: int) -> float:
        f = 140.0 + index * 31.0 + 460.0 * t
        return (_tone(f, t) + rng.uniform(-0.25, 0.25)) * math.exp(-t * 15.0) * min(1.0, t * 70.0)

    return _hits(1.2, [(0.0, 0.8), (0.12, 0.6), (0.29, 0.85), (0.52, 0.6), (0.62, 0.7), (0.86, 0.5)], blob)


def gen_tell_blind_mimic() -> list[float]:
    rng = random.Random(1111)
    n = _n(1.5)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        sniff = 0.0
        for start, length in ((0.0, 0.17), (0.25, 0.17), (0.52, 0.5)):
            if start <= t < start + length:
                sniff = math.sin(math.pi * (t - start) / length)
        lp += (rng.uniform(-1.0, 1.0) - lp) * 0.3
        tick = 0.5 * _tone(1500.0, t - 1.2) * math.exp(-(t - 1.2) * 60.0) if t > 1.2 else 0.0
        out.append((lp * 1.1 * sniff + tick) * _fade(i, n))
    return out


def gen_tell_fast_lunger() -> list[float]:
    rng = random.Random(1112)

    def claw(t: float, index: int) -> float:
        return (_tone(720.0 + index * 40.0, t) * 0.5 + rng.uniform(-0.7, 0.7)) * math.exp(-t * 60.0)

    times = [(0.9 * (1.0 - (1.0 - k / 12.0) ** 0.6), 0.35 + 0.05 * k) for k in range(12)]
    hits = _hits(1.15, times, claw)
    return [math.tanh(s + 0.35 * _tone(58.0, i / SAMPLE_RATE) * (i / len(hits)) * _fade(i, len(hits))) for i, s in enumerate(hits)]


def gen_water_drip() -> list[float]:
    def drip(t: float, index: int) -> float:
        return _tone(620.0 + index * 90.0 + 2600.0 * t, t) * math.exp(-t * 34.0)

    return _hits(0.8, [(0.0, 0.8), (0.33, 0.6), (0.52, 0.7)], drip)


def gen_drain_gurgle() -> list[float]:
    rng = random.Random(1113)
    n = _n(1.4)
    out = []
    phase = 0.0
    freq = 150.0
    for i in range(n):
        u = i / n
        if i % 900 == 0:
            freq = rng.uniform(90.0, 260.0) * (1.0 + u * 0.8)
        phase += freq * (1.0 + 0.5 * math.sin(i * 0.004)) / SAMPLE_RATE
        out.append((0.6 * math.sin(2.0 * math.pi * phase) + rng.uniform(-0.16, 0.16)) * math.sin(math.pi * u) ** 0.5 * 0.7)
    return out


def gen_broom_bang() -> list[float]:
    rng = random.Random(1114)

    def bang(t: float, index: int) -> float:
        body = 0.8 * _tone(172.0, t) + 0.5 * _tone(655.0, t) + 0.35 * _tone(1480.0, t)
        return (body + rng.uniform(-0.8, 0.8) * math.exp(-t * 60.0)) * math.exp(-t * 14.0)

    return _hits(0.45, [(0.0, 1.0)], bang)


def gen_harmonica_riff() -> list[float]:
    n = _n(1.7)
    notes = [(392.0, 0.0, 0.3), (466.2, 0.28, 0.25), (523.3, 0.5, 0.3), (466.2, 0.78, 0.2), (392.0, 0.96, 0.7)]
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for freq, start, length in notes:
            local = t - start
            if 0.0 <= local < length:
                env = min(1.0, local * 40.0) * min(1.0, (length - local) * 18.0)
                f = freq * (1.0 + 0.006 * _tone(6.0, t))
                s += sum(_tone(f * k, t) / k for k in (1, 2, 3, 4, 5)) * env * 0.34
        out.append(math.tanh(s) * (0.86 + 0.14 * _tone(9.0, t)) * _fade(i, n))
    return out


def gen_rag_splash() -> list[float]:
    return _hiss(0.5, 1115, lambda u: min(1.0, u * 30.0) * math.exp(-u * 5.0) * (0.8 + 0.2 * math.sin(u * 90.0)))


def gen_shutter_pull() -> list[float]:
    rng = random.Random(1116)

    def ratchet(t: float, index: int) -> float:
        return (_tone(150.0 + index * 7.0, t) + rng.uniform(-0.7, 0.7)) * math.exp(-t * 48.0)

    return _hits(1.0, [(0.075 * k, 0.6) for k in range(12)], ratchet)


def gen_register_ching() -> list[float]:
    def part(t: float, index: int) -> float:
        if index < 2:
            return (_tone(260.0, t) + _tone(1100.0, t) * 0.5) * math.exp(-t * 70.0)
        return (0.6 * _tone(2093.0, t) + 0.4 * _tone(3136.0, t) + 0.2 * _tone(4186.0, t)) * math.exp(-t * 7.0)

    return _hits(0.85, [(0.0, 0.7), (0.07, 0.8), (0.14, 0.7), (0.2, 0.45)], part)


def gen_plate_clink() -> list[float]:
    def clink(t: float, index: int) -> float:
        return (0.6 * _tone(2450.0 + index * 180.0, t) + 0.4 * _tone(3890.0, t)) * math.exp(-t * 34.0)

    return _hits(0.25, [(0.0, 0.6), (0.05, 0.4)], clink)


def gen_glass_wipe() -> list[float]:
    n = _n(0.42)
    out = []
    phase = 0.0
    for i in range(n):
        u = i / n
        phase += (880.0 + 420.0 * math.sin(math.pi * u * 2.0)) / SAMPLE_RATE
        out.append(math.sin(2.0 * math.pi * phase) * math.sin(math.pi * u) * 0.3)
    return out


SHIFT_SFX = {
    "vent_scratch": gen_vent_scratch,
    "vent_flee": gen_vent_flee,
    "door_breath": gen_door_breath,
    "footsteps_fade": gen_footsteps_fade,
    "door_creak": gen_door_creak,
    "metal_creak": gen_metal_creak,
    "electric_spark": gen_electric_spark,
    "light_switch": gen_light_switch,
    "pipe_hiss": gen_pipe_hiss,
    "pipe_rattle": gen_pipe_rattle,
    "steam_vent": gen_steam_vent,
    "heater_hum": gen_heater_hum,
    "sill_rattle": gen_sill_rattle,
    "tell_bell_watcher": gen_tell_bell_watcher,
    "tell_melody_fiend": gen_tell_melody_fiend,
    "tell_grease_gremlin": gen_tell_grease_gremlin,
    "tell_blind_mimic": gen_tell_blind_mimic,
    "tell_fast_lunger": gen_tell_fast_lunger,
    "water_drip": gen_water_drip,
    "drain_gurgle": gen_drain_gurgle,
    "broom_bang": gen_broom_bang,
    "harmonica_riff": gen_harmonica_riff,
    "rag_splash": gen_rag_splash,
    "shutter_pull": gen_shutter_pull,
    "register_ching": gen_register_ching,
    "plate_clink": gen_plate_clink,
    "glass_wipe": gen_glass_wipe,
}


def main() -> None:
    write_wav(os.path.join(SFX_DIR, "scrub.wav"), gen_scrub())
    write_wav(os.path.join(SFX_DIR, "clean_ding.wav"), gen_clean_ding())
    write_wav(os.path.join(SFX_DIR, "bell.wav"), gen_bell())
    write_wav(os.path.join(SFX_DIR, "shutter_slam.wav"), gen_shutter_slam())
    write_wav(os.path.join(SFX_DIR, "parry_clang.wav"), gen_parry_clang())
    write_wav(os.path.join(SFX_DIR, "bite_crunch.wav"), gen_bite_crunch())
    write_wav(os.path.join(SFX_DIR, "genie_whoosh.wav"), gen_genie_whoosh())
    write_wav(os.path.join(SFX_DIR, "ui_click.wav"), gen_ui_click())
    write_wav(os.path.join(SFX_DIR, "jumpscare.wav"), gen_jumpscare())
    for name, generate in SHIFT_SFX.items():
        write_wav(os.path.join(SFX_DIR, f"{name}.wav"), generate())
    for stage in range(4):
        write_wav(os.path.join(AMB_DIR, f"kitchen_stage_{stage}.wav"), gen_ambience(stage))
    print("Generated all WAV audio assets successfully.")


if __name__ == "__main__":
    main()
