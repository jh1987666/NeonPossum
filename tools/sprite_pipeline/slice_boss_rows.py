"""Slice a multi-clip boss sheet (one clip per ROW) into jumbotron flipbook frames.

Companion to slice_boss_sheet.py (which maps a whole sheet to ONE clip).
Use this for John's 4x4 studio sheets where each row is a different clip,
e.g. Sentinel Prime 1783110270435.png: row1 idle, row2 telegraph,
row3 fire, row4 strike.

Frames keep their full cell (no rembg, no trim) — the jumbotron is a
broadcast screen, so a baked studio background is a feature, not a bug,
and full cells guarantee a stable anchor across every clip.

Run with any python that has PIL:
  python slice_boss_rows.py <sheet.png> --boss "Sentinel Prime" ^
      --map idle,telegraph,fire,strike [--cols 4]

--map lists the clip per row, top to bottom. Use "skip" to drop a row.
Output: assets/sprites/Enemies/<boss>/jumbo_01.png..        (idle)
        assets/sprites/Enemies/<boss>/jumbo_<clip>_01.png.. (others)
boss.gd scans numbered frames from 01 and stops at the first gap.
"""
import argparse
from pathlib import Path
from PIL import Image

GAME = Path(r"F:\J Hayes\AI\NeonPossum")
VALID = {"idle", "telegraph", "fire", "strike", "skip"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("--boss", required=True, help='folder name under Enemies/')
    ap.add_argument("--map", required=True,
                    help="comma list, one clip per row: idle,telegraph,fire,strike (or skip)")
    ap.add_argument("--cols", type=int, default=4)
    args = ap.parse_args()

    clips = [c.strip().lower() for c in args.map.split(",")]
    bad = [c for c in clips if c not in VALID]
    if bad:
        raise SystemExit(f"unknown clip(s) {bad}; valid: {sorted(VALID)}")

    out_dir = GAME / "assets" / "sprites" / "Enemies" / args.boss
    if not out_dir.is_dir():
        raise SystemExit(f"boss folder not found: {out_dir}")

    im = Image.open(args.sheet).convert("RGB")
    rows = len(clips)
    cw, ch = im.width // args.cols, im.height // rows
    for r, clip in enumerate(clips):
        if clip == "skip":
            continue
        prefix = "jumbo_" if clip == "idle" else f"jumbo_{clip}_"
        for c in range(args.cols):
            cell = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            dest = out_dir / f"{prefix}{c + 1:02d}.png"
            cell.save(dest)
            print(f"row {r + 1} col {c + 1} -> {dest.name}  ({cell.width}x{cell.height})")


if __name__ == "__main__":
    main()
