#!/usr/bin/env python3
"""
Procedural SVG sprite (seed, withered, dry hazard, guard dog icon) and WAV audio asset generator for SoloFarm.
"""

import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES_CROPS = os.path.join(ROOT, "assets", "sprites", "crops")
SPRITES_WORLD = os.path.join(ROOT, "assets", "sprites", "world")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")


def ensure_dirs():
    for d in (SPRITES_CROPS, SPRITES_WORLD, AUDIO_DIR):
        os.makedirs(d, exist_ok=True)


def write_svg(path: str, width: int, height: int, body: str, defs: str = "") -> None:
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}">\n'
    )
    if defs:
        svg += f"  <defs>\n{defs}\n  </defs>\n"
    svg += body + "\n</svg>\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


def generate_active_svg_sprites():
    # Stage 0: Seed mound
    write_svg(
        os.path.join(SPRITES_CROPS, "stage_seed.svg"), 160, 160,
        """
  <ellipse cx="80" cy="118" rx="34" ry="13" fill="#6F401C" opacity="0.45"/>
  <path d="M52 118 Q80 96 108 118 Z" fill="#8D5524" stroke="#5A3310" stroke-width="2.5"/>
  <ellipse cx="70" cy="109" rx="5" ry="3.2" transform="rotate(-20 70 109)" fill="#F7DC6F" stroke="#B7950B" stroke-width="1.4"/>
  <ellipse cx="83" cy="105" rx="5" ry="3.2" transform="rotate(15 83 105)" fill="#F9E79F" stroke="#B7950B" stroke-width="1.4"/>
  <ellipse cx="92" cy="111" rx="4.5" ry="3" transform="rotate(-10 92 111)" fill="#F4D03F" stroke="#B7950B" stroke-width="1.4"/>
"""
    )

    # Stage 5: Withered
    write_svg(
        os.path.join(SPRITES_CROPS, "stage_withered.svg"), 160, 160,
        """
  <ellipse cx="80" cy="122" rx="30" ry="10" fill="#2A1708" opacity="0.4"/>
  <path d="M80 121 Q74 96 64 82" stroke="#6E5233" stroke-width="5" stroke-linecap="round" fill="none"/>
  <path d="M80 121 Q87 95 98 84" stroke="#5E4429" stroke-width="4.5" stroke-linecap="round" fill="none"/>
  <path d="M74 96 C58 98 48 106 52 114 C64 114 72 104 74 96 Z" fill="#8C6D46" stroke="#4D371F" stroke-width="2"/>
  <path d="M88 94 C104 96 113 105 108 113 C96 113 90 103 88 94 Z" fill="#7D5E3A" stroke="#4D371F" stroke-width="2"/>
  <path d="M64 82 C54 78 46 84 48 92 C58 92 63 87 64 82 Z" fill="#9E7E53" stroke="#4D371F" stroke-width="2"/>
"""
    )

    # Dry plot overlay
    write_svg(
        os.path.join(SPRITES_CROPS, "hazard_dry.svg"), 160, 160,
        """
  <path d="M46 118 L58 112 L68 122 M94 114 L106 120 L114 112" stroke="#4D290E" stroke-width="2.5" fill="none" stroke-linecap="round" opacity="0.75"/>
  <g transform="translate(42, 66)">
    <circle cx="0" cy="0" r="14" fill="#FFF3D1" stroke="#E07A1F" stroke-width="2.2"/>
    <path d="M0 -8 C5 -1 6 3 6 5 A6 6 0 1 1 -6 5 C-6 3 -5 -1 0 -8 Z" fill="#3DB2FF" stroke="#1565A8" stroke-width="1.6"/>
    <line x1="-5" y1="6" x2="5" y2="-4" stroke="#E63946" stroke-width="2.4" stroke-linecap="round"/>
  </g>
"""
    )

    # Guard Dog icon (used in shop dog tab & dog food item)
    dog_idle = """
  <ellipse cx="60" cy="102" rx="34" ry="10" fill="#2A5E22" opacity="0.32"/>
  <path d="M84 82 Q100 68 94 58" fill="none" stroke="#E59838" stroke-width="8" stroke-linecap="round"/>
  <ellipse cx="64" cy="82" rx="22" ry="18" fill="#F2AA4C" stroke="#7A4811" stroke-width="2.8"/>
  <ellipse cx="56" cy="86" rx="12" ry="12" fill="#FFF2D6"/>
  <ellipse cx="46" cy="96" rx="7" ry="5" fill="#FFF2D6" stroke="#7A4811" stroke-width="2.2"/>
  <ellipse cx="72" cy="96" rx="7" ry="5" fill="#FFF2D6" stroke="#7A4811" stroke-width="2.2"/>
  <circle cx="52" cy="52" r="20" fill="#F2AA4C" stroke="#7A4811" stroke-width="2.8"/>
  <polygon points="36,42 32,22 47,34" fill="#D9822B" stroke="#7A4811" stroke-width="2.5" stroke-linejoin="round"/>
  <polygon points="68,42 72,22 57,34" fill="#D9822B" stroke="#7A4811" stroke-width="2.5" stroke-linejoin="round"/>
  <ellipse cx="50" cy="59" rx="11" ry="8" fill="#FFF4DC"/>
  <circle cx="44" cy="48" r="2.8" fill="#231815"/>
  <circle cx="60" cy="48" r="2.8" fill="#231815"/>
  <ellipse cx="50" cy="56" rx="4" ry="2.8" fill="#231815"/>
  <path d="M46 62 Q50 66 54 62" fill="none" stroke="#231815" stroke-width="2" stroke-linecap="round"/>
  <path d="M38 67 Q52 74 66 67" fill="none" stroke="#E63946" stroke-width="5" stroke-linecap="round"/>
  <circle cx="51" cy="72" r="3.5" fill="#FFD166" stroke="#8C5A00" stroke-width="1.2"/>
"""
    write_svg(os.path.join(SPRITES_WORLD, "guard_dog_idle.svg"), 120, 120, dog_idle)


