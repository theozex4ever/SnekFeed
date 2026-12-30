"""Draw Snek's heads, faces, tails and hats as SVG files for the Godot project.

Run from the repository root after changing a shape below, then let Godot import the result:
    python tools/make_snek_art.py
    godot --headless --path godot --import

Heads and hats share one canvas, 200 x 220 units with the middle of the head at (100, 140) and
cheeks 54 units to each side. A hat drawn here therefore sits correctly in the game with no
placement code. A head has up to three layers: `_back` (ears, frills), the head itself, and
`_top` (a leaf, a horn), which the game leaves out when Snek wears a hat.
"""

# ruff: noqa: E501 - path data reads better on one line
from __future__ import annotations

import colorsys
import math
from pathlib import Path

ART = Path(__file__).resolve().parent.parent / "godot" / "art"

HEAD = (
    "M0 -46 C29 -46 47 -31 51 -9 C52 -1 57 6 57 16 C57 34 35 42 0 42 "
    "C-35 42 -57 34 -57 16 C-57 6 -52 -1 -51 -9 C-47 -31 -29 -46 0 -46Z"
)
INK = "#4a3350"


# --- drawing helpers ---------------------------------------------------------------------


def shift(color: str, light: float = 0.0, sat: float = 1.0, hue: float = 0.0) -> str:
    """`light` moves towards white (positive) or black (negative)."""
    r, g, b = (int(color[i : i + 2], 16) / 255 for i in (1, 3, 5))
    h, lum, s = colorsys.rgb_to_hls(r, g, b)
    lum = lum + (1 - lum) * light if light > 0 else lum * (1 + light)
    r, g, b = colorsys.hls_to_rgb((h + hue) % 1, lum, min(1, s * sat))
    return "#" + "".join(f"{round(max(0, min(1, v)) * 255):02x}" for v in (r, g, b))


def mix(a: str, b: str, k: float) -> str:
    pairs = zip((int(a[i : i + 2], 16) for i in (1, 3, 5)), (int(b[i : i + 2], 16) for i in (1, 3, 5)), strict=True)
    return "#" + "".join(f"{round(x + (y - x) * k):02x}" for x, y in pairs)


def rim(color: str) -> str:
    """The outline for a fill: darker and richer, never black."""
    return mix(shift(color, -0.34, 0.72), INK, 0.2)


