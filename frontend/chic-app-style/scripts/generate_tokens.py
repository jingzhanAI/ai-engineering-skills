#!/usr/bin/env python3
"""Generate assets/tokens.css for the Chic App Style from the design spec below.

Every color is computed from OKLCH targets (perceptual lightness L, chroma C, hue h)
that encode the style in words: warm ivory surfaces, a deep aubergine primary, muted
botanical accents, calm status colors. Text colors are then darkened step by step until
they meet their WCAG contrast targets. Type sizes follow a modular scale; spacing a 4px grid.

Usage:
  python scripts/generate_tokens.py            # write assets/tokens.css
  python scripts/generate_tokens.py --check    # exit 1 if the file is stale or a contrast target fails
  python scripts/generate_tokens.py --report   # print the contrast table

Standard library only.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "tokens.css"

# ---------------------------------------------------------------------------
# Design spec: (L 0..1, C, hue degrees). Hues: ~85 warm ivory/ochre, ~330 aubergine
# and mauve, ~135 sage, ~40 terracotta, ~15 rose, ~250 slate blue.
# ---------------------------------------------------------------------------
SPEC: dict[str, tuple[float, float, float]] = {
    "color-background": (0.972, 0.011, 85),     # warm ivory page
    "color-surface": (0.988, 0.008, 85),        # lighter ivory panels
    "color-surface-alt": (0.945, 0.012, 55),    # table headers, subtle fills
    "color-primary": (0.330, 0.075, 330),       # deep aubergine
    "color-primary-hover": (0.285, 0.068, 330),
    "color-primary-light": (0.920, 0.020, 330), # selection, active navigation
    "color-secondary": (0.610, 0.060, 335),     # mauve (non-text / large text)
    "color-accent": (0.770, 0.050, 340),
    "color-botanical": (0.590, 0.050, 135),     # sage line art
    "color-ochre": (0.740, 0.080, 80),
    "color-terracotta": (0.630, 0.085, 40),
    "color-text": (0.280, 0.025, 330),
    "color-text-secondary": (0.520, 0.022, 330),
    "color-text-muted": (0.560, 0.018, 330),
    "color-text-inverse": (0.988, 0.008, 85),
    "color-border": (0.870, 0.012, 345),
    "color-divider": (0.910, 0.010, 40),
    "color-success": (0.470, 0.065, 140),
    "color-success-bg": (0.940, 0.022, 140),
    "color-warning": (0.500, 0.080, 70),
    "color-warning-bg": (0.945, 0.035, 80),
    "color-error": (0.470, 0.125, 15),
    "color-error-bg": (0.935, 0.025, 15),
    "color-info": (0.480, 0.050, 250),
    "color-info-bg": (0.935, 0.015, 250),
}

# (foreground, background, minimum ratio). Foregrounds are darkened until they pass.
CONTRAST = [
    ("color-text", "color-background", 7.0),
    ("color-text-secondary", "color-background", 4.5),
    ("color-text-secondary", "color-surface-alt", 4.5),
    ("color-text-muted", "color-background", 4.5),
    ("color-text-muted", "color-surface", 4.5),
    ("color-primary", "color-background", 7.0),
    ("color-primary", "color-primary-light", 7.0),
    ("color-success", "color-success-bg", 4.5),
    ("color-warning", "color-warning-bg", 4.5),
    ("color-error", "color-error-bg", 4.5),
    ("color-info", "color-info-bg", 4.5),
    ("color-secondary", "color-background", 3.0),  # non-text / large text only
]
INVERSE = ("color-text-inverse", "color-primary", 7.0)  # checked, not adjusted

TYPE_RATIO = 1.25  # major third
TYPE_STEPS = {"xs": -2, "sm": -1, "base": 0, "lg": 1, "xl": 2, "2xl": 3, "3xl": 4, "4xl": 5}
SPACE = [1, 2, 3, 4, 5, 6, 8, 10, 12, 16]  # multiples of 4px
FONTS = {
    "font-display": '"Cormorant Garamond", "Iowan Old Style", "Palatino Linotype", Georgia, serif',
    "font-body": '"Source Sans 3", "Segoe UI", "Helvetica Neue", Arial, sans-serif',
    "font-mono": 'ui-monospace, "SF Mono", Consolas, "Liberation Mono", monospace',
}
SHAPE = {"radius-sm": "3px", "radius-md": "6px", "radius-lg": "10px", "radius-xl": "16px",
         "radius-pill": "9999px"}
LAYOUT = {"sidebar-width": "240px", "header-height": "64px", "content-max-width": "1440px",
          "transition-fast": "140ms ease-out", "transition-normal": "240ms ease-out"}


def oklch_to_srgb(lightness: float, chroma: float, hue: float) -> tuple[float, float, float]:
    """OKLCH → linear → gamma-encoded sRGB (Björn Ottosson's OKLab matrices), clipped."""
    a = chroma * math.cos(math.radians(hue))
    b = chroma * math.sin(math.radians(hue))
    l_ = (lightness + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m_ = (lightness - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s_ = (lightness - 0.0894841775 * a - 1.2914855480 * b) ** 3
    linear = (
        4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
        -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
        -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_,
    )

    def encode(c: float) -> float:
        c = min(max(c, 0.0), 1.0)
        return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055

    return tuple(encode(c) for c in linear)  # type: ignore[return-value]


def to_hex(rgb: tuple[float, float, float]) -> str:
    return "#" + "".join(f"{round(c * 255):02x}" for c in rgb)


def luminance(hex_color: str) -> float:
    def channel(v: int) -> float:
        c = v / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (int(hex_color[i : i + 2], 16) for i in (1, 3, 5))
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def contrast(fg: str, bg: str) -> float:
    hi, lo = sorted((luminance(fg), luminance(bg)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def build_palette() -> dict[str, str]:
    spec = dict(SPEC)
    palette = {k: to_hex(oklch_to_srgb(*v)) for k, v in spec.items()}
    for fg, bg, target in CONTRAST:
        while contrast(palette[fg], palette[bg]) < target:
            lightness, chroma, hue = spec[fg]
            if lightness <= 0.05:
                raise SystemExit(f"cannot reach {target}:1 for {fg} on {bg}")
            spec[fg] = (round(lightness - 0.005, 3), chroma, hue)
            palette[fg] = to_hex(oklch_to_srgb(*spec[fg]))
    return palette


def render() -> str:
    palette = build_palette()
    primary = palette["color-primary"]
    lines = [
        "/* Chic App Style — design tokens.",
        " * GENERATED by scripts/generate_tokens.py from its OKLCH design spec. Do not edit by hand;",
        " * change the spec and regenerate. Contrast targets are enforced by the generator. */",
        ":root {",
    ]
    lines += [f"  --{name}: {value};" for name, value in palette.items()]
    lines.append("")
    lines += [f"  --{name}: {value};" for name, value in FONTS.items()]
    lines += [f"  --text-{k}: {round(TYPE_RATIO ** n, 3):g}rem;" for k, n in TYPE_STEPS.items()]
    lines.append("")
    lines += [f"  --space-{n}: {n * 4}px;" for n in SPACE]
    lines.append("")
    lines += [f"  --{name}: {value};" for name, value in SHAPE.items()]
    lines += [
        f"  --shadow-sm: 0 1px 3px {primary}0d;",
        f"  --shadow-md: 0 8px 24px {primary}14;",
    ]
    lines += [f"  --{name}: {value};" for name, value in LAYOUT.items()]
    lines += [
        "}",
        "",
        "/* Tone classes: put one on a badge or tile; components read --tone-fg / --tone-bg. */",
        ".tone-positive { --tone-fg: var(--color-success); --tone-bg: var(--color-success-bg); }",
        ".tone-attention { --tone-fg: var(--color-warning); --tone-bg: var(--color-warning-bg); }",
        ".tone-critical { --tone-fg: var(--color-error); --tone-bg: var(--color-error-bg); }",
        ".tone-info { --tone-fg: var(--color-info); --tone-bg: var(--color-info-bg); }",
        ".tone-neutral { --tone-fg: var(--color-primary); --tone-bg: var(--color-primary-light); }",
        "",
        "@media (prefers-reduced-motion: reduce) {",
        "  *, *::before, *::after {",
        "    animation-duration: 0.01ms !important;",
        "    transition-duration: 0.01ms !important;",
        "    scroll-behavior: auto !important;",
        "  }",
        "}",
        "",
    ]
    return "\n".join(lines)


def report(palette: dict[str, str]) -> list[str]:
    rows = []
    for fg, bg, target in [*CONTRAST, INVERSE]:
        ratio = contrast(palette[fg], palette[bg])
        status = "ok" if ratio >= target else "FAIL"
        rows.append(f"{fg:>22} on {bg:<20} {ratio:5.2f}:1 (min {target}) {status}")
    return rows


def main() -> int:
    palette = build_palette()
    css = render()
    rows = report(palette)
    failed = [r for r in rows if r.endswith("FAIL")]
    if "--report" in sys.argv:
        print("\n".join(rows))
    if "--check" in sys.argv:
        stale = not OUT.exists() or OUT.read_text(encoding="utf-8") != css
        if stale:
            print(f"{OUT.name} is out of date; run scripts/generate_tokens.py")
        if failed:
            print("\n".join(failed))
        return 1 if stale or failed else 0
    if failed:
        print("\n".join(failed))
        return 1
    OUT.write_text(css, encoding="utf-8", newline="\n")
    print(f"wrote {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
