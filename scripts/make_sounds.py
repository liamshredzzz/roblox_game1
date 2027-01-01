#!/usr/bin/env python3
"""Makes every sound in the game from scratch, so that all of it is original.

Needs numpy and ffmpeg. Usage: python3 scripts/make_sounds.py
The files go in assets/sounds. See src/shared/Config/SoundConfig.luau for how
they are used.
"""

import subprocess
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(5)


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def decay(t, speed, attack=0.004):
    return np.minimum(1, t / attack) * np.exp(-t * speed)


def sweep(t, start, end, curve=6.0):
    """The phase of a tone that slides from one pitch to another."""
    pitch = end + (start - end) * np.exp(-t * curve)
    return 2 * np.pi * np.cumsum(pitch) / RATE


def filtered(signal, low, high, loop=False):
    """Keeps only a band of pitches. Works in one go, so a loop stays a loop."""
    size = len(signal) if loop else len(signal) * 2
    spectrum = np.fft.rfft(signal, size)
    pitch = np.fft.rfftfreq(size, 1 / RATE)
    spectrum *= 1 / (1 + (pitch / high) ** 4) * (1 - 1 / (1 + (pitch / max(low, 1)) ** 4))
    return np.fft.irfft(spectrum, size)[: len(signal)]


def noise(seconds, low, high, loop=False):
    made = filtered(rng.standard_normal(int(RATE * seconds)), low, high, loop)
    return made / np.max(np.abs(made))


def bell(note, seconds, speed=7.0):
    t = times(seconds)
    tone = np.sin(2 * np.pi * note * t) + 0.35 * np.sin(4 * np.pi * note * t) + 0.12 * np.sin(6 * np.pi * note * t)
    return tone * decay(t, speed)


def place(target, start, sound, volume=1.0, wrap=False):
    first = int(start * RATE)
    if wrap:
        np.add.at(target, np.arange(first, first + len(sound)) % len(target), sound * volume)
    else:
        sound = sound[: max(0, len(target) - first)]
        target[first : first + len(sound)] += sound * volume


def save(name, signal, peak=0.8, loop=False):
    signal = signal / np.max(np.abs(signal)) * peak
    if not loop:
        fade = min(len(signal), int(0.01 * RATE))
        signal[-fade:] *= np.linspace(1, 0, fade)
    raw = OUT / f"{name}.wav"
    with wave.open(str(raw), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((signal * 32767).astype("<i2").tobytes())
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", raw, "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT / f"{name}.ogg"],
        check=True,
    )
    raw.unlink()


def note(steps):
    """Steps are semitones from middle C."""
    return 261.63 * 2 ** (steps / 12)


# --- Short sounds ---


def tune(notes, gap, seconds, speed):
    made = np.zeros(int(RATE * (gap * len(notes) + seconds)))
    for index, step in enumerate(notes):
        place(made, index * gap, bell(note(step), seconds, speed))
    return made


def make_effects():
    save("click", bell(note(19), 0.07, 60) + 0.3 * noise(0.07, 1500, 6000) * decay(times(0.07), 120))
    save("coin", tune([23, 28], 0.055, 0.28, 14), 0.6)
    save("star", tune([12, 19, 24], 0.05, 0.5, 8), 0.7)
    save("stunt", tune([7, 12, 16, 19], 0.055, 0.35, 10), 0.7)
    save("checkpoint", tune([12, 19], 0.11, 0.6, 7), 0.7)
    save("record", tune([12, 16, 19, 24, 19, 24], 0.085, 0.7, 6), 0.7)

    t = times(0.35)
    save("land", np.sin(sweep(t, 150, 55, 18)) * decay(t, 14) + 0.45 * noise(0.35, 150, 1400) * decay(t, 22))

    t = times(0.6)
    boing = np.sin(sweep(t, 180, 620, 7) + 2.2 * np.sin(2 * np.pi * 17 * t) * np.exp(-5 * t))
    save("spring", boing * decay(t, 6), 0.7)

    t = times(0.8)
    crash = np.sin(sweep(t, 210, 45, 9)) * decay(t, 7) + 0.8 * noise(0.8, 200, 2800) * decay(t, 10)
    for start, pitch in ((0.09, 540), (0.2, 710), (0.33, 430)):  # bits bouncing away
        place(crash, start, bell(pitch, 0.18, 26), 0.28)
    save("crash", crash)

    t = times(0.9)
    save("fall", np.sin(sweep(t, 900, 170, 2.2) + 0.5 * np.sin(2 * np.pi * 9 * t)) * decay(t, 2.4, 0.02), 0.6)

    fanfare = np.zeros(int(RATE * 1.9))
    for start, steps, seconds in ((0, (0, 7, 12), 0.3), (0.16, (4, 7, 12), 0.3), (0.32, (7, 12, 16), 0.3), (0.5, (12, 16, 19, 24), 1.4)):
        for step in steps:
            place(fanfare, start, bell(note(step), seconds, 3.2))
    save("finish", fanfare)


# --- Loops: a whole number of waves, so that the join cannot be heard ---


def exhaust(firings, seconds, strike, tones, rough):
    """A one-cylinder engine: a burst for every firing, rung through its exhaust.

    tones are the pitches the pipe rings at, as (pitch, volume, how fast it dies).
    They sit mostly above 250 Hz, because tablet speakers play little below that.
    """
    t = times(0.12)
    burst = sum(volume * np.sin(2 * np.pi * pitch * t) * np.exp(-t * speed) for pitch, volume, speed in tones)
    burst += strike * filtered(rng.standard_normal(len(t)), 500, 4500) * np.exp(-t * 90)
    made = np.zeros(int(RATE * seconds))
    for index in range(firings):
        # No two firings are quite alike, which is what makes it growl.
        late = rng.uniform(0, 0.06 * rough) * seconds / firings
        place(made, index * seconds / firings + late, burst, 1 + rng.uniform(-rough, rough), True)
    return made