# ---------------------------------------------------------------------------
# COZY SOUND EFFECTS & LOOPABLE BGM (16-bit 44.1kHz mono WAV)
# ---------------------------------------------------------------------------
SAMPLE_RATE = 44100


def write_wav(path: str, samples):
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        packed = bytearray()
        for s in samples:
            val = max(-0.98, min(0.98, s))
            packed.extend(struct.pack("<h", int(val * 32767)))
        wf.writeframes(bytes(packed))


def synth_note(freq: float, dur: float, amp: float = 0.35, wave_type: str = "sine",
               attack: float = 0.008, decay: float = 0.08) -> list:
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        if t < attack:
            env = t / max(0.001, attack)
        else:
            env = math.exp(-(t - attack) / max(0.005, decay))
        if t > dur - 0.015:
            env *= max(0.0, (dur - t) / 0.015)

        if wave_type == "sine":
            val = math.sin(2.0 * math.pi * freq * t) + 0.25 * math.sin(4.0 * math.pi * freq * t)
        elif wave_type == "triangle":
            p = (t * freq) % 1.0
            val = 4.0 * abs(p - 0.5) - 1.0
        else:
            val = math.sin(2.0 * math.pi * freq * t)
        out.append(val * env * amp)
    return out


def mix_into(buf: list, start_sec: float, src: list):
    idx = int(start_sec * SAMPLE_RATE)
    for i, v in enumerate(src):
        pos = idx + i
        if 0 <= pos < len(buf):
            buf[pos] += v


