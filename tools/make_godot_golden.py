"""Record what the Python rules do, so the Godot port can prove it does the same.

Writes godot/tests/golden.json: formula samples plus random play sessions, each step
followed by the resulting state. Run from the repository root: python tools/make_godot_golden.py
"""

from __future__ import annotations

import copy
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from snekfeed import config as C  # noqa: E402
from snekfeed import state as S  # noqa: E402
from snekfeed.feeding import Feeding  # noqa: E402

WATCHED = ("hearts", "lifetime_hearts", "level", "xp", "tummy", "mood", "scales", "sheds", "pets", "snacks_eaten")


def session(seed: int, steps: int) -> dict:
    rng = random.Random(seed)
    # The port changes growth, snacks and shedding past Lv 15, so sessions stay under it.
    st = S.GameState(saved_at=0, hearts=10 ** rng.uniform(1, 7), level=rng.randint(1, 8))
    start, log = copy.deepcopy(st.to_dict()), []
    feeding = Feeding(st)
    for _ in range(steps):
        op = rng.choice(
            ["pet", "tick", "snack", "decor", "care", "land", "claim", "advance", "advance", "away", "gain"]
        )
        arg: object = None
        if op == "pet":
            st.pet()
        elif op == "tick":
            arg = rng.uniform(0, 20)
            st.tick(arg)
        elif op == "snack":
            arg = rng.choice(C.SNACKS).key
            feeding.buy(arg)
        elif op == "decor":
            arg = rng.choice(C.DECOR).key
            st.buy_decor(arg)
        elif op == "care":
            arg = rng.choice(C.CARE).key
            st.buy_care(arg)
        elif op == "land":
            feeding.advance(0, landed_ids=[s.id for s in feeding.snacks])
        elif op == "claim":
            waiting = [s.id for s in feeding.snacks if s.phase == "waiting"]
            arg = waiting[0] if waiting else -1
            feeding.claim(arg)
        elif op == "advance":
            arg = rng.uniform(0, 0.4)
            feeding.advance(arg)
        elif op == "away":
            arg = rng.choice([30.0, 4000.0, 1e6]) if rng.random() < 0.2 else 0.0
            st.credit_away(arg)
        elif op == "gain" and st.level < 14:
            arg = S.xp_needed(st.level) * 0.4
            st.gain_xp(arg)
        else:
            op = "pet"
            st.pet()
        log.append([op, arg, [getattr(st, k) for k in WATCHED], len(feeding.snacks)])
    return {"start": start, "log": log}


def main() -> None:
    golden = {
        "watched": WATCHED,
        "xp_needed": [S.xp_needed(n) for n in range(1, 16)],
        "fmt": [[n, S.fmt(n)] for n in (0, 0.5, 5.5, 9.96, 42.7, 999, 1000, 1234, 45_600_000, 3.2e5, 7.77e12, 1e36)],
        "sessions": [session(seed, 250) for seed in range(12)],
    }
    out = ROOT / "godot" / "tests" / "golden.json"
    out.write_text(json.dumps(golden, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.relative_to(ROOT)}: {len(golden['sessions'])} sessions")


if __name__ == "__main__":
    main()
