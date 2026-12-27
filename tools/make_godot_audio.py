"""Render Snek Feed's original Godot soundtrack and effects.

Run python3 tools/make_godot_audio.py with numpy and ffmpeg (libvorbis).
All times are seconds unless marked as beats. Pitches are MIDI note numbers.
"""

import subprocess
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[1] / "godot" / "audio"
RATE = 44100
TAU = 2 * np.pi
RNG = np.random.default_rng(531)
BEAT = 60 / 75


def hz(key):
    return 440 * 2 ** ((key - 69) / 12)


def timebase(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def envelope(t, attack=0.005, release=0.025):
    return np.sin(np.pi / 2 * np.minimum(1, np.minimum(t / attack, (t[-1] - t) / release))) ** 2


def mix(track, start, sound):
    """The score and ambience live on a circle, including early humanized attacks."""
    i = round(start * RATE) % len(track)
    n = min(len(track) - i, len(sound))
    track[i : i + n] += sound[:n]
    track[: len(sound) - n] += sound[n:]


def noise(t, center, width):
    # A periodic band of air, also usable as a loop without a crossfade.
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    spectrum = np.exp(-0.5 * ((f - center) / width) ** 2) * np.exp(1j * RNG.uniform(0, TAU, len(f)))
    spectrum[0] = 0
    x = np.fft.irfft(spectrum, n=len(t))
    return x / x.std()


def brush(seconds, center, width, decay):
    t = timebase(seconds)
    return noise(t, center, width) * envelope(t, 0.004) * np.exp(-t / decay)


# Each mode has its own frequency ratio, strike strength and relative decay time.
MODES = {
    "wood": [(1, 1, 1), (1.52, 0.34, 0.48), (2.74, 0.22, 0.36), (4.1, 0.12, 0.24)],
    "tine": [(1, 1, 1), (2.01, 0.21, 0.52), (3.07, 0.09, 0.36), (5.92, 0.09, 0.18)],
    "glass": [(1, 1, 1), (1.004, 0.38, 0.93), (2.34, 0.14, 0.46), (3.56, 0.065, 0.3)],
    "box": [(1, 1, 1), (2, 0.22, 0.64), (3.96, 0.11, 0.32), (5.48, 0.05, 0.23)],
    "felt": [(1, 1, 1), (2.001, 0.43, 0.74), (3.005, 0.19, 0.5), (4.015, 0.09, 0.3), (5.03, 0.04, 0.21)],
    "bass": [(1, 1, 1), (2, 0.3, 0.7), (3, 0.11, 0.48)],
}


def strike(key, seconds, kind="tine"):
    t = timebase(seconds)
    x = np.zeros_like(t)
    pitch = hz(key) * RNG.uniform(0.9994, 1.0006)
    for ratio, strength, sustain in MODES[kind]:
        f = pitch * ratio
        x += strength / (1 + (f / 3100) ** 6) * np.sin(TAU * f * t) * np.exp(-4.4 * t / (seconds * sustain))
    attack = {"wood": 0.002, "felt": 0.014, "bass": 0.027}.get(kind, 0.005)
    return x * envelope(t, attack, 0.04)


def harp(key, seconds):
    # Karplus-Strong delay line. Interpolate the fractional period so the
    # averaging filter's half-sample delay doesn't sharpen the short strings.
    period = RATE / hz(key)
    n = int(period - 0.5)
    fraction = period - 0.5 - n
    ring = RNG.normal(size=n)
    ring -= ring.mean()
    x = np.zeros_like(timebase(seconds))
    x[:n] = ring
    for i in range(n, len(x)):
        j = i - n
        x[i] = 0.49 * ((1 - fraction) * x[j] + x[j - 1] + fraction * x[j - 2])
    x = np.cumsum(x)
    # Reject slow drift from integrating the string displacement.
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    x = np.fft.irfft(np.fft.rfft(x) * (1 - np.exp(-((f / 70) ** 4))), n=len(x))
    return x / max(abs(x)) * envelope(timebase(seconds), 0.006, 0.08)


def glide(seconds, keys, voice=False, attack=0.008):
    t = timebase(seconds)
    pitch = np.interp(t, np.linspace(0, t[-1], len(keys)), [hz(k) for k in keys])
    if voice:
        pitch *= 1 + 0.012 * np.sin(TAU * 7 * t)
    phase = TAU * np.cumsum(pitch) / RATE
    x = np.sin(phase)
    if voice:
        for k in range(2, 7):
            x += 0.8 / k * np.exp(-(((pitch * k - 1250) / 730) ** 2)) * np.sin(k * phase)
        x += 0.045 * noise(t, 1400, 650)
    else:
        x += 0.15 * np.sin(2 * phase) * np.exp(-25 * t)
    return x * envelope(t, attack, seconds * 0.52)


def room(x, loop=False):
    wet = x.copy()
    for delay, gain in [
        (0.013, 0.082),
        (0.021, 0.064),
        (0.032, 0.052),
        (0.047, 0.04),
        (0.068, 0.028),
        (0.094, 0.018),
        (0.127, 0.012),
    ]:
        i = round(delay * RATE)
        wet[i:] += gain * x[:-i]
        if loop:
            wet[:i] += gain * x[-i:]
    return wet


def chip(key, seconds, square=True):
    t = timebase(seconds)
    x = np.zeros_like(t)
    for k in range(1, 13, 2):
        if k * hz(key) < 3500:
            x += np.sin(TAU * k * hz(key) * t) / (k if square else (-1) ** (k // 2) * k * k)
    return x * envelope(t, 0.003, 0.034) * np.exp(-2 * t / seconds)


def effect(name, seconds, events, peak=-6):
    t = timebase(seconds)
    x = np.zeros_like(t)
    for start, volume, sound in events:
        assert round(start * RATE) + len(sound) <= len(t), name
        mix(x, start, volume * sound)
    x = room(x, name == "purr")
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    x = np.fft.irfft(np.fft.rfft(x) / (1 + (f / 7700) ** 10), n=len(t))
    if name != "purr":
        x *= envelope(t, 0.002, 0.03)
    x *= 10 ** (peak / 20) / max(abs(x))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", ""))
        stream.writeframes(np.rint(x * 32767).astype("<i2").tobytes())


def effects():
    effect("pet", 0.32, [(0, 1, strike(72, 0.29)), (0.007, 0.082, brush(0.135, 1500, 800, 0.047))])
    effect("tap", 0.09, [(0, 1, strike(67, 0.075, "wood")), (0, 0.18, brush(0.05, 1700, 900, 0.012))])
    effect(
        "plop",
        0.19,
        [
            (0, 0.85, glide(0.098, [67, 55, 48])),
            (0.021, 0.18, brush(0.15, 1100, 800, 0.044)),
            (0.045, 0.3, strike(60, 0.122, "wood")),
        ],
    )
    effect(
        "buy", 0.42, [(0, 0.76, strike(60, 0.09, "wood")), (0.044, 0.7, strike(76, 0.18)), (0.14, 1, strike(81, 0.26))]
    )
    crunch = [(i, 0.32, brush(0.062, 2200, 1050, 0.016)) for i in [0, 0.011, 0.029, 0.04, 0.067]]
    effect(
        "munch",
        0.24,
        [
            *crunch,
            (0, 0.65, strike(60, 0.12, "wood")),
            (0.043, 0.48, glide(0.105, [60, 67, 64])),
            (0.095, 0.32, glide(0.11, [64, 52])),
        ],
    )
    effect("deny", 0.36, [(i, 1, strike(k, 0.164, "wood")) for i, k in [(0, 55), (0.17, 52)]])
    effect("boop", 0.2, [(0, 1, glide(0.166, [64, 76, 76, 67], True))])
    effect(
        "pop", 0.235, [(0, 1, glide(0.16, [67, 72, 72, 72, 72, 72, 72, 72, 72, 72])), (0.012, 0.58, strike(72, 0.2))]
    )
    effect("greet", 0.38, [(0, 0.75, glide(0.11, [67, 76, 74], True)), (0.134, 1, glide(0.215, [72, 81, 79], True))])
    t = timebase(0.7)
    air = noise(t, 930, 490) * envelope(t, 0.17, 0.22)
    effect("blow", 0.74, [(0, 0.28, air), (0.04, 0.68, glide(0.64, [48, 55, 52, 60, 57, 64, 67], attack=0.4))], -10)
    t = timebase(2.4)
    breath = 0.72 - 0.23 * np.cos(TAU * t / 2.4)
    pulse = (0.5 + 0.5 * np.cos(TAU * 60 * t / 2.4 + 0.45 * np.sin(TAU * t / 2.4))) ** 2
    rumble = (
        np.sin(TAU * 314 * t / 2.4)
        + 0.31 * np.sin(TAU * 628 * t / 2.4)
        + 0.52 * noise(t, 180, 92)
        + 0.11 * noise(t, 770, 340)
    )
    effect("purr", 2.4, [(0, 1, breath * (0.28 + pulse) * rumble)], -15)
    effect(
        "yawn",
        0.94,
        [(0, 1, glide(0.87, [55, 60, 67, 72, 72, 67, 60, 55], True, 0.25)), (0.51, 0.17, brush(0.4, 930, 460, 0.25))],
        -9,
    )
    effect(
        "sneeze",
        0.62,
        [
            (0, 0.58, glide(0.21, [60, 72], True, 0.14)),
            (0.26, 0.45, brush(0.29, 2200, 1000, 0.085)),
            (0.268, 1, glide(0.23, [81, 72, 60, 55], True)),
        ],
    )
    effect(
        "hat",
        0.48,
        [
            (0, 0.33, brush(0.215, 650, 500, 0.062)),
            (0.02, 0.52, strike(55, 0.17, "wood")),
            (0.102, 0.64, strike(81, 0.35, "glass")),
        ],
    )
    effect("chime", 1.05, [(0, 1, strike(84, 1, "glass"))], -3)
    wings = [(i * 0.058, 0.095, brush(0.09, 1900, 650, 0.042)) for i in range(6)]
    effect(
        "flutter",
        0.69,
        wings + [(i * 0.085, 0.7, strike(k, 0.41, "glass")) for i, k in enumerate([79, 84, 81, 88])],
        -4,
    )
    effect(
        "level",
        1.16,
        [(i * 0.102, 1, strike(k, 0.57, "box")) for i, k in enumerate([60, 67, 72, 76, 79, 84])]
        + [(0.51, 0.55, strike(76, 0.64, "glass"))],
        -3,
    )
    effect(
        "badge",
        1.08,
        [
            (i, 0.84, strike(k, 0.54, "felt"))
            for i, k in [(0, 60), (0.125, 64), (0.25, 67), (0.48, 60), (0.48, 67), (0.49, 76)]
        ]
        + [(0.485, 0.56, strike(79, 0.56, "box"))],
        -3,
    )
    paper = [(RNG.uniform(0, 0.85), RNG.uniform(0.035, 0.14), brush(0.14, 2000, 1050, 0.047)) for _ in range(38)]
    effect(
        "shed",
        2.45,
        paper + [(0.44 + i * 0.143, 0.8, strike(k, 1.12, "glass")) for i, k in enumerate([60, 67, 72, 76, 79, 84, 88])],
        -3,
    )
    effect(
        "finale",
        2,
        [(i * 0.077, 1, harp(k, 1)) for i, k in enumerate([48, 55, 60, 64, 67, 74, 76])]
        + [(0.5, 0.53, strike(k, 1.46, "felt")) for k in [48, 60, 67, 76]],
        -3,
    )
    for name, keys, step in [
        ("pet", [72], 0.15),
        ("tap", [67], 0.064),
        ("boop", [67, 76, 72], 0.052),
        ("munch", [64, 55, 60, 48], 0.041),
        ("level", [60, 64, 67, 72, 79, 84], 0.086),
    ]:
        effect(
            "chip_" + name,
            len(keys) * step + 0.04,
            [(i * step, 1, chip(k, step, name in ("pet", "level", "tap"))) for i, k in enumerate(keys)],
            -10,
        )


def ogg(name, track, rms, serial):
    track *= 10 ** (rms / 20) / np.sqrt(np.mean(track**2))
    assert np.max(abs(track)) < 0.99, name
    # A fixed serial per stream and bitexact muxing keep the Ogg pages reproducible.
    subprocess.run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-f",
            "f32le",
            "-ar",
            str(RATE),
            "-ac",
            str(1 if track.ndim == 1 else track.shape[1]),
            "-i",
            "-",
            "-c:a",
            "libvorbis",
            "-q:a",
            "4",
            "-fflags",
            "+bitexact",
            "-serial_offset",
            str(serial),
            OUT / f"{name}.ogg",
        ],
        input=track.astype("<f4").tobytes(),
        check=True,
    )


def outdoors(night):
    t = timebase(24)
    wind = noise(t, 160 if night else 260, 165)
    stereo = []
    for side in range(2):
        swell = 0.8 + 0.16 * np.sin(TAU * t / 8 + side) + 0.09 * np.sin(TAU * 5 * t / 24)
        stereo.append((wind + 0.52 * noise(t, 425, 255) + 0.17 * noise(t, 1200, 530)) * swell)

    def call(at, sound, pan):
        for i in range(2):
            mix(stereo[i], at, sound * (1 + pan * (2 * i - 1)))

    if night:
        for at in [1, 3.8, 6.3, 11, 12.7, 16, 19.5, 21]:
            pan = RNG.uniform(-0.58, 0.58)
            key = RNG.choice([88, 91, 93])
            for i in range(RNG.integers(3, 7)):
                call(at + i * 0.091, 0.29 * glide(0.062, [key, key + 0.25, key], attack=0.019), pan)
        call(8.7, 0.88 * glide(0.31, [55, 60, 52], True, 0.046), -0.36)
    else:
        for at, pan, keys in [
            (2, -0.47, [81, 88, 86]),
            (3, 0.15, [79, 84]),
            (13.4, 0.46, [86, 91, 88, 84]),
            (20, -0.25, [81, 88]),
        ]:
            for i, key in enumerate(keys):
                call(at + i * 0.223, 0.7 * glide(0.17, [key - 2, key, key - 5], attack=0.045), pan)
    # Put the codec boundary near a shared zero crossing in the breeze.
    field = np.column_stack(stereo)
    seam = np.argmin(np.sum(field[: RATE // 2] ** 2, axis=1))
    ogg("amb_night" if night else "amb_day", np.roll(field, -seam, axis=0), -34 if night else -32, 3 + night)


def rainfall():
    """Rain on leaves: a soft bed of air, a crackle of small drops, and a few round plips."""
    t = timebase(18)
    stereo = []
    for side in range(2):
        swell = 0.88 + 0.12 * np.sin(TAU * 2 * t / 18 + side)
        bed = 0.62 * noise(t, 900, 620) + 0.42 * noise(t, 2600, 1300) + 0.5 * noise(t, 300, 170)
        stereo.append(bed * swell)

    def fall(sound):
        at, pan = RNG.uniform(0, 18), RNG.uniform(-0.7, 0.7)
        for i in range(2):
            mix(stereo[i], at, sound * (1 + pan * (2 * i - 1)))

    for _ in range(900):
        fall(RNG.uniform(0.5, 1.7) * brush(0.03, RNG.uniform(1800, 4200), 900, 0.005))
    for _ in range(46):
        key = RNG.choice([72, 76, 79, 81, 84])
        fall(RNG.uniform(0.5, 1.5) * glide(0.07, [key - 5, key, key + 4], attack=0.004))
    ogg("amb_rain", np.column_stack(stereo), -27, 5)


def sing(seconds, keys, vowels):
    """A small falsetto voice. `vowels` are formant centres in Hz, spread evenly over the note."""
    t = timebase(seconds)
    pitch = np.interp(t, np.linspace(0, t[-1], len(keys)), [hz(k) for k in keys])
    pitch *= 1 + 0.009 * np.sin(TAU * 6.5 * t) * np.minimum(1, t / 0.12)
    phase = TAU * np.cumsum(pitch) / RATE
    formants = [np.interp(t, np.linspace(0, t[-1], len(vowels)), centres) for centres in zip(*vowels, strict=True)]
    x = np.zeros_like(t)
    for k in range(1, 15):
        f = pitch * k
        mouth = sum(
            gain * np.exp(-0.5 * ((f - centre) / width) ** 2)
            for centre, gain, width in zip(formants, (1, 0.62, 0.3), (190, 230, 320), strict=True)
        )
        x += (mouth + 0.02) / k**0.35 * np.sin(k * phase)
    return x * envelope(t, 0.018, 0.07)


def toasty():
    """Toh-stee! The word is an old arcade joke; the voice is all ours."""
    ee = (330, 2450, 3150)
    breath, hiss = timebase(0.075), timebase(0.14)
    effect(
        "toasty",
        0.99,
        [
            (0, 0.7, brush(0.05, 4400, 1500, 0.012)),
            (0.012, 0.25, noise(breath, 3800, 1500) * envelope(breath, 0.006, 0.05)),
            (0.07, 1, sing(0.32, [67, 71, 72, 71], [(560, 900, 2600), (520, 860, 2600), (380, 760, 2500)])),
            (0.36, 0.15, noise(hiss, 6000, 1300) * envelope(hiss, 0.03, 0.03)),
            (0.53, 0.26, brush(0.045, 4000, 1300, 0.01)),
            (0.545, 1.05, sing(0.4, [77, 76, 74, 72], [ee, ee])),
        ],
        -3,
    )


# Root and upper voices. Keep common tones through the changes under the pentatonic tune.
C = (36, 55, 60, 62, 64)
AM = (45, 52, 55, 60, 64)
F = (41, 53, 57, 60, 64)
G = (43, 50, 55, 57, 62)
EM = (40, 52, 55, 59, 62)
DM = (38, 53, 57, 60, 64)
CHORDS = [C, AM, F, G, C, EM, F, G, AM, EM, F, C, DM, AM, F, G, C, AM, G, C]

# A, its answering phrase, a higher middle eight, then a shortened return.
# Entries within each bar give the beat, pitch and duration in beats.
A = [
    [(0, 67, 0.72), (0.75, 72, 0.32), (1.5, 74, 0.52), (2, 76, 1.7)],
    [(0.5, 72, 0.7), (1.25, 69, 0.49), (2, 67, 1.4)],
    [(0, 64, 0.75), (0.75, 67, 0.36), (1.5, 69, 0.5), (2, 72, 1.55)],
    [(0.5, 69, 0.51), (1, 67, 0.8), (2.5, 62, 1.1)],
]
B = [
    [(0, 76, 1.35), (1.5, 79, 0.43), (2, 81, 1.1), (3.25, 79, 0.5)],
    [(0, 76, 1.7), (2, 74, 0.8), (3, 67, 0.7)],
    [(0.5, 69, 0.45), (1, 72, 0.72), (2, 76, 1.2), (3.5, 74, 0.4)],
    [(0, 72, 2.45)],
    [(0, 69, 1.25), (1.5, 72, 0.44), (2, 76, 1.25), (3.25, 74, 0.5)],
    [(0, 72, 1.5), (2, 69, 0.7), (3, 67, 0.6)],
    [(0, 64, 0.6), (1, 69, 0.7), (2, 72, 1.4)],
    [(0, 74, 1.6), (2, 67, 0.9), (3.5, 64, 0.42)],
]
MELODY = (
    A
    + A[:2]
    + [A[2], [(0, 76, 0.79), (1, 74, 1.8)]]
    + B
    + A[:2]
    + [
        [(0, 62, 0.72), (0.75, 67, 0.4), (1.5, 69, 0.5), (2, 74, 1.4)],
        [(0, 72, 2.5)],
    ]
)


def pad(key):
    t = timebase(5.1 * BEAT)
    return envelope(t, 0.79, 1.49) * sum(np.sin(TAU * t * hz(key) * d) for d in [0.998, 1.002]) * 0.5


def score(night):
    song = np.zeros(round(len(CHORDS) * 4 * BEAT * RATE))
    for bar, (chord, phrase) in enumerate(zip(CHORDS, MELODY, strict=True)):

        def play(beat, volume, sound, bar=bar):
            mix(song, (bar * 4 + beat) * BEAT + RNG.uniform(-0.012, 0.012), volume * RNG.uniform(0.91, 1.06) * sound)

        root, *voices = chord
        play(0, 0.49, strike(root, 3.1, "bass"))
        for key in voices:
            play(-0.41, 0.19 if night else 0.115, pad(key))
        if not night:
            play(2.5, 0.21, strike(root + 12, 1.4, "bass"))
            for i, key in enumerate([voices[0], voices[2], voices[1], voices[3]]):
                play([0, 0.54, 1.54, 2.54][i], 0.24, strike(key, 1.85, "felt"))
            for beat in (1, 3):
                play(beat, 0.041, brush(0.25, 1600, 940, 0.078))
                play(beat + 0.54, 0.023, brush(0.11, 2700, 860, 0.044))
            play(0, 0.21, glide(0.18, [43, 36, 36], attack=0.015))
        elif bar % 2 == 0:
            play(2.55, 0.17, strike(voices[1], 2.1, "felt"))
        for beat, key, length in phrase:
            if night and length < 0.5:
                continue
            play(beat, 0.46 if night else 0.57, strike(key, 0.57 + length * BEAT, "box" if night else "felt"))
            if not night and length >= 0.7:
                play(beat + 0.014, 0.17, strike(key, 1.16))
    ogg("music_night" if night else "music", room(song, True), -19 if night else -19.2, 1 + night)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    effects()
    for night in (False, True):
        outdoors(night)
        score(night)
    # New sounds go last, so the ones above keep their random numbers.
    rainfall()
    toasty()


if __name__ == "__main__":
    main()