def generate_audio():
    rng = random.Random(42)

    write_wav(os.path.join(AUDIO_DIR, "sfx_click.wav"), synth_note(680, 0.06, 0.28, "triangle", 0.002, 0.02))

    buf = [0.0] * int(SAMPLE_RATE * 0.28)
    mix_into(buf, 0.0, synth_note(220, 0.09, 0.35, "triangle", 0.004, 0.03))
    mix_into(buf, 0.06, synth_note(523.25, 0.14, 0.25, "sine", 0.005, 0.06))
    mix_into(buf, 0.11, synth_note(659.25, 0.16, 0.24, "sine", 0.005, 0.07))
    write_wav(os.path.join(AUDIO_DIR, "sfx_plant.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.42)
    for k, f in enumerate((420, 560, 740, 620, 880)):
        mix_into(buf, k * 0.055, synth_note(f, 0.12, 0.22, "sine", 0.004, 0.04))
    write_wav(os.path.join(AUDIO_DIR, "sfx_water.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.2)
    mix_into(buf, 0.0, synth_note(950, 0.06, 0.2, "triangle", 0.002, 0.02))
    mix_into(buf, 0.07, synth_note(1180, 0.07, 0.2, "triangle", 0.002, 0.02))
    write_wav(os.path.join(AUDIO_DIR, "sfx_weed.wav"), buf)

    n_spray = int(SAMPLE_RATE * 0.28)
    spray = []
    for i in range(n_spray):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.04) * math.pi * 0.5) * math.exp(-t / 0.11)
        noise = rng.uniform(-0.22, 0.22)
        spray.append(noise * env + 0.15 * math.sin(2 * math.pi * (800 - t * 600) * t) * env)
    write_wav(os.path.join(AUDIO_DIR, "sfx_spray.wav"), spray)

    buf = [0.0] * int(SAMPLE_RATE * 0.45)
    for k, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        mix_into(buf, k * 0.06, synth_note(f, 0.18, 0.22, "sine", 0.005, 0.08))
    write_wav(os.path.join(AUDIO_DIR, "sfx_fert.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.22)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        f = 180 - 90 * min(1.0, t / 0.15)
        buf[i] = (0.35 * math.sin(2 * math.pi * f * t) + rng.uniform(-0.08, 0.08)) * math.exp(-t / 0.07)
    write_wav(os.path.join(AUDIO_DIR, "sfx_shovel.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.42)
    for k, f in enumerate((587.33, 739.99, 880.0, 1174.66)):
        mix_into(buf, k * 0.055, synth_note(f, 0.2, 0.26, "sine", 0.004, 0.08))
    write_wav(os.path.join(AUDIO_DIR, "sfx_harvest.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.38)
    mix_into(buf, 0.0, synth_note(987.77, 0.12, 0.26, "sine", 0.003, 0.05))
    mix_into(buf, 0.08, synth_note(1318.51, 0.26, 0.28, "sine", 0.003, 0.11))
    write_wav(os.path.join(AUDIO_DIR, "sfx_coin.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.36)
    mix_into(buf, 0.0, synth_note(660, 0.08, 0.22, "triangle", 0.003, 0.03))
    mix_into(buf, 0.07, synth_note(880, 0.08, 0.22, "triangle", 0.003, 0.03))
    mix_into(buf, 0.14, synth_note(1318.51, 0.2, 0.24, "sine", 0.003, 0.09))
    write_wav(os.path.join(AUDIO_DIR, "sfx_steal.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.45)
    for start in (0.0, 0.18):
        dur = 0.12
        n = int(SAMPLE_RATE * dur)
        for i in range(n):
            t = i / SAMPLE_RATE
            f = 340 - 160 * (t / dur)
            env = math.sin((t / dur) * math.pi)
            val = (0.45 * math.sin(2 * math.pi * f * t) + 0.25 * math.sin(4 * math.pi * f * t)) * env
            idx = int(start * SAMPLE_RATE) + i
            if idx < len(buf):
                buf[idx] += val
    write_wav(os.path.join(AUDIO_DIR, "sfx_dog.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.9)
    for start, freq in ((0.0, 523.25), (0.11, 659.25), (0.22, 783.99), (0.35, 1046.50)):
        mix_into(buf, start, synth_note(freq, 0.45, 0.26, "sine", 0.006, 0.18))
    mix_into(buf, 0.35, synth_note(523.25, 0.5, 0.16, "triangle", 0.01, 0.22))
    write_wav(os.path.join(AUDIO_DIR, "sfx_levelup.wav"), buf)

    buf = [0.0] * int(SAMPLE_RATE * 0.22)
    mix_into(buf, 0.0, synth_note(190, 0.16, 0.28, "triangle", 0.005, 0.07))
    write_wav(os.path.join(AUDIO_DIR, "sfx_error.wav"), buf)

    total_dur = 16.0
    bgm = [0.0] * int(SAMPLE_RATE * total_dur)
    chords = [
        (0.0, [261.63, 329.63, 392.00]),
        (2.0, [220.00, 261.63, 329.63]),
        (4.0, [174.61, 220.00, 261.63]),
        (6.0, [196.00, 246.94, 293.66]),
        (8.0, [261.63, 329.63, 392.00]),
        (10.0, [220.00, 261.63, 329.63]),
        (12.0, [174.61, 220.00, 261.63]),
        (14.0, [196.00, 246.94, 293.66]),
    ]
    for start, freqs in chords:
        for f in freqs:
            mix_into(bgm, start, synth_note(f * 0.5, 1.9, 0.055, "sine", 0.08, 1.1))

    melody = [
        (0.0, 523.25), (0.5, 659.25), (1.0, 783.99), (1.5, 659.25),
        (2.0, 587.33), (2.5, 523.25), (3.0, 440.00), (3.5, 523.25),
        (4.0, 698.46), (4.5, 659.25), (5.0, 587.33), (5.5, 523.25),
        (6.0, 587.33), (6.5, 659.25), (7.0, 783.99), (7.5, 587.33),
        (8.0, 523.25), (8.5, 659.25), (9.0, 783.99), (9.5, 880.00),
        (10.0, 783.99), (10.5, 659.25), (11.0, 587.33), (11.5, 523.25),
        (12.0, 440.00), (12.5, 523.25), (13.0, 659.25), (13.5, 587.33),
        (14.0, 523.25), (14.5, 493.88), (15.0, 392.00), (15.5, 493.88),
    ]
    for start, f in melody:
        mix_into(bgm, start, synth_note(f, 0.55, 0.11, "sine", 0.015, 0.25))

    write_wav(os.path.join(AUDIO_DIR, "bgm_farm.wav"), bgm)


def main():
    ensure_dirs()
    generate_active_svg_sprites()
    generate_audio()
    import generate_spritesheets
    generate_spritesheets.main()
    print("Generated active SVG sprites, sequence spritesheets, and WAV audio assets.")


if __name__ == "__main__":
    main()
