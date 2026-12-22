#!/usr/bin/env python3
"""Encode captured showcase PNG frames into a sharp, color-accurate looping GIF."""

from pathlib import Path
from PIL import Image

FRAMES_DIR = Path("build/showcase_frames")
OUT_GIF = Path("doc/assets/agent_surface_hero.gif")
TARGET_SIZE = (760, 520)
FRAME_DURATION_MS = 85

# Pin UI accent colors so 256-color quantization keeps greens, blues, ambers, and
# reds vivid on the dark studio backdrop.
PINNED_COLORS = [
    (0x07, 0x09, 0x0E),
    (0x0C, 0x10, 0x18),
    (0x0E, 0x13, 0x1D),
    (0x11, 0x18, 0x27),
    (0x1F, 0x29, 0x37),
    (0x33, 0x41, 0x55),
    (0x60, 0xA5, 0xFA),  # blue accent
    (0x34, 0xD3, 0x99),  # produce green
    (0x22, 0xC5, 0x5E),  # success green
    (0xFB, 0xBF, 0x24),  # warning/pantry amber
    (0xF8, 0x71, 0x71),  # error red
    (0xF8, 0xFA, 0xFC),  # primary text
    (0xCB, 0xD5, 0xE1),  # secondary text
    (0x94, 0xA3, 0xB8),  # muted text
]


def main() -> None:
    frame_paths = sorted(FRAMES_DIR.glob("frame_*.png"))
    if not frame_paths:
        raise SystemExit(f"No frames found in {FRAMES_DIR}")

    rgb_frames = [
        Image.open(p).convert("RGB").resize(TARGET_SIZE, Image.Resampling.LANCZOS)
        for p in frame_paths
    ]

    # Build a shared global palette from key representative frames (start, mid, end).
    sample_indices = sorted(
        {0, len(rgb_frames) // 3, (2 * len(rgb_frames)) // 3, len(rgb_frames) - 1}
    )
    mosaic = Image.new("RGB", (TARGET_SIZE[0], TARGET_SIZE[1] * len(sample_indices)))
    for i, idx in enumerate(sample_indices):
        mosaic.paste(rgb_frames[idx], (0, i * TARGET_SIZE[1]))

    base_q = mosaic.quantize(
        colors=256 - len(PINNED_COLORS),
        method=Image.Quantize.MEDIANCUT,
        dither=Image.Dither.NONE,
    )
    pal = base_q.getpalette()[: (256 - len(PINNED_COLORS)) * 3]
    for r, g, b in PINNED_COLORS:
        pal.extend([r, g, b])
    pal.extend([0] * (768 - len(pal)))

    palette_img = Image.new("P", (1, 1))
    palette_img.putpalette(pal)

    pal_frames = [
        f.quantize(palette=palette_img, dither=Image.Dither.NONE) for f in rgb_frames
    ]

    durations_file = FRAMES_DIR / "durations.txt"
    if durations_file.exists():
        durations = [
            int(line.strip())
            for line in durations_file.read_text().splitlines()
            if line.strip()
        ]
    else:
        durations = [FRAME_DURATION_MS] * len(pal_frames)
        durations[-1] = 1500

    OUT_GIF.parent.mkdir(parents=True, exist_ok=True)
    pal_frames[0].save(
        OUT_GIF,
        save_all=True,
        append_images=pal_frames[1:],
        duration=durations,
        loop=0,
        optimize=True,
        disposal=1,
    )
    size_kb = OUT_GIF.stat().st_size / 1024
    print(f"Wrote {OUT_GIF} ({len(pal_frames)} frames, {size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