class Art:
    """Collects shapes, and gradients under numbered ids."""

    def __init__(self) -> None:
        self.defs: list[str] = []
        self.body: list[str] = []

    def glow(self, light: str, dark: str, cx: float = 0.36, cy: float = 0.26, r: float = 0.85) -> str:
        i = f"g{len(self.defs)}"
        self.defs.append(
            f'<radialGradient id="{i}" cx="{cx}" cy="{cy}" r="{r}"><stop offset="0" stop-color="{light}"/>'
            f'<stop offset="1" stop-color="{dark}"/></radialGradient>'
        )
        return f"url(#{i})"

    def fade(self, color: str, strong: float = 1.0) -> str:
        """A soft round spot that melts into whatever is below it."""
        i = f"g{len(self.defs)}"
        self.defs.append(
            f'<radialGradient id="{i}" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{color}" stop-opacity="{strong}"/>'
            f'<stop offset="0.55" stop-color="{color}" stop-opacity="{strong * 0.7:.2f}"/>'
            f'<stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>'
        )
        return f"url(#{i})"

    def down(self, top: str, bottom: str) -> str:
        i = f"g{len(self.defs)}"
        self.defs.append(
            f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/>'
            f'<stop offset="1" stop-color="{bottom}"/></linearGradient>'
        )
        return f"url(#{i})"

    def clip(self, path: str) -> str:
        i = f"c{len(self.defs)}"
        self.defs.append(f'<clipPath id="{i}"><path d="{path}"/></clipPath>')
        return i

    def add(self, *svg: str) -> None:
        self.body += svg

    def path(self, d: str, color: str, edge: str = "", w: float = 3, plain: bool = False) -> None:
        """A closed shape with the house shading: lit from the upper left, coloured outline."""
        fill = color if plain else self.glow(shift(color, 0.42), shift(color, -0.05, 1.05))
        self.add(f'<path d="{d}" fill="{fill}" {line(edge or rim(color), w)}/>')

    def oval(
        self, x: float, y: float, rx: float, ry: float, color: str, edge: str = "", w: float = 3, turn: float = 0
    ) -> None:
        fill = self.glow(shift(color, 0.42), shift(color, -0.05, 1.05))
        t = f' transform="rotate({turn} {x} {y})"' if turn else ""
        stroke = line(edge or rim(color), w) if w else ""
        self.add(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" {stroke}{t}/>')

    def spot(self, x: float, y: float, rx: float, ry: float, color: str, alpha: float = 1, turn: float = 0) -> None:
        t = f' transform="rotate({turn} {x} {y})"' if turn else ""
        self.add(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{color}" opacity="{alpha}"{t}/>')

    def soft(self, x: float, y: float, rx: float, ry: float, color: str, alpha: float = 1) -> None:
        self.add(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{self.fade(color, alpha)}"/>')

    def stroke(self, d: str, color: str, w: float, alpha: float = 1) -> None:
        self.add(f'<path d="{d}" fill="none" {line(color, w)} opacity="{alpha}"/>')

    def both(self, draw) -> None:
        """Run `draw(s)` for the left (-1) and right (+1) side."""
        for s in (-1, 1):
            draw(s)

    def save(
        self, path: str, size: tuple[int, int] = (200, 220), mid: tuple[float, float] = (100, 140), scale: float = 1.6
    ) -> None:
        file = ART / f"{path}.svg"
        file.parent.mkdir(parents=True, exist_ok=True)
        w, h = size
        file.write_text(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{round(w * scale)}" height="{round(h * scale)}" viewBox="0 0 {w} {h}">'
            f'<defs>{"".join(self.defs)}</defs><g transform="translate({mid[0]} {mid[1]})">{"".join(self.body)}</g></svg>\n'
        )


def line(color: str, w: float) -> str:
    return f'stroke="{color}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'


def heart(x: float, y: float, r: float) -> str:
    return (
        f"M{x} {y + r} C{x - r * 1.5:.1f} {y:.1f} {x - r * 1.05:.1f} {y - r * 1.05:.1f} {x - r * 0.45:.1f} {y - r * 0.8:.1f} "
        f"Q{x - r * 0.1:.1f} {y - r * 0.68:.1f} {x} {y - r * 0.3:.1f} Q{x + r * 0.1:.1f} {y - r * 0.68:.1f} {x + r * 0.45:.1f} {y - r * 0.8:.1f} "
        f"C{x + r * 1.05:.1f} {y - r * 1.05:.1f} {x + r * 1.5:.1f} {y:.1f} {x} {y + r}Z"
    )


def star(x: float, y: float, r: float, inner: float = 0.52, points: int = 5, turn: float = 0) -> str:
    at = []
    for i in range(points * 2):
        a = math.radians(turn - 90) + math.pi * i / points
        k = r if i % 2 == 0 else r * inner
        at.append(f"{x + math.cos(a) * k:.1f} {y + math.sin(a) * k:.1f}")
    return "M" + " L".join(at) + "Z"


def mirror(points: str, s: int) -> str:
    """Flip a path's x coordinates for the other side. Paths use plain `x y` pairs."""
    if s > 0:
        return points
    out, x_next = [], True
    for token in points.replace("Z", " Z").split():
        cmd = token[0] if token[0].isalpha() else ""
        num = token[len(cmd) :]
        if num:
            out.append(cmd + (f"{-float(num):g}" if x_next else num))
            x_next = not x_next
        else:
            out.append(cmd)
    return " ".join(out)


# --- heads -------------------------------------------------------------------------------


def base(color: str, belly: str, marks=None, edge: str = "") -> Art:
    """The mochi: a soft dome that melts into two fat cheeks."""
    a = Art()
    clip = a.clip(HEAD)
    a.add(f'<path d="{HEAD}" fill="{a.glow(shift(color, 0.38), color, 0.36, 0.2, 0.9)}"/>')
    a.add(f'<g clip-path="url(#{clip})">')
    if marks:
        marks(a)
    a.soft(0, 34, 50, 27, belly, 0.95)
    # Shade hugs the lower right edge, light the upper left, so the head reads as a ball.
    a.add(
        f'<path d="{HEAD}" transform="translate(-3.5 -4)" fill="none" stroke="{shift(color, -0.2, 1.1)}" stroke-width="7" opacity="0.28"/>'
    )
    a.add("</g>")
    a.spot(-22, -31, 10, 5, "#ffffff", 0.75, -28)
    a.spot(-35, -19, 3.4, 2.6, "#ffffff", 0.65, -50)
    a.add(f'<path d="{HEAD}" fill="none" {line(edge or rim(color), 3.2)}/>')
    return a


def leaf(a: Art, x: float, y: float, dx: float, dy: float, fat: float, color: str) -> None:
    """A leaf from (x, y) to (x + dx, y + dy)."""
    nx, ny = -dy * fat, dx * fat
    tip = (x + dx, y + dy)
    c = [(x + dx * 0.25 + nx, y + dy * 0.25 + ny), (x + dx * 0.8 + nx * 0.8, y + dy * 0.8 + ny * 0.8)]
    d = [(x + dx * 0.8 - nx * 0.8, y + dy * 0.8 - ny * 0.8), (x + dx * 0.25 - nx, y + dy * 0.25 - ny)]
    p = " ".join(f"{px:.1f} {py:.1f}" for px, py in [*c, tip])
    q = " ".join(f"{px:.1f} {py:.1f}" for px, py in [*d, (x, y)])
    a.path(f"M{x} {y} C{p} C{q}Z", color, w=2.6)
    a.stroke(f"M{x + dx * 0.15:.1f} {y + dy * 0.15:.1f} L{x + dx * 0.75:.1f} {y + dy * 0.75:.1f}", rim(color), 1.6, 0.6)


def flower(
    a: Art, x: float, y: float, r: float, color: str, middle: str = "#ffd76e", petals: int = 5, turn: float = 0
) -> None:
    for i in range(petals):
        t = math.radians(turn + 360 / petals * i - 90)
        a.oval(
            round(x + math.cos(t) * r * 0.62, 1),
            round(y + math.sin(t) * r * 0.62, 1),
            round(r * 0.46, 1),
            round(r * 0.46, 1),
            color,
            w=max(1.4, r * 0.13),
        )
    a.oval(x, y, round(r * 0.34, 1), round(r * 0.34, 1), middle, w=max(1.2, r * 0.1))


def heads() -> None:
    # Mint: a sprout with a dewdrop.
    def freckles(color: str):
        def draw(a: Art) -> None:
            for x, y, r in ((0, -33, 4.6), (-12, -26, 3.2), (12, -26, 3.2)):
                a.spot(x, y, r, r * 0.85, color, 0.75)

        return draw

    base("#a3e2bd", "#eefbe6", freckles("#74c79a")).save("heads/mint")
    a = Art()
    a.stroke("M0 -42 C1 -52 -1 -57 0 -62", "#4f9e6d", 5)
    leaf(a, 0, -61, -27, -14, 0.42, "#8fdc93")
    leaf(a, 0, -61, 29, -18, 0.42, "#a6e69a")
    a.spot(19, -76, 3.6, 3.6, "#ffffff", 0.9)
    a.save("heads/mint_top")

    # Peach: a blushing fruit with a crease and a leaf.
    def peach(a: Art) -> None:
        a.soft(26, -26, 38, 30, "#ff8f86", 0.75)
        a.stroke("M2 -46 C10 -38 11 -28 6 -20", "#ee8a72", 2.6, 0.7)

    base("#ffc3a3", "#fff1e2", peach).save("heads/peach")
    a = Art()
    a.stroke("M0 -42 C0 -50 3 -54 6 -57", "#a8734f", 5.5)
    leaf(a, 2, -49, 34, -14, 0.36, "#8ed48a")
    a.save("heads/peach_top")

    # Lilac: a lop-eared bunny.
    base("#cdb9f3", "#f8f2ff", lambda a: a.path(heart(0, -29, 7), "#b196e8", w=0, plain=True)).save("heads/lilac")
    a = Art()
    ear = "M14 -34 C12 -70 26 -100 42 -98 C60 -95 56 -58 40 -26 Z"
    inner = "M24 -40 C23 -66 32 -87 41 -86 C50 -83 46 -58 36 -34 Z"
    a.both(lambda s: (a.path(mirror(ear, s), "#cdb9f3"), a.path(mirror(inner, s), "#ffc4d8", w=0, plain=True)))
    a.save("heads/lilac_back")

    # Sky: a sleepy cloud.
    base("#a9d6fa", "#f6fbff", lambda a: a.soft(0, -40, 46, 20, "#ffffff", 0.7)).save("heads/sky")
    a = Art()
    puffs = [
        (-50, 12, 17),
        (50, 12, 17),
        (-46, -14, 19),
        (46, -14, 19),
        (-31, -36, 20),
        (31, -36, 20),
        (0, -46, 22),
        (-36, 34, 14),
        (36, 34, 14),
    ]
    for x, y, r in puffs:
        a.add(f'<circle cx="{x}" cy="{y}" r="{r + 1.6}" fill="#8fbfe8"/>')
    for x, y, r in puffs:
        a.add(f'<circle cx="{x}" cy="{y}" r="{r - 1.4}" fill="{a.glow("#ffffff", "#e3f1ff")}"/>')
    a.save("heads/sky_back")
    a = Art()
    a.add(
        '<path d="M-17 -45 C-24 -56 -12 -66 -4 -60 C2 -71 19 -67 17 -55 C25 -52 22 -43 14 -43 Z" '
        + f'fill="{a.glow("#ffffff", "#e8f4ff")}" {line("#8fbfe8", 3)}/>'
    )
    a.save("heads/sky_top")

    # Honeybee: fuzzy, striped, with bouncy antennae and little wings.
    def bee(a: Art) -> None:
        a.stroke("M-46 -20 Q0 -36 46 -20", "#a9744c", 8, 0.9)
        a.stroke("M-30 -38 Q0 -47 30 -38", "#a9744c", 7, 0.9)

    base("#ffe08a", "#fffbe2", bee).save("heads/butter")
    a = Art()
    wing = "M34 -14 C52 -52 92 -48 86 -22 C82 -4 56 0 36 -2 Z"
    a.both(lambda s: a.add(f'<path d="{mirror(wing, s)}" fill="#f4fbff" fill-opacity="0.9" {line("#a9cfe6", 2.6)}/>'))
    a.both(
        lambda s: (
            a.stroke(mirror("M14 -36 C16 -56 24 -68 34 -74", s), "#a9744c", 4.4),
            a.path(heart(s * 36, -80, 10), "#c48a58", w=2.6),
        )
    )
    a.save("heads/butter_back")

    # Rose: cradled in its own petals.
    base(
        "#ffb5cb",
        "#fff3f6",
        lambda a: a.stroke("M-9 -30 C-9 -40 9 -40 9 -30 C9 -23 -4 -23 -3 -30 C-2 -33 3 -33 3 -30", "#ee7fa2", 2.6, 0.8),
    ).save("heads/rose")
    a = Art()
    for ring, r, size, color in ((9, 52, 24, "#f7879f"), (8, 42, 24, "#ff9fb6")):
        for i in range(ring):
            t = math.radians(360 / ring * i + (0 if ring == 9 else 22))
            a.oval(
                round(math.cos(t) * r * 1.08, 1),
                round(math.sin(t) * r * 0.88 - 2, 1),
                size,
                size,
                color,
                "#d9607f",
                2.6,
            )
    a.add('<g transform="rotate(34)">')
    leaf(a, 48, 14, 34, 6, 0.4, "#8ed69a")
    a.add("</g>")
    a.save("heads/rose_back")

    # Rainbow: a tiny unicorn.
    base(
        "#ffd3e2",
        "#fffdf8",
        lambda a: (a.soft(-34, -24, 34, 30, "#ffe9a8", 0.8), a.soft(34, -24, 34, 30, "#c8dcff", 0.85)),
    ).save("heads/rainbow")
    a = Art()
    ear = "M22 -34 C26 -56 40 -66 48 -66 C52 -52 50 -34 40 -22 Z"
    inner = "M30 -36 C33 -48 40 -56 44 -57 C46 -48 44 -37 38 -30 Z"
    a.both(
        lambda s: (a.path(mirror(ear, s), "#ffd3e2", "#d88aa9"), a.path(mirror(inner, s), "#ffb0ca", w=0, plain=True))
    )
    mane = [
        ("#ff9db0", -56, 22, 15),
        ("#ffc48a", -60, 3, 15),
        ("#fff09a", -58, -16, 15),
        ("#a8ecb4", -47, -34, 15),
        ("#9fd2ff", -31, -47, 15),
        ("#c9b0ff", -12, -54, 14),
    ]
    for color, x, y, r in mane:
        a.oval(x, y, r, r, color, w=2.6)
    a.save("heads/rainbow_back")
    a = Art()
    a.path("M-10 -40 C-7 -60 -2 -76 3 -88 C6 -76 10 -58 12 -40 Q1 -35 -10 -40Z", "#ffe08a", "#cf9a3e", 2.8)
    for y, x0, x1 in ((-50, -8, 10), (-60, -5, 8), (-70, -2, 6)):
        a.stroke(f"M{x0} {y} Q{(x0 + x1) / 2} {y + 5} {x1} {y - 4}", "#cf9a3e", 2.2, 0.8)
    a.path(star(-17, -60, 7, 0.45, 4), "#ffffff", "#f3c1d4", 1.6, True)
    a.path(star(20, -80, 5, 0.45, 4), "#ffffff", "#f3c1d4", 1.4, True)
    a.save("heads/rainbow_top")

    # Berry: a strawberry with a leafy cap and a blossom.
    def seeds(a: Art) -> None:
        for x, y in ((-27, -24), (27, -24), (-41, -4), (41, -4), (-10, -22), (10, -22)):
            a.spot(x, y, 2.1, 3.4, "#fff0a6", 1, x * 0.6)

    base("#ff8d9b", "#ffe1dd", seeds).save("heads/berry")
    a = Art()
    for tip in ((-47, -25), (47, -25), (-27, -20), (27, -20), (0, -17)):
        leaf(a, tip[0] * 0.12, -45, tip[0], tip[1] + 45, 0.3, "#86d083")
    a.stroke("M0 -46 C-1 -54 3 -60 9 -62", "#5aa863", 5.5)
    flower(a, -18, -47, 13, "#ffffff")
    a.save("heads/berry_top")

    # Cocoa: a teddy with marshmallows.
    base("#cda58d", "#fff0df", lambda a: a.soft(0, -40, 34, 22, "#a87a64", 0.5)).save("heads/cocoa")
    a = Art()
    a.both(lambda s: (a.oval(s * 38, -40, 18, 18, "#cda58d"), a.spot(s * 38, -39, 10, 10, "#ffcdbf")))
    a.save("heads/cocoa_back")
    a = Art()
    for x, y, w, h, turn in ((-9, -53, 21, 17, -14), (10, -50, 20, 16, 13), (1, -65, 19, 16, 4)):
        fill = a.glow("#ffffff", "#ffe6ea")
        a.add(
            f'<rect x="{x - w / 2}" y="{y - h / 2}" width="{w}" height="{h}" rx="6.5" fill="{fill}" {line("#e2b3b3", 2.6)} transform="rotate({turn} {x} {y})"/>'
        )
    a.save("heads/cocoa_top")

    # Galaxy: star antennae and freckles that make a constellation.
    def sky(a: Art) -> None:
        a.soft(-28, -30, 40, 30, "#b08cf0", 0.8)
        a.soft(34, -18, 34, 34, "#6f8cf0", 0.6)
        a.stroke("M-26 -22 L-10 -33 L8 -27 L24 -36", "#fff3b8", 1.2, 0.6)
        for x, y, r in ((-26, -22, 3), (-10, -33, 4), (8, -27, 3), (24, -36, 4)):
            a.path(star(x, y, r + 1, 0.45, 4), "#fff6c8", w=0, plain=True)

    base("#8d7ddb", "#d9cbff", sky).save("heads/galaxy")
    a = Art()
    a.both(
        lambda s: (
            a.stroke(mirror("M16 -36 C16 -58 26 -72 38 -78", s), "#5f4fae", 4.4),
            a.path(star(s * 41, -82, 15, 0.56, 5, s * 12), "#ffe58c", "#d79a3c", 2.8),
        )
    )
    a.save("heads/galaxy_back")

    # Axolotl: frilly gills.
    base("#ffc2d4", "#fff6f4", freckles("#ff9ab8")).save("heads/axolotl")
    a = Art()
    for s in (-1, 1):
        for turn, long in ((-50, 42), (-20, 50), (10, 42)):
            t = math.radians(turn)
            x0, y0 = s * 42, -8 + turn * 0.4
            ux, uy = s * math.cos(t), math.sin(t)
            for side in (-1, 1):
                for i in range(5):
                    k = long * (0.36 + 0.15 * i)
                    out = 7.5 - i * 0.5
                    a.oval(
                        round(x0 + ux * k - uy * side * out, 1),
                        round(y0 + uy * k + ux * side * out, 1),
                        5.4,
                        5.4,
                        "#ff86a5",
                        "#d9607f",
                        2,
                    )
            a.stroke(f"M{x0} {y0:.1f} L{x0 + ux * long:.1f} {y0 + uy * long:.1f}", "#d9607f", 13)
            a.stroke(f"M{x0} {y0:.1f} L{x0 + ux * long:.1f} {y0 + uy * long:.1f}", "#ffa9bf", 9)
    a.save("heads/axolotl_back")

    # Dragon: nubby horns, fin ears and golden brows.
    def scales(a: Art) -> None:
        for x, y in ((0, -36), (-11, -29), (11, -29), (0, -23)):
            a.stroke(f"M{x - 6} {y - 2} Q{x} {y + 6} {x + 6} {y - 2}", "#4fb3a6", 2.2, 0.75)

    base("#8fe0d2", "#fff6d2", scales).save("heads/dragon")
    a = Art()
    fin = "M42 -14 C60 -36 80 -38 88 -34 C82 -28 84 -22 86 -16 C78 -14 78 -8 78 -2 C66 -2 54 4 46 4 Z"
    a.both(
        lambda s: (
            a.path(mirror(fin, s), "#ffd98a", "#d49a4a"),
            a.stroke(mirror("M50 -8 L76 -27 M52 -3 L74 -10", s), "#d49a4a", 2, 0.7),
        )
    )
    horn = "M16 -36 C16 -54 22 -68 34 -74 C40 -66 40 -48 34 -32 Z"
    a.both(
        lambda s: (
            a.path(mirror(horn, s), "#fff0c4", "#d2a45c"),
            a.stroke(mirror("M19 -52 Q28 -48 38 -52 M23 -62 Q30 -58 38 -62", s), "#d2a45c", 2, 0.7),
        )
    )
    a.save("heads/dragon_back")

    # Calico: a cat, obviously.
    def patches(a: Art) -> None:
        a.path("M-60 -50 L-4 -50 C-6 -36 -14 -22 -26 -18 C-38 -14 -50 -6 -60 -8Z", "#ffb877", w=0, plain=True)
        a.path("M60 -50 L20 -50 C20 -38 26 -26 38 -22 C46 -19 54 -14 60 -14Z", "#8d6f78", w=0, plain=True)

    base("#fff3e6", "#ffffff", patches).save("heads/calico")
    a = Art()
    ear = "M12 -40 C20 -62 34 -78 42 -78 C52 -72 54 -40 47 -14 Z"
    inner = "M24 -42 C29 -56 36 -65 40 -65 C46 -60 47 -42 43 -26 Z"
    for s, color in ((-1, "#ffb877"), (1, "#8d6f78")):
        a.path(mirror(ear, s), color)
        a.path(mirror(inner, s), "#ffb9c6", w=0, plain=True)
    a.save("heads/calico_back")

    # Milk Tea: pearls, foam and a straw.
    def pearls(a: Art) -> None:
        a.path(
            "M-60 -60 L60 -60 L60 -26 C48 -18 40 -30 28 -24 C16 -17 8 -29 -4 -23 C-16 -17 -26 -29 -36 -23 C-46 -17 -52 -24 -60 -22Z",
            "#fffaf0",
            w=0,
            plain=True,
        )

    base("#e6bd94", "#fff3e2", pearls).save("heads/boba")
    a = Art()
    a.add(
        '<g transform="rotate(14 14 -60)">'
        + f'<rect x="6" y="-104" width="15" height="66" rx="5" fill="#ffa9bd" {line("#d56c88", 2.8)}/>'
    )
    a.add(
        '<path d="M7.5 -88 L19.5 -95 M7.5 -72 L19.5 -79 M7.5 -56 L19.5 -63" stroke="#fff" stroke-width="5" opacity="0.85"/></g>'
    )
    for x, y, r in ((-25, -47, 10), (-6, -51, 11), (31, -44, 9)):
        a.oval(x, y, r, r, "#6d4a4a", "#4b2f35", 2.4)
        a.spot(x - r * 0.35, y - r * 0.4, r * 0.24, r * 0.2, "#ffffff", 0.9)
    a.save("heads/boba_top")

    # Boo: a very friendly ghost.
    base("#eeeafd", "#ffffff", lambda a: a.soft(30, 0, 44, 50, "#c3b6f5", 0.5)).save("heads/ghost")
    a = Art()
    a.add(f'<ellipse cx="0" cy="-2" rx="92" ry="80" fill="{a.fade("#d9ccff", 0.65)}"/>')
    for x, y, r in ((-74, -30, 6), (72, -44, 5), (80, 4, 3.6), (-82, 8, 3.4), (-52, -62, 4)):
        a.path(star(x, y, r * 1.7, 0.42, 4), "#fff8d8", "#b9a6ee", 1.6, True)
    a.save("heads/ghost_back")
    a = Art()
    a.path("M-9 -42 C-20 -56 -4 -64 -6 -80 C8 -74 20 -58 10 -42 Q0 -37 -9 -42Z", "#c9b8ff", "#927fd6", 2.8)
    a.path("M-3 -43 C-8 -51 1 -56 1 -64 C8 -58 11 -50 5 -43Z", "#fff6ff", w=0, plain=True)
    a.save("heads/ghost_top")

    golden_dragon()
    mermaid()


def golden_dragon() -> None:
    """A gift skin. A lucky dragon: antlers, a mane of flames, long whiskers and a glowing pearl."""

    def crest(a: Art) -> None:
        a.soft(0, -44, 60, 26, "#ff9d2e", 0.7)
        for x, y in ((-34, -20), (34, -20), (-43, -4), (43, -4), (-23, -30), (23, -30)):
            a.stroke(f"M{x - 6} {y - 2} Q{x} {y + 6} {x + 6} {y - 2}", "#e08a1e", 2.2, 0.8)

    a = base("#ffcb45", "#fff6d0", crest, "#b3631d")
    # Curled golden brows and a ruby drop on the forehead.
    for s in (-1, 1):
        a.path(
            mirror("M12 -21 C18 -31 32 -34 42 -27 C36 -28 31 -25 27 -21 C22 -18 16 -18 12 -21Z", s),
            "#fff0a8",
            "#c47a1c",
            2.2,
        )
    a.path(
        "M0 -39 C6 -32 7 -28 7 -25 C7 -20 4 -17 0 -17 C-4 -17 -7 -20 -7 -25 C-7 -28 -6 -32 0 -39Z",
        "#ff5d5d",
        "#b8322f",
        2.4,
    )
    a.spot(-2.4, -27, 1.8, 2.8, "#ffffff", 0.9, 20)
    a.save("heads/gold_dragon")

    a = Art()
    a.add(f'<ellipse cx="0" cy="-20" rx="98" ry="92" fill="{a.fade("#ffe27a", 0.5)}"/>')
    antler = (
        "M15 -36 C15 -56 20 -68 30 -80 C35 -88 37 -98 36 -108 C44 -104 48 -94 46 -84 C54 -88 60 -96 62 -104 "
        "C69 -94 66 -78 54 -70 C46 -64 40 -52 38 -32 Z"
    )
    twig = "M27 -62 C20 -68 16 -76 16 -86 C24 -84 31 -78 34 -70 Z"
    for s in (-1, 1):
        a.path(mirror(twig, s), "#ffeebb", "#b9772a")
        a.path(mirror(antler, s), "#ffeebb", "#b9772a")
        a.stroke(mirror("M23 -50 Q30 -45 38 -48 M27 -61 Q34 -56 43 -60", s), "#d49a4a", 2.2, 0.8)
    # The mane burns in three layers, red outside and gold inside.
    flames = [
        (
            "#f0563a",
            "#a8301f",
            [
                "M34 -30 C56 -50 82 -52 96 -44 C84 -40 80 -30 82 -20 C74 -18 58 -14 44 -8 Z",
                "M44 -8 C68 -18 90 -10 99 4 C88 2 80 8 78 18 C68 16 54 16 44 16 Z",
                "M42 14 C60 12 78 22 82 40 C74 34 64 36 60 44 C52 40 44 36 34 34 Z",
            ],
        ),
        (
            "#ff9a3c",
            "#c65a1e",
            [
                "M34 -26 C52 -40 68 -42 80 -38 C70 -34 67 -26 68 -18 C60 -14 52 -10 42 -8 Z",
                "M44 -4 C62 -10 76 -4 84 6 C75 5 69 9 67 16 C59 14 52 14 44 14 Z",
                "M42 16 C54 16 66 22 69 33 C62 30 56 32 53 37 C48 34 42 32 34 32 Z",
            ],
        ),
    ]
    for color, edge, tongues in flames:
        for d in tongues:
            for s in (-1, 1):
                a.path(mirror(d, s), color, edge, 2.4)
    for s in (-1, 1):
        whisker = mirror("M46 24 C62 30 70 48 84 46 C95 44 95 31 86 31 C81 31 80 37 84 39", s)
        a.stroke(whisker, "#b9772a", 6.4)
        a.stroke(whisker, "#ffe58c", 3.2)
    a.save("heads/gold_dragon_back")

    a = Art()
    a.add(f'<circle cx="0" cy="-68" r="34" fill="{a.fade("#fff3a0", 0.95)}"/>')
    flame = "M0 -100 C5 -90 18 -84 17 -68 C16 -54 8 -49 0 -49 C-8 -49 -16 -54 -17 -68 C-17 -78 -9 -80 -8 -88 C-4 -88 0 -92 0 -100Z"
    a.path(flame, "#ff8a3c", "#c65a1e", 2.6)
    a.add(f'<circle cx="0" cy="-65" r="12" fill="{a.glow("#ffffff", "#ffd9ec")}" {line("#d98a5c", 2.2)}/>')
    a.spot(-4, -69, 3.6, 2.8, "#ffffff", 0.95, -35)
    a.path(star(24, -88, 6.5, 0.4, 4), "#ffffff", "#e6b04a", 1.5, True)
    a.path(star(-25, -76, 5, 0.4, 4), "#ffffff", "#e6b04a", 1.3, True)
    a.save("heads/gold_dragon_top")


def mermaid() -> None:
    """A gift skin. Long wavy hair, fin ears, and a tiara of pearls around a pink shell."""

    def freckles(a: Art) -> None:
        a.soft(-30, -20, 40, 30, "#d6c4ff", 0.7)
        for x, y in ((-38, 4), (38, 4), (-44, 9), (44, 9), (-34, 10), (34, 10)):
            a.path(star(x, y - 2, 2.6, 0.5, 4), "#ffffff", w=0, plain=True)

    a = base("#9cebe2", "#fff6fb", freckles, "#4a8fb0")
    # Bangs: two soft waves parted on the side, falling over the edge of the head.
    left = "M10 -51 C-18 -58 -48 -46 -57 -14 C-61 0 -62 8 -66 14 C-52 12 -46 2 -45 -7 C-40 -20 -24 -22 -8 -27 C2 -31 9 -40 10 -51Z"
    right = "M8 -51 C30 -57 50 -42 57 -14 C60 0 62 8 66 14 C54 12 47 3 45 -7 C41 -20 32 -23 22 -28 C13 -33 8 -41 8 -51Z"
    for d in (right, left):
        a.path(d, "#ffa3cf", "#c25d98", 3)
    a.stroke("M2 -46 C-18 -48 -38 -38 -48 -14 M-2 -38 C-16 -38 -30 -32 -38 -21", "#ffd6ea", 2.8, 0.9)
    a.stroke("M16 -46 C32 -46 44 -34 50 -14", "#ffd6ea", 2.8, 0.9)
    a.save("heads/mermaid")

    a = Art()
    hair = (
        "M0 -56 C40 -60 66 -36 68 -4 C69 14 82 18 84 34 C86 48 76 56 78 68 C66 72 56 66 54 56 "
        "C50 68 40 74 28 72 C34 62 30 54 24 46 L0 40 Z"
    )
    for s in (-1, 1):
        a.path(mirror(hair, s), "#ff97c9", "#c25d98", 3)
        a.path(mirror("M30 40 C44 38 52 46 54 56 C50 68 40 74 28 72 C34 62 34 52 30 40Z", s), "#cba6f7", "#9a6cc9", 2.4)
        a.stroke(mirror("M58 -8 C60 14 72 24 72 38 C72 48 67 54 68 62", s), "#ffd0e6", 3, 0.8)
        a.stroke(mirror("M50 18 C54 34 62 38 62 50", s), "#ffd0e6", 2.4, 0.7)
        fin = mirror("M50 -14 C64 -34 84 -40 97 -36 C91 -29 92 -23 95 -16 C87 -15 86 -9 87 -2 C76 -3 62 4 52 6 Z", s)
        a.path(fin, "#8fd8f5", "#4a8fc0", 2.8)
        a.stroke(mirror("M56 -8 L87 -29 M57 -4 L87 -14 M58 0 L79 -4", s), "#ffffff", 2, 0.75)
    a.save("heads/mermaid_back")

    a = Art()
    for i, x in enumerate((-44, -34, -23, 23, 34, 44)):
        y = -35 - (44 - abs(x)) * 0.62
        r = 4.6 + (i in (2, 3)) * 1.2 + (i in (1, 4)) * 0.6
        a.add(f'<circle cx="{x}" cy="{y:.1f}" r="{r}" fill="{a.glow("#ffffff", "#e9dcff")}" {line("#a98fd0", 2)}/>')
    shell = "M0 -44 C-7 -45 -13 -47 -15 -51 C-24 -55 -26 -66 -20 -73 C-17 -80 -8 -84 0 -84 C8 -84 17 -80 20 -73 C26 -66 24 -55 15 -51 C13 -47 7 -45 0 -44Z"
    a.path(shell, "#ffd0e4", "#c4628f", 3)
    a.stroke("M0 -48 L0 -79 M-4 -49 L-11 -76 M4 -49 L11 -76 M-8 -51 L-19 -68 M8 -51 L19 -68", "#e58bb3", 2.2, 0.75)
    a.add(f'<circle cx="0" cy="-48" r="5.6" fill="{a.glow("#ffffff", "#e9dcff")}" {line("#a98fd0", 2)}/>')
    a.path(star(31, -62, 10.5, 0.58, 5, 18), "#ffd57e", "#cf8f36", 2.6)
    a.path(star(-30, -72, 5.5, 0.4, 4), "#ffffff", "#9cc9ea", 1.4, True)
    a.save("heads/mermaid_top")


# --- tails -------------------------------------------------------------------------------
# 60 x 60, the tail joins at the middle and points right.


def tails() -> None:
    def tail(name: str, a: Art) -> None:
        a.save("tails/" + name, (60, 60), (18, 30), 2)

    def puff(name: str, color: str, edge: str) -> None:
        a = Art()
        for i in range(8):
            t = math.tau * i / 8
            a.oval(round(10 + math.cos(t) * 9, 1), round(math.sin(t) * 9, 1), 7, 7, color, edge, 2.6)
        a.add(f'<circle cx="10" cy="0" r="11" fill="{a.glow("#ffffff", color)}"/>')
        tail(name, a)

    puff("lilac", "#f1e9ff", "#a98fd8")
    puff("sky", "#eaf5ff", "#8fbfe8")
    puff("cocoa", "#e8cbb8", "#9d7462")
    for name, color in (("mint", "#8fdc93"), ("peach", "#9ddb8e"), ("rose", "#8ed69a"), ("berry", "#86d083")):
        a = Art()
        leaf(a, 0, 0, 26, -15, 0.4, color)
        leaf(a, 0, 0, 26, 15, 0.4, color)
        tail(name, a)
    a = Art()
    a.path("M34 0 C20 -18 0 -16 -2 -3 Q-2 0 -2 3 C0 16 20 18 34 0Z", "#c48a58", w=2.8)
    tail("butter", a)
    a = Art()
    a.path(star(15, 0, 18, 0.56, 5, 90), "#ffe58c", "#d79a3c", 2.8)
    tail("galaxy", a)
    a = Art()
    for color, y in (("#ff9db0", -13), ("#fff09a", -6.5), ("#a8ecb4", 0), ("#9fd2ff", 6.5), ("#c9b0ff", 13)):
        a.path(f"M-4 0 C6 {y - 8} 20 {y * 1.5 - 5} 34 {y * 1.3} C22 {y * 1.5 + 6} 8 {y + 5} -4 0Z", color, w=2.2)
    tail("rainbow", a)
    a = Art()
    a.path("M-4 0 C4 -8 6 -20 18 -22 C18 -12 26 -4 38 0 C26 4 18 12 18 22 C6 20 4 8 -4 0Z", "#ffd98a", "#d49a4a", 2.8)
    tail("dragon", a)
    a = Art()
    a.path("M-4 0 C4 -20 26 -20 38 0 C26 20 4 20 -4 0Z", "#ff9db6", "#d9607f", 2.8)
    a.stroke("M4 0 L28 0 M10 -6 L22 -9 M10 6 L22 9", "#d9607f", 2, 0.5)
    tail("axolotl", a)
    a = Art()
    a.path("M-2 -8 C10 -14 22 -4 36 -12 C32 4 14 14 -2 8Z", "#c9b8ff", "#927fd6", 2.8)
    tail("ghost", a)
    # The gift skins wear these larger, so they carry more detail.
    a = Art()
    for color, edge, d in (
        (
            "#f0563a",
            "#a8301f",
            "M-6 0 C-2 -10 2 -20 14 -26 C12 -18 16 -14 22 -15 C24 -19 30 -22 38 -20 C32 -15 33 -9 41 -4 C34 -3 32 3 40 8 C32 10 30 14 34 20 C26 20 22 17 20 13 C16 13 12 18 14 26 C2 20 -2 10 -6 0Z",
        ),
        (
            "#ffa63f",
            "#d06a22",
            "M-5 0 C-1 -7 4 -14 12 -17 C12 -11 17 -8 23 -10 C24 -4 28 -2 32 0 C28 2 24 5 23 10 C17 8 12 11 12 17 C4 14 -1 7 -5 0Z",
        ),
        ("#fff0a0", "#e6a83c", "M-4 0 C0 -5 5 -8 10 -9 C12 -5 17 -3 22 0 C17 3 12 5 10 9 C5 8 0 5 -4 0Z"),
    ):
        a.path(d, color, edge, 2)
    tail("gold_dragon", a)
    a = Art()
    lobe = "M-6 0 C0 6 2 14 8 20 C16 28 30 28 40 24 C34 20 33 15 35 10 C30 11 27 8 27 4 C22 5 18 3 17 0 Z"
    for s in (-1, 1):
        a.add(f'<g transform="scale(1 {s})">')
        a.path(lobe, "#c7a8f7", "#7f68c4", 2.2)
        a.add("</g>")
        a.stroke(
            f"M2 {s * 4} C10 {s * 10} 20 {s * 18} 31 {s * 21} M5 {s * 3} C14 {s * 7} 22 {s * 11} 30 {s * 14} M9 {s * 1.6} C15 {s * 3} 19 {s * 5} 24 {s * 6}",
            "#ffe3f3",
            1.7,
            0.85,
        )
    a.oval(-2, 0, 6, 7, "#8fe0ee", "#4a8fc0", 2)
    tail("mermaid", a)


# --- face --------------------------------------------------------------------------------
# Eyes are drawn once and used for both sides; each file is centred on its own feature.


def faces() -> None:
    def part(name: str, a: Art, w: int = 48, h: int = 48) -> None:
        a.save("face/" + name, (w, h), (w / 2, h / 2), 2.4)

    # The open eye is three layers so the glow can take the skin's colour and the light can lag behind.
    a = Art()
    a.add(f'<ellipse cx="0" cy="0" rx="14" ry="16.5" fill="{a.down("#33213c", "#5a4170")}"/>')
    a.stroke("M-13.2 -5 C-10 -17 10 -17 13.2 -5", "#2a1a33", 3)
    a.stroke("M12.6 -7 L17 -10.5", "#2a1a33", 2.8)
    part("eye", a)
    a = Art()
    clip = a.clip("M-12.6 0 A12.6 15 0 1 0 12.6 0 A12.6 15 0 1 0 -12.6 0Z")
    a.add(f'<g clip-path="url(#{clip})"><ellipse cx="0" cy="13" rx="14" ry="12" fill="{a.fade("#ffffff", 0.95)}"/></g>')
    part("eye_glow", a)
    a = Art()
    a.spot(-4.4, -6.2, 5.2, 5.8, "#ffffff")
    a.spot(5, 5.2, 2.6, 2.8, "#ffffff", 0.95)
    a.spot(-6, 7, 1.4, 1.4, "#ffffff", 0.7)
    part("eye_shine", a)

    a = Art()
    a.stroke("M-11.5 4.5 C-8 -8.5 8 -8.5 11.5 4.5", INK, 5)
    part("eye_happy", a)
    a = Art()
    a.stroke("M-11.5 -2 C-7 7.5 7 7.5 11.5 -2", INK, 4.6)
    a.stroke("M11 -1 L15 1.5 M7.5 3.5 L10.5 7", INK, 2.6)
    part("eye_sleep", a)
    a = Art()
    a.stroke("M-10 -9 L8 0 L-10 9", INK, 5)
    part("eye_squint", a)  # the left eye; the right one is mirrored
    a = Art()
    a.path(heart(0, 1, 16), "#ff6f93", "#d2456d", 2.6)
    a.spot(-6.5, -6.5, 4, 3, "#ffffff", 0.95, -35)
    part("eye_love", a)
    a = Art()
    a.path(star(0, 0, 17.5, 0.55), "#ffd95e", "#d9932f", 2.8)
    a.spot(-4.5, -4.5, 3.4, 2.6, "#ffffff", 0.95, -35)
    part("eye_star", a)

    a = Art()
    a.soft(0, 0, 14, 10, "#ff6f8f", 0.8)
    a.stroke("M-5.5 2.5 L-2.5 -2.5 M0 2.5 L3 -2.5 M5.5 2.5 L8.5 -2.5", "#f0587c", 1.5, 0.55)
    part("blush", a, 32, 24)

    def mouth(name: str, a: Art) -> None:
        part("mouth_" + name, a, 48, 40)

    def lips(a: Art) -> None:
        a.stroke("M-9.5 -4 C-9 3 -1 3.5 0 -2.5 C1 3.5 9 3 9.5 -4", INK, 3.2)

    a = Art()
    lips(a)
    mouth("cat", a)
    a = Art()
    a.add(f'<path d="M-4.4 1 C-5.4 9 -5 12 -5 15 L0 11 L5 15 C5 12 5.4 9 4.4 1Z" fill="#ff7f9c" {line("#d9527a", 2)}/>')
    a.stroke("M0 3 L0 9", "#d9527a", 1.6, 0.7)
    lips(a)
    mouth("blep", a)
    a = Art()
    d = "M-13 -7 C-13 11 13 11 13 -7 C6 -4 -6 -4 -13 -7Z"
    clip = a.clip(d)
    a.add(
        f'<path d="{d}" fill="#9c3f62"/><g clip-path="url(#{clip})"><ellipse cx="0" cy="8" rx="8.5" ry="6" fill="#ff8ba6"/>'
    )
    a.add('<path d="M-10 -8 L-7.4 0 L-4.6 -6Z M10 -8 L7.4 0 L4.6 -6Z" fill="#fff"/></g>')
    a.stroke(d, INK, 3)
    mouth("smile", a)
    a = Art()
    a.add(
        f'<ellipse cx="0" cy="1" rx="9" ry="10.5" fill="#9c3f62" {line(INK, 3)}/><ellipse cx="0" cy="6.5" rx="5.6" ry="4" fill="#ff8ba6"/>'
    )
    mouth("open", a)
    a = Art()
    a.stroke("M-7 0 C-4 -4 -2 4 0 0 C2 -4 4 4 7 0", INK, 3.2)
    mouth("chew", a)
    a = Art()
    a.add(f'<ellipse cx="0" cy="0" rx="3.2" ry="3.6" fill="#9c3f62" {line(INK, 2.4)}/>')
    mouth("tiny", a)
    a = Art()
    a.spot(-3.6, 0, 1.3, 1, INK, 0.65)
    a.spot(3.6, 0, 1.3, 1, INK, 0.65)
    part("nose", a, 16, 8)


# --- hats --------------------------------------------------------------------------------
# Brims sit around y = -30, just above the eyes. `_back` layers go behind the head.


def hats() -> None:
    # Ribbon Bow, on the side.
    a = Art()
    a.add('<g transform="translate(30 -42) rotate(20)">')
    a.path("M4 4 C10 18 14 26 10 32 L18 28 L24 32 C22 20 16 10 8 2Z", "#ff8fae", w=2.8)
    a.path("M-4 4 C-10 18 -14 26 -10 32 L-18 28 L-24 32 C-22 20 -16 10 -8 2Z", "#ff8fae", w=2.8)
    wing = "M4 0 C12 -24 40 -28 40 -4 C42 18 14 20 4 0Z"
    a.both(
        lambda s: (
            a.path(mirror(wing, s), "#ff9fba", w=3),
            a.stroke(mirror("M10 -2 C18 -8 26 -10 32 -8 M11 2 C18 4 24 6 30 4", s), "#d9607f", 2.2, 0.6),
        )
    )
    a.oval(0, 0, 9, 10, "#ff86a5")
    a.spot(-3, -4, 2.6, 2, "#ffffff", 0.8)
    a.add("</g>")
    a.save("hats/bow")

    # Party Hat with a pom-pom and confetti dots.
    a = Art()
    cone = "M-27 -33 L1 -104 L30 -32 Q1 -22 -27 -33Z"
    a.path(cone, "#a9d8ff", "#4f86b8")
    clip = a.clip(cone)
    a.add(f'<g clip-path="url(#{clip})">')
    for y, color in ((-92, "#ffb3c9"), (-66, "#fff0a0"), (-40, "#ffb3c9")):
        a.stroke(f"M-40 {y + 10} L40 {y - 8}", color, 9)
    a.add("</g>")
    a.stroke(cone, "#4f86b8", 3)
    for i in range(7):
        a.oval(-27 + i * 9.5, -30 + math.sin(i / 6 * math.pi) * 5, 6.4, 6.4, "#ffffff", "#d5a6bd", 2)
    for i in range(8):
        t = math.tau * i / 8
        a.stroke(f"M1 -106 L{1 + math.cos(t) * 13:.1f} {-106 + math.sin(t) * 13:.1f}", ("#ffd95e", "#ff8fae")[i % 2], 5)
    a.oval(1, -106, 6, 6, "#fff3b0", "#d79a3c", 2)
    a.save("hats/party", mid=(100, 143))

    # Flower Crown.
    a = Art()
    for i in range(9):
        x = -48 + i * 12
        y = -24 - math.sin(i / 8 * math.pi) * 19
        leaf(a, x, y, (-9, 9)[i % 2], (-13, 11)[i % 3 == 0], 0.42, "#94d991")
    blooms = [
        (-47, -21, 11, "#ffffff"),
        (47, -21, 11, "#ffffff"),
        (-31, -35, 14, "#ffb0c8"),
        (31, -35, 14, "#cdb9ff"),
        (-11, -44, 13, "#ffd58c"),
        (12, -44, 16, "#ff9fb9"),
    ]
    for i, (x, y, r, color) in enumerate(blooms):
        flower(a, x, y, r, color, turn=i * 17)
    a.save("hats/flower")

    # Pom Beanie.
    a = Art()
    for i in range(12):
        t = math.tau * i / 12
        a.oval(round(math.cos(t) * 11, 1), round(-83 + math.sin(t) * 11, 1), 7, 7, "#ffffff", "#c9b3dc", 2.2)
    a.add(f'<circle cx="0" cy="-83" r="13" fill="{a.glow("#ffffff", "#f3eafc")}"/>')
    dome = "M-49 -26 C-50 -62 -26 -76 0 -76 C26 -76 50 -62 49 -26 Q0 -44 -49 -26Z"
    a.path(dome, "#b9a2ee")
    clip = a.clip(dome)
    a.add(f'<g clip-path="url(#{clip})">')
    a.stroke("M-60 -50 L-45 -60 L-30 -50 L-15 -60 L0 -50 L15 -60 L30 -50 L45 -60 L60 -50", "#fff3f8", 6)
    a.add("</g>")
    a.stroke(dome, rim("#b9a2ee"), 3)
    band = "M-54 -20 C-56 -32 -50 -36 -44 -38 Q0 -56 44 -38 C50 -36 56 -32 54 -20 C52 -14 46 -16 42 -18 Q0 -34 -42 -18 C-46 -16 -52 -14 -54 -20Z"
    a.path(band, "#ffc7da", "#c46b8c")
    a.stroke(
        "M-41 -34 L-43 -22 M-27 -39 L-28 -27 M-13 -43 L-13 -31 M0 -44 L0 -32 M13 -43 L13 -31 M27 -39 L28 -27 M41 -34 L43 -22",
        "#c46b8c",
        2,
        0.45,
    )
    a.save("hats/beanie")

    # Chef Hat.
    a = Art()
    puff = "M-31 -44 C-60 -48 -58 -84 -33 -82 C-28 -104 -6 -106 1 -94 C10 -106 34 -102 34 -82 C60 -82 58 -46 32 -44Z"
    a.path(puff, "#ffffff", "#c2aebf")
    a.stroke("M-16 -80 Q-13 -66 -17 -54 M14 -82 Q11 -68 15 -54", "#dccddb", 3)
    a.path("M-34 -52 Q0 -64 34 -52 L36 -29 Q0 -42 -36 -29Z", "#ffffff", "#c2aebf")
    a.path(heart(0, -46, 6.5), "#ff8fae", "#d9607f", 2)
    a.save("hats/chef", mid=(100, 146))

    # Froggy Hood: sits right round the face.
    a = Art()
    a.path(
        "M-65 14 C-68 -34 -40 -60 0 -60 C40 -60 68 -34 65 14 C65 40 42 52 0 52 C-42 52 -65 40 -65 14Z",
        "#93d886",
        "#4e8f52",
    )
    a.save("hats/frog_back")
    a = Art()
    hood = "M-65 6 C-68 -40 -38 -62 0 -62 C38 -62 68 -40 65 6 C58 -18 36 -29 0 -29 C-36 -29 -58 -18 -65 6Z"
    a.both(lambda s: a.oval(s * 31, -62, 17, 17, "#a5e395", "#4e8f52"))
    a.path(hood, "#a5e395", "#4e8f52")
    for s in (-1, 1):
        a.add(
            f'<circle cx="{s * 31}" cy="-63" r="10.5" fill="#fff"/><ellipse cx="{s * 30}" cy="-62" rx="7" ry="7.6" fill="#33213c"/>'
        )
        a.spot(s * 30 - 2.4, -65, 2.6, 2.6, "#ffffff")
        a.soft(s * 43, -40, 8, 5, "#ff8fae", 0.8)
    a.stroke("M-9 -45 C-6 -40 -1 -40 0 -44 C1 -40 6 -40 9 -45", "#4e8f52", 3)
    a.save("hats/frog")

    # Wizard Hat, slouching under its own magic.
    a = Art()
    a.oval(0, -30, 62, 15, "#6d5bc4")
    a.save("hats/wizard_back")
    a = Art()
    cone = "M-36 -32 C-28 -66 -14 -92 8 -112 C22 -124 44 -116 42 -100 C34 -106 26 -102 24 -92 C22 -72 34 -56 37 -32 Q0 -18 -36 -32Z"
    a.path(cone, "#8f7be8", "#4c3b96")
    a.path("M-37 -40 Q0 -26 37 -41 L38 -30 Q0 -14 -39 -29Z", "#ffd76e", "#b98a2e", 2.6)
    a.path(star(42, -98, 9, 0.5), "#ffe58c", "#c9932f", 2.2)
    a.path(star(-4, -62, 8, 0.5, 5, -12), "#fff0a8", w=0, plain=True)
    a.path(star(14, -82, 5, 0.45, 4), "#fff0a8", w=0, plain=True)
    a.path(star(20, -52, 4.5, 0.45, 4), "#fff0a8", w=0, plain=True)
    a.path(
        "M-62 -26 C-50 -42 -38 -38 -34 -33 Q0 -18 34 -33 C40 -38 52 -42 62 -26 C48 -14 24 -10 0 -10 C-24 -10 -48 -14 -62 -26Z",
        "#8f7be8",
        "#4c3b96",
    )
    a.save("hats/wizard")

    # Halo.
    a = Art()
    a.add(f'<ellipse cx="0" cy="-66" rx="56" ry="26" fill="{a.fade("#fff0a0", 0.7)}"/>')
    a.add(
        f'<ellipse cx="0" cy="-66" rx="34" ry="10.5" fill="none" {line("#d79a3c", 13)}/><ellipse cx="0" cy="-66" rx="34" ry="10.5" fill="none" {line("#ffe58c", 8)}/>'
    )
    a.stroke("M-31 -70 C-22 -78 -8 -79 2 -78", "#ffffff", 3, 0.9)
    a.path(star(43, -84, 7, 0.4, 4), "#ffffff", "#e6c06a", 1.6, True)
    a.path(star(-45, -80, 5, 0.4, 4), "#ffffff", "#e6c06a", 1.4, True)
    a.save("hats/halo")

    # Tiny Crown.
    a = Art()
    a.add('<g transform="rotate(-8 0 -40)">')
    a.path("M-29 -40 L-35 -74 L-17 -57 L0 -84 L17 -57 L35 -74 L29 -40 Q0 -29 -29 -40Z", "#ffd75e", "#b98226")
    for x, y, color in ((-35, -76, "#ff8fae"), (0, -86, "#9fd2ff"), (35, -76, "#ff8fae")):
        a.oval(x, y, 6, 6, color, w=2.4)
    a.stroke("M-28 -46 Q0 -35 28 -46", "#fff3b8", 3, 0.9)
    a.path(heart(0, -51, 8), "#ff7f9c", "#c9476c", 2.2)
    a.spot(-16, -49, 3, 3.6, "#a8ecd0")
    a.spot(16, -49, 3, 3.6, "#a8ecd0")
    a.add("</g>")
    a.save("hats/crown", mid=(100, 145))

    # Berry Beret.
    a = Art()
    a.path("M-50 -36 C-66 -62 -30 -84 8 -78 C46 -74 64 -52 46 -34 C28 -20 -34 -22 -50 -36Z", "#ff7d8e", "#b83f58")
    for x, y in ((-34, -52), (-14, -62), (-12, -40), (10, -52), (28, -62), (32, -42), (50, -52)):
        a.spot(x, y, 2.1, 3.3, "#fff0a6", 1, x * 0.4)
    for dx, dy in ((-22, 3), (20, 6), (-11, 13), (10, 14)):
        leaf(a, 2, -77, dx, dy, 0.34, "#8ad487")
    a.stroke("M2 -77 C1 -84 5 -88 10 -89", "#5aa863", 5)
    a.save("hats/beret")

    # Sleepy Nightcap (Snek has shed twice and is an old soul).
    a = Art()
    cap = "M-46 -30 C-44 -62 -20 -80 8 -78 C40 -76 62 -58 66 -26 C54 -40 46 -44 40 -34 Q0 -48 -46 -30Z"
    a.path(cap, "#8fb8f2")
    clip = a.clip(cap)
    a.add(f'<g clip-path="url(#{clip})">')
    for x, y in ((-26, -52), (-2, -64), (4, -46), (28, -60), (52, -46)):
        a.path(star(x, y, 6, 0.5), "#fff3b0", w=0, plain=True)
    a.add("</g>")
    a.oval(67, -20, 11, 11, "#ffffff", "#a9b9d6", 2.6)
    a.path(
        "M-51 -27 C-52 -37 -47 -39 -42 -40 Q0 -56 42 -40 C48 -38 52 -34 50 -26 C48 -20 42 -22 38 -24 Q0 -38 -40 -22 C-46 -20 -50 -21 -51 -27Z",
        "#ffffff",
        "#a9b9d6",
    )
    a.save("hats/nightcap")

    # Cowboy hat. Yeehaw.
    a = Art()
    a.oval(0, -42, 66, 13, "#a8754f")
    a.save("hats/cowboy_back")
    a = Art()
    a.add('<g transform="translate(0 -11)">')
    a.path(
        "M-33 -36 C-34 -62 -30 -82 -16 -82 C-8 -82 -6 -76 0 -76 C6 -76 8 -82 16 -82 C30 -82 34 -62 33 -36 Q0 -24 -33 -36Z",
        "#d8a26f",
        "#7d4f36",
    )
    a.path("M-34 -47 Q0 -34 34 -47 L34 -35 Q0 -21 -34 -35Z", "#ff9fb6", "#b85572", 2.6)
    a.path(star(0, -36, 9.5, 0.55), "#ffe08a", "#b98226", 2.4)
    a.path(
        "M-72 -46 C-62 -34 -48 -34 -34 -36 Q0 -22 34 -36 C48 -34 62 -34 72 -46 C74 -24 44 -10 0 -10 C-44 -10 -74 -24 -72 -46Z",
        "#d8a26f",
        "#7d4f36",
    )
    a.stroke("M-62 -32 C-40 -16 40 -16 62 -32", "#fbe3c4", 1.8, 0.7)
    a.add("</g>")
    a.save("hats/cowboy")

    # Rubber Ducky, just sitting there.
    a = Art()
    a.path(
        "M-26 -46 C-32 -62 -22 -66 -12 -62 C-2 -58 6 -60 10 -66 C28 -66 38 -50 28 -41 C16 -32 -16 -32 -26 -46Z",
        "#ffe070",
        "#c08a2c",
    )
    a.path("M-10 -52 C-4 -60 10 -58 12 -48 C6 -42 -8 -42 -10 -52Z", "#ffd04f", "#c08a2c", 2.4)
    a.oval(14, -74, 17, 16, "#ffe070", "#c08a2c")
    a.path("M27 -74 C36 -78 42 -72 40 -68 C36 -64 28 -66 26 -68Z", "#ff9d5c", "#b96330", 2.4)
    a.stroke("M11 -90 C10 -96 14 -98 17 -96", "#c08a2c", 3)
    a.spot(18, -77, 3.4, 4, "#33213c")
    a.spot(17, -78.6, 1.3, 1.4, "#ffffff")
    a.soft(12, -69, 5, 3.4, "#ff8a7a", 0.8)
    a.save("hats/duck", mid=(100, 144))

    # Birthday Cake.
    a = Art()
    a.oval(0, -40, 40, 11, "#ffffff", "#b9a8c6")
    a.path("M-28 -44 L-28 -66 Q0 -76 28 -66 L28 -44 Q0 -33 -28 -44Z", "#ffe3b8", "#b98564")
    a.path(
        "M-30 -68 Q0 -84 30 -68 L30 -58 C26 -50 20 -52 18 -56 C15 -46 7 -46 5 -53 C1 -44 -8 -46 -9 -54 C-13 -47 -20 -48 -21 -56 C-24 -52 -30 -53 -30 -60Z",
        "#ffb0c8",
        "#c9658a",
        2.8,
    )
    for x, color in ((-15, "#a9d8ff"), (0, "#fff0a0"), (15, "#c9f0c4")):
        y = -71 - (4 if x == 0 else 0)
        a.add(f'<rect x="{x - 3}" y="{y - 18}" width="6" height="20" rx="2.6" fill="{color}" {line("#9b7d9d", 2)}/>')
        a.path(
            f"M{x} {y - 34} C{x + 7} {y - 26} {x + 4} {y - 20} {x} {y - 20} C{x - 4} {y - 20} {x - 7} {y - 26} {x} {y - 34}Z",
            "#ffc24f",
            "#e08a3c",
            1.8,
        )
    a.save("hats/cake", mid=(100, 143))

    # Teacup, perfectly balanced.
    a = Art()
    a.add('<g transform="rotate(7 0 -40)">')
    a.oval(0, -38, 40, 9, "#ffffff", "#8fa9cc")
    a.stroke("M27 -66 C50 -72 50 -46 24 -48", "#8fa9cc", 9)
    a.stroke("M27 -66 C50 -72 50 -46 24 -48", "#ffffff", 4)
    a.path("M-30 -76 C-30 -52 -20 -40 0 -40 C20 -40 30 -52 30 -76Z", "#ffffff", "#8fa9cc")
    a.add(f'<ellipse cx="0" cy="-76" rx="30" ry="8" fill="#c98a5c" {line("#8fa9cc", 3)}/>')
    a.path(heart(0, -58, 7), "#ff9fb6", w=0, plain=True)
    a.stroke("M-8 -90 C-14 -98 -2 -102 -8 -110 M8 -90 C2 -98 14 -102 8 -110", "#ffffff", 3.6, 0.85)
    a.add("</g>")
    a.save("hats/teacup", mid=(100, 143))

    # Headphones with cat ears.
    a = Art()
    a.path("M-46 -44 L-36 -76 L-14 -58Z", "#ff9fd0", "#a34f86")
    a.path("M46 -44 L36 -76 L14 -58Z", "#ff9fd0", "#a34f86")
    a.stroke("M-55 0 C-60 -72 60 -72 55 0", "#5d4a86", 15)
    a.stroke("M-55 0 C-60 -72 60 -72 55 0", "#a996e8", 9)
    a.save("hats/headphones_back")
    a = Art()
    a.stroke("M-50 -20 C-40 -66 40 -66 50 -20", "#5d4a86", 14)
    a.stroke("M-50 -20 C-40 -66 40 -66 50 -20", "#b9a6f5", 8)
    a.stroke("M-37 -43 C-20 -56 4 -56 16 -53", "#ffffff", 2.6, 0.7)
    for s in (-1, 1):
        a.oval(s * 56, -4, 12, 18, "#ff9fd0", "#a34f86")
        a.path(heart(s * 57, -4, 6.5), "#ffffff", w=0, plain=True)
    a.save("hats/headphones")

    # Mushroom Cap.
    a = Art()
    cap = (
        "M-57 -22 C-61 -62 -32 -90 0 -90 C32 -90 61 -62 57 -22 Q56 -18 51 -20 C33 -31 -33 -31 -51 -20 Q-56 -18 -57 -22Z"
    )
    a.path(cap, "#ff7f8f", "#b5435e")
    clip = a.clip(cap)
    a.add(f'<g clip-path="url(#{clip})">')
    for x, y, r in (
        (-4, -66, 12),
        (-36, -50, 9),
        (32, -56, 10),
        (14, -88, 8),
        (-28, -78, 7),
        (56, -36, 8),
        (6, -42, 6),
    ):
        a.spot(x, y, r, r * 0.86, "#fff8f2")
    a.add("</g>")
    a.spot(-22, -80, 9, 4, "#ffffff", 0.7, -28)
    a.save("hats/shroom", mid=(100, 143))

    # Shooting Star clip with a rainbow tail.
    a = Art()
    for i, color in enumerate(("#ff9db0", "#fff09a", "#a8ecb4", "#9fd2ff", "#c9b0ff")):
        a.stroke(
            f"M{28 - i * 1.6:.1f} {-56 + i * 5.6:.1f} C6 {-60 + i * 5.6:.1f} -18 {-52 + i * 5:.1f} -40 {-32 + i * 3:.1f}",
            color,
            6.4,
            0.95,
        )
    a.path(star(33, -46, 24, 0.56, 5, 14), "#ffe070", "#c08a2c")
    a.add(f'<circle cx="28" cy="-47" r="2.6" fill="{INK}"/><circle cx="39" cy="-46" r="2.6" fill="{INK}"/>')
    a.stroke("M31 -42 Q33 -39 36 -41.5", INK, 2)
    a.save("hats/star")

    # A sleepy crescent resting on a little cloud.
    a = Art()
    a.path("M-11 -99 C-55 -80 -25 -24 13 -47 Q25 -54 26 -67 C0 -53 -21 -76 -11 -99Z", "#ffdc75", "#ae7040")
    a.stroke("M-27 -73 Q-24 -69 -20 -73", INK, 2.6)
    a.spot(-25, -66, 4, 2.5, "#ff998b")
    a.path(
        "M-34 -36 C-50 -36 -46 -55 -32 -54 C-30 -66 -13 -65 -9 -58 C0 -72 19 -69 22 -57 "
        "C43 -62 50 -35 32 -35 Q0 -44 -34 -36Z",
        "#d8ceff",
        "#8262ae",
    )
    a.path(star(15, -84, 12, 0.52, 5, 9), "#ffea8c", "#b57737", 2.4)
    a.path(star(34, -72, 7, 0.4, 4), "#fffaf0", "#9876bf", 2)
    a.save("hats/moon", mid=(100, 148))

    # Lucky Clover.
    a = Art()
    a.add('<g transform="translate(-24 -48) rotate(-16)">')
    a.stroke("M0 2 C2 12 0 18 -4 22", "#4f9e6d", 5)
    for turn in (0, 90, 180, 270):
        a.add(f'<g transform="rotate({turn + 45})">')
        a.path(
            "M0 -1 C-20 -10 -17 -29 -6 -28 Q-1 -27 0 -23 Q1 -27 6 -28 C17 -29 20 -10 0 -1Z", "#8fdc93", "#3f8a58", 2.8
        )
        a.stroke("M0 -6 L0 -17", "#dff8cf", 2.4, 0.9)
        a.add("</g>")
    a.path(star(20, -22, 6, 0.4, 4), "#ffffff", "#9ed6a0", 1.4, True)
    a.add("</g>")
    a.save("hats/clover")


def friendship_hats() -> None:
    """One wearable keepsake from each garden visitor."""
    a = Art()
    a.add('<g transform="translate(-26 -48) rotate(-19)">')
    for side in (-1, 1):
        a.add(f'<g transform="scale({side} 1)">')
        a.path("M0 0 Q26 -28 30 -12 Q37 19 21 15 Q6 9 0 0Z", "#fa6371", "#a33551")
        for x, y in [(12, -3), (23, -9), (24, 6)]:
            a.spot(x, y, 3.2, 3.2, INK)
        a.add("</g>")
    a.oval(0, 0, 8, 9, "#ffda78")
    a.add("</g>")
    a.save("hats/pal_ladybug", mid=(100, 146))

    a = Art()
    a.oval(0, -59, 30, 26, "#ffbc8b", "#b65e60")
    a.stroke(
        "M-23 -46 C-51 -98 42 -100 24 -51 C16 -31 -18 -35 -16 -56 C-14 -77 14 -74 11 -58 Q8 -49 0 -54", "#b65e60", 4
    )
    a.stroke("M-20 -71 Q-14 -79 -4 -79", "#fff6d4", 5)
    a.path(star(27, -46, 11, 0.52), "#f9dd70")
    a.save("hats/pal_snail", mid=(100, 144))

    a = Art()
    a.path("M-30 -46 Q-32 -82 0 -81 Q32 -82 30 -46 Q0 -35 -30 -46Z", "#ea9952")
    a.stroke("M0 -79 Q-4 -90 7 -96", "#774239", 7)
    a.path("M3 -85 Q18 -104 36 -90 Q23 -72 3 -85Z", "#93d785")
    a.path("M-38 -62 C-35 -96 35 -96 38 -62 Q0 -71 -38 -62Z", "#a96543", "#804033")
    for x in (-20, -6, 8, 22):
        a.stroke(f"M{x - 3} -74 l4 3 4 -5", "#744432", 2.6)
    a.save("hats/pal_hedgehog", mid=(100, 149))

    a = Art()
    a.path("M-46 -50 C-47 -71 47 -71 46 -50 Q46 -43 34 -42 L7 -50 L22 -39 Q-46 -30 -46 -50Z", "#78d890", "#388765")
    for angle in (-55, 55, 0):
        a.add(f'<g transform="translate(-8 -52) rotate({angle})">')
        a.path("M0 0 Q-23 -10 0 -34 Q23 -10 0 0Z", "#ffacd1", "#ca5989")
        a.add("</g>")
    a.oval(-8, -54, 9, 6, "#ffd55e")
    a.save("hats/pal_frog", mid=(100, 145))

    a = Art()
    a.path("M-31 -52 Q-58 -88 0 -86 Q58 -88 31 -52Z", "#f5fcff", "#6582ac")
    a.path("M-35 -61 Q0 -69 35 -61 L31 -44 Q0 -50 -31 -44Z", "#529de3", "#345681")
    a.stroke("M-30 -55 Q0 -61 30 -55", "#ffffff", 2.5)
    a.path(star(0, -58, 11), "#ffdc6e")
    a.oval(0, -88, 10, 7, "#ff7077")
    a.save("hats/pal_duck", mid=(100, 151))

    a = Art()
    for side in (-1, 1):
        a.add(f'<g transform="scale({side} 1)">')
        a.path("M5 -46 C-2 -122 60 -124 27 -44Z", "#fff3e7", "#af7781")
        a.oval(22, -73, 6, 20, "#ffacc1", w=0, turn=12)
        a.add("</g>")
    a.path("M-34 -41 Q-34 -64 0 -59 Q34 -64 34 -41 Q0 -51 -34 -41Z", "#fff3e7", "#af7781")
    a.path(heart(0, -54, 10), "#ff8196")
    a.save("hats/pal_bunny", mid=(100, 149))

    a = Art()
    for side in (-1, 1):
        a.add(f'<g transform="scale({side} 1)">')
        a.path("M0 -50 Q6 -84 47 -85 Q50 -62 30 -56 Q44 -31 19 -33 Q5 -35 0 -50Z", "#baa2ff", "#754f9b")
        a.path(star(29, -69, 9, 0.45, 4), "#fff297", "#926498", 2)
        a.spot(23, -46, 5, 5, "#fff5d4")
        a.add("</g>")
    a.oval(0, -52, 9, 13, "#ffe385")
    a.save("hats/pal_moth", mid=(100, 144))

    a = Art()
    a.path("M-21 -43 Q-25 -90 43 -103 Q44 -82 31 -72 L22 -70 L30 -67 Q15 -47 -21 -43Z", "#73d4ff", "#3979ae")
    a.stroke("M-29 -37 Q3 -62 33 -93", "#3c79ae", 4)
    a.stroke("M-3 -66 L-1 -76 M10 -77 L13 -85 M8 -65 L18 -68", "#d7f5ff", 3)
    a.oval(-22, -47, 11, 10, "#ffda70")
    a.path(heart(-22, -47, 5), "#ff8a99", w=1)
    a.save("hats/pal_bird", mid=(100, 148))


def main() -> None:
    heads()
    hats()
    friendship_hats()
    tails()
    faces()
    print(f"wrote {ART}")


if __name__ == "__main__":
    main()