def make_loops():
    # Pulling hard, at 78 firings a second
    revs = exhaust(156, 2.0, 0.8, ((210, 0.8, 230), (430, 1, 260), (790, 1, 330), (1350, 0.8, 420), (2200, 0.5, 600)), 0.3)
    revs = np.tanh(2.2 * revs / np.max(np.abs(revs)))
    save("engine", filtered(revs, 110, 4200, loop=True), 0.75, loop=True)
    # Ticking over, at 24 firings a second
    idle = exhaust(48, 2.0, 0.6, ((170, 0.9, 110), (340, 1, 140), (620, 0.8, 190), (1100, 0.5, 260)), 0.3)
    idle = np.tanh(1.6 * idle / np.max(np.abs(idle)))
    save("idle", filtered(idle, 90, 3200, loop=True), 0.75, loop=True)
    save("tires", noise(2.0, 250, 1100, loop=True), 0.5, loop=True)


# --- Music ---


def pluck(step, seconds, bright):
    t = times(seconds)
    pitch = note(step)
    tone = sum(np.sin(2 * np.pi * pitch * n * t) / n ** (2.4 - bright) for n in (1, 2, 3, 4, 5))
    return tone * decay(t, 5.5)


def bass_note(step, seconds):
    t = times(seconds)
    pitch = note(step)
    return np.tanh(1.6 * np.sin(2 * np.pi * pitch * t) + 0.5 * np.sin(4 * np.pi * pitch * t)) * decay(t, 3.5)


def kick():
    t = times(0.22)
    return np.sin(sweep(t, 160, 48, 30)) * decay(t, 16)


def song(name, tempo, chords, melody, busy):
    """One bar for each chord; the melody is a list of eighth notes, None for a rest."""
    eighth = 60 / tempo / 2
    made = np.zeros(int(RATE * eighth * 8 * len(chords)))
    snare = noise(0.16, 900, 6000) * decay(times(0.16), 26)
    hat = noise(0.05, 5000, 12000) * decay(times(0.05), 80)
    for bar, (root, shape) in enumerate(chords):
        start = bar * 8 * eighth
        for beat in range(8):
            now = start + beat * eighth
            if beat in ((0, 3, 4, 6) if busy else (0, 4)):
                place(made, now, bass_note(root - 24, eighth * 1.7), 0.5, True)
            place(made, now, pluck(root + shape[(0, 1, 2, 1, 0, 2, 1, 2)[beat]], 0.5, 0.3), 0.16, True)
            place(made, now, hat, 0.09 if beat % 2 else 0.05, True)
            if beat in (0, 4) or (busy and beat == 7 and bar % 2):
                place(made, now, kick(), 0.75, True)
            if beat in (2, 6):
                place(made, now, snare, 0.22 if busy else 0.12, True)
    for index, step in enumerate(melody):
        if step is not None:
            place(made, index * eighth, pluck(step + 12, 0.9, 0.9), 0.3, True)
    save(name, made, 0.7, loop=True)


MAJOR, MINOR = (0, 4, 7), (0, 3, 7)
_ = None


def make_music():
    # Relaxed and sunny
    song(
        "menu-music",
        104,
        [(0, MAJOR), (9, MINOR), (5, MAJOR), (7, MAJOR)] * 2 + [(5, MAJOR), (7, MAJOR), (4, MINOR), (9, MINOR), (5, MAJOR), (7, MAJOR), (0, MAJOR), (0, MAJOR)],
        [4, _, 7, _, 9, 7, _, 4, _, _, 0, _, 4, _, _, _, 5, _, 9, _, 12, 9, _, 5, 7, _, _, 2, _, _, _, _]
        + [4, _, 7, _, 9, 7, _, 12, _, _, 9, _, 7, _, _, _, 5, _, 9, _, 12, _, 14, _, 11, _, _, 7, _, _, _, _]
        + [9, _, _, 12, _, _, 9, _, 11, _, _, 14, _, _, 11, _, 12, _, 11, _, 7, _, 4, _, 9, _, _, _, 4, _, _, _]
        + [9, _, 12, _, 9, _, 5, _, 11, _, 14, _, 11, _, 7, _, 12, _, _, 7, _, _, 4, _, 0, _, _, _, _, _, _, _],
        False,
    )
    # Quicker, for riding
    song(
        "ride-music",
        138,
        [(2, MINOR), (10 - 12, MAJOR), (5, MAJOR), (0, MAJOR)] * 2 + [(7, MINOR), (2, MINOR), (10 - 12, MAJOR), (0, MAJOR)] * 2,
        [2, _, 5, 9, _, 5, 9, _, 10, _, 9, 5, _, 2, _, _, 9, _, 12, 9, _, 5, _, 9, 7, _, 4, _, 7, _, _, _]
        + [2, _, 5, 9, _, 5, 9, _, 14, _, 10, 9, _, 5, _, _, 9, _, 12, 14, _, 12, _, 9, 7, _, 12, _, 7, _, _, _]
        + [10, _, 10, _, 14, _, 10, _, 9, _, 5, _, 9, _, _, _, 10, _, 9, _, 5, _, 2, _, 4, _, 7, _, 4, _, _, _]
        + [10, _, 14, _, 10, _, 7, _, 9, _, 14, _, 9, _, 5, _, 10, _, 9, _, 10, _, 14, _, 12, _, 7, _, 4, _, _, _],
        True,
    )


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    make_effects()
    make_loops()
    make_music()
    for file in sorted(OUT.glob("*.ogg")):
        print(f"{file.name}: {file.stat().st_size // 1024} KB")
