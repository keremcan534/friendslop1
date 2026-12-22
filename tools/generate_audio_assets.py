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
    for stage in range(4):
        write_wav(os.path.join(AMB_DIR, f"kitchen_stage_{stage}.wav"), gen_ambience(stage))
    print("Generated all WAV audio assets successfully.")


if __name__ == "__main__":
    main()
