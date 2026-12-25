"""Render the game's synthesized music and sound effects to files for the Godot project.

Run from the repository root after changing snekfeed/music.py or the recipes below:
    python tools/make_godot_audio.py        (needs ffmpeg with libvorbis)
"""

from __future__ import annotations

import array
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from snekfeed import audio as A  # noqa: E402
from snekfeed import music  # noqa: E402

OUT = ROOT / "godot" / "audio"
RATE = 44100


def note(n: int) -> float:
    return 440 * 2 ** ((n - 69) / 12)


def notes(numbers: list[int], dur: float, vol: float, slide: float = 1.0) -> list[float]:
    return A._seq(*[A._tone(note(n), note(n) * slide, dur, vol) for n in numbers])


def effects() -> dict[str, list[float]]:
    return {
        "pet": A._tone(700, 945, 0.09, 0.3),
        "plop": A._tone(420, 190, 0.12, 0.4),
        "buy": A._seq(notes([79], 0.08, 0.28), notes([84], 0.14, 0.28)),
        "munch": A._seq(A._noise(0.05, 0.3), A._noise(0.05, 0.25), gap=0.04),
        "level": notes([72, 76, 79, 84], 0.12, 0.3),
        "flutter": notes([88, 91, 96], 0.07, 0.2),
        "deny": A._tone(240, 200, 0.12, 0.28),
        "shed": notes([60, 64, 67, 71, 72, 76, 79, 84, 88], 0.1, 0.26, 1.01),
        "tap": A._tone(520, 600, 0.05, 0.2),
        "badge": A._seq(notes([76, 81, 85], 0.09, 0.26), notes([88], 0.3, 0.26)),
        "greet": A._seq(A._tone(1100, 1500, 0.07, 0.2), A._tone(1300, 1750, 0.1, 0.2), gap=0.03),
    }


def write_wav(path: Path, samples: list[float]) -> None:
    pcm = array.array("h", [int(max(-1.0, min(1.0, s)) * 32767) for s in samples])
    if sys.byteorder == "big":
        pcm.byteswap()
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())


def main() -> None:
    A.RATE = RATE
    OUT.mkdir(parents=True, exist_ok=True)
    for name, samples in effects().items():
        write_wav(OUT / f"{name}.wav", samples)
    with tempfile.TemporaryDirectory() as tmp:
        loop = Path(tmp) / "music.wav"
        write_wav(loop, [s * 2 for s in music.compose(RATE)])
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", loop, "-c:a", "libvorbis", "-q:a", "4", OUT / "music.ogg"], check=True
        )
    print(f"wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
